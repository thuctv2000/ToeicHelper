import SwiftUI
import SwiftData
#if os(iOS)
import UIKit
#endif

/// Chế độ Chép chính tả: nghe từng câu, gõ lại, chấm theo từ. Toàn bộ nghiệp vụ (chấm điểm,
/// persist, tiến trình, tự phát lại) nằm trong `DictationSessionViewModel`; view chỉ render + gọi VM.
struct DictationModeView: View {
    let detail: ListeningLessonDetail
    /// Gọi khi người dùng muốn luyện Shadowing các câu chưa đúng; truyền danh sách sentence.position.
    var onShadowingRequest: (([Int]) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.deps) private var deps
    @EnvironmentObject private var progressStore: ProgressStore
    @StateObject private var player = ListeningAudioPlayer()
    @State private var viewModel: DictationSessionViewModel
    @FocusState private var inputFocused: Bool

    /// Số lần tự phát lại mỗi câu (1–3). Lưu qua @AppStorage.
    @AppStorage("dictationRepeatCount") private var repeatCount = 1

    private var sentences: [ListeningSentence] { detail.sentences }

    init(detail: ListeningLessonDetail, onShadowingRequest: (([Int]) -> Void)? = nil) {
        self.detail = detail
        self.onShadowingRequest = onShadowingRequest
        _viewModel = State(wrappedValue: DictationSessionViewModel(
            detail: detail,
            resultsStore: DictationResultsStore(lessonID: detail.id)
        ))
    }

    var body: some View {
        VStack(spacing: 0) {
            if let sentence = viewModel.currentSentence {
                ScrollView {
                    VStack(spacing: 20) {
                        progressHeader

                        playbackControls(sentence)

                        hintView(sentence)

                        if let results = viewModel.states[viewModel.currentIndex].results {
                            resultView(results, userResults: viewModel.states[viewModel.currentIndex].userResults)
                        } else if viewModel.states[viewModel.currentIndex].revealed {
                            Text(sentence.textDisplay)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(.orange.opacity(0.12), in: .rect(cornerRadius: 10, style: .continuous))
                        }

                        TextField("Gõ những gì bạn nghe được...", text: $viewModel.userInput, axis: .vertical)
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

                        if viewModel.allAnswered {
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
                    viewModel.playCurrent()
                } label: {
                    Label("Nghe lại", systemImage: "arrow.counterclockwise.circle")
                }
                Spacer()
                Button("Kiểm tra") { submit() }
                    .disabled(viewModel.currentSentence == nil
                        || viewModel.userInput.trimmingCharacters(in: .whitespaces).isEmpty
                        || viewModel.states[viewModel.currentIndex].results != nil)
            }
        }
        #endif
        .onAppear {
            wireViewModel()
            viewModel.start()
        }
        .onDisappear {
            viewModel.stop()
        }
        .onChange(of: repeatCount) { _, newValue in
            viewModel.repeatCount = newValue
        }
    }

    /// Nối VM với player (bọc closure) + tiến trình học (ProgressStore từ environment). Làm trong
    /// onAppear vì player là @StateObject và progressStore là @EnvironmentObject (chưa có ở init).
    private func wireViewModel() {
        viewModel.repeatCount = repeatCount
        viewModel.playSentence = { [player] urlString, onFinished in
            player.play(urlString: urlString, onFinished: onFinished)
        }
        viewModel.stopPlayback = { [player] in
            player.stop()
        }
        viewModel.onSentenceCompleted = { index in
            progressStore.recordSentenceCompleted(
                lessonID: detail.id,
                position: index,
                totalSentences: detail.sentences.count,
                lessonTitle: detail.title,
                topic: detail.topic
            )
        }
        viewModel.onLessonFinished = { scorePercent in
            progressStore.recordLessonFinished(
                lessonID: detail.id,
                totalSentences: detail.sentences.count,
                score: scorePercent,
                lessonTitle: detail.title,
                topic: detail.topic
            )
            Task { await progressStore.syncNow() }
        }
        viewModel.onActivity = { sentences, seconds in
            progressStore.recordActivity(sentences: sentences, seconds: seconds)
        }
    }

    /// Đưa con trỏ vào ô nhập khi sang một câu chưa chấm — trước đây mỗi câu tốn thêm một lần
    /// chạm chỉ để bắt đầu gõ. Câu đã chấm thì không focus vì không gõ được nữa.
    private func focusInputIfUnanswered() {
        inputFocused = viewModel.states[viewModel.currentIndex].results == nil
    }

    /// Chấm câu hiện tại; rung haptic + bỏ focus nếu thực sự có chấm.
    private func submit() {
        if let isFullyCorrect = viewModel.submit() {
            inputFocused = false
            playFeedbackHaptic(success: isFullyCorrect)
        }
    }

    private var progressHeader: some View {
        VStack(spacing: 6) {
            HStack {
                Text("Câu \(viewModel.currentIndex + 1)/\(sentences.count)")
                    .font(.caption.bold())
                Spacer()
                Text("Điểm: \(viewModel.correctTotal)/\(viewModel.attemptedTotal)")
                    .font(.caption.bold())
                    .foregroundStyle(.green)
            }
            // Tiến trình theo số câu đã có kết quả / tổng số câu, để làm xong câu cuối là 100%.
            let progress = sentences.isEmpty ? 0 : Double(viewModel.attemptedTotal) / Double(sentences.count)
            ProgressView(value: progress)
                .tint(.accentColor)
        }
    }

    private func playbackControls(_ sentence: ListeningSentence) -> some View {
        HStack(spacing: 12) {
            Button {
                viewModel.playCurrent()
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
                viewModel.cycleHint()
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
        let level = viewModel.states[viewModel.currentIndex].hintLevel
        if level > 0 {
            let words = DictationScorer.words(from: sentence.textDisplay)
            let revealed = viewModel.states[viewModel.currentIndex].revealedWordIndices
            FlowLayout(spacing: 8) {
                ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                    let isRevealed = revealed.contains(index)
                    Button {
                        viewModel.revealWord(index)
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
                .disabled(viewModel.userInput.trimmingCharacters(in: .whitespaces).isEmpty
                    || viewModel.states[viewModel.currentIndex].results != nil)

            Button("Đáp án") { viewModel.reveal() }
                .buttonStyle(.bordered)

            if viewModel.states[viewModel.currentIndex].results != nil {
                Button("Làm lại câu này") {
                    viewModel.retryCurrentSentence()
                    inputFocused = true
                }
                .buttonStyle(.bordered)
            }

            Spacer()
        }
    }

    private var navButtons: some View {
        HStack(spacing: 10) {
            Button("Câu trước") {
                viewModel.previous()
                focusInputIfUnanswered()
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.currentIndex == 0)

            Spacer()

            Button("Câu tiếp") {
                viewModel.next()
                focusInputIfUnanswered()
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.currentIndex >= sentences.count - 1)
        }
    }

    private var vocabSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Từ vựng")
                    .font(.headline)
                Spacer()
                Button {
                    deps.makeFlashCardRepository(modelContext)
                        .addCards(detail.vocab.map { ($0.word, $0.meaningVi, $0.phonetic ?? "", detail.exampleSentence(for: $0.word)) }, to: .listening)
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
                    VocabAddButton(vocab: vocab, repository: deps.makeFlashCardRepository(modelContext))
                }
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Tổng kết

    private var summaryCard: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.green)
                Text("Hoàn thành bài chép")
                    .font(.title2.weight(.semibold))
                Text("Điểm: \(viewModel.correctTotal)/\(sentences.count) câu đúng (\(viewModel.totalPercent)%)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .cardBackground()

            let incorrect = viewModel.incorrectIndices
            if !incorrect.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Câu chưa đúng")
                        .font(.headline)
                    ForEach(incorrect, id: \.self) { index in
                        HStack(alignment: .top) {
                            Text(sentences[index].textDisplay)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(viewModel.percent(for: index))%")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .padding()
                .cardBackground()

                Button {
                    viewModel.retryIncorrect()
                    inputFocused = false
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

            let wrongWords = viewModel.wrongWordEntries
            if !wrongWords.isEmpty {
                WrongWordsSection(
                    entries: wrongWords,
                    vocab: detail.vocab,
                    repository: deps.makeFlashCardRepository(modelContext),
                    translator: deps.translator
                )
            }

            Button {
                viewModel.restartAll()
                inputFocused = false
            } label: {
                Text("Làm lại từ đầu")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    #if os(iOS)
    private func playFeedbackHaptic(success: Bool) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(success ? .success : .error)
    }
    #else
    private func playFeedbackHaptic(success: Bool) {}
    #endif
}

// MARK: - Sổ từ nghe sai

/// Section "Từ bạn nghe sai" trong tổng kết: liệt kê từ sai, cho thêm vào Flash Cards
/// (dùng nghĩa có sẵn nếu trùng vocab bài, ngược lại tra nghĩa qua TranslationService).
struct WrongWordsSection: View {
    let entries: [WrongWordEntry]
    let vocab: [ListeningVocab]
    let repository: any FlashCardRepository
    /// Tra nghĩa cho từ nghe sai trước khi thêm flashcard — inject thay vì gọi `TranslationService.shared`.
    let translator: TranslationProviding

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
            if repository.contains(english: english, in: .listening) {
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
            repository.addCard(
                english: match.word,
                vietnamese: match.meaningVi,
                phonetic: match.phonetic ?? "",
                to: .listening
            )
            added.insert(entry.normalized)
            return
        }

        let english = cleanEnglish(entry.word)
        var meaning = "(chưa có nghĩa)"
        if let translated = try? await translator.translate(word: english),
           !translated.trimmingCharacters(in: .whitespaces).isEmpty {
            meaning = translated
        }
        repository.addCard(english: english, vietnamese: meaning, phonetic: "", to: .listening)
        added.insert(entry.normalized)
    }

    private func addAll() async {
        for entry in entries where !added.contains(entry.normalized) {
            await add(entry)
        }
    }
}
