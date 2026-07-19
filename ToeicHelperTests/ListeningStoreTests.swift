import Testing
import Foundation
@testable import ToeicHelper

/// Test cache-then-network + offline fallback của `ListeningStore` với mock `ListeningCatalogProviding`.
@MainActor
struct ListeningStoreTests {

    // MARK: - Mock catalog

    /// Mock nguồn catalog: cấu hình được kết quả/lỗi, đếm số lần gọi.
    final class MockCatalog: ListeningCatalogProviding {
        var topicsResult: Result<[ListeningTopic], Error> = .failure(URLError(.notConnectedToInternet))
        var lessonsResult: Result<ListeningLessonPage, Error> = .failure(URLError(.notConnectedToInternet))
        var detailResult: Result<ListeningLessonDetail, Error> = .failure(URLError(.notConnectedToInternet))
        private(set) var fetchTopicsCalls = 0
        private(set) var fetchLessonsCalls = 0
        private(set) var fetchDetailCalls = 0

        func fetchTopics() async throws -> [ListeningTopic] {
            fetchTopicsCalls += 1
            return try topicsResult.get()
        }

        func fetchLessons(topic: String?, level: ListeningLevel?, page: Int, pageSize: Int) async throws -> ListeningLessonPage {
            fetchLessonsCalls += 1
            return try lessonsResult.get()
        }

        func fetchLessonDetail(id: String) async throws -> ListeningLessonDetail {
            fetchDetailCalls += 1
            return try detailResult.get()
        }
    }

    // MARK: - Fixtures

    private static func makeTopic(_ name: String, count: Int = 3) -> ListeningTopic {
        ListeningTopic(topic: name, contentType: .conversation, lessonCount: count)
    }

    private static func makeLesson(id: String) -> ListeningLesson {
        ListeningLesson(
            id: id, title: "Bài \(id)", contentType: .conversation, topic: "office",
            subtopic: nil, level: .beginner,
            fullAudioURL: "https://example.com/\(id)/full.mp3", fullAudioDurationMs: 60_000, sentenceCount: 5
        )
    }

    private static func makeDetail(id: String) -> ListeningLessonDetail {
        ListeningLessonDetail(
            id: id, title: "Bài \(id)", contentType: .monologue, topic: "office",
            subtopic: nil, level: .beginner,
            fullAudioURL: "https://example.com/\(id)/full.mp3", fullAudioDurationMs: 60_000,
            speakers: [], sentences: [
                ListeningSentence(position: 1, speakerTag: nil, textDisplay: "Hello.", audioURL: "https://example.com/\(id)/s01.mp3", durationMs: 2_000)
            ], vocab: []
        )
    }

    /// Cache trỏ vào thư mục temp riêng cho từng test để không đụng dữ liệu thật.
    private func makeCache() -> ListeningCache {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("listening-store-tests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        return ListeningCache(
            directory: base.appendingPathComponent("json", isDirectory: true),
            audioCache: ListeningAudioCache(directory: base.appendingPathComponent("audio", isDirectory: true))
        )
    }

    // MARK: - Topics

    @Test func loadTopicsNetworkSuccessSavesToCache() async {
        let cache = makeCache()
        let api = MockCatalog()
        api.topicsResult = .success([Self.makeTopic("office")])

        let store = ListeningStore(catalog: api, cache: cache)
        await store.loadTopics(forceRefresh: false)

        #expect(store.topics.map(\.topic) == ["office"])
        #expect(store.topicsErrorMessage == nil)
        #expect(api.fetchTopicsCalls == 1)
        // Cache đã có dữ liệu: store mới với API chết vẫn hiển thị được (offline fallback).
        let offlineStore = ListeningStore(catalog: MockCatalog(), cache: cache)
        await offlineStore.loadTopics(forceRefresh: false)
        #expect(offlineStore.topics.map(\.topic) == ["office"])
        #expect(offlineStore.topicsErrorMessage == nil)
    }

    @Test func loadTopicsOfflineWithEmptyCacheReportsError() async {
        let store = ListeningStore(catalog: MockCatalog(), cache: makeCache())
        await store.loadTopics(forceRefresh: false)

        #expect(store.topics.isEmpty)
        #expect(store.topicsErrorMessage != nil)
    }

    // MARK: - Lessons

    @Test func fetchLessonsFallsBackToCacheWhenOffline() async {
        let cache = makeCache()
        let api = MockCatalog()
        api.lessonsResult = .success(ListeningLessonPage(items: [Self.makeLesson(id: "l1")], total: 1, page: 1, pageSize: 20))

        let store = ListeningStore(catalog: api, cache: cache)
        let fresh = await store.fetchLessons(topic: "office", level: nil, page: 1, pageSize: 20)
        #expect(fresh.page?.items.map(\.id) == ["l1"])
        #expect(fresh.error == nil)

        // API chết -> trả bản cache, không lỗi.
        api.lessonsResult = .failure(URLError(.notConnectedToInternet))
        let offline = await store.fetchLessons(topic: "office", level: nil, page: 1, pageSize: 20)
        #expect(offline.page?.items.map(\.id) == ["l1"])
        #expect(offline.error == nil)
    }

    @Test func fetchLessonsOfflineWithEmptyCacheReturnsError() async {
        let store = ListeningStore(catalog: MockCatalog(), cache: makeCache())
        let result = await store.fetchLessons(topic: "office", level: .beginner, page: 1, pageSize: 20)
        #expect(result.page == nil)
        #expect(result.error != nil)
    }

    // MARK: - Lesson detail

    @Test func fetchLessonDetailFallsBackToCacheWhenOffline() async {
        let cache = makeCache()
        let api = MockCatalog()
        api.detailResult = .success(Self.makeDetail(id: "l1"))

        let store = ListeningStore(catalog: api, cache: cache)
        let fresh = await store.fetchLessonDetail(id: "l1")
        #expect(fresh.detail?.id == "l1")
        #expect(fresh.error == nil)

        api.detailResult = .failure(URLError(.timedOut))
        let offline = await store.fetchLessonDetail(id: "l1")
        #expect(offline.detail?.id == "l1")
        #expect(offline.error == nil)

        // Bài khác chưa từng cache -> lỗi.
        let missing = await store.fetchLessonDetail(id: "l2")
        #expect(missing.detail == nil)
        #expect(missing.error != nil)
    }
}
