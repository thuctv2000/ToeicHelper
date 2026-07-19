import Foundation
import Observation

/// Nghiệp vụ của màn "Kiểm tra ngẫu nhiên": giữ state (giai đoạn, bộ lọc cấp độ, danh sách câu,
/// lịch sử), dựng đề từ pool ứng viên, chấm điểm khi kết thúc và lưu lịch sử.
///
/// View chỉ render + cung cấp closure lấy dữ liệu mạng. Store lịch sử và việc report activity
/// được inject để test được (không gọi `.shared`).
@Observable
@MainActor
final class PracticeTestViewModel {
    var stage: PracticeTestStage = .setup
    var levelFilter: PracticeTestLevelFilter = .all
    var questionCountOption = 10
    var questions: [PracticeQuestion] = []
    var currentIndex = 0
    var history: [PracticeTestResult] = []
    var loadErrorMessage: String?

    let questionCountOptions = [5, 10, 20]

    private var historyStore: PracticeTestHistoryStore?
    private var onActivity: (Int, Int) -> Void

    /// Init đầy đủ (dùng cho test): inject store lịch sử + closure report activity.
    init(historyStore: PracticeTestHistoryStore? = nil, onActivity: @escaping (Int, Int) -> Void = { _, _ in }) {
        self.historyStore = historyStore
        self.onActivity = onActivity
    }

    /// View cấu hình dependency sau khi Environment sẵn sàng (deps + progress store).
    func configure(historyStore: PracticeTestHistoryStore, onActivity: @escaping (Int, Int) -> Void) {
        self.historyStore = historyStore
        self.onActivity = onActivity
    }

    func loadHistory() {
        history = historyStore?.load() ?? []
    }

    // MARK: - Chuẩn bị câu hỏi

    /// Chạy một lượt kiểm tra: chuyển sang loading, lấy pool ứng viên qua closure (mạng do view lo),
    /// dựng đề rồi chuyển sang running; nếu rỗng thì báo lỗi và về setup.
    func startTest(
        fetchCandidates: (_ count: Int, _ level: ListeningLevel?) async -> [PracticeCandidate]
    ) async {
        stage = .loading
        loadErrorMessage = nil
        currentIndex = 0
        questions = []

        let level = levelFilter.listeningLevel
        let candidates = await fetchCandidates(questionCountOption, level)
        let built = buildRandomQuestions(from: candidates, count: questionCountOption, level: level)
        if built.isEmpty {
            loadErrorMessage = "Không lấy được câu hỏi. Kiểm tra kết nối và thử lại."
            stage = .setup
            return
        }
        questions = built
        stage = .running
    }

    /// Dựng đề từ pool ứng viên (thuần, test được): tôn trọng bộ lọc cấp độ, bỏ câu trùng
    /// (theo lessonID + vị trí câu), rồi lấy tối đa `count` câu.
    func buildRandomQuestions(
        from candidates: [PracticeCandidate],
        count: Int,
        level: ListeningLevel?
    ) -> [PracticeQuestion] {
        var seen = Set<String>()
        var result: [PracticeQuestion] = []

        for candidate in candidates {
            if let level, candidate.level != level { continue }
            let key = "\(candidate.lessonID)#\(candidate.sentence.position)"
            if seen.contains(key) { continue }
            seen.insert(key)
            result.append(PracticeQuestion(
                lessonID: candidate.lessonID,
                lessonTitle: candidate.lessonTitle,
                sentence: candidate.sentence
            ))
            if result.count >= count { break }
        }
        return result
    }

    func goToNext() {
        if currentIndex < questions.count - 1 {
            currentIndex += 1
        } else {
            finishTest()
        }
    }

    // MARK: - Kết thúc & chấm điểm

    func finishTest() {
        let totalCorrect = questions.reduce(0) { $0 + ($1.correctCount == $1.totalCount && $1.totalCount > 0 ? 1 : 0) }
        let percent = questions.isEmpty ? 0 : (Double(totalCorrect) / Double(questions.count)) * 100

        let details = questions.map { question in
            PracticeTestQuestionDetail(
                lessonTitle: question.lessonTitle,
                expectedText: question.sentence.textDisplay,
                userAnswer: question.userAnswer,
                correctCount: question.correctCount,
                totalCount: question.totalCount
            )
        }
        let result = PracticeTestResult(
            date: .now,
            level: levelFilter.rawValue,
            questionCount: questions.count,
            correctSentences: totalCorrect,
            percent: percent,
            details: details
        )
        historyStore?.save(result)
        history = historyStore?.load() ?? []

        onActivity(questions.count, 0)

        stage = .result
    }
}
