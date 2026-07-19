import Foundation
#if os(iOS)
import AVFoundation
import Speech
import Combine

/// Ghi âm người dùng đọc theo (shadowing) và nhận diện giọng nói bằng Speech framework.
/// Dùng chung AVAudioEngine để vừa ghi ra file .caf vừa đẩy buffer vào SFSpeechRecognizer,
/// đồng thời tính mức âm lượng (RMS) để UI hiển thị mic level.
@MainActor
final class SpeechRecognitionService: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var audioLevel: Float = 0

    enum PermissionStatus {
        case granted, denied, undetermined
    }

    struct RecordingResult {
        let transcript: String
        let recordingURL: URL
    }

    enum RecognitionError: LocalizedError {
        case permissionDenied
        case recognizerUnavailable
        case audioEngineFailure(String)
        case cancelled

        var errorDescription: String? {
            switch self {
            case .permissionDenied:
                return "Chưa được cấp quyền micro hoặc nhận diện giọng nói."
            case .recognizerUnavailable:
                return "Không thể sử dụng nhận diện giọng nói lúc này."
            case .audioEngineFailure(let message):
                return "Lỗi ghi âm: \(message)"
            case .cancelled:
                return "Đã huỷ ghi âm."
            }
        }
    }

    private(set) var permissionStatus: PermissionStatus = .undetermined

    /// Mức âm lượng dưới ngưỡng này được coi là im lặng khi tính silence timeout.
    private let silenceLevelThreshold: Float = 0.05
    private let pollingInterval: UInt64 = 100_000_000 // 0.1s

    private let audioEngine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioFile: AVAudioFile?
    private var currentRecordingURL: URL?

    private var lastTranscript = ""
    private var lastTranscriptChangeDate: Date?
    private var manualStopRequested = false
    private var cancelRequested = false

    // MARK: - Quyền

    /// Xin quyền micro (iOS 17 API) và quyền nhận diện giọng nói. Cập nhật permissionStatus.
    func requestPermissions() async -> Bool {
        let micGranted = await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
        guard micGranted else {
            permissionStatus = .denied
            return false
        }

        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }

        if speechStatus == .authorized {
            permissionStatus = .granted
            return true
        } else {
            permissionStatus = .denied
            return false
        }
    }

    // MARK: - Ghi âm & nhận diện

    /// Ghi âm tối đa `maxDuration` giây, dừng sớm nếu đã có lời nói mà im lặng liên tục
    /// `silenceTimeout` giây, hoặc khi stop()/cancel() được gọi thủ công.
    func record(maxDuration: TimeInterval, silenceTimeout: TimeInterval = 1.2) async throws -> RecordingResult {
        guard !isRecording else {
            throw RecognitionError.audioEngineFailure("Đang có phiên ghi âm khác chạy")
        }

        if permissionStatus != .granted {
            let granted = await requestPermissions()
            guard granted else { throw RecognitionError.permissionDenied }
        }

        let locale = Locale(identifier: "en-US")
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            throw RecognitionError.recognizerUnavailable
        }
        self.recognizer = recognizer

        manualStopRequested = false
        cancelRequested = false
        lastTranscript = ""
        lastTranscriptChangeDate = nil
        isRecording = true
        audioLevel = 0

        ShadowingAudioSession.activateRecording()
        defer {
            ShadowingAudioSession.restorePlayback()
            isRecording = false
            audioLevel = 0
        }

        let recordingURL = try Self.makeRecordingURL()
        currentRecordingURL = recordingURL

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        do {
            audioFile = try AVAudioFile(forWriting: recordingURL, settings: recordingFormat.settings)
        } catch {
            cleanupAfterRecording()
            throw RecognitionError.audioEngineFailure(error.localizedDescription)
        }

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            guard let self else { return }
            self.recognitionRequest?.append(buffer)
            try? self.audioFile?.write(from: buffer)
            let level = Self.rmsLevel(of: buffer)
            Task { @MainActor in
                self.audioLevel = level
            }
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            cleanupAfterRecording()
            throw RecognitionError.audioEngineFailure(error.localizedDescription)
        }

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, _ in
            guard let self, let result else { return }
            let transcript = result.bestTranscription.formattedString
            Task { @MainActor in
                if transcript != self.lastTranscript {
                    self.lastTranscript = transcript
                    self.lastTranscriptChangeDate = Date()
                }
            }
        }

        do {
            try await waitUntilFinished(maxDuration: maxDuration, silenceTimeout: silenceTimeout)
        } catch {
            cleanupAfterRecording()
            try? FileManager.default.removeItem(at: recordingURL)
            throw error
        }

        let transcript = lastTranscript
        cleanupAfterRecording()

        if cancelRequested {
            try? FileManager.default.removeItem(at: recordingURL)
            throw RecognitionError.cancelled
        }

        return RecordingResult(transcript: transcript, recordingURL: recordingURL)
    }

    /// Dừng ghi âm thủ công, giữ lại transcript đã nhận diện được tới thời điểm này.
    func stop() {
        manualStopRequested = true
    }

    /// Huỷ giữa chừng, xoá file ghi âm dở dang.
    func cancel() {
        cancelRequested = true
        manualStopRequested = true
    }

    private func waitUntilFinished(maxDuration: TimeInterval, silenceTimeout: TimeInterval) async throws {
        let startDate = Date()
        while true {
            try Task.checkCancellation()

            if manualStopRequested { return }
            if Date().timeIntervalSince(startDate) >= maxDuration { return }

            if let lastChange = lastTranscriptChangeDate, !lastTranscript.isEmpty {
                let silentFor = Date().timeIntervalSince(lastChange)
                if silentFor >= silenceTimeout, audioLevel < silenceLevelThreshold {
                    return
                }
            }

            try await Task.sleep(nanoseconds: pollingInterval)
        }
    }

    private func cleanupAfterRecording() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        audioFile = nil
        recognizer = nil
        currentRecordingURL = nil
    }

    // MARK: - Tiện ích

    private static func rmsLevel(of buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData?[0] else { return 0 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0 }

        var sum: Float = 0
        for i in 0..<frameLength {
            let sample = channelData[i]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(frameLength))
        return min(1.0, rms * 20)
    }

    private static func recordingsDirectory() throws -> URL {
        let caches = try FileManager.default.url(
            for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        let directory = caches.appendingPathComponent("ShadowingRecordings", isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory
    }

    private static func makeRecordingURL() throws -> URL {
        let directory = try recordingsDirectory()
        return directory.appendingPathComponent("\(UUID().uuidString).caf")
    }

    /// Xoá bớt file ghi âm cũ, chỉ giữ lại `n` file gần nhất theo ngày tạo.
    static func cleanupOldRecordings(keepingLast n: Int = 50) {
        guard let directory = try? recordingsDirectory() else { return }
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.creationDateKey]
        )) ?? []

        let sorted = files.sorted { lhs, rhs in
            let lhsDate = (try? lhs.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
            let rhsDate = (try? rhs.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
            return lhsDate > rhsDate
        }

        guard sorted.count > n else { return }
        for file in sorted.dropFirst(n) {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
#else
import Combine

/// macOS chưa hỗ trợ shadowing - giữ cùng API surface để code gọi compile được cả 2 platform.
@MainActor
final class SpeechRecognitionService: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var audioLevel: Float = 0

    enum PermissionStatus {
        case granted, denied, undetermined
    }

    struct RecordingResult {
        let transcript: String
        let recordingURL: URL
    }

    enum RecognitionError: LocalizedError {
        case unavailable

        var errorDescription: String? {
            switch self {
            case .unavailable:
                return "Shadowing chưa hỗ trợ trên macOS"
            }
        }
    }

    private(set) var permissionStatus: PermissionStatus = .undetermined

    func requestPermissions() async -> Bool {
        permissionStatus = .denied
        return false
    }

    func record(maxDuration: TimeInterval, silenceTimeout: TimeInterval = 1.2) async throws -> RecordingResult {
        throw RecognitionError.unavailable
    }

    func stop() {}

    func cancel() {}

    static func cleanupOldRecordings(keepingLast n: Int = 50) {}
}
#endif
