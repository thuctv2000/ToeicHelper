import Testing
import Foundation
@testable import ToeicHelper

struct JSONFileStoreTests {
    private struct Sample: Codable, Equatable {
        var id: String
        var count: Int
    }

    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("jsonfilestore-tests", isDirectory: true)
            .appendingPathComponent("\(UUID().uuidString).json")
    }

    @Test func roundTripSaveThenLoad() throws {
        let url = tempURL()
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: url) }

        let store = JSONFileStore<Sample>(fileURL: url)
        let value = Sample(id: "abc", count: 7)
        try store.save(value)

        #expect(store.load() == value)
    }

    @Test func loadMissingFileReturnsNil() {
        let store = JSONFileStore<Sample>(fileURL: tempURL())
        #expect(store.load() == nil)
    }

    @Test func applicationSupportURLIsUnderSubdirectory() {
        let url = JSONFileStore<Sample>.applicationSupportURL(
            subdirectory: "Listening", fileName: "sample.json"
        )
        #expect(url.lastPathComponent == "sample.json")
        #expect(url.deletingLastPathComponent().lastPathComponent == "Listening")
    }

    // MARK: - Fixture: schema JSON cũ vẫn decode được qua store mới (chống đổi schema âm thầm)

    @Test func decodesLegacyShadowingRecordFixture() throws {
        let json = """
        {
          "lessonID": "lesson-42",
          "updatedAt": 700000000,
          "results": {
            "0": {
              "position": 0,
              "assessment": {
                "transcript": "hello world",
                "wordScores": [
                  { "word": "hello", "matched": true, "accuracy": 0.9 }
                ],
                "score": 0.85,
                "fluencyScore": 0.7
              },
              "recordingFileName": "rec-0.caf",
              "attemptCount": 2,
              "updatedAt": 700000000
            }
          }
        }
        """
        let url = tempURL()
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(json.utf8).write(to: url)

        let store = JSONFileStore<ShadowingLessonRecord>(fileURL: url)
        let record = try #require(store.load())
        #expect(record.lessonID == "lesson-42")
        let sentence = try #require(record.results[0])
        #expect(sentence.position == 0)
        #expect(sentence.attemptCount == 2)
        #expect(sentence.recordingFileName == "rec-0.caf")
        #expect(abs(sentence.assessment.score - 0.85) < 0.0001)
    }

    @Test func decodesLegacyDictationRecordFixture() throws {
        let json = """
        {
          "lessonID": "lesson-7",
          "updatedAt": 700000000,
          "results": {
            "3": {
              "position": 3,
              "userInput": "the quick brown fox",
              "correctCount": 3,
              "totalCount": 4,
              "revealed": false,
              "attemptCount": 5,
              "updatedAt": 700000000
            }
          }
        }
        """
        let url = tempURL()
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(json.utf8).write(to: url)

        let store = JSONFileStore<DictationLessonRecord>(fileURL: url)
        let record = try #require(store.load())
        #expect(record.lessonID == "lesson-7")
        let sentence = try #require(record.results[3])
        #expect(sentence.userInput == "the quick brown fox")
        #expect(sentence.correctCount == 3)
        #expect(sentence.totalCount == 4)
        #expect(sentence.revealed == false)
        #expect(sentence.attemptCount == 5)
    }
}
