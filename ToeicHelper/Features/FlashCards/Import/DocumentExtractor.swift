import Foundation
import PDFKit

enum DocumentExtractorError: Error, LocalizedError {
    case fileNotFound
    case unsupportedFormat(String)
    case cannotReadPDF
    case cannotReadFile(String)

    var errorDescription: String? {
        switch self {
        case .fileNotFound:
            return "Không tìm thấy file"
        case .unsupportedFormat(let ext):
            return "Định dạng '\(ext)' chưa được hỗ trợ"
        case .cannotReadPDF:
            return "Không thể đọc file PDF"
        case .cannotReadFile(let reason):
            return "Không thể đọc file: \(reason)"
        }
    }
}

enum SupportedFileType: String {
    case pdf
    case docx
    case txt
    case unsupported
}

enum DocumentExtractor {

    // MARK: - File Type Detection

    static func detectFileType(from url: URL) -> SupportedFileType {
        switch url.pathExtension.lowercased() {
        case "pdf":
            return .pdf
        case "docx":
            return .docx
        case "txt", "text":
            return .txt
        default:
            return .unsupported
        }
    }

    // MARK: - Text Extraction

    static func extractText(from url: URL) async throws -> String {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw DocumentExtractorError.fileNotFound
        }

        let fileType = detectFileType(from: url)
        switch fileType {
        case .pdf:
            return try extractFromPDF(url: url)
        case .docx:
            return try await extractFromDocx(url: url)
        case .txt:
            return try extractFromTxt(url: url)
        case .unsupported:
            throw DocumentExtractorError.unsupportedFormat(url.pathExtension)
        }
    }

    // MARK: - PDF Extraction (PDFKit)

    private static func extractFromPDF(url: URL) throws -> String {
        guard let document = PDFDocument(url: url) else {
            throw DocumentExtractorError.cannotReadPDF
        }

        var fullText = ""
        for i in 0..<document.pageCount {
            guard let page = document.page(at: i) else { continue }
            if let pageText = page.string {
                fullText += pageText
                if i < document.pageCount - 1 {
                    fullText += "\n"
                }
            }
        }
        return fullText
    }

    // MARK: - PDF Line Extraction (by bounding box)

    /// Extracts lines from a PDF by grouping words with similar Y positions.
    /// Returns array of lines, each line is an array of words in left-to-right order.
    static func extractLines(from url: URL) throws -> [[String]] {
        guard let document = PDFDocument(url: url) else {
            throw DocumentExtractorError.cannotReadPDF
        }

        var allLines: [[String]] = []

        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex),
                  let fullText = page.string, !fullText.isEmpty else { continue }

            // Use PDFSelection to get word-level bounding boxes
            let pageBounds = page.bounds(for: .mediaBox)
            var wordRects: [(word: String, rect: CGRect)] = []

            // Enumerate words via character-level selection
            let words = fullText.components(separatedBy: .whitespacesAndNewlines)
                .map { $0.trimmingCharacters(in: .punctuationCharacters) }
                .filter { !$0.isEmpty }

            // Get selections for each word to find bounding boxes
            var searchStart = fullText.startIndex
            for word in words {
                guard !word.isEmpty,
                      let range = fullText.range(of: word, range: searchStart..<fullText.endIndex) else { continue }

                let selection = page.selection(for: NSRange(range, in: fullText))
                let rect = selection?.bounds(for: page) ?? .zero
                if rect != .zero {
                    wordRects.append((word: word, rect: rect))
                }
                searchStart = range.upperBound
            }

            // Group words by Y coordinate (same line = similar Y, within threshold)
            let lineThreshold: CGFloat = 5.0
            var lineGroups: [(y: CGFloat, words: [(word: String, rect: CGRect)])] = []

            for item in wordRects {
                // PDFKit uses bottom-left origin, so Y increases upward
                let itemY = item.rect.midY

                if let idx = lineGroups.firstIndex(where: { abs($0.y - itemY) <= lineThreshold }) {
                    lineGroups[idx].words.append(item)
                } else {
                    lineGroups.append((y: itemY, words: [item]))
                }
            }

            // Sort lines top-to-bottom (higher Y = higher on page in PDFKit coords)
            let sortedLines = lineGroups
                .sorted { $0.y > $1.y }
                .map { group in
                    group.words
                        .sorted { $0.rect.minX < $1.rect.minX }
                        .map { $0.word }
                }

            allLines.append(contentsOf: sortedLines)
        }

        return allLines
    }

    // MARK: - DOCX Extraction (ZIP + XML parsing)

    private static func extractFromDocx(url: URL) async throws -> String {
        // A .docx file is a ZIP archive containing word/document.xml
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("docx_\(UUID().uuidString)")

        defer {
            try? FileManager.default.removeItem(at: tempDir)
        }

        // Unzip on background thread to avoid blocking main/AppKit
        try await Task.detached {
            try unzipFile(at: url, to: tempDir)
        }.value

        let documentXMLPath = tempDir.appendingPathComponent("word/document.xml")

        guard FileManager.default.fileExists(atPath: documentXMLPath.path) else {
            throw DocumentExtractorError.cannotReadFile("word/document.xml not found in DOCX")
        }

        let xmlData = try Data(contentsOf: documentXMLPath)
        let parser = DocxXMLParser(data: xmlData)
        return parser.parse()
    }

    // MARK: - TXT Extraction

    private static func extractFromTxt(url: URL) throws -> String {
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            throw DocumentExtractorError.cannotReadFile(error.localizedDescription)
        }
    }

    // MARK: - Unzip Helper

    private static func unzipFile(at sourceURL: URL, to destinationURL: URL) throws {
        try FileManager.default.createDirectory(at: destinationURL, withIntermediateDirectories: true)

        #if os(macOS)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-o", sourceURL.path, "-d", destinationURL.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            throw DocumentExtractorError.cannotReadFile("Failed to unzip DOCX file")
        }
        #else
        // iOS: Use Foundation's built-in archive support
        // For iOS we use a simple approach reading the ZIP
        throw DocumentExtractorError.cannotReadFile("DOCX extraction requires macOS. On iOS, please use PDF or TXT format.")
        #endif
    }
}

// MARK: - DOCX XML Parser

/// Parses word/document.xml to extract text content from <w:t> tags
final class DocxXMLParser: NSObject, XMLParserDelegate {
    private let data: Data
    private var extractedText = ""
    private var currentText = ""
    private var isInsideTextTag = false

    init(data: Data) {
        self.data = data
    }

    func parse() -> String {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
        return extractedText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // XMLParserDelegate

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        // Text content is in <w:t> tags
        if elementName == "w:t" || elementName.hasSuffix(":t") {
            isInsideTextTag = true
            currentText = ""
        }
        // Add space for paragraph breaks
        if elementName == "w:p" || elementName.hasSuffix(":p") {
            if !extractedText.isEmpty {
                extractedText += " "
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if isInsideTextTag {
            currentText += string
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "w:t" || elementName.hasSuffix(":t") {
            extractedText += currentText
            isInsideTextTag = false
        }
    }
}
