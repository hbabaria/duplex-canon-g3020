import PDFKit

/// Builds the PDF for one print run from the combined document.
enum SidePDFBuilder {
    static func build(from document: PDFDocument, slots: [SideSlot]) -> PDFDocument {
        let output = PDFDocument()
        // Blank pages match the size of the last page, which is the sheet they back.
        let blankSize = document.page(at: document.pageCount - 1)?.bounds(for: .mediaBox).size
            ?? PDFRendering.a4

        for slot in slots {
            let page: PDFPage?
            switch slot {
            case .page(let number):
                page = document.page(at: number - 1)?.copy() as? PDFPage
            case .blank:
                page = PDFRendering.blankPage(size: blankSize)
            }
            if let page {
                output.insert(page, at: output.pageCount)
            }
        }
        return output
    }
}
