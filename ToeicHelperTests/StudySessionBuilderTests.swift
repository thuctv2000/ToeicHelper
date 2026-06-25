import Testing
import Foundation
@testable import ToeicHelper

struct StudySessionBuilderTests {

    /// Tạo thẻ ở trạng thái mong muốn (không cần ModelContext).
    private func makeCard(_ state: LearningState) -> FlashCard {
        let card = FlashCard(english: "w", vietnamese: "t")
        switch state {
        case .notStarted:
            break // lastReviewedAt == nil
        case .due:
            card.lastReviewedAt = .now
            card.nextReviewDate = .now.addingTimeInterval(-60) // đã tới hạn
        case .waiting:
            card.lastReviewedAt = .now
            card.nextReviewDate = .now.addingTimeInterval(3600) // chưa tới hạn
        case .mastered:
            card.isMastered = true
        }
        return card
    }

    private func cards(new: Int, due: Int, waiting: Int = 0, mastered: Int = 0) -> [FlashCard] {
        var result: [FlashCard] = []
        result += (0..<new).map { _ in makeCard(.notStarted) }
        result += (0..<due).map { _ in makeCard(.due) }
        result += (0..<waiting).map { _ in makeCard(.waiting) }
        result += (0..<mastered).map { _ in makeCard(.mastered) }
        return result
    }

    @Test func picks6New4Due_whenPlentyAvailable() {
        let queue = StudySessionBuilder.buildQueue(from: cards(new: 20, due: 20))
        #expect(queue.count == 10)
        #expect(queue.filter { $0.learningState == .notStarted }.count == 6)
        #expect(queue.filter { $0.learningState == .due }.count == 4)
    }

    @Test func ignoresWaitingAndMastered() {
        let queue = StudySessionBuilder.buildQueue(from: cards(new: 6, due: 4, waiting: 50, mastered: 50))
        #expect(queue.count == 10)
        #expect(queue.allSatisfy { $0.learningState == .notStarted || $0.learningState == .due })
    }

    @Test func fillsWithDue_whenFewNew() {
        // 2 mới, nhiều cần ôn → bù bằng cần ôn cho đủ 10
        let queue = StudySessionBuilder.buildQueue(from: cards(new: 2, due: 20))
        #expect(queue.count == 10)
        #expect(queue.filter { $0.learningState == .notStarted }.count == 2)
        #expect(queue.filter { $0.learningState == .due }.count == 8)
    }

    @Test func fillsWithNew_whenFewDue() {
        let queue = StudySessionBuilder.buildQueue(from: cards(new: 20, due: 1))
        #expect(queue.count == 10)
        #expect(queue.filter { $0.learningState == .due }.count == 1)
        #expect(queue.filter { $0.learningState == .notStarted }.count == 9)
    }

    @Test func dueOnlyBatch_whenOver100Due() {
        let queue = StudySessionBuilder.buildQueue(from: cards(new: 20, due: 150))
        #expect(queue.count == StudySessionBuilder.dueBatchCap)
        #expect(queue.allSatisfy { $0.learningState == .due })
    }

    @Test func handlesEmpty() {
        #expect(StudySessionBuilder.buildQueue(from: []).isEmpty)
    }
}
