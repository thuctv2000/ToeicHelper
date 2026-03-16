import Foundation
import CoreGraphics
import CoreText
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif
import PDFKit

/// Helper to create test PDF files programmatically (cross-platform)
enum TestPDFFactory {

    /// Creates a PDF with the given text using Core Graphics (works on both macOS and iOS)
    static func createSimplePDF(with text: String) -> URL {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test_toeic_\(UUID().uuidString).pdf")

        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)

        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            fatalError("Cannot create PDF context")
        }

        var mediaBox = pageRect
        context.beginPage(mediaBox: &mediaBox)

        // Flip coordinate system for text rendering
        context.translateBy(x: 0, y: pageRect.height)
        context.scaleBy(x: 1, y: -1)

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .natural
        paragraphStyle.lineBreakMode = .byWordWrapping

        #if canImport(AppKit)
        let font = NSFont.systemFont(ofSize: 12)
        #else
        let font = UIFont.systemFont(ofSize: 12)
        #endif

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: paragraphStyle
        ]

        let attrString = NSAttributedString(string: text, attributes: attrs)
        let textRect = pageRect.insetBy(dx: 40, dy: 50)

        let framesetter = CTFramesetterCreateWithAttributedString(attrString)
        let path = CGPath(rect: textRect, transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, nil)
        CTFrameDraw(frame, context)

        context.endPage()
        context.closePDF()

        try! (data as Data).write(to: tempURL)
        return tempURL
    }
}
