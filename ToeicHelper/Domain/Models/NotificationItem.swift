import Foundation

/// Một thông báo trong hộp thư (inbox) của người dùng, đồng bộ từ backend.
struct NotificationItem: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var body: String
    var deeplink: String?
    var category: String?
    var read: Bool
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id, title, body, deeplink, category, read
        case createdAt = "created_at"
    }
}

/// Trang kết quả phân trang danh sách thông báo.
struct NotificationPage: Codable {
    var items: [NotificationItem]
    var total: Int
    var unreadCount: Int
    var page: Int
    var pageSize: Int

    enum CodingKeys: String, CodingKey {
        case items, total, page
        case unreadCount = "unread_count"
        case pageSize = "page_size"
    }
}

/// Danh mục thông báo, dùng để lọc / hiển thị icon và cho phép bật/tắt riêng từng loại.
enum NotificationCategory: String, CaseIterable, Codable {
    case reminders
    case content
    case general

    var label: String {
        switch self {
        case .reminders: return "Nhắc nhở"
        case .content: return "Nội dung mới"
        case .general: return "Chung"
        }
    }

    var iconName: String {
        switch self {
        case .reminders: return "alarm.fill"
        case .content: return "sparkles"
        case .general: return "bell.fill"
        }
    }

    init(rawValueOrGeneral raw: String?) {
        self = NotificationCategory(rawValue: raw ?? "") ?? .general
    }
}
