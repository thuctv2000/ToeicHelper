import Foundation

/// Điểm chấm cho một từ trong câu gốc khi luyện shadowing.
struct PronunciationWordScore: Codable, Equatable {
    let word: String          // từ trong câu gốc
    let matched: Bool         // free tier: đúng/sai theo LCS
    let accuracy: Double?     // premium (Azure) mới có, 0–100; nil ở free tier
}

/// Kết quả chấm phát âm cho một câu shadowing (transcript nhận diện + điểm từng từ + điểm tổng).
struct PronunciationAssessment: Codable, Equatable {
    let transcript: String
    let wordScores: [PronunciationWordScore]
    let score: Double         // 0–1, tỉ lệ tổng
    let fluencyScore: Double? // premium mới có
}

/// Giao thức chấm điểm phát âm — cho phép thay free tier (LCS cục bộ) bằng dịch vụ premium (Azure) sau này.
protocol PronunciationScoring {
    func assess(recordingURL: URL, transcript: String, referenceText: String) async throws -> PronunciationAssessment
}

/// Free tier: chỉ so khớp transcript (do Speech framework nhận diện) với câu gốc bằng LCS,
/// không cần đọc/phân tích file audio.
struct LocalMatchScorer: PronunciationScoring {
    func assess(recordingURL: URL, transcript: String, referenceText: String) async throws -> PronunciationAssessment {
        let (results, _, correctCount, totalCount) = DictationScorer.scoreWithUserSide(
            userInput: transcript,
            expected: referenceText
        )

        let wordScores = results.map { result -> PronunciationWordScore in
            switch result {
            case .correct(let word):
                return PronunciationWordScore(word: word, matched: true, accuracy: nil)
            case .wrong(let word):
                return PronunciationWordScore(word: word, matched: false, accuracy: nil)
            }
        }

        let score = totalCount > 0 ? Double(correctCount) / Double(totalCount) : 0

        return PronunciationAssessment(
            transcript: transcript,
            wordScores: wordScores,
            score: score,
            fluencyScore: nil
        )
    }
}
