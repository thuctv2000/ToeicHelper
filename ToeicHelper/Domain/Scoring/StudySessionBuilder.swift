import Foundation

/// Dựng hàng đợi thẻ cho một phiên học từ danh sách thẻ của một bộ.
///
/// Quy tắc:
/// - Mỗi phiên lấy `newPerSession` (6) từ mới + `duePerSession` (4) từ cần ôn.
/// - Thiếu loại nào thì bù bằng loại còn lại cho đủ `targetSize` (10).
/// - Nếu số từ cần ôn vượt `dueOnlyThreshold` (100) → ưu tiên ôn: phiên chỉ gồm
///   từ cần ôn, cắt theo `dueBatchCap` (20) để tránh phiên quá dài.
enum StudySessionBuilder {
    static let newPerSession = 6
    static let duePerSession = 4
    static let dueOnlyThreshold = 100
    static let dueBatchCap = 20

    static var targetSize: Int { newPerSession + duePerSession }

    static func buildQueue(from cards: [FlashCard]) -> [FlashCard] {
        let newCards = cards.filter { $0.learningState == .notStarted }
        let dueCards = cards.filter { $0.learningState == .due }

        // Nợ ôn tập quá lớn → chỉ ôn, theo batch.
        if dueCards.count > dueOnlyThreshold {
            return Array(dueCards.shuffled().prefix(dueBatchCap))
        }

        let shuffledNew = newCards.shuffled()
        let shuffledDue = dueCards.shuffled()

        var pickedNew = Array(shuffledNew.prefix(newPerSession))
        var pickedDue = Array(shuffledDue.prefix(duePerSession))

        // Bù phần thiếu cho đủ targetSize: ưu tiên thêm "cần ôn", sau đó "mới".
        var deficit = targetSize - pickedNew.count - pickedDue.count
        if deficit > 0 {
            let moreDue = Array(shuffledDue.dropFirst(pickedDue.count).prefix(deficit))
            pickedDue += moreDue
            deficit = targetSize - pickedNew.count - pickedDue.count
            if deficit > 0 {
                pickedNew += Array(shuffledNew.dropFirst(pickedNew.count).prefix(deficit))
            }
        }

        return (pickedNew + pickedDue).shuffled()
    }
}
