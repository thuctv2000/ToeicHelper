import Foundation
import Combine

/// Lưu trữ kết quả shadowing của một bài nghe (local-first), persist JSON riêng theo lessonID.
/// Không phải singleton — mỗi bài nghe dùng một instance riêng (init(lessonID:)).
@MainActor
final class ShadowingResultsStore: ObservableObject {
    @Published private(set) var record: ShadowingLessonRecord

    private let fileManager = FileManager.default
    private let fileURL: URL
    let lessonID: String

    init(lessonID: String) {
        self.lessonID = lessonID
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = appSupport.appendingPathComponent("Listening", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let sanitized = Self.sanitize(lessonID)
        fileURL = directory.appendingPathComponent("shadowing-\(sanitized).json")

        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(ShadowingLessonRecord.self, from: data) {
            record = decoded
        } else {
            record = ShadowingLessonRecord(lessonID: lessonID, results: [:], updatedAt: .now)
        }
    }

    // MARK: - API công khai

    /// Thêm/cập nhật kết quả cho một câu: giữ lại điểm cao hơn giữa kết quả cũ và mới,
    /// nhưng luôn tăng attemptCount và cập nhật recordingFileName mới nhất.
    func upsert(_ result: ShadowingSentenceResult) {
        if let existing = record.results[result.position] {
            var merged = existing.assessment.score >= result.assessment.score ? existing : result
            merged.attemptCount = existing.attemptCount + 1
            merged.recordingFileName = result.recordingFileName
            merged.updatedAt = .now
            record.results[result.position] = merged
        } else {
            var new = result
            new.attemptCount = 1
            new.updatedAt = .now
            record.results[result.position] = new
        }
        record.updatedAt = .now
        persist()
    }

    func result(for position: Int) -> ShadowingSentenceResult? {
        record.results[position]
    }

    var averageScore: Double? {
        guard !record.results.isEmpty else { return nil }
        let total = record.results.values.reduce(0.0) { $0 + $1.assessment.score }
        return total / Double(record.results.count)
    }

    /// Vị trí các câu có điểm dưới ngưỡng — dùng để "luyện lại câu yếu".
    func weakPositions(threshold: Double = 0.6) -> [Int] {
        record.results.values
            .filter { $0.assessment.score < threshold }
            .map { $0.position }
            .sorted()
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
