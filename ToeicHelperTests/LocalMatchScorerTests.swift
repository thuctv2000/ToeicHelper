import Testing
import Foundation
@testable import ToeicHelper

struct LocalMatchScorerTests {
    private let dummyURL = URL(fileURLWithPath: "/tmp/does-not-exist.caf")

    @Test func assess_withExactMatch_returnsFullScore() async throws {
        let scorer = LocalMatchScorer()
        let result = try await scorer.assess(
            recordingURL: dummyURL,
            transcript: "The company needs a new plan",
            referenceText: "The company needs a new plan"
        )

        #expect(result.score == 1.0)
        #expect(result.wordScores.allSatisfy { $0.matched })
        #expect(result.wordScores.count == 6)
        #expect(result.fluencyScore == nil)
    }

    @Test func assess_withPartialMatch_returnsPartialScore() async throws {
        let scorer = LocalMatchScorer()
        let result = try await scorer.assess(
            recordingURL: dummyURL,
            transcript: "The company needs",
            referenceText: "The company needs a new plan"
        )

        #expect(result.score > 0)
        #expect(result.score < 1.0)
        let matchedCount = result.wordScores.filter { $0.matched }.count
        #expect(matchedCount == 3)
    }

    @Test func assess_withEmptyTranscript_returnsZeroScore() async throws {
        let scorer = LocalMatchScorer()
        let result = try await scorer.assess(
            recordingURL: dummyURL,
            transcript: "",
            referenceText: "The company needs a new plan"
        )

        #expect(result.score == 0)
        #expect(result.wordScores.allSatisfy { !$0.matched })
    }

    @Test func assess_isCaseAndPunctuationInsensitive() async throws {
        let scorer = LocalMatchScorer()
        let result = try await scorer.assess(
            recordingURL: dummyURL,
            transcript: "the COMPANY needs, a new plan.",
            referenceText: "The company needs a new plan"
        )

        #expect(result.score == 1.0)
    }
}
