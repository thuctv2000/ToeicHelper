import Testing
import Foundation
import PDFKit
@testable import ToeicHelper

// MARK: - DocumentExtractor Tests

struct DocumentExtractorTests {

    // MARK: - PDF Text Extraction

    @Test func extractTextFromPDF_withBusinessText_returnsText() async throws {
        let text = """
        The company needs to negotiate a new agreement with the supplier.
        All employees must comply with the updated office procedures.
        The manager will evaluate the budget forecast for next quarter.
        """
        let pdfURL = TestPDFFactory.createSimplePDF(with: text)
        defer { try? FileManager.default.removeItem(at: pdfURL) }

        let result = try await DocumentExtractor.extractText(from: pdfURL)

        #expect(!result.isEmpty)
        #expect(result.contains("negotiate"))
        #expect(result.contains("agreement"))
        #expect(result.contains("comply"))
    }

    @Test func extractTextFromPDF_withEmptyPDF_returnsEmpty() async throws {
        let pdfURL = TestPDFFactory.createSimplePDF(with: "")
        defer { try? FileManager.default.removeItem(at: pdfURL) }

        let result = try await DocumentExtractor.extractText(from: pdfURL)
        // Empty or whitespace-only is acceptable
        #expect(result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    @Test func extractText_withInvalidURL_throwsError() async throws {
        let fakeURL = URL(fileURLWithPath: "/nonexistent/file.pdf")

        await #expect(throws: DocumentExtractorError.self) {
            try await DocumentExtractor.extractText(from: fakeURL)
        }
    }

    @Test func extractText_detectsFileType() async throws {
        let pdfURL = TestPDFFactory.createSimplePDF(with: "Hello world")
        defer { try? FileManager.default.removeItem(at: pdfURL) }

        let fileType = DocumentExtractor.detectFileType(from: pdfURL)
        #expect(fileType == .pdf)
    }

    @Test func detectFileType_forDocx() async throws {
        let url = URL(fileURLWithPath: "/test/document.docx")
        let fileType = DocumentExtractor.detectFileType(from: url)
        #expect(fileType == .docx)
    }

    @Test func detectFileType_forTxt() async throws {
        let url = URL(fileURLWithPath: "/test/document.txt")
        let fileType = DocumentExtractor.detectFileType(from: url)
        #expect(fileType == .txt)
    }

    @Test func detectFileType_forUnsupported() async throws {
        let url = URL(fileURLWithPath: "/test/image.png")
        let fileType = DocumentExtractor.detectFileType(from: url)
        #expect(fileType == .unsupported)
    }

    // MARK: - Plain Text Extraction

    @Test func extractTextFromTxt_returnsContent() async throws {
        let text = "The deadline for the project is next Friday. Please submit your report."
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test_\(UUID().uuidString).txt")
        try text.write(to: tempURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let result = try await DocumentExtractor.extractText(from: tempURL)
        #expect(result == text)
    }
}

// MARK: - VocabularyDetector Tests

struct VocabularyDetectorTests {

    @Test func detectVocabulary_findsEnglishWords() async throws {
        let text = "The manager will evaluate the budget forecast for next quarter."
        let words = VocabularyDetector.extractWords(from: text)

        #expect(!words.isEmpty)
        #expect(words.contains("manager"))
        #expect(words.contains("evaluate"))
        #expect(words.contains("budget"))
        #expect(words.contains("forecast"))
    }

    @Test func detectVocabulary_removesStopWords() async throws {
        let text = "The company is at the top of its game and will be very successful."
        let words = VocabularyDetector.extractWords(from: text)

        // Stop words like "the", "is", "at", "of", "its", "and", "will", "be", "very" should be filtered
        #expect(!words.contains("the"))
        #expect(!words.contains("is"))
        #expect(!words.contains("at"))
        #expect(!words.contains("of"))
        #expect(!words.contains("and"))
    }

    @Test func detectVocabulary_lemmatizesWords() async throws {
        let text = "The employees were negotiating agreements and evaluating strategies."
        let words = VocabularyDetector.extractWords(from: text)

        // Should lemmatize to base forms
        // "negotiating" -> "negotiate", "agreements" -> "agreement", "evaluating" -> "evaluate"
        #expect(words.contains("negotiate") || words.contains("negotiating"))
        #expect(words.contains("agreement") || words.contains("agreements"))
    }

    @Test func detectVocabulary_deduplicates() async throws {
        let text = "The budget was discussed. The budget is important. Budget planning is key."
        let words = VocabularyDetector.extractWords(from: text)

        let budgetCount = words.filter { $0 == "budget" }.count
        #expect(budgetCount == 1)
    }

    @Test func detectVocabulary_emptyText_returnsEmpty() async throws {
        let words = VocabularyDetector.extractWords(from: "")
        #expect(words.isEmpty)
    }

    @Test func matchToeicWords_findsMatches() async throws {
        let text = """
        We need to negotiate a new agreement with the supplier.
        The deadline is next Friday. Please submit the report.
        The manager will evaluate the budget forecast.
        All employees must comply with updated procedures.
        """
        let matches = VocabularyDetector.matchToeicWords(from: text)

        #expect(!matches.isEmpty)
        // These words exist in ToeicVocabularyData
        let matchedEnglish = matches.map { $0.english.lowercased() }
        // At least some TOEIC words should be found
        let expectedWords = ["negotiate", "agreement", "deadline", "submit", "evaluate", "budget", "forecast", "comply"]
        let foundCount = expectedWords.filter { expected in
            matchedEnglish.contains(expected)
        }.count

        #expect(foundCount >= 3, "Should match at least 3 TOEIC words, found \(foundCount)")
    }

    @Test func matchToeicWords_emptyText_returnsEmpty() async throws {
        let matches = VocabularyDetector.matchToeicWords(from: "")
        #expect(matches.isEmpty)
    }

    @Test func matchToeicWords_noToeicWords_returnsEmpty() async throws {
        let text = "The quick brown fox jumps over the lazy dog."
        let matches = VocabularyDetector.matchToeicWords(from: text)
        // These common words are unlikely to be in TOEIC list
        #expect(matches.count <= 1)
    }

    @Test func extractWords_filtersShortWords() async throws {
        let text = "I am at it go to do be he we no or an if"
        let words = VocabularyDetector.extractWords(from: text)
        // Words shorter than 3 chars should be filtered
        for word in words {
            #expect(word.count >= 3, "Word '\(word)' should be >= 3 chars")
        }
    }

    @Test func extractWords_keepsContentWords() async throws {
        let text = "The innovative prototype was manufactured efficiently."
        let words = VocabularyDetector.extractWords(from: text)

        // Content words (nouns, verbs, adjectives, adverbs) should be kept
        #expect(words.contains("innovative") || words.contains("innovate"))
        #expect(words.contains("prototype"))
    }
}

// MARK: - Integration Test: PDF -> Vocabulary Detection

struct DocumentToVocabularyIntegrationTests {

    @Test func fullPipeline_PDF_to_ToeicMatches() async throws {
        let text = """
        TOEIC Preparation Guide - Business English

        Chapter 1: Office Communication
        All employees must submit their reports before the deadline.
        The manager will evaluate each submission and provide feedback.
        Please comply with the company procedures and attend the meeting.

        Chapter 2: Financial Planning
        The accountant will audit the budget and prepare the forecast.
        Revenue from investments has exceeded our expectations.
        We need to allocate resources and prioritize our objectives.

        Chapter 3: Marketing Strategy
        Our campaign aims to attract new consumers and promote our brand.
        We must convince stakeholders and persuade potential investors.
        The target market requires an innovative approach to strategy.

        Chapter 4: Human Resources
        The company is recruiting new candidates for the vacancy.
        Applicants must have relevant qualifications and experience.
        Training orientation begins next Monday for all new hires.

        Chapter 5: Travel and Accommodation
        Book your accommodation and check the itinerary for the destination.
        The departure is scheduled for Tuesday with a connecting flight.
        Remember to make a reservation at the hotel near the venue.
        """

        let pdfURL = TestPDFFactory.createSimplePDF(with: text)
        defer { try? FileManager.default.removeItem(at: pdfURL) }

        // Step 1: Extract text from PDF
        let extractedText = try await DocumentExtractor.extractText(from: pdfURL)
        #expect(!extractedText.isEmpty)

        // Step 2: Match TOEIC words
        let matches = VocabularyDetector.matchToeicWords(from: extractedText)
        #expect(matches.count >= 10, "Should find at least 10 TOEIC words, found \(matches.count)")

        // Step 3: Verify some specific matches
        let matchedWords = Set(matches.map { $0.english.lowercased() })
        let expectedMatches = ["submit", "deadline", "evaluate", "comply", "budget",
                               "forecast", "revenue", "campaign", "attract", "recruit",
                               "candidate", "accommodation", "itinerary", "reservation"]
        let found = expectedMatches.filter { matchedWords.contains($0) }
        #expect(found.count >= 5, "Expected at least 5 known TOEIC words, found: \(found)")

        // Step 4: Verify categories are diverse
        let categories = Set(matches.map { $0.category })
        #expect(categories.count >= 3, "Should span at least 3 TOEIC categories, found \(categories.count)")
    }
}
