import Testing
import Foundation
@testable import ToeicHelper

/// Kiểm thử chấm "gần đúng" (near-miss) của `DictationScorer.scoreDetailed`.
struct DictationScorerNearMissTests {

    // MARK: - Helpers

    private func isCorrect(_ r: DictationDetailedWordResult) -> Bool {
        if case .correct = r { return true } else { return false }
    }
    private func isWrong(_ r: DictationDetailedWordResult) -> Bool {
        if case .wrong = r { return true } else { return false }
    }
    private func nearMissExpected(_ r: DictationDetailedWordResult) -> String? {
        if case .nearMiss(let expected, _) = r { return expected } else { return nil }
    }

    // MARK: - Tests

    @Test func spellingError_oneCharacter_isNearMiss() {
        // "needs" (5 ký tự) gõ thành "neds" -> khoảng cách 1, ngưỡng 2 -> gần đúng.
        let scored = DictationScorer.scoreDetailed(
            userInput: "The company neds a new plan",
            expected: "The company needs a new plan"
        )
        #expect(nearMissExpected(scored.results[2]) == "needs")
        // Gần đúng KHÔNG tính là đúng: 5/6 từ đúng thật.
        #expect(scored.correctCount == 5)
        #expect(scored.totalCount == 6)
        // Phía người dùng: từ "neds" hiển thị gần đúng.
        if case .nearMiss(let typed) = scored.userResults[2] {
            #expect(typed == "neds")
        } else {
            Issue.record("Từ người dùng phải là nearMiss")
        }
    }

    @Test func transposition_twoAdjacentChars_isNearMiss() {
        // "form" gõ thành "from" -> hoán vị 2 ký tự liền kề, khoảng cách 1, từ 4 ký tự ngưỡng 1.
        let scored = DictationScorer.scoreDetailed(
            userInput: "Please fill the from",
            expected: "Please fill the form"
        )
        #expect(nearMissExpected(scored.results[3]) == "form")
        #expect(scored.correctCount == 3)
    }

    @Test func shortWord_singleSubstitution_isNearMiss() {
        // Từ ngắn "cat" (3 ký tự) gõ "bat" -> khoảng cách 1 <= ngưỡng 1 -> gần đúng.
        let scored = DictationScorer.scoreDetailed(
            userInput: "The bat ran",
            expected: "The cat ran"
        )
        #expect(nearMissExpected(scored.results[1]) == "cat")
    }

    @Test func shortWord_twoSubstitutions_isNotNearMiss() {
        // Từ ngắn "cat" gõ "dot" -> khoảng cách 2 > ngưỡng 1 (từ <= 4 ký tự) -> tính là sai.
        let scored = DictationScorer.scoreDetailed(
            userInput: "The dot ran",
            expected: "The cat ran"
        )
        #expect(isWrong(scored.results[1]))
        #expect(nearMissExpected(scored.results[1]) == nil)
    }

    @Test func completelyDifferentWord_isNotNearMiss() {
        // "quick" gõ "slow" khác hoàn toàn -> sai, không phải gần đúng.
        let scored = DictationScorer.scoreDetailed(
            userInput: "The slow brown fox",
            expected: "The quick brown fox"
        )
        #expect(isWrong(scored.results[1]))
        #expect(nearMissExpected(scored.results[1]) == nil)
        #expect(scored.correctCount == 3)
    }

    @Test func exactMatch_allCorrect_noNearMiss() {
        let scored = DictationScorer.scoreDetailed(
            userInput: "The company needs a new plan",
            expected: "The company needs a new plan"
        )
        #expect(scored.results.allSatisfy { isCorrect($0) })
        #expect(scored.correctCount == 6)
        #expect(scored.totalCount == 6)
        #expect(scored.results.compactMap { nearMissExpected($0) }.isEmpty)
        #expect(scored.userResults.allSatisfy { if case .matched = $0 { return true } else { return false } })
    }

    @Test func damerauLevenshtein_basicDistances() {
        #expect(DictationScorer.damerauLevenshtein("needs", "neds") == 1)
        #expect(DictationScorer.damerauLevenshtein("form", "from") == 1)   // hoán vị
        #expect(DictationScorer.damerauLevenshtein("cat", "cat") == 0)
        #expect(DictationScorer.damerauLevenshtein("cat", "dot") == 2)
    }
}
