import Foundation

/// Loại nội dung của bài nghe: hội thoại hay độc thoại (giống dailydictation.com).
enum ListeningContentType: String, Codable, CaseIterable {
    case conversation
    case monologue

    var label: String {
        switch self {
        case .conversation: return "Hội thoại"
        case .monologue: return "Độc thoại"
        }
    }
}

/// Cấp độ của bài nghe.
enum ListeningLevel: String, Codable, CaseIterable, Identifiable {
    case beginner
    case intermediate
    case advanced

    var id: String { rawValue }

    var label: String {
        switch self {
        case .beginner: return "Cơ bản"
        case .intermediate: return "Trung cấp"
        case .advanced: return "Nâng cao"
        }
    }
}

/// Một chủ đề nghe (vd "office"), kèm số lượng bài học thuộc chủ đề đó.
struct ListeningTopic: Codable, Identifiable, Hashable {
    var topic: String
    var contentType: ListeningContentType
    var lessonCount: Int

    var id: String { topic }

    enum CodingKeys: String, CodingKey {
        case topic
        case contentType = "content_type"
        case lessonCount = "lesson_count"
    }
}
