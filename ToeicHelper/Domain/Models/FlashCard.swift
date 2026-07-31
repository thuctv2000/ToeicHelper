import Foundation
import SwiftData

/// Trạng thái học của một thẻ — suy ra từ dữ liệu, KHÔNG lưu cứng.
/// "waiting" và "due" là cùng một thẻ tại hai thời điểm (so `nextReviewDate` với hiện tại).
enum LearningState: String {
    case notStarted   // Chưa học
    case waiting      // Đang chờ (đã lên lịch, chưa tới hạn)
    case due          // Cần ôn (đã tới hạn)
    case mastered     // Đã thuộc (đánh dấu thủ công)

    var label: String {
        switch self {
        case .notStarted: return "Chưa học"
        case .waiting: return "Đang chờ"
        case .due: return "Cần ôn"
        case .mastered: return "Đã thuộc"
        }
    }
}

/// Độ khó người dùng chọn khi học một thẻ — quyết định mức giãn lịch ôn.
enum ReviewDifficulty {
    case hard, medium, easy
}

@Model
final class FlashCard {
    var english: String
    var vietnamese: String
    var phonetic: String
    var category: String
    var example: String

    // SRS (Spaced Repetition System)
    var level: Int          // 0 = new, tăng dần khi nhớ tốt
    var nextReviewDate: Date
    var correctCount: Int
    var wrongCount: Int
    var lastReviewedAt: Date?

    var isFromBuiltIn: Bool = false // true = from bundled TOEIC data
    // Default ở cấp property (không chỉ trong init) để SwiftData backfill được khi migrate
    // store cũ chưa có cột này — nếu thiếu, lightweight migration sẽ thất bại.
    var isMastered: Bool = false    // true = đã thuộc (đặt thủ công), loại khỏi vòng ôn

    // Bộ từ vựng chứa thẻ này (mỗi thẻ thuộc đúng một bộ)
    var studySet: StudySet?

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
        isFromBuiltIn: Bool = false,
        isMastered: Bool = false,
        studySet: StudySet? = nil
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
        self.isMastered = isMastered
        self.studySet = studySet
    }

    // MARK: - Bậc giãn lịch ôn theo level
    // 10m → 1h → 6h → 1d → 3d → 7d → 14d → 30d (mặc định; mỗi StudySet có thể tùy chỉnh riêng)
    static let intervals: [TimeInterval] = [600, 3600, 21600, 86400, 259200, 604800, 1209600, 2592000]
    static let maxLevel = intervals.count - 1

    /// Bảng khoảng thời gian đang áp dụng cho thẻ này: ưu tiên preset của bộ chứa nó.
    private var activeIntervals: [TimeInterval] {
        let custom = studySet?.reviewIntervals ?? []
        return custom.isEmpty ? FlashCard.intervals : custom
    }
    private var activeMaxLevel: Int { activeIntervals.count - 1 }

    var accuracy: Double {
        let total = correctCount + wrongCount
        guard total > 0 else { return 0 }
        return Double(correctCount) / Double(total)
    }

    var isDueForReview: Bool {
        nextReviewDate <= .now
    }

    /// Trạng thái học suy ra tại thời điểm gọi.
    var learningState: LearningState {
        if isMastered { return .mastered }
        if lastReviewedAt == nil { return .notStarted }
        return isDueForReview ? .due : .waiting
    }

    var levelLabel: String { FlashCard.levelLabel(forLevel: level) }

    static func levelLabel(forLevel level: Int) -> String {
        switch level {
        case 0: return "Mới"
        case 1: return "Bắt đầu"
        case 2: return "Nhận biết"
        case 3: return "Quen thuộc"
        case 4: return "Thành thạo"
        default: return "Vững"
        }
    }

    // MARK: - Hoàn tác

    /// Ảnh chụp các trường SRS của thẻ, đủ để trả thẻ về đúng trạng thái trước một lần chấm.
    struct SRSSnapshot {
        let level: Int
        let nextReviewDate: Date
        let correctCount: Int
        let wrongCount: Int
        let lastReviewedAt: Date?
        let isMastered: Bool
    }

    var srsSnapshot: SRSSnapshot {
        SRSSnapshot(
            level: level,
            nextReviewDate: nextReviewDate,
            correctCount: correctCount,
            wrongCount: wrongCount,
            lastReviewedAt: lastReviewedAt,
            isMastered: isMastered
        )
    }

    func restore(_ snapshot: SRSSnapshot) {
        level = snapshot.level
        nextReviewDate = snapshot.nextReviewDate
        correctCount = snapshot.correctCount
        wrongCount = snapshot.wrongCount
        lastReviewedAt = snapshot.lastReviewedAt
        isMastered = snapshot.isMastered
    }

    // MARK: - Đặt lịch ôn theo độ khó
    private func reschedule(for level: Int) {
        self.level = level
        let index = min(max(level, 0), activeMaxLevel)
        nextReviewDate = Date.now.addingTimeInterval(activeIntervals[index])
        lastReviewedAt = .now
    }

    /// Khó → hạ level, ôn lại sớm.
    func markHard() {
        wrongCount += 1
        reschedule(for: max(0, level - 1))
    }

    /// Trung bình → lên một bậc.
    func markMedium() {
        correctCount += 1
        reschedule(for: min(activeMaxLevel, level + 1))
    }

    /// Dễ → lên hai bậc, giãn lịch xa hơn hẳn.
    ///
    /// Trước đây Trung bình giữ nguyên level còn Dễ mới +1, nên với thẻ chưa học (level 0)
    /// cả hai cùng ra một khoảng thời gian — người dùng thấy ba nút nhưng chỉ có hai lựa chọn
    /// thật, mà thẻ mới chiếm phần lớn mỗi phiên.
    func markEasy() {
        correctCount += 1
        reschedule(for: min(activeMaxLevel, level + 2))
    }

    /// Đã thuộc → loại khỏi vòng ôn (chỉ đặt thủ công).
    func markMastered() {
        isMastered = true
        lastReviewedAt = .now
    }

    /// Đưa từ "đã thuộc" trở lại vòng ôn nếu cần.
    func unmarkMastered() {
        isMastered = false
    }

    func mark(_ difficulty: ReviewDifficulty) {
        switch difficulty {
        case .hard: markHard()
        case .medium: markMedium()
        case .easy: markEasy()
        }
    }

    /// Level mà thẻ sẽ chuyển tới nếu chọn độ khó này (chưa áp dụng).
    func previewLevel(for difficulty: ReviewDifficulty) -> Int {
        switch difficulty {
        case .hard: return max(0, level - 1)
        case .medium: return min(activeMaxLevel, level + 1)
        case .easy: return min(activeMaxLevel, level + 2)
        }
    }

    /// Nhãn khoảng thời gian ôn lại nếu chọn độ khó này (vd "10 phút", "1 ngày").
    func intervalText(for difficulty: ReviewDifficulty) -> String {
        FlashCard.intervalLabel(forLevel: previewLevel(for: difficulty), intervals: activeIntervals)
    }

    static func intervalLabel(forLevel level: Int, intervals customIntervals: [TimeInterval]? = nil) -> String {
        let table = customIntervals ?? intervals
        let secs = table[min(max(level, 0), table.count - 1)]
        switch secs {
        case ..<3600:
            return "\(Int(secs / 60)) phút"
        case ..<86400:
            return "\(Int(secs / 3600)) giờ"
        default:
            return "\(Int(secs / 86400)) ngày"
        }
    }
}
