import Testing
@testable import ToeicHelper

/// Chọn scorer Shadowing theo entitlement (inject `isPremium: Bool`, không đụng StoreKit).
@MainActor
struct ScorerFactoryTests {
    @Test func premiumChoosesAzureScorer() {
        #expect(AppDependencies.makeScorer(isPremium: true) is AzurePronunciationScorer)
    }

    @Test func freeChoosesLocalMatchScorer() {
        #expect(AppDependencies.makeScorer(isPremium: false) is LocalMatchScorer)
    }
}
