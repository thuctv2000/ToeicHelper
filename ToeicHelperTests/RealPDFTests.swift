import Testing
import Foundation
@testable import ToeicHelper

// MARK: - Integration test with real TOEIC PDF from ETS

struct RealPDFTests {

    /// Test with real TOEIC sample PDF downloaded from ETS website
    /// PDF is at /tmp/toeic_sample.pdf (downloaded during test setup)
    @Test func realToeicPDF_extractsTextAndFindsVocabulary() async throws {
        let pdfURL = URL(fileURLWithPath: "/tmp/toeic_sample.pdf")

        guard FileManager.default.fileExists(atPath: pdfURL.path) else {
            // Skip test if PDF not downloaded
            print("⚠️ Skipping real PDF test - file not found at /tmp/toeic_sample.pdf")
            return
        }

        // Step 1: Extract text
        let extractedText = try await DocumentExtractor.extractText(from: pdfURL)
        print("📄 Extracted \(extractedText.count) characters from real TOEIC PDF")
        #expect(extractedText.count > 100, "Real PDF should have substantial text")

        // Step 2: Extract vocabulary
        let words = VocabularyDetector.extractWords(from: extractedText)
        print("📝 Found \(words.count) unique words")
        #expect(words.count > 20, "Should extract at least 20 unique words")

        // Step 3: Match TOEIC words
        let toeicMatches = VocabularyDetector.matchToeicWords(from: extractedText)
        print("🎯 Matched \(toeicMatches.count) TOEIC words:")
        for match in toeicMatches.prefix(20) {
            print("   - \(match.english) (\(match.category)): \(match.vietnamese)")
        }

        #expect(toeicMatches.count >= 5, "Real TOEIC PDF should match at least 5 TOEIC words, found \(toeicMatches.count)")

        // Step 4: Check category diversity
        let categories = Set(toeicMatches.map { $0.category })
        print("📂 Categories found: \(categories.sorted().joined(separator: ", "))")
        #expect(categories.count >= 2, "Should span at least 2 categories")

        // Step 5: Test filtering already-known words
        let knownWords: Set<String> = Set(toeicMatches.prefix(3).map { $0.english.lowercased() })
        let newWords = VocabularyDetector.matchNewToeicWords(from: extractedText, existingWords: knownWords)
        #expect(newWords.count == toeicMatches.count - knownWords.count,
                "After filtering \(knownWords.count) known words, should have \(toeicMatches.count - knownWords.count) new words")
    }

    /// Test that text extraction handles multi-page PDF correctly
    @Test func realToeicPDF_handlesMultiplePages() async throws {
        let pdfURL = URL(fileURLWithPath: "/tmp/toeic_sample.pdf")

        guard FileManager.default.fileExists(atPath: pdfURL.path) else {
            print("⚠️ Skipping real PDF test - file not found")
            return
        }

        let text = try await DocumentExtractor.extractText(from: pdfURL)

        // A real TOEIC sample should have content from multiple pages
        // It should contain diverse vocabulary from different sections
        let lines = text.components(separatedBy: .newlines).filter { !$0.isEmpty }
        print("📄 Text has \(lines.count) non-empty lines across pages")
        #expect(lines.count > 10, "Multi-page PDF should have many lines of text")
    }
}
