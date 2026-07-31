import Testing
import Foundation
@testable import ToeicHelper

/// Test ProgressStore: hàng đợi offline (local-first, persist rồi flush khi syncNow),
/// merge remote theo updatedAt, và decode đúng format file progress.json cũ.
@MainActor
struct ProgressStoreTests {

    // MARK: - Spy reporter

    /// Spy `ProgressReporting`: ghi lại từng lần push, chuyển được sang chế độ "offline" (throw).
    /// (Qualify `ToeicHelper.` vì Foundation cũng có protocol `ProgressReporting` của NSProgress.)
    @MainActor
    final class SpyReporter: ToeicHelper.ProgressReporting {
        var isOffline = false
        var remoteProgress: [RemoteLessonProgressPublic] = []
        private(set) var putProgressCalls: [(lessonID: String, completed: Int, total: Int, score: Double)] = []
        private(set) var postActivityCalls: [(date: String, sentences: Int, seconds: Int)] = []
        private(set) var fetchCalls = 0

        func putProgress(lessonID: String, completedSentences: Int, totalSentences: Int, score: Double) async throws {
            if isOffline { throw URLError(.notConnectedToInternet) }
            putProgressCalls.append((lessonID, completedSentences, totalSentences, score))
        }

        func postActivity(date: String, sentencesCompleted: Int, secondsListened: Int) async throws {
            if isOffline { throw URLError(.notConnectedToInternet) }
            postActivityCalls.append((date, sentencesCompleted, secondsListened))
        }

        func fetchMyProgress() async throws -> [RemoteLessonProgressPublic] {
            if isOffline { throw URLError(.notConnectedToInternet) }
            fetchCalls += 1
            return remoteProgress
        }
    }

    private func tempFileURL() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("progress-store-tests", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("\(UUID().uuidString).json")
    }

    // MARK: - Offline queue: ghi local trước, persist ra đĩa

    @Test func recordsPersistLocallyAndReloadFromDisk() {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let store = ProgressStore(reporter: SpyReporter(), fileURL: fileURL)
        store.recordSentenceCompleted(lessonID: "l1", position: 0, totalSentences: 5, lessonTitle: "Bài 1", topic: "office")
        store.recordSentenceCompleted(lessonID: "l1", position: 1, totalSentences: 5)
        store.recordActivity(sentences: 2, seconds: 30)

        // Store mới đọc lại từ cùng file: dữ liệu offline còn nguyên (hàng đợi persist).
        let reloaded = ProgressStore(reporter: SpyReporter(), fileURL: fileURL)
        let record = reloaded.progress(for: "l1")
        #expect(record?.completedSentences == 2)
        #expect(record?.totalSentences == 5)
        #expect(record?.lessonTitle == "Bài 1")
        #expect(reloaded.totalSentencesAllTime == 2)
        #expect(reloaded.totalSecondsAllTime == 30)
    }

    @Test func repeatingOneSentenceDoesNotMarkLessonFinished() throws {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let store = ProgressStore(reporter: SpyReporter(), fileURL: fileURL)
        // Làm đúng đúng một câu, lặp lại nhiều lần (kịch bản "Làm lại từ đầu" rồi làm lại câu đó).
        for _ in 0..<10 {
            store.recordSentenceCompleted(lessonID: "l1", position: 0, totalSentences: 5)
        }

        let record = try #require(store.progress(for: "l1"))
        #expect(record.completedCount == 1)
        #expect(record.isFinished == false)
    }

    @Test func distinctSentencesAccumulateAndFinishLesson() throws {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let store = ProgressStore(reporter: SpyReporter(), fileURL: fileURL)
        for position in 0..<5 {
            store.recordSentenceCompleted(lessonID: "l1", position: position, totalSentences: 5)
        }

        let record = try #require(store.progress(for: "l1"))
        #expect(record.completedCount == 5)
        #expect(record.isFinished == true)
    }

    @Test func legacyRecordWithoutPositionsKeepsItsCount() {
        // Dữ liệu cũ không có completedPositions: vẫn phải giữ nguyên số câu đã đếm được trước đây.
        let legacy = LessonProgress(
            lessonID: "l1", completedSentences: 4, totalSentences: 5, bestScore: 0, updatedAt: .now
        )
        #expect(legacy.completedPositions == nil)
        #expect(legacy.completedCount == 4)
        #expect(legacy.isFinished == false)
    }

    @Test func offlineReporterDoesNotLoseLocalData() async {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let reporter = SpyReporter()
        reporter.isOffline = true
        let store = ProgressStore(reporter: reporter, fileURL: fileURL)
        store.recordLessonFinished(lessonID: "l1", totalSentences: 5, score: 80)
        await store.syncNow()

        // Push thất bại nhưng local vẫn là nguồn chân lý.
        #expect(store.progress(for: "l1")?.bestScore == 80)
        #expect(reporter.putProgressCalls.isEmpty)
    }

    // MARK: - Flush khi có mạng

    @Test func syncNowFlushesAllProgressAndTodayActivity() async {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let reporter = SpyReporter()
        let store = ProgressStore(reporter: reporter, fileURL: fileURL)
        store.recordLessonFinished(lessonID: "l1", totalSentences: 5, score: 80)
        store.recordLessonFinished(lessonID: "l2", totalSentences: 3, score: 100)
        store.recordActivity(sentences: 4, seconds: 120)

        await store.syncNow()

        let pushedLessons = Set(reporter.putProgressCalls.map(\.lessonID))
        #expect(pushedLessons.contains("l1"))
        #expect(pushedLessons.contains("l2"))
        #expect(reporter.postActivityCalls.contains { $0.date == ProgressStore.dayKey(for: .now) && $0.sentences == 4 && $0.seconds == 120 })
        #expect(reporter.fetchCalls == 1)
    }

    // MARK: - Merge remote

    @Test func syncNowMergesNewerRemoteAndKeepsLocalMetadata() async {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let reporter = SpyReporter()
        let store = ProgressStore(reporter: reporter, fileURL: fileURL)
        store.recordSentenceCompleted(lessonID: "l1", position: 0, totalSentences: 5, lessonTitle: "Bài 1", topic: "office")

        // Remote mới hơn hẳn (năm sau) -> thắng, nhưng giữ title/topic cục bộ.
        let future = ISO8601DateFormatter().string(from: Date().addingTimeInterval(365 * 24 * 3600))
        reporter.remoteProgress = [
            RemoteLessonProgressPublic(lessonID: "l1", completedSentences: 5, totalSentences: 5, score: 95, updatedAt: future),
            RemoteLessonProgressPublic(lessonID: "l9", completedSentences: 1, totalSentences: 4, score: 25, updatedAt: future)
        ]
        await store.syncNow()

        let merged = store.progress(for: "l1")
        #expect(merged?.completedSentences == 5)
        #expect(merged?.bestScore == 95)
        #expect(merged?.lessonTitle == "Bài 1")
        #expect(merged?.topic == "office")
        // Server chỉ lưu tổng số câu — chi tiết câu nào đã đúng phải giữ lại từ bản cục bộ.
        #expect(merged?.completedPositions == [0])
        // Bài chỉ có trên server được thêm vào local.
        #expect(store.progress(for: "l9")?.completedSentences == 1)
    }

    @Test func syncNowIgnoresOlderRemote() async {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let reporter = SpyReporter()
        let store = ProgressStore(reporter: reporter, fileURL: fileURL)
        store.recordLessonFinished(lessonID: "l1", totalSentences: 5, score: 80)

        let past = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-24 * 3600))
        reporter.remoteProgress = [
            RemoteLessonProgressPublic(lessonID: "l1", completedSentences: 1, totalSentences: 5, score: 20, updatedAt: past)
        ]
        await store.syncNow()

        #expect(store.progress(for: "l1")?.bestScore == 80)
        #expect(store.progress(for: "l1")?.completedSentences == 5)
    }

    // MARK: - Fixture: decode đúng format progress.json cũ

    @Test func decodesLegacyProgressFileFormat() throws {
        let fileURL = tempFileURL()
        defer { try? FileManager.default.removeItem(at: fileURL) }

        // Format cũ: Date encode dạng secondsSinceReferenceDate (JSONEncoder mặc định);
        // record cũ không có lessonTitle/topic (optional thêm sau).
        let legacyJSON = """
        {"lessonProgress":{"l1":{"lessonID":"l1","completedSentences":3,"totalSentences":5,"bestScore":72.5,"updatedAt":700000000}},"dailyActivity":{"2026-07-18":{"sentences":6,"seconds":300}}}
        """
        try legacyJSON.data(using: .utf8)!.write(to: fileURL)

        let store = ProgressStore(reporter: SpyReporter(), fileURL: fileURL)
        let record = store.progress(for: "l1")
        #expect(record?.completedSentences == 3)
        #expect(record?.bestScore == 72.5)
        #expect(record?.lessonTitle == nil)
        #expect(store.totalSentencesAllTime == 6)
        #expect(store.totalSecondsAllTime == 300)
    }
}
