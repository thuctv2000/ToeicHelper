import Foundation
#if canImport(FirebaseAuth)
import FirebaseAuth
#endif

/// Bản ghi tiến độ một bài học lấy từ GET /me/progress, dùng để merge vào ProgressStore.
struct RemoteLessonProgressPublic {
    var lessonID: String
    var completedSentences: Int
    var totalSentences: Int
    var score: Double
    var updatedAt: String
}

enum ListeningAPIError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "URL không hợp lệ"
        case .invalidResponse: return "Phản hồi không hợp lệ từ máy chủ"
        case .http(let code): return "Máy chủ trả lỗi (mã \(code))"
        }
    }
}

/// Client gọi backend TOEIC Listening. Base URL đọc từ UserDefaults để có thể trỏ sang môi trường
/// khác khi cần (mặc định máy chủ local dùng khi phát triển).
///
/// Không còn singleton `.shared`: khởi tạo tại composition root (`AppDependencies`) và inject.
/// Token Firebase lấy qua closure `tokenProvider` để tách khỏi FirebaseAuth khi test.
final class ListeningAPIClient: ListeningCatalogProviding, ProgressReporting {
    private let session: URLSession
    private let decoder: JSONDecoder
    private let baseURLProvider: () -> URL
    private let tokenProvider: () async -> String?

    init(
        session: URLSession = .shared,
        baseURLProvider: @escaping () -> URL = { APIConfig.baseURL },
        tokenProvider: @escaping () async -> String? = ListeningAPIClient.firebaseIDTokenProvider
    ) {
        self.session = session
        self.decoder = JSONDecoder()
        self.baseURLProvider = baseURLProvider
        self.tokenProvider = tokenProvider
    }

    var baseURL: URL { baseURLProvider() }

    func fetchTopics() async throws -> [ListeningTopic] {
        try await get([ListeningTopic].self, path: "/api/v1/topics")
    }

    func fetchLessons(
        topic: String? = nil,
        level: ListeningLevel? = nil,
        page: Int = 1,
        pageSize: Int = 20
    ) async throws -> ListeningLessonPage {
        var query: [URLQueryItem] = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "page_size", value: String(pageSize))
        ]
        if let topic { query.append(URLQueryItem(name: "topic", value: topic)) }
        if let level { query.append(URLQueryItem(name: "level", value: level.rawValue)) }
        return try await get(ListeningLessonPage.self, path: "/api/v1/lessons", query: query)
    }

    func fetchLessonDetail(id: String) async throws -> ListeningLessonDetail {
        let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        return try await get(ListeningLessonDetail.self, path: "/api/v1/lessons/\(encoded)")
    }

    // MARK: - Progress / activity / stats (ghi "fire and forget" — caller nuốt lỗi)

    private struct PutProgressPayload: Encodable {
        var completedSentences: Int
        var totalSentences: Int
        // Backend/DB lưu score dạng INTEGER (phần trăm làm tròn) — phải gửi Int, nếu gửi
        // số thực (85.5) server decode `*int` thất bại và trả 400, tiến độ không đồng bộ.
        var score: Int

        enum CodingKeys: String, CodingKey {
            case completedSentences = "completed_sentences"
            case totalSentences = "total_sentences"
            case score
        }
    }

    private struct PostActivityPayload: Encodable {
        var date: String
        var sentencesCompleted: Int
        var secondsListened: Int

        enum CodingKeys: String, CodingKey {
            case date
            case sentencesCompleted = "sentences_completed"
            case secondsListened = "seconds_listened"
        }
    }

    private struct RemoteLessonProgress: Decodable {
        var lessonID: String
        var completedSentences: Int
        var totalSentences: Int
        var score: Double
        var updatedAt: String

        enum CodingKeys: String, CodingKey {
            case lessonID = "lesson_id"
            case completedSentences = "completed_sentences"
            case totalSentences = "total_sentences"
            case score
            case updatedAt = "updated_at"
        }
    }

    func putProgress(lessonID: String, completedSentences: Int, totalSentences: Int, score: Double) async throws {
        let body = PutProgressPayload(completedSentences: completedSentences, totalSentences: totalSentences, score: Int(score.rounded()))
        let encoded = lessonID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? lessonID
        try await putNoContent(path: "/api/v1/me/progress/\(encoded)", body: body)
    }

    func postActivity(date: String, sentencesCompleted: Int, secondsListened: Int) async throws {
        let body = PostActivityPayload(date: date, sentencesCompleted: sentencesCompleted, secondsListened: secondsListened)
        try await postNoContent(path: "/api/v1/me/activity", body: body)
    }

    func fetchMyProgress() async throws -> [RemoteLessonProgressPublic] {
        let raw = try await get([RemoteLessonProgress].self, path: "/api/v1/me/progress")
        return raw.map {
            RemoteLessonProgressPublic(
                lessonID: $0.lessonID,
                completedSentences: $0.completedSentences,
                totalSentences: $0.totalSentences,
                score: $0.score,
                updatedAt: $0.updatedAt
            )
        }
    }

    /// Xoá toàn bộ dữ liệu người dùng phía backend (progress, devices, notifications, activity).
    /// Không xoá tài khoản Firebase — caller cần tự gọi `Auth.auth().currentUser?.delete()`.
    func deleteAccount() async throws {
        guard let url = URLComponents(url: baseURL.appendingPathComponent("/api/v1/me"), resolvingAgainstBaseURL: false)?.url else {
            throw ListeningAPIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        if let token = await currentIDToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ListeningAPIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw ListeningAPIError.http(http.statusCode) }
    }

    func fetchStats() async throws -> ListeningStats {
        let today = Self.localDayKey(for: Date())
        return try await get(
            ListeningStats.self,
            path: "/api/v1/me/stats",
            query: [URLQueryItem(name: "today", value: today)]
        )
    }

    /// Formats `date` as "yyyy-MM-dd" in the device's current calendar/timezone. The
    /// server computes "today" in UTC by default, which can be off by a day for clients
    /// far from UTC (e.g. UTC+7 in the evening); passing this along lets the server align
    /// streaks and the last-7-days window to the client's local calendar day.
    private static func localDayKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = .current
        formatter.calendar = Calendar.current
        return formatter.string(from: date)
    }

    // MARK: - Helper

    private func get<T: Decodable>(_ type: T.Type, path: String, query: [URLQueryItem] = []) async throws -> T {
        guard var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw ListeningAPIError.invalidURL
        }
        if !query.isEmpty {
            components.queryItems = query
        }
        guard let url = components.url else { throw ListeningAPIError.invalidURL }

        var request = URLRequest(url: url)
        if let token = await currentIDToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ListeningAPIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw ListeningAPIError.http(http.statusCode) }

        return try decoder.decode(T.self, from: data)
    }

    private func putNoContent<T: Encodable>(path: String, body: T) async throws {
        try await sendNoContent(method: "PUT", path: path, body: body)
    }

    private func postNoContent<T: Encodable>(path: String, body: T) async throws {
        try await sendNoContent(method: "POST", path: path, body: body)
    }

    private func sendNoContent<T: Encodable>(method: String, path: String, body: T) async throws {
        guard let url = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)?.url else {
            throw ListeningAPIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = await currentIDToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(body)

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ListeningAPIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw ListeningAPIError.http(http.statusCode) }
    }

    /// Lấy token để đính kèm header Authorization qua closure đã inject.
    private func currentIDToken() async -> String? {
        await tokenProvider()
    }

    /// Closure mặc định: đọc Firebase ID token của người dùng hiện tại (nil nếu chưa đăng nhập/không có Firebase).
    static let firebaseIDTokenProvider: () async -> String? = {
        #if canImport(FirebaseAuth)
        guard let user = Auth.auth().currentUser else { return nil }
        return try? await user.getIDToken()
        #else
        return nil
        #endif
    }
}
