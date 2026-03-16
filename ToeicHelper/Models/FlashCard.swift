import Foundation
import SwiftData

@Model
final class FlashCard {
    var english: String
    var vietnamese: String
    var phonetic: String
    var category: String
    var example: String

    // SRS (Spaced Repetition System)
    var level: Int          // 0 = new, 1-5 = learning levels
    var nextReviewDate: Date
    var correctCount: Int
    var wrongCount: Int
    var lastReviewedAt: Date?

    var isFromBuiltIn: Bool // true = from bundled TOEIC data

    init(
        english: String,
        vietnamese: String,
        phonetic: String = "",
        category: String = "",
        example: String = "",
        level: Int = 0,
        nextReviewDate: Date = .now,
        correctCount: Int = 0,
        wrongCount: Int = 0,
        lastReviewedAt: Date? = nil,
        isFromBuiltIn: Bool = false
    ) {
        self.english = english
        self.vietnamese = vietnamese
        self.phonetic = phonetic
        self.category = category
        self.example = example
        self.level = level
        self.nextReviewDate = nextReviewDate
        self.correctCount = correctCount
        self.wrongCount = wrongCount
        self.lastReviewedAt = lastReviewedAt
        self.isFromBuiltIn = isFromBuiltIn
    }

    var accuracy: Double {
        let total = correctCount + wrongCount
        guard total > 0 else { return 0 }
        return Double(correctCount) / Double(total)
    }

    var isDueForReview: Bool {
        nextReviewDate <= .now
    }

    var levelLabel: String {
        switch level {
        case 0: return "Mới"
        case 1: return "Bắt đầu"
        case 2: return "Nhận biết"
        case 3: return "Quen thuộc"
        case 4: return "Thành thạo"
        case 5: return "Hoàn hảo"
        default: return "Hoàn hảo"
        }
    }

    var levelColor: String {
        switch level {
        case 0: return "gray"
        case 1: return "red"
        case 2: return "orange"
        case 3: return "yellow"
        case 4: return "blue"
        case 5: return "green"
        default: return "green"
        }
    }

    func markCorrect() {
        correctCount += 1
        lastReviewedAt = .now
        if level < 5 {
            level += 1
        }
        // SRS intervals: 1h, 6h, 1d, 3d, 7d, 14d
        let intervals: [TimeInterval] = [3600, 21600, 86400, 259200, 604800, 1209600]
        let index = min(level, intervals.count - 1)
        nextReviewDate = Date.now.addingTimeInterval(intervals[index])
    }

    func markWrong() {
        wrongCount += 1
        lastReviewedAt = .now
        level = max(0, level - 1)
        // Review again in 5 minutes
        nextReviewDate = Date.now.addingTimeInterval(300)
    }
}
