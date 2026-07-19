import Testing
import Foundation
@testable import ToeicHelper

@MainActor
struct PracticeTestViewModelTests {
    // MARK: - Helpers

    private func makeSentence(position: Int, text: String = "hello world") -> ListeningSentence {
        ListeningSentence(
            position: position,
            speakerTag: nil,
            textDisplay: text,
            audioURL: "https://example.com/\(position).mp3",
            durationMs: 1000
        )
    }

    private func makeCandidate(
        lessonID: String,
        position: Int,
        level: ListeningLevel = .beginner,
        text: String = "hello world"
    ) -> PracticeCandidate {
        PracticeCandidate(
            lessonID: lessonID,
            lessonTitle: "Bài \(lessonID)",
            level: level,
            sentence: makeSentence(position: position, text: text)
        )
    }

    private func makeTempStore() -> PracticeTestHistoryStore {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PracticeTestVMTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return PracticeTestHistoryStore(fileURL: dir.appendingPathComponent("tests.json"))
    }

    // MARK: - Dựng đề

    @Test func buildRandomQuestions_takesRequestedCount() {
        let viewModel = PracticeTestViewModel()
        let candidates = (1...20).map { makeCandidate(lessonID: "l\($0)", position: 1) }

        let questions = viewModel.buildRandomQuestions(from: candidates, count: 10, level: nil)

        #expect(questions.count == 10)
    }

    @Test func buildRandomQuestions_deduplicatesSameSentence() {
        let viewModel = PracticeTestViewModel()
        // Cùng lessonID + position lặp lại nhiều lần — chỉ được tính một lần.
        let candidates = [
            makeCandidate(lessonID: "a", position: 1),
            makeCandidate(lessonID: "a", position: 1),
            makeCandidate(lessonID: "a", position: 2),
            makeCandidate(lessonID: "b", position: 1),
            makeCandidate(lessonID: "b", position: 1)
        ]

        let questions = viewModel.buildRandomQuestions(from: candidates, count: 10, level: nil)

        #expect(questions.count == 3)
        let keys = questions.map { "\($0.lessonID)#\($0.sentence.position)" }
        #expect(Set(keys).count == questions.count)
    }

    @Test func buildRandomQuestions_respectsLevelFilter() {
        let viewModel = PracticeTestViewModel()
        let candidates = [
            makeCandidate(lessonID: "a", position: 1, level: .beginner),
            makeCandidate(lessonID: "b", position: 1, level: .advanced),
            makeCandidate(lessonID: "c", position: 1, level: .intermediate),
            makeCandidate(lessonID: "d", position: 1, level: .advanced)
        ]

        let advanced = viewModel.buildRandomQuestions(from: candidates, count: 10, level: .advanced)
        #expect(advanced.count == 2)
        #expect(advanced.allSatisfy { ["b", "d"].contains($0.lessonID) })

        let all = viewModel.buildRandomQuestions(from: candidates, count: 10, level: nil)
        #expect(all.count == 4)
    }

    // MARK: - startTest

    @Test func startTest_success_movesToRunning() async {
        let viewModel = PracticeTestViewModel(historyStore: makeTempStore())
        viewModel.questionCountOption = 5

        await viewModel.startTest { count, _ in
            (1...count).map { self.makeCandidate(lessonID: "l\($0)", position: 1) }
        }

        #expect(viewModel.stage == .running)
        #expect(viewModel.questions.count == 5)
        #expect(viewModel.currentIndex == 0)
        #expect(viewModel.loadErrorMessage == nil)
    }

    @Test func startTest_emptyPool_showsErrorAndReturnsToSetup() async {
        let viewModel = PracticeTestViewModel(historyStore: makeTempStore())

        await viewModel.startTest { _, _ in [] }

        #expect(viewModel.stage == .setup)
        #expect(viewModel.questions.isEmpty)
        #expect(viewModel.loadErrorMessage != nil)
    }

    // MARK: - Chấm điểm & kết thúc

    @Test func finishTest_scoresSavesHistoryAndReportsActivity() {
        let store = makeTempStore()
        var reported: (sentences: Int, seconds: Int)?
        let viewModel = PracticeTestViewModel(historyStore: store) { sentences, seconds in
            reported = (sentences, seconds)
        }
        viewModel.levelFilter = .beginner

        // 2 câu đúng hoàn toàn, 1 câu sai, 1 câu chưa submit (totalCount == 0 → không tính đúng).
        viewModel.questions = [
            PracticeQuestion(lessonID: "a", lessonTitle: "A", sentence: makeSentence(position: 1),
                             userAnswer: "hello world", isSubmitted: true, correctCount: 2, totalCount: 2),
            PracticeQuestion(lessonID: "b", lessonTitle: "B", sentence: makeSentence(position: 2),
                             userAnswer: "hello", isSubmitted: true, correctCount: 1, totalCount: 2),
            PracticeQuestion(lessonID: "c", lessonTitle: "C", sentence: makeSentence(position: 3),
                             userAnswer: "hello world", isSubmitted: true, correctCount: 2, totalCount: 2),
            PracticeQuestion(lessonID: "d", lessonTitle: "D", sentence: makeSentence(position: 4))
        ]

        viewModel.finishTest()

        #expect(viewModel.stage == .result)

        // Report activity: đủ số câu, 0 giây.
        #expect(reported?.sentences == 4)
        #expect(reported?.seconds == 0)

        // Lưu vào store + reload history.
        #expect(viewModel.history.count == 1)
        let saved = store.load()
        #expect(saved.count == 1)
        #expect(saved[0].questionCount == 4)
        #expect(saved[0].correctSentences == 2)
        #expect(saved[0].percent == 50)
        #expect(saved[0].level == "beginner")
        #expect(saved[0].details?.count == 4)
        #expect(saved[0].details?[1].isFullyCorrect == false)
        #expect(saved[0].details?[0].isFullyCorrect == true)
    }

    @Test func goToNext_advancesThenFinishesOnLastQuestion() {
        let store = makeTempStore()
        let viewModel = PracticeTestViewModel(historyStore: store)
        viewModel.questions = [
            PracticeQuestion(lessonID: "a", lessonTitle: "A", sentence: makeSentence(position: 1)),
            PracticeQuestion(lessonID: "b", lessonTitle: "B", sentence: makeSentence(position: 2))
        ]
        viewModel.stage = .running

        viewModel.goToNext()
        #expect(viewModel.currentIndex == 1)
        #expect(viewModel.stage == .running)

        viewModel.goToNext()
        #expect(viewModel.stage == .result)
        #expect(store.load().count == 1)
    }
}
