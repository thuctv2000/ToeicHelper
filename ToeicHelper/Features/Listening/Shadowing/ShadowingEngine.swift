import Foundation
import Combine

/// Trạng thái hiện tại của một phiên luyện shadowing.
enum ShadowingPhase: Equatable {
    case idle
    case listening(position: Int)   // đang phát audio câu gốc
    case recording(position: Int)   // đang ghi âm người dùng đọc theo
    case scoring(position: Int)     // đang chấm điểm
    case review(position: Int)      // kết quả đọc từ resultsStore, chờ người dùng bấm tiếp
    case finished
}

/// State machine điều phối một phiên luyện shadowing qua các câu trong bài nghe:
/// nghe câu gốc -> ghi âm -> chấm điểm -> xem lại -> câu kế tiếp.
@MainActor
final class ShadowingEngine: ObservableObject {
    @Published private(set) var phase: ShadowingPhase = .idle
    @Published var autoAdvance: Bool = false
    @Published private(set) var lastError: String?

    /// Tốc độ nghe câu gốc trước khi đọc theo. Nghe chậm rồi tăng dần là cách luyện shadowing
    /// tiêu chuẩn; dùng `transientRate` nên không đụng tốc độ mặc định của toàn app.
    @Published var listenRate: Float = 1.0
    /// Số lần phát câu gốc trước mỗi lượt ghi âm (1–5). Lặp nhiều lần cùng một câu là cơ chế
    /// cốt lõi của shadowing, trước đây không có nên mỗi câu chỉ nghe được đúng một lần.
    @Published var listenRepeat: Int = 1

    /// Các mức tốc độ cho picker.
    static let listenRateOptions: [Float] = [0.5, 0.75, 1.0, 1.25]
    /// Khoảng nghỉ giữa hai lần phát lặp.
    private static let repeatGapNanos: UInt64 = 600_000_000

    private let detail: ListeningLessonDetail
    private let player: ListeningAudioPlayer
    private let speech: SpeechRecognitionService
    private let scorer: PronunciationScoring
    private let resultsStore: ShadowingResultsStore
    /// Ghi nhận hoạt động học khi kết thúc phiên (tham số: số câu, số giây).
    /// Caller nối vào `ProgressStore.recordActivity` — inject closure để engine không ôm singleton.
    private let onActivity: (Int, Int) -> Void
    private let positions: [Int]

    private var currentIndex = 0
    private var sessionTask: Task<Void, Never>?
    private var sessionStartDate: Date?
    private var completedPositions = Set<Int>()

    /// `positions` nil = luyện tất cả câu theo thứ tự trong bài; truyền subset để luyện lại câu yếu.
    init(
        detail: ListeningLessonDetail,
        player: ListeningAudioPlayer,
        speech: SpeechRecognitionService,
        scorer: PronunciationScoring,
        resultsStore: ShadowingResultsStore,
        positions: [Int]? = nil,
        autoAdvance: Bool = false,
        onActivity: @escaping (Int, Int) -> Void = { _, _ in }
    ) {
        self.detail = detail
        self.player = player
        self.speech = speech
        self.scorer = scorer
        self.resultsStore = resultsStore
        self.onActivity = onActivity
        // Seed ngay trong init (chưa có observer nào) để view không phải gán @Published
        // trong onAppear — gán trong vòng cập nhật view gây warning "Publishing changes...".
        self.autoAdvance = autoAdvance
        if let positions {
            let sentencePositions = Set(detail.sentences.map { $0.position })
            self.positions = positions.filter { sentencePositions.contains($0) }.sorted()
        } else {
            self.positions = detail.sentences.map { $0.position }.sorted()
        }
    }

    // MARK: - Điều khiển phiên

    /// Bắt đầu chạy tuần tự qua danh sách câu.
    func start() {
        guard sessionTask == nil else { return }
        guard !positions.isEmpty else {
            phase = .finished
            return
        }
        currentIndex = 0
        lastError = nil
        completedPositions.removeAll()
        sessionStartDate = .now
        sessionTask = Task { [weak self] in
            await self?.runSession()
        }
    }

    /// Chuyển sang câu kế tiếp (hoặc kết thúc phiên nếu đã hết câu).
    func advance() {
        guard sessionTask == nil else { return }
        currentIndex += 1
        sessionTask = Task { [weak self] in
            await self?.runSession()
        }
    }

    func replayOriginal() {
        guard case .review(let position) = phase, let sentence = sentence(at: position) else { return }
        player.transientRate = listenRate
        player.play(urlString: sentence.audioURL) { [weak player] in
            player?.transientRate = nil
        }
    }

    /// Phát lại bản ghi âm của người dùng cho câu đang xem lại.
    func replayRecording() {
        guard case .review(let position) = phase,
              let result = resultsStore.result(for: position),
              let fileName = result.recordingFileName else { return }
        // Giọng mình luôn phát ở tốc độ thật, kể cả khi tốc độ nghe đang là 0.75× — và reset ở đây
        // còn dọn luôn `transientRate` nếu lần "Bản gốc" trước bị cắt ngang trước khi kịp reset.
        player.transientRate = nil
        let url = Self.recordingsDirectory().appendingPathComponent(fileName)
        player.play(urlString: url.absoluteString)
    }

    /// Ghi âm lại và chấm lại câu đang xem lại (không tính là câu mới trong tiến trình phiên).
    ///
    /// Phải tự trả `sessionTask` về nil khi xong — `runSession()` có `defer` riêng, còn nhánh này
    /// thì không, nên nếu thiếu thì `advance()`/`retryCurrentSentence()` bị guard chặn vĩnh viễn
    /// và phiên kẹt lại ở câu vừa thử.
    func retryCurrentSentence() {
        guard case .review(let position) = phase, let sentence = sentence(at: position) else { return }
        guard sessionTask == nil else { return }
        sessionTask = Task { [weak self] in
            guard let self else { return }
            defer { self.sessionTask = nil }
            await self.recordAndScore(sentence: sentence)
        }
    }

    func stopRecordingEarly() {
        speech.stop()
    }

    // MARK: - Trạng thái hiển thị cho UI

    /// Tổng số câu trong phiên hiện tại (theo `positions` truyền vào init).
    var totalCount: Int { positions.count }

    /// Vị trí (1-based) của câu đang xử lý trong danh sách `positions`; 0 nếu không có câu nào đang chạy.
    var currentPositionIndex: Int {
        guard let position = currentPhasePosition, let idx = positions.firstIndex(of: position) else { return 0 }
        return idx + 1
    }

    /// Câu đang được xử lý ở phase hiện tại (listening/recording/scoring/review), nil nếu idle/finished.
    var currentSentence: ListeningSentence? {
        guard let position = currentPhasePosition else { return nil }
        return sentence(at: position)
    }

    /// File ghi âm của câu đang xem lại, nếu còn trên đĩa. Dùng để vẽ waveform so sánh.
    var currentRecordingURL: URL? {
        guard case .review(let position) = phase,
              let fileName = resultsStore.result(for: position)?.recordingFileName else { return nil }
        let url = Self.recordingsDirectory().appendingPathComponent(fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private var currentPhasePosition: Int? {
        switch phase {
        case .listening(let position), .recording(let position), .scoring(let position), .review(let position):
            return position
        case .idle, .finished:
            return nil
        }
    }

    /// Huỷ toàn bộ phiên đang chạy, dừng phát/ghi âm, đưa về idle.
    func cancelSession() {
        sessionTask?.cancel()
        sessionTask = nil
        speech.cancel()
        player.stop()
        phase = .idle
    }

    // MARK: - Vòng lặp chính

    private func runSession() async {
        defer { sessionTask = nil }

        while currentIndex < positions.count {
            if Task.isCancelled { return }

            let position = positions[currentIndex]
            guard let sentence = sentence(at: position) else {
                currentIndex += 1
                continue
            }

            await recordAndScore(sentence: sentence)
            if Task.isCancelled { return }

            completedPositions.insert(position)

            if autoAdvance {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled { return }
                currentIndex += 1
            } else {
                // Đứng ở .review chờ view gọi advance()/retryCurrentSentence().
                return
            }
        }

        finishSession()
    }

    /// Nghe câu gốc -> ghi âm -> chấm điểm -> lưu kết quả -> chuyển phase .review.
    private func recordAndScore(sentence: ListeningSentence) async {
        let position = sentence.position

        phase = .listening(position: position)
        await listenToOriginal(urlString: sentence.audioURL)
        if Task.isCancelled { return }

        phase = .recording(position: position)
        // Trần an toàn, KHÔNG phải thời lượng kỳ vọng: `speech.record` tự dừng sau ~1.2s im lặng
        // khi người dùng đọc xong. Hệ số 1.3 cũ quá chật — người mới học đọc chậm hơn bản gốc là
        // bị cắt giữa câu rồi bị chấm thiếu từ, tức phạt đúng nhóm cần luyện nhất. Hệ số 2.0 phủ
        // được người đọc chậm gấp đôi bản gốc; nới hơn nữa thì ở nơi ồn (silence-detect không kích
        // hoạt) người dùng phải ngồi chờ hết trần.
        let maxDuration = max(5.0, Double(sentence.durationMs) / 1000 * 2.0 + 1.5)

        do {
            let recording = try await speech.record(maxDuration: maxDuration)
            if Task.isCancelled { return }

            phase = .scoring(position: position)
            let assessment = try await scorer.assess(
                recordingURL: recording.recordingURL,
                transcript: recording.transcript,
                referenceText: sentence.textDisplay
            )
            if Task.isCancelled { return }

            let fileName = recording.recordingURL.lastPathComponent
            let result = ShadowingSentenceResult(
                position: position,
                assessment: assessment,
                recordingFileName: fileName,
                attemptCount: 1,
                updatedAt: .now
            )
            resultsStore.upsert(result)
        } catch {
            // Lỗi ghi âm/chấm điểm không được làm kẹt session - ghi lỗi rồi vẫn cho xem lại/tiếp tục.
            lastError = error.localizedDescription
        }

        if Task.isCancelled { return }
        phase = .review(position: position)
    }

    /// Phát câu gốc `listenRepeat` lần ở tốc độ `listenRate`, rồi trả tốc độ về mặc định của app
    /// trước khi chuyển sang ghi âm.
    private func listenToOriginal(urlString: String) async {
        player.transientRate = listenRate
        defer { player.transientRate = nil }

        let times = max(1, min(listenRepeat, 5))
        for round in 0..<times {
            if Task.isCancelled { return }
            await playAndWait(urlString: urlString)
            if round < times - 1 {
                try? await Task.sleep(nanoseconds: Self.repeatGapNanos)
            }
        }
    }

    /// Phát audio và chờ tới khi phát xong (dùng continuation qua onFinished của player).
    private func playAndWait(urlString: String) async {
        await withCheckedContinuation { continuation in
            player.play(urlString: urlString) {
                continuation.resume()
            }
        }
    }

    private func finishSession() {
        let seconds: Int
        if let sessionStartDate {
            seconds = max(0, Int(Date().timeIntervalSince(sessionStartDate)))
        } else {
            seconds = 0
        }
        onActivity(completedPositions.count, seconds)
        phase = .finished
    }

    private func sentence(at position: Int) -> ListeningSentence? {
        detail.sentences.first { $0.position == position }
    }

    private static func recordingsDirectory() -> URL {
        let caches = (try? FileManager.default.url(
            for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )) ?? FileManager.default.temporaryDirectory
        return caches.appendingPathComponent("ShadowingRecordings", isDirectory: true)
    }
}
