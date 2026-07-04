import Foundation
import Combine

/// Trạng thái tải dữ liệu chung cho các màn Listening: có cache hiển thị ngay,
/// làm mới ngầm từ network, báo lỗi nhẹ nhàng nếu backend không phản hồi (vẫn giữ cache cũ).
@MainActor
final class ListeningStore: ObservableObject {
    static let shared = ListeningStore()

    @Published private(set) var topics: [ListeningTopic] = []
    @Published private(set) var isLoadingTopics = false
    @Published var topicsErrorMessage: String?

    private let api = ListeningAPIClient.shared
    private let cache = ListeningCache.shared

    private init() {
        cache.seedFromBundleIfNeeded()
    }

    func loadTopics(forceRefresh: Bool = false) async {
        if let cached: [ListeningTopic] = cache.load([ListeningTopic].self, key: ListeningCache.topicsKey), !forceRefresh || topics.isEmpty {
            topics = cached
        }
        isLoadingTopics = true
        topicsErrorMessage = nil
        defer { isLoadingTopics = false }
        do {
            let fresh = try await api.fetchTopics()
            topics = fresh
            cache.save(fresh, key: ListeningCache.topicsKey)
        } catch {
            if topics.isEmpty {
                topicsErrorMessage = error.localizedDescription
            }
        }
    }

    func fetchLessons(topic: String?, level: ListeningLevel?, page: Int, pageSize: Int = 20) async -> (page: ListeningLessonPage?, error: String?) {
        let key = ListeningCache.lessonsKey(topic: topic, level: level, page: page, pageSize: pageSize)
        let cached: ListeningLessonPage? = cache.load(ListeningLessonPage.self, key: key)
        do {
            let fresh = try await api.fetchLessons(topic: topic, level: level, page: page, pageSize: pageSize)
            cache.save(fresh, key: key)
            return (fresh, nil)
        } catch {
            if let cached {
                return (cached, nil)
            }
            return (nil, error.localizedDescription)
        }
    }

    func fetchLessonDetail(id: String) async -> (detail: ListeningLessonDetail?, error: String?) {
        let key = ListeningCache.lessonDetailKey(id: id)
        let cached: ListeningLessonDetail? = cache.load(ListeningLessonDetail.self, key: key)
        do {
            let fresh = try await api.fetchLessonDetail(id: id)
            cache.save(fresh, key: key)
            return (fresh, nil)
        } catch {
            if let cached {
                return (cached, nil)
            }
            return (nil, error.localizedDescription)
        }
    }
}
