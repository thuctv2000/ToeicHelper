import Foundation

struct TranslationResponse: Decodable {
    let responseData: ResponseData

    struct ResponseData: Decodable {
        let translatedText: String
    }
}

struct DictionaryEntry: Decodable {
    let phonetic: String?
    let phonetics: [Phonetic]?

    struct Phonetic: Decodable {
        let text: String?
        let audio: String?
    }
}

actor TranslationService: TranslationProviding {
    /// Còn `.shared` tạm cho các call-site tầng từ vựng (AddVocabularyView...) thuộc Đợt 4;
    /// tầng Listening (Đợt 5) đã inject qua `TranslationProviding`. Xoá hẳn khi Đợt 4 gỡ nốt.
    static let shared = TranslationService()

    func translate(word: String) async throws -> String {
        let encoded = word.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? word
        let urlString = "https://api.mymemory.translated.net/get?q=\(encoded)&langpair=en|vi"
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try JSONDecoder().decode(TranslationResponse.self, from: data)
        return response.responseData.translatedText
    }

    func fetchPhonetic(word: String) async throws -> String {
        let encoded = word.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? word
        let urlString = "https://api.dictionaryapi.dev/api/v2/entries/en/\(encoded)"
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }
        let (data, _) = try await URLSession.shared.data(from: url)
        let entries = try JSONDecoder().decode([DictionaryEntry].self, from: data)
        if let phonetic = entries.first?.phonetic, !phonetic.isEmpty {
            return phonetic
        }
        if let phonetic = entries.first?.phonetics?.first(where: { $0.text != nil && !$0.text!.isEmpty })?.text {
            return phonetic
        }
        return ""
    }
}
