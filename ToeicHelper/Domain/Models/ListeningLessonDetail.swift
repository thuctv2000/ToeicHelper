import Foundation

/// Người nói trong một bài hội thoại (vd "A", "B" với vai trò/giới tính/giọng).
struct ListeningSpeaker: Codable, Hashable, Identifiable {
    var tag: String
    var role: String?
    var gender: String?
    var accent: String?

    var id: String { tag }
}

/// Một câu trong bài nghe, gắn với audio riêng để luyện nghe/chép chính tả từng câu.
struct ListeningSentence: Codable, Hashable, Identifiable {
    var position: Int
    var speakerTag: String?
    var textDisplay: String
    var audioURL: String
    var durationMs: Int

    var id: Int { position }

    enum CodingKeys: String, CodingKey {
        case position
        case speakerTag = "speaker_tag"
        case textDisplay = "text_display"
        case audioURL = "audio_url"
        case durationMs = "duration_ms"
    }
}

/// Từ vựng nổi bật gắn với bài nghe.
struct ListeningVocab: Codable, Hashable, Identifiable {
    var word: String
    var meaningVi: String
    var phonetic: String?

    var id: String { word }

    enum CodingKeys: String, CodingKey {
        case word
        case meaningVi = "meaning_vi"
        case phonetic
    }
}

/// Chi tiết đầy đủ một bài nghe: metadata + người nói + từng câu + từ vựng.
struct ListeningLessonDetail: Codable, Hashable, Identifiable {
    var id: String
    var title: String
    var contentType: ListeningContentType
    var topic: String
    var subtopic: String?
    var level: ListeningLevel
    var fullAudioURL: String
    var fullAudioDurationMs: Int
    var speakers: [ListeningSpeaker]
    var sentences: [ListeningSentence]
    var vocab: [ListeningVocab]

    /// Chi tiết bài học không trả về `sentence_count` (chỉ danh sách bài trả) — tính lại từ `sentences`.
    var sentenceCount: Int { sentences.count }

    /// Câu đầu tiên trong bài có chứa `word`, dùng làm câu ví dụ khi thêm từ vào flashcard.
    /// Backend không trả kèm ví dụ cho `vocab`, nhưng transcript thì luôn có từ đó trong ngữ cảnh —
    /// không lấy thì mặt sau thẻ trống trơn.
    func exampleSentence(for word: String) -> String {
        let needle = word.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return "" }
        return sentences.first { $0.textDisplay.lowercased().contains(needle) }?.textDisplay ?? ""
    }

    enum CodingKeys: String, CodingKey {
        case id, title, topic, subtopic, level, speakers, sentences, vocab
        case contentType = "content_type"
        case fullAudioURL = "full_audio_url"
        case fullAudioDurationMs = "full_audio_duration_ms"
    }

    func speaker(for tag: String?) -> ListeningSpeaker? {
        guard let tag else { return nil }
        return speakers.first { $0.tag == tag }
    }
}
