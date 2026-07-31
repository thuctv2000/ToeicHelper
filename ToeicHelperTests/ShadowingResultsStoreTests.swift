import Testing
import Foundation
@testable import ToeicHelper

@MainActor
struct ShadowingResultsStoreTests {
    private func makeAssessment(score: Double) -> PronunciationAssessment {
        PronunciationAssessment(
            transcript: "hello world",
            wordScores: [PronunciationWordScore(word: "hello", matched: score >= 1.0, accuracy: nil)],
            score: score,
            fluencyScore: nil
        )
    }

    private func cleanupFile(lessonID: String) {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = appSupport.appendingPathComponent("Listening", isDirectory: true)
        let sanitized = lessonID.unicodeScalars.map { scalar -> String in
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
            return allowed.contains(scalar) ? String(scalar) : "_"
        }.joined()
        let fileURL = directory.appendingPathComponent("shadowing-\(sanitized).json")
        try? FileManager.default.removeItem(at: fileURL)
    }

    @Test func upsert_keepsBestScore_andIncrementsAttemptCount() async throws {
        let lessonID = "test-lesson-upsert"
        cleanupFile(lessonID: lessonID)
        defer { cleanupFile(lessonID: lessonID) }

        let store = ShadowingResultsStore(lessonID: lessonID)

        store.upsert(ShadowingSentenceResult(
            position: 1, assessment: makeAssessment(score: 0.5),
            recordingFileName: "first.caf", attemptCount: 1, updatedAt: .now
        ))
        store.upsert(ShadowingSentenceResult(
            position: 1, assessment: makeAssessment(score: 0.3),
            recordingFileName: "second.caf", attemptCount: 1, updatedAt: .now
        ))

        let result = try #require(store.result(for: 1))
        #expect(result.assessment.score == 0.5) // giữ điểm cao hơn
        #expect(result.attemptCount == 2)        // vẫn tăng attemptCount
        // Bản ghi phải đi liền với điểm được giữ: giữ điểm lần 1 thì cũng giữ file lần 1,
        // nếu không màn xem lại hiện điểm của lần này mà phát tiếng của lần khác.
        #expect(result.recordingFileName == "first.caf")

        store.upsert(ShadowingSentenceResult(
            position: 1, assessment: makeAssessment(score: 0.9),
            recordingFileName: "third.caf", attemptCount: 1, updatedAt: .now
        ))
        let improved = try #require(store.result(for: 1))
        #expect(improved.assessment.score == 0.9)
        #expect(improved.attemptCount == 3)
        #expect(improved.recordingFileName == "third.caf") // điểm mới cao hơn → lấy cả file mới
    }

    @Test func persistAndReload_roundTrips() async throws {
        let lessonID = "test-lesson-persist"
        cleanupFile(lessonID: lessonID)
        defer { cleanupFile(lessonID: lessonID) }

        let store = ShadowingResultsStore(lessonID: lessonID)
        store.upsert(ShadowingSentenceResult(
            position: 2, assessment: makeAssessment(score: 0.75),
            recordingFileName: "audio.caf", attemptCount: 1, updatedAt: .now
        ))

        let reloaded = ShadowingResultsStore(lessonID: lessonID)
        let result = try #require(reloaded.result(for: 2))
        #expect(result.assessment.score == 0.75)
        #expect(result.recordingFileName == "audio.caf")
    }

    @Test func weakPositions_returnsPositionsBelowThreshold() async throws {
        let lessonID = "test-lesson-weak"
        cleanupFile(lessonID: lessonID)
        defer { cleanupFile(lessonID: lessonID) }

        let store = ShadowingResultsStore(lessonID: lessonID)
        store.upsert(ShadowingSentenceResult(
            position: 1, assessment: makeAssessment(score: 0.9),
            recordingFileName: nil, attemptCount: 1, updatedAt: .now
        ))
        store.upsert(ShadowingSentenceResult(
            position: 2, assessment: makeAssessment(score: 0.4),
            recordingFileName: nil, attemptCount: 1, updatedAt: .now
        ))
        store.upsert(ShadowingSentenceResult(
            position: 3, assessment: makeAssessment(score: 0.55),
            recordingFileName: nil, attemptCount: 1, updatedAt: .now
        ))

        #expect(store.weakPositions(threshold: 0.6) == [2, 3])
        #expect(store.weakPositions(threshold: 0.5) == [2])
    }
}
