import SwiftUI
import SwiftData
#if os(iOS)
import UIKit
#endif

enum ListeningDetailMode: String, CaseIterable {
    case listen = "Nghe"
    case dictation = "Chép chính tả"
    case shadowing = "Shadowing"
}

/// Chi tiết một bài nghe: chế độ Nghe (phát toàn bài / từng câu, có transcript) và
/// chế độ Chép chính tả (nghe từng câu, gõ lại, chấm theo từ).
struct ListeningLessonDetailView: View {
    let lessonID: String

    @State private var detail: ListeningLessonDetail?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var mode: ListeningDetailMode = .listen
    /// Vị trí (sentence.position) các câu để seed phiên shadowing khi bắc cầu từ Chép chính tả.
    @State private var shadowingInitialPositions: [Int]?

    @EnvironmentObject private var store: ListeningStore

    var body: some View {
        Group {
            if let detail {
                content(detail)
            } else if isLoading {
                ProgressView("Đang tải bài học...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                emptyView
            }
        }
        .navigationTitle(detail?.title ?? "Bài học")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task {
            await load()
        }
    }

    private func content(_ detail: ListeningLessonDetail) -> some View {
        VStack(spacing: 0) {
            Picker("Chế độ", selection: $mode) {
                ForEach(ListeningDetailMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding()

            switch mode {
            case .listen:
                ListenModeView(detail: detail)
            case .dictation:
                DictationModeView(detail: detail, onShadowingRequest: { positions in
                    shadowingInitialPositions = positions
                    mode = .shadowing
                })
            case .shadowing:
                ShadowingModeView(detail: detail, initialPositions: shadowingInitialPositions)
            }
        }
        // Khi rời khỏi Shadowing (đổi mode thủ công), bỏ danh sách câu bắc cầu để lần sau
        // vào Shadowing bằng picker sẽ luyện toàn bài thay vì lặp lại các câu cũ.
        .onChange(of: mode) { _, newMode in
            if newMode != .shadowing {
                shadowingInitialPositions = nil
            }
        }
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("Không tải được bài học", systemImage: "wifi.slash")
        } description: {
            Text(errorMessage ?? "Kiểm tra kết nối và thử lại.")
        } actions: {
            Button("Thử lại") { Task { await load() } }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxHeight: .infinity)
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let result = await store.fetchLessonDetail(id: lessonID)
        if let fetchedDetail = result.detail {
            detail = fetchedDetail
        } else {
            errorMessage = result.error
        }
    }
}

// MARK: - Listen mode

private struct ListenModeView: View {
    let detail: ListeningLessonDetail

    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var progressStore: ProgressStore
    @StateObject private var player = ListeningAudioPlayer()
    @State private var showTranscript = true
    @State private var playingSentencePosition: Int?
    @State private var loopSentence = false
    @State private var isDraggingSlider = false
    @State private var sliderValue: Double = 0
    @State private var sessionStart: Date?

    var body: some View {
        VStack(spacing: 0) {
            fullAudioBar
                .padding()
                .readableWidth()
            Divider()

            controlsBar
                .padding(.horizontal)
                .padding(.top, 8)
                .readableWidth()

            List {
                Section {
                    ForEach(detail.sentences) { sentence in
                        sentenceRow(sentence)
                    }
                }
                if !detail.vocab.isEmpty {
                    Section("Từ vựng") {
                        ForEach(detail.vocab) { vocab in
                            vocabRow(vocab)
                        }
                        addAllVocabButton
                    }
                }
            }
            #if os(macOS)
            .listStyle(.inset(alternatesRowBackgrounds: true))
            #endif
        }
        .onAppear {
            sessionStart = .now
            player.nowPlayingTitle = detail.title
            if UserDefaults.standard.bool(forKey: "listeningAutoPlay"), player.currentURLString == nil {
                playingSentencePosition = nil
                player.play(urlString: detail.fullAudioURL)
            }
        }
        .onDisappear {
            player.stop()
            // Ghi thời gian ở chế độ Nghe (0 câu), có trần chống giá trị bất thường.
            if let start = sessionStart {
                sessionStart = nil
                let seconds = min(max(Int(Date.now.timeIntervalSince(start)), 0), 2 * 60 * 60)
                if seconds > 0 {
                    progressStore.recordActivity(sentences: 0, seconds: seconds)
                }
            }
        }
        .onChange(of: loopSentence) { _, newValue in
            player.loopEnabled = newValue
        }
    }

    private var controlsBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle("Hiện lời thoại", isOn: $showTranscript)
                Spacer()
                speedMenu
            }
            HStack {
                Toggle("Lặp câu", isOn: $loopSentence)
                    .toggleStyle(.switch)
                Spacer()
            }
        }
    }

    private var speedMenu: some View {
        Menu {
            ForEach([0.5, 0.75, 1.0, 1.25, 1.5], id: \.self) { rate in
                Button {
                    player.playbackRate = Float(rate)
                } label: {
                    if player.playbackRate == Float(rate) {
                        Label(speedLabel(rate), systemImage: "checkmark")
                    } else {
                        Text(speedLabel(rate))
                    }
                }
            }
        } label: {
            Label(speedLabel(Double(player.playbackRate)), systemImage: "speedometer")
                .font(.caption.weight(.medium))
        }
    }

    private func speedLabel(_ rate: Double) -> String {
        "\(rate == rate.rounded() ? String(format: "%.0fx", rate) : String(format: "%.2gx", rate))"
    }

    private var isPlayingFullAudio: Bool { player.currentURLString == detail.fullAudioURL }

    private var fullAudioBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 16) {
                Button {
                    if isPlayingFullAudio {
                        player.togglePlayPause()
                    } else {
                        playingSentencePosition = nil
                        player.play(urlString: detail.fullAudioURL)
                    }
                } label: {
                    Image(systemName: (player.isPlaying) ? "pause.circle.fill" : "play.circle.fill")
                        .font(.largeTitle)
                        .imageScale(.large)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.isPlaying ? "Tạm dừng" : "Phát")
                // Chỉ ở chế độ Nghe (không có TextField), an toàn để dùng Space làm phím tắt phát/dừng.
                .keyboardShortcut(.space, modifiers: [])

                VStack(alignment: .leading, spacing: 2) {
                    Text("Nghe toàn bài")
                        .font(.subheadline.weight(.semibold))
                    Text(detail.contentType.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if isPlayingFullAudio {
                seekBar
            }
        }
        .padding(12)
        .cardBackground()
    }

    private var seekBar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 12) {
                Button {
                    player.skip(by: -5)
                } label: {
                    Image(systemName: "gobackward.5")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tua lại 5 giây")

                Slider(
                    value: Binding(
                        get: { isDraggingSlider ? sliderValue : player.currentTime },
                        set: { sliderValue = $0 }
                    ),
                    in: 0...max(player.duration, 0.1),
                    onEditingChanged: { editing in
                        if editing {
                            isDraggingSlider = true
                            sliderValue = player.currentTime
                        } else {
                            player.seek(to: sliderValue)
                            isDraggingSlider = false
                        }
                    }
                )

                Button {
                    player.skip(by: 5)
                } label: {
                    Image(systemName: "goforward.5")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tua tới 5 giây")
            }

            HStack {
                Text(formatTime(isDraggingSlider ? sliderValue : player.currentTime))
                Spacer()
                Text(formatTime(player.duration))
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        let minutes = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", minutes, secs)
    }

    private func sentenceRow(_ sentence: ListeningSentence) -> some View {
        let isPlayingThis = player.isPlaying && playingSentencePosition == sentence.position
        return Button {
            playingSentencePosition = sentence.position
            player.loopEnabled = loopSentence
            player.play(urlString: sentence.audioURL) {
                if !loopSentence {
                    playingSentencePosition = nil
                }
            }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isPlayingThis ? "pause.circle.fill" : "play.circle")
                    .foregroundStyle(.tint)
                    .font(.title3)
                    .accessibilityLabel(isPlayingThis ? "Tạm dừng câu" : "Phát câu")

                VStack(alignment: .leading, spacing: 4) {
                    if detail.contentType == .conversation, let speaker = detail.speaker(for: sentence.speakerTag) {
                        Text(speakerLabel(speaker))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    if showTranscript {
                        Text(sentence.textDisplay)
                            .font(.body)
                            .foregroundStyle(.primary)
                    } else {
                        Text("Câu \(sentence.position)")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 4)
    }

    private func speakerLabel(_ speaker: ListeningSpeaker) -> String {
        var parts = [speaker.tag]
        if let role = speaker.role { parts.append(role) }
        return parts.joined(separator: " • ")
    }

    private func vocabRow(_ vocab: ListeningVocab) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(vocab.word).font(.body.weight(.medium))
                    if let phonetic = vocab.phonetic, !phonetic.isEmpty {
                        Text(phonetic)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(vocab.meaningVi)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VocabAddButton(vocab: vocab, modelContext: modelContext)
        }
    }

    private var addAllVocabButton: some View {
        Button {
            VocabFlashcardHelper.addAll(detail.vocab, modelContext: modelContext)
        } label: {
            Label("Thêm tất cả vào Flash Cards", systemImage: "plus.rectangle.on.folder")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
    }

}

// MARK: - Vocab -> Flashcard sharing helpers

/// Tên bộ Flash Cards dùng chung cho từ vựng gom được khi luyện nghe. Cố định để tìm-hoặc-tạo
/// cùng một bộ giữa các phiên học khác nhau.
enum VocabFlashcardHelper {
    static let studySetName = "Từ vựng luyện nghe"

    static func findOrCreateStudySet(modelContext: ModelContext) -> StudySet {
        let name = studySetName
        let descriptor = FetchDescriptor<StudySet>(predicate: #Predicate { $0.name == name })
        if let existing = try? modelContext.fetch(descriptor).first {
            return existing
        }
        let set = StudySet(
            name: studySetName,
            detail: "Từ vựng gom từ các bài luyện nghe",
            iconName: "headphones",
            ownerUserID: AuthService.shared.userID ?? ""
        )
        modelContext.insert(set)
        return set
    }

    static func isAdded(_ vocab: ListeningVocab, modelContext: ModelContext) -> Bool {
        let name = studySetName
        let word = vocab.word.lowercased()
        let descriptor = FetchDescriptor<StudySet>(predicate: #Predicate { $0.name == name })
        guard let set = try? modelContext.fetch(descriptor).first else { return false }
        return set.cards.contains { $0.english.lowercased() == word }
    }

    static func add(_ vocab: ListeningVocab, modelContext: ModelContext) {
        let set = findOrCreateStudySet(modelContext: modelContext)
        let word = vocab.word.lowercased()
        guard !set.cards.contains(where: { $0.english.lowercased() == word }) else { return }
        let card = FlashCard(english: vocab.word, vietnamese: vocab.meaningVi, phonetic: vocab.phonetic ?? "")
        modelContext.insert(card)
        card.studySet = set
        try? modelContext.save()
    }

    static func addAll(_ vocabList: [ListeningVocab], modelContext: ModelContext) {
        let set = findOrCreateStudySet(modelContext: modelContext)
        let existingWords = Set(set.cards.map { $0.english.lowercased() })
        for vocab in vocabList where !existingWords.contains(vocab.word.lowercased()) {
            let card = FlashCard(english: vocab.word, vietnamese: vocab.meaningVi, phonetic: vocab.phonetic ?? "")
            modelContext.insert(card)
            card.studySet = set
        }
        try? modelContext.save()
    }

    /// Đã có FlashCard cho một từ tiếng Anh bất kỳ (không nhất thiết thuộc `detail.vocab`) chưa.
    static func isWordAdded(_ english: String, modelContext: ModelContext) -> Bool {
        let name = studySetName
        let lower = english.lowercased()
        let descriptor = FetchDescriptor<StudySet>(predicate: #Predicate { $0.name == name })
        guard let set = try? modelContext.fetch(descriptor).first else { return false }
        return set.cards.contains { $0.english.lowercased() == lower }
    }

    /// Thêm một từ tiếng Anh tuỳ ý (kèm nghĩa đã tra) vào bộ Flash Cards dùng chung.
    static func addWord(english: String, vietnamese: String, phonetic: String = "", modelContext: ModelContext) {
        let set = findOrCreateStudySet(modelContext: modelContext)
        let lower = english.lowercased()
        guard !set.cards.contains(where: { $0.english.lowercased() == lower }) else { return }
        let card = FlashCard(english: english, vietnamese: vietnamese, phonetic: phonetic)
        modelContext.insert(card)
        card.studySet = set
        try? modelContext.save()
    }
}

/// Nút thêm 1 từ vựng vào Flash Cards; hiển thị dấu tick nếu đã có sẵn trong bộ.
private struct VocabAddButton: View {
    let vocab: ListeningVocab
    let modelContext: ModelContext

    var body: some View {
        if VocabFlashcardHelper.isAdded(vocab, modelContext: modelContext) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else {
            Button {
                VocabFlashcardHelper.add(vocab, modelContext: modelContext)
            } label: {
                Image(systemName: "plus.circle")
                    .foregroundStyle(.tint)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Sổ từ nghe sai

/// Một từ người dùng nghe sai trong bài chép chính tả (dạng gốc + số lần sai).
private struct WrongWordEntry: Identifiable {
    let word: String        // dạng gốc trong đáp án
    let normalized: String  // dạng normalize để dedupe/so khớp vocab
    let count: Int          // số lần sai
    var id: String { normalized }
}

/// Section "Từ bạn nghe sai" trong tổng kết: liệt kê từ sai, cho thêm vào Flash Cards
/// (dùng nghĩa có sẵn nếu trùng vocab bài, ngược lại tra nghĩa qua TranslationService).
private struct WrongWordsSection: View {
    let entries: [WrongWordEntry]
    let vocab: [ListeningVocab]
    let modelContext: ModelContext

    /// Ký tự dấu câu cần cắt ở hai đầu để lấy từ tiếng Anh sạch cho flashcard.
    private static let trimPunctuation = CharacterSet(charactersIn: ".,!?;:\"'()[]{}…")

    @State private var added: Set<String> = []
    @State private var adding: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Từ bạn nghe sai")
                    .font(.headline)
                Spacer()
                Button {
                    Task { await addAll() }
                } label: {
                    Label("Thêm tất cả", systemImage: "plus.rectangle.on.folder")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .disabled(entries.allSatisfy { added.contains($0.normalized) })
            }
            ForEach(entries) { entry in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.word)
                            .font(.body.weight(.medium))
                        Text("Sai \(entry.count) lần")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    trailing(entry)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground()
        .onAppear(perform: syncAdded)
    }

    @ViewBuilder
    private func trailing(_ entry: WrongWordEntry) -> some View {
        if added.contains(entry.normalized) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else if adding.contains(entry.normalized) {
            ProgressView()
        } else {
            Button {
                Task { await add(entry) }
            } label: {
                Image(systemName: "plus.circle")
                    .foregroundStyle(.tint)
            }
            .buttonStyle(.plain)
        }
    }

    /// Đánh dấu các từ đã có sẵn trong bộ Flash Cards (từ phiên trước) để hiện checkmark.
    private func syncAdded() {
        for entry in entries {
            let english = cleanEnglish(entry.word)
            if VocabFlashcardHelper.isWordAdded(english, modelContext: modelContext) {
                added.insert(entry.normalized)
            }
        }
    }

    private func cleanEnglish(_ word: String) -> String {
        word.trimmingCharacters(in: Self.trimPunctuation)
    }

    private func add(_ entry: WrongWordEntry) async {
        guard !added.contains(entry.normalized), !adding.contains(entry.normalized) else { return }
        adding.insert(entry.normalized)
        defer { adding.remove(entry.normalized) }

        // Trùng từ vựng của bài -> dùng luôn nghĩa/phiên âm có sẵn.
        if let match = vocab.first(where: { DictationScorer.normalize($0.word) == entry.normalized }) {
            VocabFlashcardHelper.add(match, modelContext: modelContext)
            added.insert(entry.normalized)
            return
        }

        let english = cleanEnglish(entry.word)
        var meaning = "(chưa có nghĩa)"
        if let translated = try? await TranslationService.shared.translate(word: english),
           !translated.trimmingCharacters(in: .whitespaces).isEmpty {
            meaning = translated
        }
        VocabFlashcardHelper.addWord(english: english, vietnamese: meaning, modelContext: modelContext)
        added.insert(entry.normalized)
    }

    private func addAll() async {
        for entry in entries where !added.contains(entry.normalized) {
            await add(entry)
        }
    }
}

// MARK: - Dictation mode

/// Trạng thái đã lưu cho một câu: input người dùng gõ, kết quả chấm (nếu đã kiểm tra/xem đáp án),
/// và mức gợi ý đã dùng. Lưu theo mảng song song với `sentences` để cho phép back/forward mà
/// không mất dữ liệu và không đếm điểm trùng lặp.
private struct DictationSentenceState {
    var userInput: String = ""
    var results: [DictationDetailedWordResult]?
    var userResults: [DictationDetailedUserWordResult]?
    var revealed = false
    var hintLevel = 0   // 0 = tắt, 1 = số từ, 2 = + chữ cái đầu
    /// Chỉ số các từ trong câu người dùng đã tap để lộ nguyên từ (gợi ý theo từng từ).
    var revealedWordIndices: Set<Int> = []
}

private struct DictationModeView: View {
    let detail: ListeningLessonDetail
    /// Gọi khi người dùng muốn luyện Shadowing các câu chưa đúng; truyền danh sách sentence.position.
    var onShadowingRequest: (([Int]) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @StateObject private var player = ListeningAudioPlayer()
    @StateObject private var resultsStore: DictationResultsStore
    @State private var currentIndex = 0
    @State private var userInput = ""
    @State private var states: [DictationSentenceState]
    @State private var didRestore = false
    @State private var finishRecorded = false
    @State private var autoAdvanceTask: Task<Void, Never>?
    @State private var repeatTask: Task<Void, Never>?
    /// Token tăng dần mỗi lần bắt đầu phát câu mới; callback phát cũ so token để tự huỷ.
    @State private var playGeneration = 0
    @State private var sessionStart: Date?
    @FocusState private var inputFocused: Bool

    /// Số lần tự phát lại mỗi câu (1–3). Lưu qua @AppStorage.
    @AppStorage("dictationRepeatCount") private var repeatCount = 1

    /// Khoảng nghỉ giữa các lần tự phát lại (giây).
    private static let repeatGapSeconds: UInt64 = 800_000_000

    /// Trần thời gian ghi nhận cho một phiên học (chống giá trị bất thường, vd để app mở qua đêm).
    private static let maxSessionSeconds = 2 * 60 * 60

    private var sentences: [ListeningSentence] { detail.sentences }
    private var currentSentence: ListeningSentence? {
        guard sentences.indices.contains(currentIndex) else { return nil }
        return sentences[currentIndex]
    }

    init(detail: ListeningLessonDetail, onShadowingRequest: (([Int]) -> Void)? = nil) {
        self.detail = detail
        self.onShadowingRequest = onShadowingRequest
        _states = State(initialValue: Array(repeating: DictationSentenceState(), count: detail.sentences.count))
        _resultsStore = StateObject(wrappedValue: DictationResultsStore(lessonID: detail.id))
    }

    /// Tổng số câu đúng hoàn toàn / tổng số câu đã thử, tính lại từ mảng trạng thái (tránh đếm trùng).
    private var correctTotal: Int {
        states.reduce(0) { partial, state in
            guard let results = state.results else { return partial }
            let allCorrect = results.allSatisfy { if case .correct = $0 { return true } else { return false } }
            return partial + (allCorrect && !results.isEmpty ? 1 : 0)
        }
    }
    private var attemptedTotal: Int {
        states.filter { $0.results != nil }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            if let sentence = currentSentence {
                ScrollView {
                    VStack(spacing: 20) {
                        progressHeader

                        playbackControls(sentence)

                        hintView(sentence)

                        if let results = states[currentIndex].results {
                            resultView(results, userResults: states[currentIndex].userResults)
                        } else if states[currentIndex].revealed {
                            Text(sentence.textDisplay)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(.orange.opacity(0.12), in: .rect(cornerRadius: 10, style: .continuous))
                        }

                        TextField("Gõ những gì bạn nghe được...", text: $userInput, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .focused($inputFocused)
                            .onSubmit(submit)
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                            .autocorrectionDisabled()

                        actionButtons

                        navButtons

                        if !detail.vocab.isEmpty {
                            vocabSection
                        }

                        if allAnswered {
                            summaryCard
                        }
                    }
                    .padding()
                    .readableWidth()
                }
            } else {
                ContentUnavailableView("Bài học không có câu nào", systemImage: "text.badge.xmark")
                    .frame(maxHeight: .infinity)
            }
        }
        #if os(iOS)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Button {
                    playCurrent()
                } label: {
                    Label("Nghe lại", systemImage: "arrow.counterclockwise.circle")
                }
                Spacer()
                Button("Kiểm tra") { submit() }
                    .disabled(currentSentence == nil
                        || userInput.trimmingCharacters(in: .whitespaces).isEmpty
                        || states[currentIndex].results != nil)
            }
        }
        #endif
        .onAppear {
            sessionStart = .now
            restoreFromStore()
            playCurrent()
        }
        .onDisappear {
            autoAdvanceTask?.cancel()
            cancelRepeat()
            player.stop()
            // Chốt thời gian học còn lại của phiên (nếu bài đã xong thì chỉ tính phần sau khi xong).
            flushStudyTime()
        }
    }

    /// Ghi nhận thời gian học thực tế kể từ `sessionStart` (kèm số câu nếu có) rồi reset mốc,
    /// đảm bảo không đếm trùng giữa lúc hoàn thành bài và lúc rời màn hình.
    private func flushStudyTime(sentences: Int = 0) {
        var seconds = 0
        if let start = sessionStart {
            seconds = min(max(Int(Date.now.timeIntervalSince(start)), 0), Self.maxSessionSeconds)
            sessionStart = nil
        }
        guard sentences > 0 || seconds > 0 else { return }
        ProgressStore.shared.recordActivity(sentences: sentences, seconds: seconds)
    }

    private var progressHeader: some View {
        VStack(spacing: 6) {
            HStack {
                Text("Câu \(currentIndex + 1)/\(sentences.count)")
                    .font(.caption.bold())
                Spacer()
                Text("Điểm: \(correctTotal)/\(attemptedTotal)")
                    .font(.caption.bold())
                    .foregroundStyle(.green)
            }
            // Tiến trình theo số câu đã có kết quả / tổng số câu, để làm xong câu cuối là 100%.
            let progress = sentences.isEmpty ? 0 : Double(attemptedTotal) / Double(sentences.count)
            ProgressView(value: progress)
                .tint(.accentColor)
        }
    }

    private func playbackControls(_ sentence: ListeningSentence) -> some View {
        HStack(spacing: 12) {
            Button {
                playCurrent()
            } label: {
                Label("Nghe lại", systemImage: "arrow.counterclockwise.circle.fill")
                    .font(.title3)
            }
            .buttonStyle(.plain)

            Menu {
                Picker("Tốc độ phát", selection: $player.playbackRate) {
                    Text("0.5×").tag(Float(0.5))
                    Text("0.65×").tag(Float(0.65))
                    Text("0.8×").tag(Float(0.8))
                    Text("1×").tag(Float(1.0))
                }
            } label: {
                Label(rateLabel, systemImage: "speedometer")
                    .font(.caption)
            }
            .buttonStyle(.bordered)

            Menu {
                Picker("Tự phát lại", selection: $repeatCount) {
                    Text("1 lần").tag(1)
                    Text("2 lần").tag(2)
                    Text("3 lần").tag(3)
                }
            } label: {
                Label("\(repeatCount)×", systemImage: "repeat")
                    .font(.caption)
            }
            .buttonStyle(.bordered)

            Spacer()

            if detail.contentType == .conversation, let speaker = detail.speaker(for: sentence.speakerTag) {
                Text(speaker.tag)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Button {
                cycleHint()
            } label: {
                Label("Gợi ý", systemImage: "lightbulb")
                    .font(.caption)
            }
            .buttonStyle(.bordered)
        }
    }

    /// Nhãn hiển thị cho tốc độ phát hiện tại.
    private var rateLabel: String {
        switch player.playbackRate {
        case 0.5: return "0.5×"
        case 0.65: return "0.65×"
        case 0.8: return "0.8×"
        default: return "1×"
        }
    }

    @ViewBuilder
    private func hintView(_ sentence: ListeningSentence) -> some View {
        let level = states[currentIndex].hintLevel
        if level > 0 {
            let words = DictationScorer.words(from: sentence.textDisplay)
            let revealed = states[currentIndex].revealedWordIndices
            FlowLayout(spacing: 8) {
                ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                    let isRevealed = revealed.contains(index)
                    Button {
                        revealWord(index)
                    } label: {
                        Text(hintChipText(word: word, level: level, revealed: isRevealed))
                            .font(.body.monospaced())
                            .foregroundStyle(isRevealed ? .primary : .secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                (isRevealed ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.1)),
                                in: .rect(cornerRadius: 6, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(isRevealed)
                    .accessibilityLabel(isRevealed ? word : "Lộ từ số \(index + 1)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Sinh chuỗi gợi ý cho một ô từ: từ đã tap thì lộ nguyên từ; nếu chưa, level 1 hiện số ký tự
    /// dưới dạng gạch dưới, level 2 thêm chữ cái đầu.
    private func hintChipText(word: String, level: Int, revealed: Bool) -> String {
        if revealed { return word }
        // Chỉ đếm ký tự chữ/số làm gạch dưới, bỏ dấu câu (vd "world!" -> 5 gạch, không phải 6).
        let core = word.filter { $0.isLetter || $0.isNumber }
        let count = max(core.count, 1)
        guard level >= 2, let first = core.first else {
            return String(repeating: "_", count: count)
        }
        let rest = String(repeating: "_", count: max(count - 1, 0))
        return "\(first)\(rest)"
    }

    /// Đánh dấu một từ trong câu hiện tại đã được tap để lộ nguyên từ.
    private func revealWord(_ index: Int) {
        states[currentIndex].revealedWordIndices.insert(index)
    }

    private func resultView(_ results: [DictationDetailedWordResult], userResults: [DictationDetailedUserWordResult]?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Đáp án")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                FlowLayout(spacing: 6) {
                    ForEach(Array(results.enumerated()), id: \.offset) { _, result in
                        switch result {
                        case .correct(let word):
                            Text(word)
                                .foregroundStyle(.green)
                        case .nearMiss(let word, _):
                            Text(word)
                                .foregroundStyle(.orange)
                        case .wrong(let word):
                            Text(word)
                                .foregroundStyle(.red)
                        }
                    }
                }
            }

            if let userResults, !userResults.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bạn gõ")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    FlowLayout(spacing: 6) {
                        ForEach(Array(userResults.enumerated()), id: \.offset) { _, result in
                            switch result {
                            case .matched(let word):
                                Text(word)
                                    .foregroundStyle(.green)
                            case .nearMiss(let word):
                                Text(word)
                                    .foregroundStyle(.orange)
                            case .wrong(let word):
                                Text(word)
                                    .foregroundStyle(.red)
                                    .strikethrough(true)
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground(cornerRadius: 10)
    }

    private var actionButtons: some View {
        HStack(spacing: 10) {
            Button("Kiểm tra") { submit() }
                .buttonStyle(.borderedProminent)
                .disabled(userInput.trimmingCharacters(in: .whitespaces).isEmpty || states[currentIndex].results != nil)

            Button("Đáp án") { reveal() }
                .buttonStyle(.bordered)

            Spacer()
        }
    }

    private var navButtons: some View {
        HStack(spacing: 10) {
            Button("Câu trước") { previous() }
                .buttonStyle(.bordered)
                .disabled(currentIndex == 0)

            Spacer()

            Button("Câu tiếp") { next() }
                .buttonStyle(.bordered)
                .disabled(currentIndex >= sentences.count - 1)
        }
    }

    private var vocabSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Từ vựng")
                    .font(.headline)
                Spacer()
                Button {
                    VocabFlashcardHelper.addAll(detail.vocab, modelContext: modelContext)
                } label: {
                    Label("Thêm tất cả", systemImage: "plus.rectangle.on.folder")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
            }
            ForEach(detail.vocab) { vocab in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(vocab.word).font(.body.weight(.medium))
                            if let phonetic = vocab.phonetic, !phonetic.isEmpty {
                                Text(phonetic).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Text(vocab.meaningVi).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VocabAddButton(vocab: vocab, modelContext: modelContext)
                }
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Tổng kết

    /// Đã có kết quả cho toàn bộ câu trong bài.
    private var allAnswered: Bool {
        sentences.count > 0 && attemptedTotal == sentences.count
    }

    /// Các câu chưa đúng 100% (đã có kết quả nhưng còn từ chưa đúng thật — sai hoặc gần đúng).
    private var incorrectIndices: [Int] {
        sentences.indices.filter { index in
            guard let results = states[index].results, !results.isEmpty else { return false }
            return results.contains { if case .correct = $0 { return false } else { return true } }
        }
    }

    /// Phần trăm đúng của một câu đã có kết quả.
    private func percent(for index: Int) -> Int {
        guard let results = states[index].results, !results.isEmpty else { return 0 }
        let correct = results.reduce(0) { if case .correct = $1 { return $0 + 1 } else { return $0 } }
        return Int((Double(correct) / Double(results.count) * 100).rounded())
    }

    private var totalPercent: Int {
        sentences.isEmpty ? 0 : Int((Double(correctTotal) / Double(sentences.count) * 100).rounded())
    }

    /// Các stop word phổ biến bị loại khỏi "sổ từ nghe sai" (không đáng thêm vào flashcard).
    private static let stopWords: Set<String> = [
        "a", "an", "the", "is", "are", "was", "were", "am", "be", "been", "being",
        "to", "of", "in", "on", "at", "by", "for", "with", "as", "from", "into", "up",
        "and", "or", "but", "if", "so", "than", "then",
        "it", "its", "that", "this", "these", "those", "there", "here",
        "he", "she", "they", "we", "you", "him", "her", "them", "us", "his", "our", "your",
        "do", "did", "does", "has", "had", "have", "will", "would", "can", "could",
        "not", "no", "yes", "out", "off"
    ]

    /// Từ người dùng nghe sai gom từ mọi câu đã chấm (chỉ .wrong): dạng gốc trong đáp án,
    /// dedupe theo normalize, bỏ từ ≤ 2 ký tự và stop words, kèm số lần sai.
    private var wrongWordEntries: [WrongWordEntry] {
        var order: [String] = []
        var display: [String: String] = [:]
        var counts: [String: Int] = [:]
        for state in states {
            guard let results = state.results else { continue }
            for result in results {
                guard case .wrong(let word) = result else { continue }
                let norm = DictationScorer.normalize(word)
                guard norm.count > 2, !Self.stopWords.contains(norm) else { continue }
                if display[norm] == nil {
                    display[norm] = word
                    order.append(norm)
                }
                counts[norm, default: 0] += 1
            }
        }
        return order.map { WrongWordEntry(word: display[$0] ?? $0, normalized: $0, count: counts[$0] ?? 1) }
    }

    private var summaryCard: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.green)
                Text("Hoàn thành bài chép")
                    .font(.title2.weight(.semibold))
                Text("Điểm: \(correctTotal)/\(sentences.count) câu đúng (\(totalPercent)%)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .cardBackground()

            let incorrect = incorrectIndices
            if !incorrect.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Câu chưa đúng")
                        .font(.headline)
                    ForEach(incorrect, id: \.self) { index in
                        HStack(alignment: .top) {
                            Text(sentences[index].textDisplay)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(percent(for: index))%")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .padding()
                .cardBackground()

                Button {
                    retryIncorrect()
                } label: {
                    Text("Làm lại câu sai")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                #if os(iOS)
                if onShadowingRequest != nil {
                    Button {
                        let positions = incorrect.map { sentences[$0].position }
                        onShadowingRequest?(positions)
                    } label: {
                        Label("Shadowing câu sai", systemImage: "waveform.badge.mic")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }
                #endif
            }

            let wrongWords = wrongWordEntries
            if !wrongWords.isEmpty {
                WrongWordsSection(entries: wrongWords, vocab: detail.vocab, modelContext: modelContext)
            }

            Button {
                restartAll()
            } label: {
                Text("Làm lại từ đầu")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    /// Reset các câu chưa đúng về rỗng, xoá khỏi store, nhảy tới câu sai đầu tiên.
    private func retryIncorrect() {
        let targets = incorrectIndices
        guard let first = targets.first else { return }
        for index in targets {
            states[index] = DictationSentenceState()
            resultsStore.clear(position: index)
        }
        autoAdvanceTask?.cancel()
        currentIndex = first
        userInput = ""
        inputFocused = false
        playCurrent()
    }

    /// Reset toàn bộ bài về rỗng và quay lại câu đầu.
    private func restartAll() {
        for index in sentences.indices {
            states[index] = DictationSentenceState()
            resultsStore.clear(position: index)
        }
        autoAdvanceTask?.cancel()
        currentIndex = 0
        userInput = ""
        inputFocused = false
        playCurrent()
    }

    // MARK: - Actions

    /// Khôi phục input + kết quả đã chấm từ store (một lần khi vào màn hình). Kết quả từng câu
    /// được tính lại từ `userInput` đã lưu để dựng lại phần đối chiếu đáp án.
    private func restoreFromStore() {
        guard !didRestore else { return }
        didRestore = true
        for index in sentences.indices {
            guard let rec = resultsStore.result(for: index) else { continue }
            states[index].userInput = rec.userInput
            states[index].revealed = rec.revealed
            let scored = DictationScorer.scoreDetailed(userInput: rec.userInput, expected: sentences[index].textDisplay)
            states[index].results = scored.results
            states[index].userResults = scored.userResults
        }
        userInput = states[currentIndex].userInput
        // Nếu khôi phục thấy bài đã hoàn tất trước đó thì không ghi nhận lại điểm hoàn thành.
        if sentences.count > 0, attemptedTotal == sentences.count {
            finishRecorded = true
        }
    }

    private func playCurrent() {
        guard let sentence = currentSentence else { return }
        // Bắt đầu một chu kỳ phát mới: vô hiệu hoá mọi callback/loop cũ bằng token thế hệ.
        repeatTask?.cancel()
        repeatTask = nil
        playGeneration += 1
        let count = max(1, min(repeatCount, 3))
        playRepeat(urlString: sentence.audioURL, remaining: count, generation: playGeneration)
    }

    /// Phát câu, và khi xong (nếu vẫn cùng thế hệ) hẹn lần phát kế tiếp sau `repeatGapSeconds`.
    private func playRepeat(urlString: String, remaining: Int, generation: Int) {
        guard generation == playGeneration, remaining > 0 else { return }
        player.play(urlString: urlString) {
            guard generation == playGeneration, remaining - 1 > 0 else { return }
            repeatTask?.cancel()
            repeatTask = Task {
                try? await Task.sleep(nanoseconds: Self.repeatGapSeconds)
                guard !Task.isCancelled, generation == playGeneration else { return }
                playRepeat(urlString: urlString, remaining: remaining - 1, generation: generation)
            }
        }
    }

    /// Dừng mọi chu kỳ tự phát lại đang chạy (khi chuyển câu / rời màn hình).
    private func cancelRepeat() {
        repeatTask?.cancel()
        repeatTask = nil
        playGeneration += 1
    }

    private func cycleHint() {
        let level = states[currentIndex].hintLevel
        states[currentIndex].hintLevel = level >= 2 ? 0 : level + 1
    }

    private func submit() {
        guard let sentence = currentSentence, states[currentIndex].results == nil else { return }
        let scored = DictationScorer.scoreDetailed(userInput: userInput, expected: sentence.textDisplay)
        states[currentIndex].results = scored.results
        states[currentIndex].userResults = scored.userResults
        states[currentIndex].userInput = userInput
        inputFocused = false
        resultsStore.upsert(
            position: currentIndex,
            userInput: userInput,
            correctCount: scored.correctCount,
            totalCount: scored.totalCount,
            revealed: states[currentIndex].revealed
        )

        let isFullyCorrect = scored.correctCount == scored.totalCount && scored.totalCount > 0
        if isFullyCorrect {
            ProgressStore.shared.recordSentenceCompleted(
                lessonID: detail.id,
                totalSentences: sentences.count,
                lessonTitle: detail.title,
                topic: detail.topic
            )
        }
        playFeedbackHaptic(success: isFullyCorrect)
        checkLessonFinished()

        if isFullyCorrect, currentIndex < sentences.count - 1 {
            scheduleAutoAdvance()
        }
    }

    private func reveal() {
        states[currentIndex].revealed = true
        if states[currentIndex].results == nil, let sentence = currentSentence {
            let scored = DictationScorer.scoreDetailed(userInput: userInput, expected: sentence.textDisplay)
            states[currentIndex].results = scored.results
            states[currentIndex].userResults = scored.userResults
            states[currentIndex].userInput = userInput
        }
        let results = states[currentIndex].results ?? []
        let correct = results.reduce(0) { if case .correct = $1 { return $0 + 1 } else { return $0 } }
        resultsStore.upsert(
            position: currentIndex,
            userInput: states[currentIndex].userInput,
            correctCount: correct,
            totalCount: results.count,
            revealed: true
        )
        checkLessonFinished()
    }

    private func scheduleAutoAdvance() {
        autoAdvanceTask?.cancel()
        autoAdvanceTask = Task {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            next()
        }
    }

    private func previous() {
        guard currentIndex > 0 else { return }
        autoAdvanceTask?.cancel()
        currentIndex -= 1
        loadStateForCurrentIndex()
        playCurrent()
    }

    private func next() {
        guard currentIndex < sentences.count - 1 else { return }
        autoAdvanceTask?.cancel()
        currentIndex += 1
        loadStateForCurrentIndex()
        playCurrent()
    }

    /// Nạp lại input đã lưu (hoặc rỗng) khi chuyển câu, để back/forward không mất dữ liệu.
    private func loadStateForCurrentIndex() {
        userInput = states[currentIndex].userInput
        inputFocused = false
    }

    #if os(iOS)
    private func playFeedbackHaptic(success: Bool) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(success ? .success : .error)
    }
    #else
    private func playFeedbackHaptic(success: Bool) {}
    #endif

    /// Khi người dùng đã có kết quả cho câu cuối cùng, ghi nhận điểm hoàn thành bài học.
    private func checkLessonFinished() {
        // Bắn khi TẤT CẢ câu đã có kết quả, bất kể đang đứng ở câu nào.
        guard !finishRecorded, sentences.count > 0, attemptedTotal == sentences.count else { return }
        finishRecorded = true
        let scorePercent = attemptedTotal > 0 ? (Double(correctTotal) / Double(attemptedTotal)) * 100 : 0
        ProgressStore.shared.recordLessonFinished(
            lessonID: detail.id,
            totalSentences: sentences.count,
            score: scorePercent,
            lessonTitle: detail.title,
            topic: detail.topic
        )
        // Ghi số câu + thời gian học thực tế; mở lại mốc để phần thời gian sau khi hoàn thành
        // vẫn được tính khi rời màn hình mà không bị đếm trùng.
        flushStudyTime(sentences: sentences.count)
        sessionStart = .now
        Task { await ProgressStore.shared.syncNow() }
    }
}
