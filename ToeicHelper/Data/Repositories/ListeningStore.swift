import Foundation
import Combine

/// Nguồn dữ liệu danh mục bài nghe cho UI: cache hiển thị ngay, refresh ngầm, offline fallback.
/// `ListeningStore` là impl duy nhất hiện tại; protocol tồn tại để tài liệu hoá contract data-layer.
@MainActor
protocol ListeningRepository: AnyObject {
    var topics: [ListeningTopic] { get }
    func loadTopics(forceRefresh: Bool) async
    func fetchLessons(topic: String?, level: ListeningLevel?, page: Int, pageSize: Int) async -> (page: ListeningLessonPage?, error: String?)
    func fetchLessonDetail(id: String) async -> (detail: ListeningLessonDetail?, error: String?)
}

/// Trạng thái tải dữ liệu chung cho các màn Listening: có cache hiển thị ngay,
/// làm mới ngầm từ network, báo lỗi nhẹ nhàng nếu backend không phản hồi (vẫn giữ cache cũ).
///
/// Không còn singleton: nhận nguồn catalog (`ListeningCatalogProviding`) + cache qua init,
/// khởi tạo tại `AppDependencies` và truyền xuống view qua `.environmentObject`.
@MainActor
final class ListeningStore: ObservableObject, ListeningRepository {
    @Published private(set) var topics: [ListeningTopic] = []
    @Published private(set) var isLoadingTopics = false
    @Published var topicsErrorMessage: String?

    private let api: ListeningCatalogProviding
    private let cache: ListeningCache

    init(catalog: ListeningCatalogProviding, cache: ListeningCache) {
        self.api = catalog
        self.cache = cache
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
