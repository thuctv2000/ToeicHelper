import Foundation
import CryptoKit

/// Cache "local-first" cho tính năng Listening: lưu JSON đã tải xuống Application Support
/// để app dùng được ngay cả khi mất mạng, đồng thời tải mới ngầm để cập nhật.
///
/// Không còn singleton: khởi tạo tại `AppDependencies` và inject. Toàn bộ state nằm trên đĩa
/// nên nhiều instance trỏ cùng thư mục vẫn nhất quán. `directory` inject được cho test.
final class ListeningCache {
    private let fileManager = FileManager.default
    private let directory: URL
    private let audioCache: ListeningAudioCache

    init(directory: URL? = nil, audioCache: ListeningAudioCache) {
        if let directory {
            self.directory = directory
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            self.directory = appSupport.appendingPathComponent("Listening", isDirectory: true)
        }
        self.audioCache = audioCache
        try? fileManager.createDirectory(at: self.directory, withIntermediateDirectories: true)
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

    static func lessonDetailKey(id: String) -> String {
        "lesson_detail_\(id)"
    }

    // MARK: - Seed bài mẫu offline (chạy đúng một lần khi cài mới)

    private static let seedFlagKey = "didSeedSampleLessonsV1"

    /// Nạp sẵn vài bài mẫu (JSON danh sách/chi tiết + audio) từ bundle vào cache khi cài mới,
    /// để lần đầu mở app lúc chưa có mạng vẫn duyệt và học được thay vì thấy màn lỗi.
    /// Chạy đúng một lần (cờ UserDefaults); sau đó luồng local-first tự phục vụ và mỗi lần
    /// refresh mạng sẽ ghi đè JSON như bình thường. Không đè lên cache đã có sẵn.
    func seedFromBundleIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: Self.seedFlagKey) else { return }
        defer { UserDefaults.standard.set(true, forKey: Self.seedFlagKey) }

        // Tên resource trong bundle -> key cache tương ứng.
        let jsonSeeds: [(resource: String, key: String)] = [
            ("topics", Self.topicsKey),
            ("lessons-office-all-p1", Self.lessonsKey(topic: "office", level: nil, page: 1, pageSize: 20)),
            ("lessons-office-beginner-p1", Self.lessonsKey(topic: "office", level: .beginner, page: 1, pageSize: 20)),
            ("lessons-restaurant-all-p1", Self.lessonsKey(topic: "restaurant", level: nil, page: 1, pageSize: 20)),
            ("lessons-restaurant-advanced-p1", Self.lessonsKey(topic: "restaurant", level: .advanced, page: 1, pageSize: 20)),
            ("lessons-travel-all-p1", Self.lessonsKey(topic: "travel", level: nil, page: 1, pageSize: 20)),
            ("lessons-travel-intermediate-p1", Self.lessonsKey(topic: "travel", level: .intermediate, page: 1, pageSize: 20)),
            ("detail-office-002", Self.lessonDetailKey(id: "lesson-office-002")),
            ("detail-restaurant-003", Self.lessonDetailKey(id: "lesson-restaurant-003")),
            ("detail-travel-015", Self.lessonDetailKey(id: "lesson-travel-015"))
        ]
        for seed in jsonSeeds {
            guard let src = Bundle.main.url(forResource: seed.resource, withExtension: "json"),
                  let data = try? Data(contentsOf: src) else { continue }
            let dest = fileURL(for: seed.key)
            guard !fileManager.fileExists(atPath: dest.path) else { continue }
            try? data.write(to: dest, options: .atomic)
        }

        // Audio: lấy URL remote từ các file chi tiết rồi copy mp3 bundle vào audio cache theo hash URL.
        audioCache.seedFromBundle(
            detailResources: ["detail-office-002", "detail-restaurant-003", "detail-travel-015"]
        )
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
///
/// Không còn singleton: state nằm hoàn toàn trên đĩa (thư mục Caches/ListeningAudio) nên
/// nhiều instance trỏ cùng thư mục vẫn nhất quán; instance chung giữ ở `AppDependencies`.
final class ListeningAudioCache {
    private let fileManager = FileManager.default
    private let directory: URL

    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            self.directory = caches.appendingPathComponent("ListeningAudio", isDirectory: true)
        }
        try? fileManager.createDirectory(at: self.directory, withIntermediateDirectories: true)
    }

    /// Trần dung lượng cache audio; vượt thì dọn bớt file cũ nhất (LRU).
    private static let maxBytes: Int64 = 500 * 1024 * 1024
    /// Tên file của các bài mẫu seed sẵn — không xoá khi dọn LRU (offline không tải lại được).
    private static let protectedNamesKey = "sampleAudioFileNames"

    /// Trả về URL local nếu đã cache; nếu không, tải về nền rồi trả lại URL local cho lần sau.
    func localURL(for remoteURL: URL) -> URL? {
        let local = cacheFileURL(for: remoteURL)
        guard fileManager.fileExists(atPath: local.path) else { return nil }
        // Đánh dấu "vừa dùng" để LRU giữ lại file đang nghe.
        try? fileManager.setAttributes([.modificationDate: Date()], ofItemAtPath: local.path)
        return local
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
            self.enforceBudgetIfNeeded()
        }
        task.resume()
    }

    // MARK: - Seed audio bài mẫu từ bundle

    /// Copy các mp3 đóng gói sẵn vào cache theo đúng key (hash URL remote) mà player sẽ tra.
    /// URL remote lấy từ các file chi tiết bundle (`full_audio_url` + `audio_url` từng câu);
    /// tên file bundle suy ra từ 2 thành phần cuối của URL: `{lesson-id}_{full|sNN}.mp3`.
    func seedFromBundle(detailResources: [String]) {
        var protectedNames: [String] = []
        for res in detailResources {
            guard let url = Bundle.main.url(forResource: res, withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }

            var remotes: [String] = []
            if let full = obj["full_audio_url"] as? String { remotes.append(full) }
            if let sentences = obj["sentences"] as? [[String: Any]] {
                remotes.append(contentsOf: sentences.compactMap { $0["audio_url"] as? String })
            }

            for remote in remotes {
                guard let remoteURL = URL(string: remote) else { continue }
                let dest = cacheFileURL(for: remoteURL)
                protectedNames.append(dest.lastPathComponent)
                guard !fileManager.fileExists(atPath: dest.path) else { continue }

                let comps = remoteURL.pathComponents
                guard comps.count >= 2 else { continue }
                let lessonSeg = comps[comps.count - 2]                              // "lesson-office-002"
                let fileSeg = remoteURL.deletingPathExtension().lastPathComponent   // "full" / "s01"
                let bundleName = "\(lessonSeg)_\(fileSeg)"                          // "lesson-office-002_full"
                guard let bundleURL = Bundle.main.url(forResource: bundleName, withExtension: "mp3") else { continue }
                try? fileManager.copyItem(at: bundleURL, to: dest)
            }
        }
        UserDefaults.standard.set(protectedNames, forKey: Self.protectedNamesKey)
    }

    // MARK: - Giới hạn dung lượng (LRU)

    /// Nếu tổng dung lượng vượt trần, xoá dần các file cũ nhất (theo ngày sửa đổi = lần dùng gần nhất)
    /// cho tới khi dưới ngưỡng; bỏ qua các file bài mẫu seed sẵn.
    private func enforceBudgetIfNeeded() {
        let protected = Set(UserDefaults.standard.stringArray(forKey: Self.protectedNamesKey) ?? [])
        guard let items = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        var entries: [(url: URL, size: Int64, date: Date)] = []
        var total: Int64 = 0
        for url in items {
            let v = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let size = Int64(v?.fileSize ?? 0)
            total += size
            entries.append((url, size, v?.contentModificationDate ?? .distantPast))
        }
        guard total > Self.maxBytes else { return }

        for entry in entries.sorted(by: { $0.date < $1.date }) {
            if total <= Self.maxBytes { break }
            guard !protected.contains(entry.url.lastPathComponent) else { continue }
            try? fileManager.removeItem(at: entry.url)
            total -= entry.size
        }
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
