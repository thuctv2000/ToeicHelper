import Foundation

/// Lưu/đọc một giá trị `Codable` thành một file JSON trên đĩa (atomic write).
///
/// Trừu tượng dùng chung cho các store local-first (shadowing, dictation, notification inbox...):
/// giữ nguyên tên file + schema JSON cũ, chỉ gom phần đọc/ghi vào một chỗ để test được và
/// cho phép inject `fileURL` (test trỏ vào temp dir).
struct JSONFileStore<Value: Codable> {
    let fileURL: URL

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// Đọc giá trị đã lưu; trả `nil` nếu file chưa tồn tại hoặc giải mã lỗi.
    func load() -> Value? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    /// Ghi giá trị xuống file (atomic). Ném lỗi nếu mã hoá hoặc ghi thất bại.
    func save(_ value: Value) throws {
        let data = try JSONEncoder().encode(value)
        try data.write(to: fileURL, options: .atomic)
    }

    /// Tạo URL trong Application Support theo thư mục con + tên file, tự tạo thư mục nếu chưa có.
    /// Giữ đúng pattern cũ: Application Support/<subdirectory>/<fileName>.
    static func applicationSupportURL(subdirectory: String, fileName: String) -> URL {
        let fileManager = FileManager.default
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = appSupport.appendingPathComponent(subdirectory, isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(fileName)
    }
}
