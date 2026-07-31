import Testing
import Foundation
@testable import ToeicHelper

/// Thang giãn lịch ôn của `FlashCard`: ba mức Khó/Trung bình/Dễ phải cho ra ba lịch khác nhau
/// ở MỌI level — trước đây thẻ chưa học (level 0) có Trung bình và Dễ trùng nhau.
struct FlashCardSRSTests {

    private func makeCard() -> FlashCard {
        FlashCard(english: "gate", vietnamese: "cổng", phonetic: "/ɡeɪt/")
    }

    @Test func newCardGivesThreeDistinctIntervals() {
        let card = makeCard()
        #expect(card.level == 0)

        let hard = card.previewLevel(for: .hard)
        let medium = card.previewLevel(for: .medium)
        let easy = card.previewLevel(for: .easy)

        #expect(hard == 0)
        #expect(medium == 1)
        #expect(easy == 2)
        #expect(Set([hard, medium, easy]).count == 3)
    }

    @Test func everyLevelKeepsMediumAndEasyApart() {
        let card = makeCard()
        // Tới sát trần thì Trung bình và Dễ buộc phải chạm nhau (không còn bậc để lên);
        // dưới trần thì luôn phải khác nhau.
        for level in 0..<(FlashCard.intervals.count - 2) {
            card.level = level
            #expect(card.previewLevel(for: .medium) != card.previewLevel(for: .easy),
                    "level \(level): Trung bình và Dễ trùng nhau")
        }
    }

    @Test func markEasyAdvancesTwoLevels() {
        let card = makeCard()
        card.markEasy()
        #expect(card.level == 2)
        #expect(card.correctCount == 1)
    }

    @Test func markMediumAdvancesOneLevel() {
        let card = makeCard()
        card.markMedium()
        #expect(card.level == 1)
        #expect(card.correctCount == 1)
    }

    @Test func markHardDropsLevelAndCountsWrong() {
        let card = makeCard()
        card.level = 3
        card.markHard()
        #expect(card.level == 2)
        #expect(card.wrongCount == 1)
    }

    @Test func levelsClampAtMax() {
        let card = makeCard()
        card.level = FlashCard.intervals.count - 1
        card.markEasy()
        #expect(card.level == FlashCard.intervals.count - 1)
    }

    // MARK: - Hoàn tác

    @Test func restoreUndoesAGrade() {
        let card = makeCard()
        card.level = 2
        card.correctCount = 5
        let before = card.srsSnapshot

        card.markEasy()
        #expect(card.level != before.level)

        card.restore(before)
        #expect(card.level == 2)
        #expect(card.correctCount == 5)
        #expect(card.nextReviewDate == before.nextReviewDate)
    }

    @Test func restoreUndoesMastered() {
        let card = makeCard()
        let before = card.srsSnapshot
        card.markMastered()
        #expect(card.isMastered)

        card.restore(before)
        #expect(card.isMastered == false)
    }
}

/// `ListeningLessonDetail.exampleSentence(for:)` — lấy câu trong transcript làm ví dụ cho từ vựng.
struct ListeningExampleSentenceTests {

    private func makeDetail() -> ListeningLessonDetail {
        ListeningLessonDetail(
            id: "l1",
            title: "Test",
            contentType: .conversation,
            topic: "office",
            subtopic: nil,
            level: .beginner,
            fullAudioURL: "",
            fullAudioDurationMs: 0,
            speakers: [],
            sentences: [
                ListeningSentence(position: 0, speakerTag: "A", textDisplay: "Hi, I'd like to open a savings account.", audioURL: "", durationMs: 1000),
                ListeningSentence(position: 1, speakerTag: "B", textDisplay: "The minimum deposit is fifty dollars.", audioURL: "", durationMs: 1000)
            ],
            vocab: []
        )
    }

    @Test func findsSentenceContainingWord() {
        let detail = makeDetail()
        #expect(detail.exampleSentence(for: "deposit") == "The minimum deposit is fifty dollars.")
    }

    @Test func matchIsCaseInsensitive() {
        let detail = makeDetail()
        #expect(detail.exampleSentence(for: "Savings") == "Hi, I'd like to open a savings account.")
    }

    @Test func returnsEmptyWhenWordAbsent() {
        let detail = makeDetail()
        #expect(detail.exampleSentence(for: "helicopter") == "")
    }

    @Test func returnsEmptyForBlankWord() {
        let detail = makeDetail()
        #expect(detail.exampleSentence(for: "   ") == "")
    }
}
