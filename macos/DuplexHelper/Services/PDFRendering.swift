import AppKit
import PDFKit

/// Small helpers for drawing new PDF pages with Core Graphics and AppKit.
enum PDFRendering {
    /// A4 in PDF points (210 × 297 mm).
    static let a4 = CGSize(width: 595.276, height: 841.89)

    struct RenderError: LocalizedError {
        var errorDescription: String? { "The PDF could not be created." }
    }

    /// Makes a PDF with `pageCount` pages, calling `draw` once per page.
    /// The context uses PDF coordinates (origin at the bottom left).
    static func makePDF(pageCount: Int,
                        pageSize: CGSize = a4,
                        draw: (CGContext, Int) -> Void) throws -> PDFDocument {
        let data = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw RenderError()
        }
        for index in 0..<max(pageCount, 1) {
            context.beginPDFPage(nil)
            if index < pageCount { draw(context, index) }
            context.endPDFPage()
        }
        context.closePDF()
        guard let document = PDFDocument(data: data as Data) else { throw RenderError() }
        return document
    }

    /// Runs `body` with AppKit drawing set up on a flipped context,
    /// so (0, 0) is the top-left corner of the page.
    static func drawFlipped(in context: CGContext, pageSize: CGSize = a4, _ body: () -> Void) {
        context.saveGState()
        context.translateBy(x: 0, y: pageSize.height)
        context.scaleBy(x: 1, y: -1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        body()
        NSGraphicsContext.restoreGraphicsState()
        context.restoreGState()
    }

    /// A single blank page of the given size.
    static func blankPage(size: CGSize) -> PDFPage? {
        guard let document = try? makePDF(pageCount: 1, pageSize: size, draw: { _, _ in }) else { return nil }
        return document.page(at: 0)?.copy() as? PDFPage
    }
}
