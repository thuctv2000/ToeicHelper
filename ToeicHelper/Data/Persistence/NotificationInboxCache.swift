import Foundation

/// Cache đơn giản cho trang thông báo gần nhất, dùng khi backend 503/offline.
/// Giữ nguyên tên file cũ (Application Support/Notifications/inbox.json) để không mất dữ liệu.
final class NotificationInboxCache {
    static let shared = NotificationInboxCache()

    private let store: JSONFileStore<NotificationPage>

    /// Init dùng chung: cho phép inject `fileURL` tuỳ biến (test trỏ vào temp dir).
    init(fileURL: URL) {
        self.store = JSONFileStore(fileURL: fileURL)
    }

    /// Convenience giữ hành vi cũ: file "inbox.json" trong Application Support/Notifications.
    convenience init() {
        let fileURL = JSONFileStore<NotificationPage>.applicationSupportURL(
            subdirectory: "Notifications",
            fileName: "inbox.json"
        )
        self.init(fileURL: fileURL)
    }

    func load() -> NotificationPage? {
        store.load()
    }

    func save(_ page: NotificationPage) {
        try? store.save(page)
    }
}
