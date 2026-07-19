import Foundation

/// Cấu hình base URL cho backend TOEIC Listening.
///
/// - Mặc định theo build config: **DEBUG → localhost** (dev test máy), **RELEASE → server production**.
/// - Có thể override runtime bằng `UserDefaults["listeningAPIBaseURL"]` (tiện trỏ sang môi trường khác
///   khi phát triển) — nếu key này có giá trị thì nó thắng mặc định.
enum APIConfig {
    static let baseURLDefaultsKey = "listeningAPIBaseURL"

    #if DEBUG
    static let defaultBaseURLString = "http://localhost:8080"
    #else
    static let defaultBaseURLString = "https://toeic-api.zipmaster.cc"
    #endif

    /// URL cuối cùng dùng cho mọi request: ưu tiên giá trị lưu trong UserDefaults, fallback về mặc định.
    static var baseURL: URL {
        let stored = UserDefaults.standard.string(forKey: baseURLDefaultsKey)
        let raw = (stored?.isEmpty == false ? stored! : defaultBaseURLString)
        return URL(string: raw) ?? URL(string: defaultBaseURLString)!
    }
}
