import Foundation

/// Nguồn cung cấp danh mục bài nghe (topics/lessons/detail). Tách khỏi `ListeningAPIClient`
/// để `ListeningStore` phụ thuộc protocol → test được bằng mock (cache-then-network, offline fallback).
protocol ListeningCatalogProviding {
    func fetchTopics() async throws -> [ListeningTopic]
    func fetchLessons(topic: String?, level: ListeningLevel?, page: Int, pageSize: Int) async throws -> ListeningLessonPage
    func fetchLessonDetail(id: String) async throws -> ListeningLessonDetail
}

/// Phần "báo cáo tiến độ lên backend" của `ProgressStore`, rút sau protocol để mock trong test
/// (kiểm tra hàng đợi offline flush đúng số lần push, merge remote...). Mọi lỗi caller tự nuốt.
protocol ProgressReporting {
    func putProgress(lessonID: String, completedSentences: Int, totalSentences: Int, score: Double) async throws
    func postActivity(date: String, sentencesCompleted: Int, secondsListened: Int) async throws
    func fetchMyProgress() async throws -> [RemoteLessonProgressPublic]
}

/// Tra nghĩa/phiên âm. Rút protocol để inject vào view/VM thay vì gọi singleton `TranslationService.shared`.
protocol TranslationProviding {
    func translate(word: String) async throws -> String
    func fetchPhonetic(word: String) async throws -> String
}

/// Adapter mỏng đưa 3 endpoint tiến độ của `ListeningAPIClient` ra sau `ProgressReporting`.
/// Tách tên riêng để composition root nối rõ ràng và để đây là chỗ đổi backend sau này nếu cần.
struct LiveProgressReporter: ProgressReporting {
    private let api: ListeningAPIClient

    init(api: ListeningAPIClient) {
        self.api = api
    }

    func putProgress(lessonID: String, completedSentences: Int, totalSentences: Int, score: Double) async throws {
        try await api.putProgress(lessonID: lessonID, completedSentences: completedSentences, totalSentences: totalSentences, score: score)
    }

    func postActivity(date: String, sentencesCompleted: Int, secondsListened: Int) async throws {
        try await api.postActivity(date: date, sentencesCompleted: sentencesCompleted, secondsListened: secondsListened)
    }

    func fetchMyProgress() async throws -> [RemoteLessonProgressPublic] {
        try await api.fetchMyProgress()
    }
}
