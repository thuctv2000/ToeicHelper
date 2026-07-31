import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Chế độ Shadowing: nghe câu gốc -> ghi âm đọc theo -> chấm "độ khớp" -> xem lại -> câu kế tiếp.
/// Chỉ hỗ trợ iOS (cần Speech framework ghi âm+nhận diện); trên macOS hiện thông báo chưa hỗ trợ.
struct ShadowingModeView: View {
    let detail: ListeningLessonDetail
    /// Vị trí (sentence.position) câu để seed phiên đầu tiên (vd bắc cầu từ Chép chính tả).
    /// nil = luyện toàn bài.
    var initialPositions: [Int]? = nil

    #if os(iOS)
    @Environment(\.deps) private var deps
    @EnvironmentObject private var progressStore: ProgressStore
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @StateObject private var player = ListeningAudioPlayer()
    @StateObject private var speech = SpeechRecognitionService()
    @StateObject private var resultsStore: ShadowingResultsStore
    @AppStorage("shadowingAutoAdvance") private var autoAdvance = false

    /// Danh sách vị trí câu cho phiên hiện tại (nil = toàn bộ bài); đổi giá trị này + `sessionID`
    /// để buộc SwiftUI tạo lại `ShadowingSessionView` (và engine bên trong) từ đầu.
    @State private var sessionPositions: [Int]?
    @State private var sessionID = UUID()

    init(detail: ListeningLessonDetail, initialPositions: [Int]? = nil) {
        self.detail = detail
        self.initialPositions = initialPositions
        _resultsStore = StateObject(wrappedValue: ShadowingResultsStore(lessonID: detail.id))
        _sessionPositions = State(initialValue: initialPositions)
    }
    #endif

    var body: some View {
        #if os(iOS)
        ShadowingSessionView(
            detail: detail,
            player: player,
            speech: speech,
            resultsStore: resultsStore,
            positions: sessionPositions,
            scorer: deps.makeScorer(isPremium: entitlementStore.isPremium),
            autoAdvance: $autoAdvance,
            onActivity: { [progressStore] sentences, seconds in
                progressStore.recordActivity(sentences: sentences, seconds: seconds)
            },
            onRestart: { positions in
                sessionPositions = positions
                sessionID = UUID()
            }
        )
        .id(sessionID)
        #else
        ContentUnavailableView {
            Label("Shadowing", systemImage: "waveform.badge.mic")
        } description: {
            Text("Shadowing cần micro và nhận diện giọng nói, hiện chỉ hỗ trợ trên iPhone/iPad.")
        }
        .frame(maxHeight: .infinity)
        #endif
    }
}

#if os(iOS)
/// Sở hữu `ShadowingEngine` cho một phiên luyện cụ thể (toàn bài hoặc subset câu yếu).
/// View cha tạo lại view này (qua `.id()`) khi cần đổi `positions`, vì `positions` cố định
/// trong vòng đời của engine.
private struct ShadowingSessionView: View {
    let detail: ListeningLessonDetail
    @ObservedObject var player: ListeningAudioPlayer
    @ObservedObject var speech: SpeechRecognitionService
    @ObservedObject var resultsStore: ShadowingResultsStore
    @StateObject private var engine: ShadowingEngine
    @Binding var autoAdvance: Bool
    let onRestart: ([Int]?) -> Void

    @AppStorage("shadowingShowTranscript") private var showTranscript = true
    @State private var isRequestingPermission = false
    @State private var showEndConfirm = false
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @Environment(\.deps) private var deps
    @State private var showPaywall = false

    /// Sóng âm của câu đang xem lại. `nil` = chưa rút xong; `.empty` = không đọc được file.
    @State private var originalEnvelope: WaveformExtractor.Envelope?
    @State private var recordingEnvelope: WaveformExtractor.Envelope?
    /// Câu đang có sóng âm, để không rút lại khi view render lại vì lý do khác.
    @State private var envelopePosition: Int?

    init(
        detail: ListeningLessonDetail,
        player: ListeningAudioPlayer,
        speech: SpeechRecognitionService,
        resultsStore: ShadowingResultsStore,
        positions: [Int]?,
        scorer: PronunciationScoring,
        autoAdvance: Binding<Bool>,
        onActivity: @escaping (Int, Int) -> Void,
        onRestart: @escaping ([Int]?) -> Void
    ) {
        self.detail = detail
        self.player = player
        self.speech = speech
        self.resultsStore = resultsStore
        self._autoAdvance = autoAdvance
        self.onRestart = onRestart
        _engine = StateObject(wrappedValue: ShadowingEngine(
            detail: detail,
            player: player,
            speech: speech,
            scorer: scorer,
            resultsStore: resultsStore,
            positions: positions,
            autoAdvance: autoAdvance.wrappedValue,
            onActivity: onActivity
        ))
    }

    var body: some View {
        content
            .onChange(of: autoAdvance) { _, newValue in engine.autoAdvance = newValue }
            .onChange(of: engine.phase) { _, newPhase in
                if case .review(let position) = newPhase {
                    if let result = resultsStore.result(for: position) {
                        playFeedbackHaptic(success: result.assessment.score >= 0.6)
                    }
                    Task { await loadEnvelopes(for: position) }
                } else {
                    envelopePosition = nil
                }
            }
            .onDisappear { engine.cancelSession() }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
    }

    @ViewBuilder
    private var content: some View {
        switch engine.phase {
        case .idle:
            startScreen
        case .listening, .recording, .scoring, .review:
            sessionScreen
        case .finished:
            finishedScreen
        }
    }

    // MARK: - Màn bắt đầu

    private var startScreen: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                    Image(systemName: "waveform.badge.mic")
                        .font(.largeTitle)
                        .imageScale(.large)
                        .foregroundStyle(.tint)
                    Text("Luyện Shadowing")
                        .font(.title2.weight(.semibold))
                    Text("\(engine.totalCount) câu")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let average = resultsStore.averageScore {
                        Text("Độ khớp trung bình lần trước: \(Int((average * 100).rounded()))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .cardBackground()

                VStack(spacing: 0) {
                    Toggle("Tự chuyển câu", isOn: $autoAdvance)
                    Divider().padding(.vertical, 10)
                    // LabeledContent để nhãn nằm trái, control nằm phải giống hàng Toggle ở trên —
                    // Picker trần ngoài Form chỉ hiện giá trị, người dùng không biết nó là gì.
                    LabeledContent("Tốc độ nghe") {
                        Picker("Tốc độ nghe", selection: $engine.listenRate) {
                            ForEach(ShadowingEngine.listenRateOptions, id: \.self) { rate in
                                Text(Self.rateLabel(rate)).tag(rate)
                            }
                        }
                        .labelsHidden()
                    }
                    Divider().padding(.vertical, 10)
                    LabeledContent("Nghe mỗi câu") {
                        Picker("Nghe mỗi câu", selection: $engine.listenRepeat) {
                            ForEach(1...5, id: \.self) { count in
                                Text("\(count) lần").tag(count)
                            }
                        }
                        .labelsHidden()
                    }
                }
                .padding()
                .cardBackground()

                if speech.permissionStatus == .denied {
                    permissionDeniedView
                } else {
                    Button {
                        Task { await beginSession() }
                    } label: {
                        if isRequestingPermission {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Bắt đầu luyện")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(isRequestingPermission || engine.totalCount == 0)
                }
            }
            .padding()
            .readableWidth()
        }
    }

    private static func rateLabel(_ rate: Float) -> String {
        rate == 1.0 ? "Bình thường" : String(format: "%g×", rate)
    }

    private var permissionDeniedView: some View {
        ContentUnavailableView {
            Label("Chưa có quyền micro", systemImage: "mic.slash")
        } description: {
            Text("Hãy cấp quyền Micro và Nhận diện giọng nói trong Cài đặt để luyện Shadowing.")
        } actions: {
            Button("Mở Cài đặt") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private func beginSession() async {
        isRequestingPermission = true
        defer { isRequestingPermission = false }
        let granted = await speech.requestPermissions()
        guard granted else { return }
        engine.autoAdvance = autoAdvance
        engine.start()
    }

    // MARK: - Trong session

    private var sessionScreen: some View {
        ScrollView {
            VStack(spacing: 16) {
                progressHeader
                sentenceCard
                phaseStatus
                if case .review = engine.phase {
                    reviewBlock
                }
            }
            .padding()
            .readableWidth()
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Kết thúc") { showEndConfirm = true }
            }
        }
        .confirmationDialog(
            "Kết thúc phiên luyện?",
            isPresented: $showEndConfirm,
            titleVisibility: .visible
        ) {
            Button("Kết thúc", role: .destructive) { engine.cancelSession() }
            Button("Tiếp tục luyện", role: .cancel) {}
        }
    }

    private var progressHeader: some View {
        VStack(spacing: 6) {
            HStack {
                Text("Câu \(engine.currentPositionIndex)/\(engine.totalCount)")
                    .font(.caption.bold())
                Spacer()
            }
            let progress = engine.totalCount == 0 ? 0 : Double(engine.currentPositionIndex) / Double(engine.totalCount)
            ProgressView(value: progress)
                .tint(.accentColor)
        }
    }

    private var sentenceCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            if detail.contentType == .conversation,
               let sentence = engine.currentSentence,
               let speaker = detail.speaker(for: sentence.speakerTag) {
                Text(speakerLabel(speaker))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if let sentence = engine.currentSentence {
                if showTranscript {
                    Text(sentence.textDisplay)
                        .font(.body)
                } else {
                    Text("Câu \(sentence.position)")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .cardBackground()
        .overlay(alignment: .topTrailing) {
            Button {
                showTranscript.toggle()
            } label: {
                Image(systemName: showTranscript ? "eye.slash" : "eye")
            }
            .buttonStyle(.plain)
            .padding(10)
            .foregroundStyle(.secondary)
            .accessibilityLabel(showTranscript ? "Ẩn transcript" : "Hiện transcript")
        }
    }

    @ViewBuilder
    private var phaseStatus: some View {
        switch engine.phase {
        case .listening:
            Label("Đang phát bản gốc...", systemImage: "speaker.wave.2.fill")
                .font(.headline)
                .symbolEffect(.variableColor.iterative, isActive: true)
                .frame(maxWidth: .infinity)
                .padding()
                .cardBackground()

        case .recording:
            VStack(spacing: 12) {
                Label("Đang nghe bạn đọc...", systemImage: "mic.fill")
                    .font(.headline)
                    .foregroundStyle(.red)
                    .symbolEffect(.pulse, isActive: true)

                Gauge(value: Double(speech.audioLevel), in: 0...1) {
                    EmptyView()
                }
                .gaugeStyle(.linearCapacity)
                .tint(.red)

                Button("Xong") {
                    engine.stopRecordingEarly()
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .cardBackground()

        case .scoring:
            HStack {
                ProgressView()
                Text("Đang chấm...")
            }
            .frame(maxWidth: .infinity)
            .padding()
            .cardBackground()

        default:
            EmptyView()
        }
    }

    private var reviewBlock: some View {
        VStack(alignment: .leading, spacing: 14) {
            if case .review(let position) = engine.phase, let result = resultsStore.result(for: position) {
                let isAzureResult = result.assessment.wordScores.contains { $0.accuracy != nil }

                VStack(spacing: 4) {
                    Text("\(Int((result.assessment.score * 100).rounded()))%")
                        .font(.system(.largeTitle, design: .rounded).bold())
                        .foregroundStyle(result.assessment.score >= 0.6 ? .green : .orange)
                    Text(isAzureResult ? "Điểm phát âm" : "Độ khớp")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let fluency = result.assessment.fluencyScore {
                        Text("Trôi chảy: \(Int(fluency.rounded()))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)

                if !entitlementStore.isPremium {
                    Button {
                        showPaywall = true
                    } label: {
                        HStack {
                            Label("Chấm phát âm chi tiết", systemImage: "waveform.badge.mic")
                                .font(.caption)
                            Spacer()
                            Text("Premium")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(.tint.opacity(0.15), in: .capsule)
                                .foregroundStyle(.tint)
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Kết quả")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    FlowLayout(spacing: 6) {
                        ForEach(Array(result.assessment.wordScores.enumerated()), id: \.offset) { _, wordScore in
                            Text(wordScore.word)
                                .foregroundStyle(wordColor(for: wordScore))
                        }
                    }
                }

                if !result.assessment.transcript.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Bạn đã nói")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(result.assessment.transcript)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let lastError = engine.lastError {
                Text(lastError)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.yellow.opacity(0.15), in: .rect(cornerRadius: 8, style: .continuous))
            }

            VStack(spacing: 10) {
                waveformBlock

                HStack(spacing: 10) {
                    Button("Bản gốc") { engine.replayOriginal() }
                        .buttonStyle(.bordered)

                    Button("Giọng bạn") { engine.replayRecording() }
                        .buttonStyle(.bordered)
                        .disabled(!hasRecording)

                    Button("Nói lại") { engine.retryCurrentSentence() }
                        .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity)

                Button("Tiếp") { engine.advance() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding()
        .cardBackground()
    }

    /// Kết quả Azure (accuracy != nil) tô theo ngưỡng độ chính xác; kết quả local (accuracy nil)
    /// giữ nguyên style matched/đỏ.
    private func wordColor(for wordScore: PronunciationWordScore) -> Color {
        guard let accuracy = wordScore.accuracy else {
            return wordScore.matched ? Color.primary : Color.red
        }
        if accuracy >= 80 { return .green }
        if accuracy >= 60 { return .orange }
        return .red
    }

    // MARK: - Sóng âm so sánh

    @ViewBuilder
    private var waveformBlock: some View {
        if let original = originalEnvelope, let recording = recordingEnvelope,
           !original.isEmpty, !recording.isEmpty {
            WaveformComparisonView(original: original, recording: recording)
        } else if originalEnvelope == nil || recordingEnvelope == nil {
            // Đang rút sóng — giữ chỗ đúng chiều cao để khối kết quả không nhảy.
            ProgressView()
                .frame(maxWidth: .infinity)
                .frame(height: 90)
        }
        // Rút không ra (file thiếu/hỏng): không hiện gì, waveform chỉ là phần phụ trợ.
    }

    /// Rút sóng âm cho câu đang xem lại. Bản gốc lấy từ cache local; chưa cache thì bỏ qua thay vì
    /// tải lại — người dùng vừa nghe câu đó nên hầu như luôn đã có trong cache.
    private func loadEnvelopes(for position: Int) async {
        guard envelopePosition != position else { return }
        envelopePosition = position
        originalEnvelope = nil
        recordingEnvelope = nil

        let recordingURL = engine.currentRecordingURL
        let originalURL = engine.currentSentence
            .flatMap { URL(string: $0.audioURL) }
            .flatMap { deps.audioCache.localURL(for: $0) }

        // Rút song song hai file — mỗi file mất vài chục ms, làm tuần tự thì người dùng thấy giật.
        async let original: WaveformExtractor.Envelope = {
            guard let originalURL else { return .empty }
            return await WaveformExtractor.envelope(from: originalURL)
        }()
        async let recording: WaveformExtractor.Envelope = {
            guard let recordingURL else { return .empty }
            return await WaveformExtractor.envelope(from: recordingURL)
        }()

        let (originalResult, recordingResult) = await (original, recording)
        guard envelopePosition == position else { return }  // đã sang câu khác trong lúc rút
        originalEnvelope = originalResult
        recordingEnvelope = recordingResult
    }

    private var hasRecording: Bool {
        if case .review(let position) = engine.phase, let result = resultsStore.result(for: position) {
            return result.recordingFileName != nil
        }
        return false
    }

    private func speakerLabel(_ speaker: ListeningSpeaker) -> String {
        var parts = [speaker.tag]
        if let role = speaker.role { parts.append(role) }
        return parts.joined(separator: " • ")
    }

    // MARK: - Màn kết thúc

    private var finishedScreen: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.largeTitle)
                        .imageScale(.large)
                        .foregroundStyle(.green)
                    Text("Hoàn thành phiên luyện")
                        .font(.title2.weight(.semibold))
                    if let average = resultsStore.averageScore {
                        Text("Độ khớp trung bình: \(Int((average * 100).rounded()))%")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Text("Tổng \(detail.sentences.count) câu")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .cardBackground()

                let weakPositions = resultsStore.weakPositions(threshold: 0.6)
                if !weakPositions.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Câu cần luyện lại")
                            .font(.headline)
                        ForEach(weakPositions, id: \.self) { position in
                            if let sentence = detail.sentences.first(where: { $0.position == position }),
                               let result = resultsStore.result(for: position) {
                                HStack(alignment: .top) {
                                    Text(sentence.textDisplay)
                                        .font(.body)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text("\(Int((result.assessment.score * 100).rounded()))%")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                    .padding()
                    .cardBackground()

                    Button {
                        onRestart(weakPositions)
                    } label: {
                        Text("Luyện lại câu yếu")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }

                Button {
                    onRestart(nil)
                } label: {
                    Text("Luyện lại từ đầu")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                Button {
                    engine.cancelSession()
                } label: {
                    Text("Xong")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding()
            .readableWidth()
        }
    }

    private func playFeedbackHaptic(success: Bool) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(success ? .success : .warning)
    }
}
#endif
