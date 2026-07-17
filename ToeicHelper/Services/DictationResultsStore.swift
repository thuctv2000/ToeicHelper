import Foundation
import Combine

/// Kết quả chép chính tả đã lưu cho một câu trong bài nghe.
/// `correctCount/totalCount` giữ lần tốt nhất; `userInput` giữ lần gõ gần nhất.
struct DictationSentenceRecord: Codable, Equatable {
    var position: Int
    var userInput: String
    var correctCount: Int
    var totalCount: Int
    var revealed: Bool
    var attemptCount: Int
    var updatedAt: Date
}

/// Toàn bộ kết quả chép chính tả của một bài nghe, lưu thành 1 file JSON.
struct DictationLessonRecord: Codable {
    var lessonID: String
    var results: [Int: DictationSentenceRecord]  // key = position
    var updatedAt: Date
}

/// Lưu trữ kết quả chép chính tả của một bài nghe (local-first), persist JSON riêng theo lessonID.
/// Mirror `ShadowingResultsStore`: mỗi bài nghe dùng một instance riêng (init(lessonID:)).
@MainActor
final class DictationResultsStore: ObservableObject {
    @Published private(set) var record: DictationLessonRecord

    private let fileManager = FileManager.default
    private let fileURL: URL
    let lessonID: String

    init(lessonID: String) {
        self.lessonID = lessonID
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = appSupport.appendingPathComponent("Listening", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let sanitized = Self.sanitize(lessonID)
        fileURL = directory.appendingPathComponent("dictation-\(sanitized).json")

        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(DictationLessonRecord.self, from: data) {
            record = decoded
        } else {
            record = DictationLessonRecord(lessonID: lessonID, results: [:], updatedAt: .now)
        }
    }

    // MARK: - API công khai

    /// Thêm/cập nhật kết quả cho một câu: giữ điểm (correctCount) cao hơn giữa cũ và mới,
    /// nhưng luôn cập nhật `userInput` mới nhất, tăng `attemptCount`, và OR cờ `revealed`.
    func upsert(position: Int, userInput: String, correctCount: Int, totalCount: Int, revealed: Bool) {
        if let existing = record.results[position] {
            let keepNewScore = correctCount >= existing.correctCount
            let merged = DictationSentenceRecord(
                position: position,
                userInput: userInput,
                correctCount: keepNewScore ? correctCount : existing.correctCount,
                totalCount: keepNewScore ? totalCount : existing.totalCount,
                revealed: existing.revealed || revealed,
                attemptCount: existing.attemptCount + 1,
                updatedAt: .now
            )
            record.results[position] = merged
        } else {
            record.results[position] = DictationSentenceRecord(
                position: position,
                userInput: userInput,
                correctCount: correctCount,
                totalCount: totalCount,
                revealed: revealed,
                attemptCount: 1,
                updatedAt: .now
            )
        }
        record.updatedAt = .now
        persist()
    }

    func result(for position: Int) -> DictationSentenceRecord? {
        record.results[position]
    }

    /// Xoá kết quả một câu (dùng khi "làm lại câu sai" / "làm lại từ đầu").
    func clear(position: Int) {
        guard record.results[position] != nil else { return }
        record.results[position] = nil
        record.updatedAt = .now
        persist()
    }

    // MARK: - Persistence

    private func persist() {
        guard let data = try? JSONEncoder().encode(record) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static func sanitize(_ lessonID: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return lessonID.unicodeScalars.map { allowed.contains($0) ? String($0) : "_" }.joined()
    }
}
