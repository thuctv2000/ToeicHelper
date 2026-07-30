import Foundation

/// Chấm phát âm premium: convert bản ghi sang WAV rồi gửi lên backend proxy, backend gọi
/// Azure Speech Pronunciation Assessment (key nằm ở backend, client không bao giờ thấy).
/// Bất kỳ lỗi nào (mạng, HTTP, decode, convert audio) đều được nuốt và rơi về `fallback`
/// (mặc định `LocalMatchScorer`) — người dùng luôn nhận được kết quả, kể cả khi backend
/// chưa tồn tại hoặc đang lỗi.
///
/// Sống ở tầng Data (không phải Domain) vì đây là API client: giữ `URLSession`, đọc
/// `APIConfig.baseURL`. Protocol `PronunciationScoring` mới là phần thuộc Domain.
struct AzurePronunciationScorer: PronunciationScoring {
    var fallback: PronunciationScoring = LocalMatchScorer()
    private let session: URLSession
    private let requestTimeout: TimeInterval = 15
    /// Token Firebase lấy qua closure để tách khỏi FirebaseAuth khi test — cùng cách
    /// `ListeningAPIClient` đang dùng, thay vì gọi thẳng `Auth.auth()`.
    private let tokenProvider: () async -> String?

    init(
        fallback: PronunciationScoring = LocalMatchScorer(),
        session: URLSession = .shared,
        tokenProvider: @escaping () async -> String? = ListeningAPIClient.firebaseIDTokenProvider
    ) {
        self.fallback = fallback
        self.session = session
        self.tokenProvider = tokenProvider
    }

    private var baseURL: URL { APIConfig.baseURL }

    func assess(recordingURL: URL, transcript: String, referenceText: String) async throws -> PronunciationAssessment {
        do {
            return try await assessRemote(recordingURL: recordingURL, transcript: transcript, referenceText: referenceText)
        } catch {
            print("[AzurePronunciationScorer] remote assess failed, falling back to local: \(error)")
            return try await fallback.assess(recordingURL: recordingURL, transcript: transcript, referenceText: referenceText)
        }
    }

    private func assessRemote(recordingURL: URL, transcript: String, referenceText: String) async throws -> PronunciationAssessment {
        let wavURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: wavURL) }
        try AudioWAVConverter.convertToWAV(sourceURL: recordingURL, destinationURL: wavURL)
        let wavData = try Data(contentsOf: wavURL)

        guard let url = URLComponents(
            url: baseURL.appendingPathComponent("/api/v1/me/pronunciation/assess"),
            resolvingAgainstBaseURL: false
        )?.url else {
            throw AzurePronunciationScorerError.invalidURL
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = requestTimeout
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if let token = await tokenProvider() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = Self.multipartBody(
            boundary: boundary,
            audioData: wavData,
            audioFilename: "recording.wav",
            referenceText: referenceText
        )

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AzurePronunciationScorerError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw AzurePronunciationScorerError.http(http.statusCode)
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let decoded = try decoder.decode(AzurePronunciationResponse.self, from: data)

        let wordScores = decoded.words.map { word -> PronunciationWordScore in
            let matched = word.errorType == "None" && word.accuracy >= 60
            return PronunciationWordScore(word: word.word, matched: matched, accuracy: word.accuracy)
        }

        return PronunciationAssessment(
            transcript: decoded.transcript,
            wordScores: wordScores,
            score: decoded.score / 100,
            fluencyScore: decoded.fluencyScore
        )
    }

    private static func multipartBody(boundary: String, audioData: Data, audioFilename: String, referenceText: String) -> Data {
        var body = Data()
        let lineBreak = "\r\n"

        func appendString(_ string: String) {
            if let data = string.data(using: .utf8) {
                body.append(data)
            }
        }

        appendString("--\(boundary)\(lineBreak)")
        appendString("Content-Disposition: form-data; name=\"reference_text\"\(lineBreak)\(lineBreak)")
        appendString(referenceText)
        appendString(lineBreak)

        appendString("--\(boundary)\(lineBreak)")
        appendString("Content-Disposition: form-data; name=\"audio\"; filename=\"\(audioFilename)\"\(lineBreak)")
        appendString("Content-Type: audio/wav\(lineBreak)\(lineBreak)")
        body.append(audioData)
        appendString(lineBreak)

        appendString("--\(boundary)--\(lineBreak)")
        return body
    }
}

enum AzurePronunciationScorerError: Error, LocalizedError {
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

/// Payload JSON trả về từ backend proxy (snake_case), khớp với contract trong docs/pronunciation-api-contract.md.
private struct AzurePronunciationResponse: Decodable {
    let transcript: String
    let score: Double
    let fluencyScore: Double?
    let words: [AzureWordScore]
}

private struct AzureWordScore: Decodable {
    let word: String
    let accuracy: Double
    let errorType: String
}
