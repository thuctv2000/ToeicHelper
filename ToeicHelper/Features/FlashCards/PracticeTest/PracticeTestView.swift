import SwiftUI

/// Bài kiểm tra ngẫu nhiên: chọn cấp độ + số câu, lấy ngẫu nhiên các câu từ nhiều bài nghe,
/// làm dictation từng câu, rồi hiện kết quả tổng kết + review từng câu. Lưu lịch sử cục bộ.
struct PracticeTestView: View {
    @State private var viewModel = PracticeTestViewModel()

    @Environment(\.deps) private var deps
    @EnvironmentObject private var store: ListeningStore
    @EnvironmentObject private var progressStore: ProgressStore

    var body: some View {
        Group {
            switch viewModel.stage {
            case .setup:
                setupView
            case .loading:
                ProgressView("Đang chuẩn bị câu hỏi...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .running:
                if viewModel.questions.indices.contains(viewModel.currentIndex) {
                    PracticeQuestionView(
                        question: $viewModel.questions[viewModel.currentIndex],
                        questionNumber: viewModel.currentIndex + 1,
                        totalQuestions: viewModel.questions.count,
                        onNext: viewModel.goToNext
                    )
                }
            case .result:
                PracticeResultView(
                    questions: viewModel.questions,
                    onRestart: { viewModel.stage = .setup },
                    onDone: { viewModel.stage = .setup }
                )
            }
        }
        .navigationTitle("Kiểm tra ngẫu nhiên")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationDestination(for: PracticeTestResult.self) { result in
            PracticeTestReviewView(result: result)
        }
        .onAppear {
            viewModel.configure(historyStore: deps.practiceHistory) { sentences, seconds in
                progressStore.recordActivity(sentences: sentences, seconds: seconds)
            }
            viewModel.loadHistory()
        }
    }

    private var setupView: some View {
        Form {
            Section("Cấp độ") {
                Picker("Cấp độ", selection: $viewModel.levelFilter) {
                    ForEach(PracticeTestLevelFilter.allCases) { level in
                        Text(level.label).tag(level)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Số câu") {
                Picker("Số câu", selection: $viewModel.questionCountOption) {
                    ForEach(viewModel.questionCountOptions, id: \.self) { count in
                        Text("\(count) câu").tag(count)
                    }
                }
                .pickerStyle(.segmented)
            }

            if let loadErrorMessage = viewModel.loadErrorMessage {
                Section {
                    Text(loadErrorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Button {
                    Task { await viewModel.startTest(fetchCandidates: fetchCandidates) }
                } label: {
                    HStack {
                        Spacer()
                        Label("Bắt đầu", systemImage: "play.fill")
                            .font(.headline)
                        Spacer()
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            if !viewModel.history.isEmpty {
                Section("5 kết quả gần nhất") {
                    ForEach(viewModel.history.prefix(5)) { result in
                        NavigationLink(value: result) {
                            historyRow(result)
                        }
                    }
                }
            }
        }
    }

    private func historyRow(_ result: PracticeTestResult) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(result.correctSentences)/\(result.questionCount) câu đúng")
                    .font(.subheadline.weight(.medium))
                Text("\(levelLabel(result.level)) • \(formattedDate(result.date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(Int(result.percent.rounded()))%")
                .font(.headline)
                .foregroundStyle(result.percent >= 70 ? .green : .orange)
        }
    }

    private func levelLabel(_ raw: String) -> String {
        PracticeTestLevelFilter(rawValue: raw)?.label ?? raw
    }

    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "dd/MM HH:mm"
        return formatter.string(from: date)
    }

    // MARK: - Lấy dữ liệu mạng (view lo phần store; VM lo state + dựng đề)

    /// Lấy ngẫu nhiên vài bài nghe (qua cache/API), rồi random câu trong từng bài cho đến khi đủ số lượng.
    private func fetchCandidates(count: Int, level: ListeningLevel?) async -> [PracticeCandidate] {
        var pool: [PracticeCandidate] = []
        var attempts = 0
        let maxAttempts = 6

        while pool.count < count, attempts < maxAttempts {
            attempts += 1
            let page = Int.random(in: 1...3)
            let result = await store.fetchLessons(topic: nil, level: level, page: page, pageSize: 20)
            guard let lessons = result.page?.items, !lessons.isEmpty else { continue }

            for lesson in lessons.shuffled().prefix(4) {
                let detailResult = await store.fetchLessonDetail(id: lesson.id)
                guard let detail = detailResult.detail, !detail.sentences.isEmpty else { continue }
                if let sentence = detail.sentences.randomElement() {
                    pool.append(PracticeCandidate(
                        lessonID: lesson.id,
                        lessonTitle: lesson.title,
                        level: lesson.level,
                        sentence: sentence
                    ))
                }
                if pool.count >= count { break }
            }
        }
        return pool
    }
}

// MARK: - Câu hỏi (dictation từng câu)

private struct PracticeQuestionView: View {
    @Binding var question: PracticeQuestion
    let questionNumber: Int
    let totalQuestions: Int
    let onNext: () -> Void

    @StateObject private var player = ListeningAudioPlayer()
    @FocusState private var inputFocused: Bool
    @State private var results: [DictationWordResult]?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 6) {
                    HStack {
                        Text("Câu \(questionNumber)/\(totalQuestions)")
                            .font(.caption.bold())
                        Spacer()
                        Text(question.lessonTitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if totalQuestions > 0 {
                        ProgressView(value: Double(questionNumber - 1), total: Double(totalQuestions))
                            .progressViewStyle(.linear)
                    }
                }

                Button {
                    player.play(urlString: question.sentence.audioURL)
                } label: {
                    Label(player.isPlaying ? "Đang phát..." : "Phát lại", systemImage: "arrow.counterclockwise.circle.fill")
                        .font(.title3)
                }
                .buttonStyle(.plain)

                if let results {
                    resultView(results)
                }

                TextField("Gõ những gì bạn nghe được...", text: $question.userAnswer, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .focused($inputFocused)
                    .disabled(question.isSubmitted)
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .autocorrectionDisabled()

                HStack {
                    Button("Kiểm tra") { submit() }
                        .buttonStyle(.borderedProminent)
                        .disabled(question.userAnswer.trimmingCharacters(in: .whitespaces).isEmpty || question.isSubmitted)

                    Spacer()

                    Button(questionNumber == totalQuestions ? "Xem kết quả" : "Câu tiếp") {
                        onNext()
                    }
                    .buttonStyle(.bordered)
                    .disabled(!question.isSubmitted)
                }
            }
            .padding()
        }
        .onAppear {
            player.play(urlString: question.sentence.audioURL)
        }
        .onDisappear { player.stop() }
    }

    private func resultView(_ results: [DictationWordResult]) -> some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(results.enumerated()), id: \.offset) { _, result in
                switch result {
                case .correct(let word):
                    Text(word).foregroundStyle(.green)
                case .wrong(let word):
                    Text(word).foregroundStyle(.red)
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func submit() {
        guard !question.isSubmitted else { return }
        let scored = DictationScorer.score(userInput: question.userAnswer, expected: question.sentence.textDisplay)
        results = scored.results
        question.correctCount = scored.correctCount
        question.totalCount = scored.totalCount
        question.isSubmitted = true
        inputFocused = false
    }
}

// MARK: - Kết quả

private struct PracticeResultView: View {
    let questions: [PracticeQuestion]
    let onRestart: () -> Void
    let onDone: () -> Void

    private var correctSentences: Int {
        questions.filter { $0.correctCount == $0.totalCount && $0.totalCount > 0 }.count
    }

    private var percent: Double {
        questions.isEmpty ? 0 : (Double(correctSentences) / Double(questions.count)) * 100
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 6) {
                    Text("\(correctSentences)/\(questions.count)")
                        .font(.largeTitle.bold())
                    Text("câu đúng hoàn toàn")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("\(Int(percent.rounded()))%")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(percent >= 70 ? .green : .orange)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))

                VStack(alignment: .leading, spacing: 12) {
                    Text("Xem lại từng câu")
                        .font(.headline)
                    ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
                        reviewRow(index: index, question: question)
                    }
                }

                HStack {
                    Button("Làm lại") { onRestart() }
                        .buttonStyle(.borderedProminent)
                    Button("Xong") { onDone() }
                        .buttonStyle(.bordered)
                }
            }
            .padding()
        }
    }

    private func reviewRow(index: Int, question: PracticeQuestion) -> some View {
        let isCorrect = question.correctCount == question.totalCount && question.totalCount > 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Câu \(index + 1)")
                    .font(.caption.bold())
                Spacer()
                Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(isCorrect ? .green : .red)
            }
            Text("Đáp án: \(question.sentence.textDisplay)")
                .font(.caption)
                .foregroundStyle(.primary)
            Text("Bài làm: \(question.userAnswer.isEmpty ? "(bỏ trống)" : question.userAnswer)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Xem lại một lượt kiểm tra đã lưu

/// Xem lại từng câu của một lượt kiểm tra trong lịch sử: đáp án chuẩn (từ sai tô đỏ,
/// chấm lại bằng DictationScorer trên chuỗi đã lưu), bài làm của người dùng và điểm từng câu.
private struct PracticeTestReviewView: View {
    let result: PracticeTestResult

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                summaryCard

                if let details = result.details, !details.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Xem lại từng câu")
                            .font(.headline)
                        ForEach(Array(details.enumerated()), id: \.offset) { index, detail in
                            questionCard(index: index, detail: detail)
                        }
                    }
                } else {
                    ContentUnavailableView {
                        Label("Không có chi tiết", systemImage: "doc.questionmark")
                    } description: {
                        Text("Lượt kiểm tra này được lưu trước khi có tính năng xem lại chi tiết.")
                    }
                    .padding(.top, 20)
                }
            }
            .padding()
        }
        .navigationTitle("Kết quả \(formattedDate(result.date))")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private var summaryCard: some View {
        VStack(spacing: 6) {
            Text("\(result.correctSentences)/\(result.questionCount)")
                .font(.largeTitle.bold())
            Text("câu đúng hoàn toàn")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("\(Int(result.percent.rounded()))%")
                .font(.title2.weight(.semibold))
                .foregroundStyle(result.percent >= 70 ? .green : .orange)
            Text("\(PracticeTestLevelFilter(rawValue: result.level)?.label ?? result.level) • \(formattedDate(result.date))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }

    private func questionCard(index: Int, detail: PracticeTestQuestionDetail) -> some View {
        // Chấm lại trên chuỗi đã lưu để tô màu từng từ đúng/sai.
        let scored = DictationScorer.score(userInput: detail.userAnswer, expected: detail.expectedText)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Câu \(index + 1)")
                    .font(.caption.bold())
                Text(detail.lessonTitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text("\(detail.correctCount)/\(detail.totalCount) từ")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(detail.isFullyCorrect ? .green : .orange)
                Image(systemName: detail.isFullyCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(detail.isFullyCorrect ? .green : .red)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Đáp án")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                FlowLayout(spacing: 6) {
                    ForEach(Array(scored.results.enumerated()), id: \.offset) { _, wordResult in
                        switch wordResult {
                        case .correct(let word):
                            Text(word).foregroundStyle(.green)
                        case .wrong(let word):
                            Text(word).foregroundStyle(.red)
                        }
                    }
                }
                .font(.callout)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Bài làm")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(detail.userAnswer.isEmpty ? "(bỏ trống)" : detail.userAnswer)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "dd/MM HH:mm"
        return formatter.string(from: date)
    }
}

#Preview {
    NavigationStack {
        PracticeTestView()
    }
    .environmentObject(AppDependencies.live().listeningStore)
    .environmentObject(AppDependencies.live().progress)
}
