import Foundation
import SwiftData

/// Một "bộ từ vựng" người dùng chọn để học. Mỗi thẻ (`FlashCard`) thuộc về đúng một bộ,
/// nên tiến độ học của cùng một từ ở các bộ khác nhau là độc lập.
@Model
final class StudySet {
    var name: String
    var detail: String          // mô tả ngắn
    var iconName: String        // SF Symbol
    var isFromBuiltIn: Bool      // true = tạo từ catalog dựng sẵn
    var createdAt: Date

    // Default ở cấp property để lightweight migration không vỡ store cũ (giống isMastered ở FlashCard).
    var ownerUserID: String = ""             // uid Firebase; "" = bộ cũ tạo trước khi có auth
    var reviewIntervals: [TimeInterval] = FlashCard.intervals  // preset lịch ôn riêng của bộ này

    @Relationship(deleteRule: .cascade, inverse: \FlashCard.studySet)
    var cards: [FlashCard] = []

    init(
        name: String,
        detail: String = "",
        iconName: String = "rectangle.stack.fill",
        isFromBuiltIn: Bool = false,
        createdAt: Date = .now,
        ownerUserID: String = "",
        reviewIntervals: [TimeInterval] = FlashCard.intervals
    ) {
        self.name = name
        self.detail = detail
        self.iconName = iconName
        self.isFromBuiltIn = isFromBuiltIn
        self.createdAt = createdAt
        self.ownerUserID = ownerUserID
        self.reviewIntervals = reviewIntervals
    }

    // MARK: - Thống kê theo trạng thái (tính trên cards)
    var totalCount: Int { cards.count }
    var newCount: Int { cards.lazy.filter { $0.learningState == .notStarted }.count }
    var dueCount: Int { cards.lazy.filter { $0.learningState == .due }.count }
    var waitingCount: Int { cards.lazy.filter { $0.learningState == .waiting }.count }
    var masteredCount: Int { cards.lazy.filter { $0.learningState == .mastered }.count }
}
