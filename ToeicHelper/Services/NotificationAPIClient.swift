import Foundation
#if canImport(FirebaseAuth)
import FirebaseAuth
#endif

enum NotificationAPIError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case serviceUnavailable
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "URL không hợp lệ"
        case .invalidResponse: return "Phản hồi không hợp lệ từ máy chủ"
        case .serviceUnavailable: return "Đăng nhập Firebase để đồng bộ thông báo"
        case .http(let code): return "Máy chủ trả lỗi (mã \(code))"
        }
    }
}

/// Client gọi các API thông báo (device token, inbox) trên backend TOEIC.
/// Theo cùng cách dùng base URL + Bearer ID token như `ListeningAPIClient`.
final class NotificationAPIClient {
    static let shared = NotificationAPIClient()

    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    private init(session: URLSession = .shared) {
        self.session = session
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
    }

    var baseURL: URL {
        let stored = UserDefaults.standard.string(forKey: "listeningAPIBaseURL")
        let raw = (stored?.isEmpty == false ? stored! : "http://localhost:8080")
        return URL(string: raw) ?? URL(string: "http://localhost:8080")!
    }

    // MARK: - Devices

    func registerDevice(fcmToken: String) async throws {
        struct Body: Encodable {
            let fcm_token: String
            let platform: String
        }
        try await send(
            Body(fcm_token: fcmToken, platform: "ios"),
            method: "POST",
            path: "/api/v1/me/devices"
        )
    }

    func unregisterDevice(fcmToken: String) async throws {
        let escapedToken = fcmToken.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? fcmToken
        try await sendNoBody(method: "DELETE", path: "/api/v1/me/devices/\(escapedToken)")
    }

    // MARK: - Notifications inbox

    func fetchNotifications(page: Int = 1, pageSize: Int = 20) async throws -> NotificationPage {
        let query = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "page_size", value: String(pageSize))
        ]
        return try await get(NotificationPage.self, path: "/api/v1/me/notifications", query: query)
    }

    func markRead(id: String) async throws {
        try await sendNoBody(method: "PUT", path: "/api/v1/me/notifications/\(id)/read")
    }

    func markAllRead() async throws {
        try await sendNoBody(method: "PUT", path: "/api/v1/me/notifications/read-all")
    }

    // MARK: - Helpers

    private func get<T: Decodable>(_ type: T.Type, path: String, query: [URLQueryItem] = []) async throws -> T {
        guard var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw NotificationAPIError.invalidURL
        }
        if !query.isEmpty {
            components.queryItems = query
        }
        guard let url = components.url else { throw NotificationAPIError.invalidURL }

        var request = URLRequest(url: url)
        if let token = await currentIDToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        try Self.validate(response)
        return try decoder.decode(T.self, from: data)
    }

    private func send<Body: Encodable>(_ body: Body, method: String, path: String) async throws {
        guard let url = URL(string: path, relativeTo: baseURL) else { throw NotificationAPIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)
        if let token = await currentIDToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let (_, response) = try await session.data(for: request)
        try Self.validate(response)
    }

    private func sendNoBody(method: String, path: String) async throws {
        guard let url = URL(string: path, relativeTo: baseURL) else { throw NotificationAPIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let token = await currentIDToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let (_, response) = try await session.data(for: request)
        try Self.validate(response)
    }

    private static func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw NotificationAPIError.invalidResponse }
        if http.statusCode == 503 { throw NotificationAPIError.serviceUnavailable }
        guard (200..<300).contains(http.statusCode) else { throw NotificationAPIError.http(http.statusCode) }
    }

    /// Lấy Firebase ID token của người dùng hiện tại (nếu có) để đính kèm header Authorization.
    private func currentIDToken() async -> String? {
        #if canImport(FirebaseAuth)
        guard let user = Auth.auth().currentUser else { return nil }
        return try? await user.getIDToken()
        #else
        return nil
        #endif
    }
}
