import Testing
import Foundation
@testable import ToeicHelper

@MainActor
struct DictationResultsStoreTests {
    private func cleanupFile(lessonID: String) {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = appSupport.appendingPathComponent("Listening", isDirectory: true)
        let sanitized = lessonID.unicodeScalars.map { scalar -> String in
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
            return allowed.contains(scalar) ? String(scalar) : "_"
        }.joined()
        let fileURL = directory.appendingPathComponent("dictation-\(sanitized).json")
        try? FileManager.default.removeItem(at: fileURL)
    }

    @Test func upsert_keepsBestScore_latestInput_andIncrementsAttempt() async throws {
        let lessonID = "test-dictation-upsert"
        cleanupFile(lessonID: lessonID)
        defer { cleanupFile(lessonID: lessonID) }

        let store = DictationResultsStore(lessonID: lessonID)

        store.upsert(position: 0, userInput: "hello world", correctCount: 2, totalCount: 3, revealed: false)
        store.upsert(position: 0, userInput: "hello", correctCount: 1, totalCount: 3, revealed: false)

        let result = try #require(store.result(for: 0))
        #expect(result.correctCount == 2)        // giữ điểm cao hơn
        #expect(result.userInput == "hello")     // luôn giữ input mới nhất
        #expect(result.attemptCount == 2)        // vẫn tăng attemptCount
        #expect(result.revealed == false)

        store.upsert(position: 0, userInput: "hello world today", correctCount: 3, totalCount: 3, revealed: true)
        let improved = try #require(store.result(for: 0))
        #expect(improved.correctCount == 3)
        #expect(improved.userInput == "hello world today")
        #expect(improved.attemptCount == 3)
        #expect(improved.revealed == true)       // cờ revealed được OR
    }

    @Test func persistAndReload_roundTrips() async throws {
        let lessonID = "test-dictation-persist"
        cleanupFile(lessonID: lessonID)
        defer { cleanupFile(lessonID: lessonID) }

        let store = DictationResultsStore(lessonID: lessonID)
        store.upsert(position: 2, userInput: "the meeting is at noon", correctCount: 4, totalCount: 5, revealed: false)

        let reloaded = DictationResultsStore(lessonID: lessonID)
        let result = try #require(reloaded.result(for: 2))
        #expect(result.userInput == "the meeting is at noon")
        #expect(result.correctCount == 4)
        #expect(result.totalCount == 5)
    }

    @Test func clear_removesRecord() async throws {
        let lessonID = "test-dictation-clear"
        cleanupFile(lessonID: lessonID)
        defer { cleanupFile(lessonID: lessonID) }

        let store = DictationResultsStore(lessonID: lessonID)
        store.upsert(position: 1, userInput: "abc", correctCount: 1, totalCount: 1, revealed: false)
        #expect(store.result(for: 1) != nil)

        store.clear(position: 1)
        #expect(store.result(for: 1) == nil)

        // Xoá persist luôn: reload không còn record.
        let reloaded = DictationResultsStore(lessonID: lessonID)
        #expect(reloaded.result(for: 1) == nil)
    }
}
