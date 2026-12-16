import PDFKit

/// Builds the PDF for one print run from the combined document.
enum SidePDFBuilder {
    /// `reloadMark` adds a small grey arrow near the top-left corner of every
    /// printed (non-blank) page, pointing at the top edge, so the user can
    /// check how the stack went back in before the second run.
    static func build(from document: PDFDocument, slots: [SideSlot], reloadMark: Bool = false) -> PDFDocument {
        let output = PDFDocument()
        // Blank pages match the size of the last page, which is the sheet they back.
        let blankSize = document.page(at: document.pageCount - 1)?.bounds(for: .mediaBox).size
            ?? PDFRendering.a4

        var blanks: Set<Int> = []
        for slot in slots {
            let page: PDFPage?
            switch slot {
            case .page(let number):
                page = document.page(at: number - 1)?.copy() as? PDFPage
            case .blank:
                page = PDFRendering.blankPage(size: blankSize)
                blanks.insert(output.pageCount)
            }
            if let page {
                output.insert(page, at: output.pageCount)
            }
        }
        guard reloadMark else { return output }
        return (try? addReloadMark(to: output, skipping: blanks)) ?? output
    }

    /// Size and position of the arrow, in points from the top-left corner.
    static let markInset: CGFloat = 12
    static let markSize: CGFloat = 7

    /// Redraws every page with the arrow on top. Page content and
    /// annotations are drawn as vectors, so nothing is lost in quality.
    static func addReloadMark(to document: PDFDocument, skipping blanks: Set<Int>) throws -> PDFDocument {
        let data = NSMutableData()
        var defaultBox = CGRect(origin: .zero, size: PDFRendering.a4)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &defaultBox, nil) else {
            throw PDFRendering.RenderError()
        }
        for index in 0..<document.pageCount {
            guard let page = document.page(at: index) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let turned = page.rotation % 180 != 0
            let size = turned ? CGSize(width: bounds.height, height: bounds.width) : bounds.size
            var box = CGRect(origin: .zero, size: size)
            let boxData = withUnsafeBytes(of: &box) { Data($0) }
            context.beginPDFPage([kCGPDFContextMediaBox as String: boxData] as CFDictionary)

            context.saveGState()
            page.transform(context, for: .mediaBox)
            page.draw(with: .mediaBox, to: context)
            context.restoreGState()

            if !blanks.contains(index) {
                // PDF coordinates: y grows upwards, so the top edge is at size.height.
                let x = markInset
                let tip = size.height - markInset
                context.saveGState()
                context.setFillColor(CGColor(gray: 0.55, alpha: 1))
                context.move(to: CGPoint(x: x + markSize / 2, y: tip))
                context.addLine(to: CGPoint(x: x + markSize, y: tip - markSize))
                context.addLine(to: CGPoint(x: x, y: tip - markSize))
                context.closePath()
                context.fillPath()
                context.restoreGState()
            }
            context.endPDFPage()
        }
        context.closePDF()
        guard let result = PDFDocument(data: data as Data) else { throw PDFRendering.RenderError() }
        return result
    }
}
