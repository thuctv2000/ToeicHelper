import Foundation

/// Một câu hỏi trong bài kiểm tra ngẫu nhiên: câu nghe kèm audio, đáp án chuẩn, và bài làm của người dùng.
struct PracticeQuestion: Identifiable {
    let id = UUID()
    var lessonID: String
    var lessonTitle: String
    var sentence: ListeningSentence
    var userAnswer: String = ""
    var isSubmitted: Bool = false
    var correctCount: Int = 0
    var totalCount: Int = 0
}

/// Chi tiết một câu trong lượt kiểm tra đã lưu, dùng cho màn xem lại lịch sử.
struct PracticeTestQuestionDetail: Codable, Hashable {
    var lessonTitle: String
    var expectedText: String
    var userAnswer: String
    var correctCount: Int
    var totalCount: Int

    var isFullyCorrect: Bool {
        totalCount > 0 && correctCount == totalCount
    }
}

/// Một lượt làm bài đã lưu lịch sử (Application Support/Listening/tests.json).
/// `details` là optional để tests.json cũ (không có trường này) vẫn decode được.
struct PracticeTestResult: Codable, Identifiable, Hashable {
    var id = UUID()
    var date: Date
    var level: String
    var questionCount: Int
    var correctSentences: Int
    var percent: Double
    var details: [PracticeTestQuestionDetail]?
}

enum PracticeTestLevelFilter: String, CaseIterable, Identifiable {
    case all, beginner, intermediate, advanced

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "Tất cả"
        case .beginner: return "Cơ bản"
        case .intermediate: return "Trung cấp"
        case .advanced: return "Nâng cao"
        }
    }

    var listeningLevel: ListeningLevel? {
        switch self {
        case .all: return nil
        case .beginner: return .beginner
        case .intermediate: return .intermediate
        case .advanced: return .advanced
        }
    }
}

enum PracticeTestStage {
    case setup
    case loading
    case running
    case result
}

/// Ứng viên câu hỏi lấy từ một bài nghe (kèm cấp độ để lọc theo bộ lọc), trước khi rút gọn thành đề.
struct PracticeCandidate {
    var lessonID: String
    var lessonTitle: String
    var level: ListeningLevel?
    var sentence: ListeningSentence
}
