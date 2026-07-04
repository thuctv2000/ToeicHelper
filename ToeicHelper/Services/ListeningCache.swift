import Foundation
import CryptoKit

/// Cache "local-first" cho tính năng Listening: lưu JSON đã tải xuống Application Support
/// để app dùng được ngay cả khi mất mạng, đồng thời tải mới ngầm để cập nhật.
final class ListeningCache {
    static let shared = ListeningCache()

    private let fileManager = FileManager.default
    private let directory: URL

    private init() {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        directory = appSupport.appendingPathComponent("Listening", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    // MARK: - Generic JSON cache

    func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        let url = fileURL(for: key)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    func save<T: Encodable>(_ value: T, key: String) {
        let url = fileURL(for: key)
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func fileURL(for key: String) -> URL {
        let safeKey = key.replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "?", with: "_")
            .replacingOccurrences(of: "&", with: "_")
        return directory.appendingPathComponent("\(safeKey).json")
    }

    // MARK: - Cache keys

    static let topicsKey = "topics"

    static func lessonsKey(topic: String?, level: ListeningLevel?, page: Int, pageSize: Int) -> String {
        "lessons_t-\(topic ?? "all")_l-\(level?.rawValue ?? "all")_p-\(page)_s-\(pageSize)"
    }

    static func lessonDetailKey(id: Int) -> String {
        "lesson_detail_\(id)"
    }

    // MARK: - Quản lý dung lượng (dùng cho màn hình Cài đặt chung)

    /// Tổng dung lượng (bytes) của thư mục cache JSON.
    func totalSize() -> Int64 {
        Self.directorySize(at: directory, fileManager: fileManager)
    }

    /// Xoá toàn bộ file JSON đã cache.
    func clear() {
        guard let contents = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return }
        for url in contents {
            try? fileManager.removeItem(at: url)
        }
    }

    static func directorySize(at url: URL, fileManager: FileManager = .default) -> Int64 {
        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey])
            total += Int64(values?.fileSize ?? 0)
        }
        return total
    }
}

/// Cache file đơn giản cho audio đã tải, dùng key là hash của URL để tránh tải lại nhiều lần.
/// Best-effort: nếu tải lỗi, view chỉ cần phát trực tiếp URL gốc qua AVPlayer.
final class ListeningAudioCache {
    static let shared = ListeningAudioCache()

    private let fileManager = FileManager.default
    private let directory: URL

    private init() {
        let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        directory = caches.appendingPathComponent("ListeningAudio", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// Trả về URL local nếu đã cache; nếu không, tải về nền rồi trả lại URL local cho lần sau.
    func localURL(for remoteURL: URL) -> URL? {
        let local = cacheFileURL(for: remoteURL)
        return fileManager.fileExists(atPath: local.path) ? local : nil
    }

    func cacheFileURL(for remoteURL: URL) -> URL {
        let hash = SHA256.hash(data: Data(remoteURL.absoluteString.utf8))
        let hex = hash.compactMap { String(format: "%02x", $0) }.joined()
        let ext = remoteURL.pathExtension.isEmpty ? "mp3" : remoteURL.pathExtension
        return directory.appendingPathComponent("\(hex).\(ext)")
    }

    /// Tải file về cache nếu chưa có. Best-effort — lỗi bị nuốt, caller vẫn phát qua network được.
    func prefetch(_ remoteURL: URL) {
        let destination = cacheFileURL(for: remoteURL)
        guard !fileManager.fileExists(atPath: destination.path) else { return }
        let task = URLSession.shared.downloadTask(with: remoteURL) { [weak self] tempURL, _, _ in
            guard let self, let tempURL else { return }
            try? self.fileManager.moveItem(at: tempURL, to: destination)
        }
        task.resume()
    }

    // MARK: - Quản lý dung lượng (dùng cho màn hình Cài đặt chung)

    /// Tổng dung lượng (bytes) của thư mục cache audio.
    func totalSize() -> Int64 {
        ListeningCache.directorySize(at: directory, fileManager: fileManager)
    }

    /// Xoá toàn bộ file audio đã cache.
    func clear() {
        guard let contents = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return }
        for url in contents {
            try? fileManager.removeItem(at: url)
        }
    }
}
