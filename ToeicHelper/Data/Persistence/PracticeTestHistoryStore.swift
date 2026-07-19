import Foundation

/// Lưu lịch sử các lượt kiểm tra ngẫu nhiên tại Application Support/Listening/tests.json.
/// Ruột đọc/ghi dùng chung `JSONFileStore`; giữ nguyên tên file + schema JSON cũ.
/// Không phải singleton — inject qua `AppDependencies`; init(fileURL:) cho test trỏ temp dir.
final class PracticeTestHistoryStore {
    private let store: JSONFileStore<[PracticeTestResult]>

    /// Init dùng chung: cho phép inject `fileURL` tuỳ biến (test trỏ vào temp dir).
    init(fileURL: URL) {
        self.store = JSONFileStore(fileURL: fileURL)
    }

    /// Convenience giữ hành vi cũ: file "tests.json" trong Application Support/Listening.
    convenience init() {
        let fileURL = JSONFileStore<[PracticeTestResult]>.applicationSupportURL(
            subdirectory: "Listening",
            fileName: "tests.json"
        )
        self.init(fileURL: fileURL)
    }

    func load() -> [PracticeTestResult] {
        (store.load() ?? []).sorted { $0.date > $1.date }
    }

    func save(_ result: PracticeTestResult) {
        var all = load()
        all.insert(result, at: 0)
        all = Array(all.prefix(50))
        try? store.save(all)
    }
}
