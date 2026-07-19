import Foundation

/// Một bài nghe trong danh sách (chưa có transcript/câu — xem `ListeningLessonDetail`).
struct ListeningLesson: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var contentType: ListeningContentType
    var topic: String
    var subtopic: String?
    var level: ListeningLevel
    var fullAudioURL: String
    var fullAudioDurationMs: Int
    var sentenceCount: Int

    enum CodingKeys: String, CodingKey {
        case id, title, topic, subtopic, level
        case contentType = "content_type"
        case fullAudioURL = "full_audio_url"
        case fullAudioDurationMs = "full_audio_duration_ms"
        case sentenceCount = "sentence_count"
    }

    var durationText: String {
        let totalSeconds = fullAudioDurationMs / 1000
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

/// Trang kết quả phân trang danh sách bài nghe.
struct ListeningLessonPage: Codable {
    var items: [ListeningLesson]
    var total: Int
    var page: Int
    var pageSize: Int

    enum CodingKeys: String, CodingKey {
        case items, total, page
        case pageSize = "page_size"
    }

    var hasMore: Bool {
        page * pageSize < total
    }
}
