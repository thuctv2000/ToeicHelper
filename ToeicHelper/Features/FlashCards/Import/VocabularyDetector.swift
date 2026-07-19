import Foundation
import NaturalLanguage

struct VocabularyPair {
    let english: String
    let vietnamese: String
    let phonetic: String
}

enum VocabularyDetector {

    // MARK: - Common English stop words to filter out
    private static let stopWords: Set<String> = [
        "the", "a", "an", "is", "are", "was", "were", "be", "been", "being",
        "have", "has", "had", "do", "does", "did", "will", "would", "shall",
        "should", "may", "might", "must", "can", "could", "am", "it", "its",
        "i", "me", "my", "we", "our", "you", "your", "he", "him", "his",
        "she", "her", "they", "them", "their", "this", "that", "these", "those",
        "what", "which", "who", "whom", "where", "when", "why", "how",
        "all", "each", "every", "both", "few", "more", "most", "other",
        "some", "such", "no", "not", "only", "same", "so", "than", "too",
        "very", "just", "because", "as", "until", "while", "of", "at", "by",
        "for", "with", "about", "against", "between", "through", "during",
        "before", "after", "above", "below", "to", "from", "up", "down",
        "in", "out", "on", "off", "over", "under", "again", "further",
        "then", "once", "here", "there", "if", "or", "and", "but", "nor",
        "yet", "also", "any", "many", "much", "own", "into", "get", "got",
        "let", "say", "said", "like", "make", "made", "take", "took",
        "come", "came", "go", "went", "gone", "give", "gave", "given",
        "see", "saw", "seen", "know", "knew", "known", "think", "thought",
        "thing", "things", "even", "well", "back", "still", "way", "use",
        "used", "work", "need", "put", "keep", "call", "called"
    ]

    // MARK: - Extract unique words using NaturalLanguage framework

    /// Extracts unique content words from text using NLP tokenization and lemmatization
    static func extractWords(from text: String) -> [String] {
        guard !text.isEmpty else { return [] }

        let tagger = NLTagger(tagSchemes: [.lemma, .lexicalClass])
        tagger.string = text

        var uniqueWords = Set<String>()

        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .lemma,
            options: [.omitPunctuation, .omitWhitespace, .omitOther]
        ) { tag, range in
            // Get lemma (base form) or original word
            let lemma = tag?.rawValue.lowercased() ?? String(text[range]).lowercased()
            let original = String(text[range]).lowercased()

            // Use lemma if available, otherwise original
            let word = lemma.isEmpty ? original : lemma

            // Filter criteria:
            // 1. At least 3 characters
            // 2. Not a stop word
            // 3. Only contains letters (no numbers/symbols)
            // 4. Is a content word (check POS if possible)
            guard word.count >= 3,
                  !stopWords.contains(word),
                  word.allSatisfy({ $0.isLetter }) else {
                return true
            }

            uniqueWords.insert(word)
            return true
        }

        return Array(uniqueWords).sorted()
    }

    // MARK: - Match extracted words against TOEIC vocabulary

    /// Finds TOEIC words that appear in the given text
    static func matchToeicWords(from text: String) -> [ToeicWord] {
        guard !text.isEmpty else { return [] }

        let extractedWords = Set(extractWords(from: text))
        let textLower = text.lowercased()

        // Build a lookup dictionary from TOEIC data
        var toeicLookup: [String: ToeicWord] = [:]
        for word in ToeicVocabularyData.allWords {
            let key = word.english.lowercased()
            // Only keep first occurrence (avoid duplicates)
            if toeicLookup[key] == nil {
                toeicLookup[key] = word
            }
        }

        var matches: [ToeicWord] = []
        var matchedKeys = Set<String>()

        for toeicKey in toeicLookup.keys {
            guard !matchedKeys.contains(toeicKey) else { continue }

            // Check if the TOEIC word appears in extracted words (lemma match)
            // OR if it appears directly in the text (for compound words)
            if extractedWords.contains(toeicKey) || textLower.contains(toeicKey) {
                if let word = toeicLookup[toeicKey] {
                    matches.append(word)
                    matchedKeys.insert(toeicKey)
                }
            }
        }

        return matches.sorted { $0.english < $1.english }
    }

    // MARK: - Extract vocabulary pairs from PDF lines

    private static let posTags: Set<String> = [
        "n", "v", "adj", "adv", "prep", "conj", "pron", "det", "num", "interj"
    ]

    /// Returns true if the token is an English word (all ASCII letters, length >= 2).
    /// Also accepts compound forms like "according" or "network" with parenthetical tags stripped.
    private static func isEnglishWord(_ token: String) -> Bool {
        let cleaned = token
            .replacingOccurrences(of: #"\([^)]*\)"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        guard cleaned.count >= 2 else { return false }
        return cleaned.unicodeScalars.allSatisfy { $0.value < 128 } && cleaned.first?.isLetter == true
    }

    /// Returns true if the token looks like a phonetic string (IPA markers).
    private static func isPhonetic(_ token: String) -> Bool {
        token.hasPrefix("/") || token.hasPrefix("'") || token.hasPrefix("ˈ") ||
        token.hasPrefix("ˌ") || token.contains("ː") || token.contains("ə")
    }

    /// Returns true if the token contains at least one Vietnamese (non-ASCII) character.
    private static func hasVietnamese(_ token: String) -> Bool {
        token.unicodeScalars.contains { $0.value > 127 }
    }

    /// From lines extracted via PDFKit bounding boxes, detect rows that contain
    /// an English word and a Vietnamese meaning on the same line.
    /// Handles layouts with or without STT column, with or without phonetic/POS columns.
    static func extractVocabularyPairs(from lines: [[String]]) -> [VocabularyPair] {
        var results: [VocabularyPair] = []
        var seen = Set<String>()

        for tokens in lines {
            guard tokens.count >= 2 else { continue }

            var idx = 0

            // Skip leading number (optional STT column)
            if let first = tokens.first, Int(first) != nil {
                idx += 1
            }

            // Find first English word token
            guard idx < tokens.count, isEnglishWord(tokens[idx]) else { continue }

            let englishRaw = tokens[idx]
                .replacingOccurrences(of: #"\([^)]*\)"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            let english = englishRaw.lowercased()

            guard !seen.contains(english) else { continue }
            idx += 1

            // Skip optional POS tag(s)
            while idx < tokens.count && posTags.contains(tokens[idx].lowercased()) {
                idx += 1
            }

            // Collect phonetic (may span multiple tokens until closing /)
            var phonetic = ""
            if idx < tokens.count && isPhonetic(tokens[idx]) {
                phonetic = tokens[idx]
                idx += 1
                while idx < tokens.count && !phonetic.hasSuffix("/") && !hasVietnamese(tokens[idx]) {
                    phonetic += tokens[idx]
                    idx += 1
                }
            }

            // Remaining tokens = Vietnamese meaning
            guard idx < tokens.count else { continue }
            let vietnameseParts = tokens[idx...]
            let vietnamese = vietnameseParts.joined(separator: " ")

            // Must contain Vietnamese characters to be a real meaning
            guard hasVietnamese(vietnamese) else { continue }

            seen.insert(english)
            results.append(VocabularyPair(
                english: englishRaw,
                vietnamese: vietnamese,
                phonetic: phonetic
            ))
        }

        return results
    }

    // MARK: - Match with existing FlashCards filter

    /// Finds TOEIC words from text that are NOT already in user's flashcards
    static func matchNewToeicWords(from text: String, existingWords: Set<String>) -> [ToeicWord] {
        let matches = matchToeicWords(from: text)
        return matches.filter { !existingWords.contains($0.english.lowercased()) }
    }
}
