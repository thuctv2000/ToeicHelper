import Foundation
import Combine

/// Lưu trữ kết quả shadowing của một bài nghe (local-first), persist JSON riêng theo lessonID.
/// Không phải singleton — mỗi bài nghe dùng một instance riêng (init(lessonID:)).
@MainActor
final class ShadowingResultsStore: ObservableObject {
    @Published private(set) var record: ShadowingLessonRecord

    private let store: JSONFileStore<ShadowingLessonRecord>
    let lessonID: String

    /// Init dùng chung: cho phép inject `fileURL` tuỳ biến (test trỏ vào temp dir).
    init(lessonID: String, fileURL: URL) {
        self.lessonID = lessonID
        self.store = JSONFileStore(fileURL: fileURL)
        record = store.load() ?? ShadowingLessonRecord(lessonID: lessonID, results: [:], updatedAt: .now)
    }

    /// Convenience giữ hành vi cũ: file "shadowing-<sanitized>.json" trong Application Support/Listening.
    convenience init(lessonID: String) {
        let fileURL = JSONFileStore<ShadowingLessonRecord>.applicationSupportURL(
            subdirectory: "Listening",
            fileName: "shadowing-\(Self.sanitize(lessonID)).json"
        )
        self.init(lessonID: lessonID, fileURL: fileURL)
    }

    // MARK: - API công khai

    /// Thêm/cập nhật kết quả cho một câu: giữ lại điểm cao hơn giữa kết quả cũ và mới,
    /// và tăng attemptCount.
    ///
    /// `recordingFileName` đi liền với assessment được giữ — không ghi đè bằng file mới nhất,
    /// nếu không màn xem lại sẽ hiện điểm của lần đọc này nhưng phát bản ghi của lần đọc khác.
    func upsert(_ result: ShadowingSentenceResult) {
        if let existing = record.results[result.position] {
            var merged = existing.assessment.score >= result.assessment.score ? existing : result
            merged.attemptCount = existing.attemptCount + 1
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
        try? store.save(record)
    }

    private static func sanitize(_ lessonID: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return lessonID.unicodeScalars.map { allowed.contains($0) ? String($0) : "_" }.joined()
    }
}
