import Testing
import Foundation
@testable import ToeicHelper

struct PracticeTestHistoryStoreTests {
    private func makeTempFileURL() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PracticeTestHistoryStoreTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("tests.json")
    }

    private func makeResult(date: Date = .now, percent: Double = 80) -> PracticeTestResult {
        PracticeTestResult(
            date: date,
            level: "all",
            questionCount: 10,
            correctSentences: 8,
            percent: percent,
            details: [
                PracticeTestQuestionDetail(
                    lessonTitle: "Bài 1",
                    expectedText: "hello world",
                    userAnswer: "hello word",
                    correctCount: 1,
                    totalCount: 2
                )
            ]
        )
    }

    @Test func saveAndLoad_roundTrips() {
        let fileURL = makeTempFileURL()
        let store = PracticeTestHistoryStore(fileURL: fileURL)

        #expect(store.load().isEmpty)

        let result = makeResult()
        store.save(result)

        let reloaded = PracticeTestHistoryStore(fileURL: fileURL).load()
        #expect(reloaded.count == 1)
        #expect(reloaded[0].id == result.id)
        #expect(reloaded[0].level == result.level)
        #expect(reloaded[0].questionCount == result.questionCount)
        #expect(reloaded[0].correctSentences == result.correctSentences)
        #expect(reloaded[0].percent == result.percent)
        #expect(reloaded[0].details == result.details)
    }

    @Test func load_sortsNewestFirst() {
        let fileURL = makeTempFileURL()
        let store = PracticeTestHistoryStore(fileURL: fileURL)

        let older = makeResult(date: Date(timeIntervalSinceNow: -3600))
        let newer = makeResult(date: .now)
        store.save(older)
        store.save(newer)

        let loaded = store.load()
        #expect(loaded.count == 2)
        #expect(loaded[0].date > loaded[1].date)
        #expect(loaded[0].id == newer.id)
    }

    @Test func save_capsAtFiftyEntries() {
        let fileURL = makeTempFileURL()
        let store = PracticeTestHistoryStore(fileURL: fileURL)

        for i in 0..<55 {
            store.save(makeResult(date: Date(timeIntervalSinceNow: Double(i))))
        }

        #expect(store.load().count == 50)
    }

    /// tests.json format cũ (được ghi trước khi có trường `details`, date là
    /// timeIntervalSinceReferenceDate — mặc định của JSONEncoder) vẫn decode được.
    @Test func load_decodesLegacyFixtureWithoutDetails() throws {
        let fileURL = makeTempFileURL()
        let legacyJSON = """
        [
          {
            "id": "1B0C97D3-2F5A-4E8B-9C6D-0A1B2C3D4E5F",
            "date": 761600000.0,
            "level": "beginner",
            "questionCount": 5,
            "correctSentences": 3,
            "percent": 60.0
          },
          {
            "id": "2B0C97D3-2F5A-4E8B-9C6D-0A1B2C3D4E5F",
            "date": 761500000.0,
            "level": "all",
            "questionCount": 10,
            "correctSentences": 10,
            "percent": 100.0
          }
        ]
        """
        try legacyJSON.data(using: .utf8)!.write(to: fileURL)

        let loaded = PracticeTestHistoryStore(fileURL: fileURL).load()

        #expect(loaded.count == 2)
        #expect(loaded[0].level == "beginner") // date lớn hơn → đứng đầu
        #expect(loaded[0].questionCount == 5)
        #expect(loaded[0].correctSentences == 3)
        #expect(loaded[0].percent == 60.0)
        #expect(loaded[0].details == nil)
        #expect(loaded[1].percent == 100.0)
    }

    /// Ghi thêm kết quả mới lên file format cũ không phá các bản ghi cũ.
    @Test func save_ontoLegacyFile_preservesOldEntries() throws {
        let fileURL = makeTempFileURL()
        let legacyJSON = """
        [
          {
            "id": "1B0C97D3-2F5A-4E8B-9C6D-0A1B2C3D4E5F",
            "date": 700000000.0,
            "level": "all",
            "questionCount": 5,
            "correctSentences": 2,
            "percent": 40.0
          }
        ]
        """
        try legacyJSON.data(using: .utf8)!.write(to: fileURL)

        let store = PracticeTestHistoryStore(fileURL: fileURL)
        store.save(makeResult())

        let loaded = store.load()
        #expect(loaded.count == 2)
        #expect(loaded[1].percent == 40.0)
        #expect(loaded[1].details == nil)
    }
}
