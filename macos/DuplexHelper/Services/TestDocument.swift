import AppKit
import PDFKit

/// The built-in 4-page test print: two sheets, each with a front and a back.
enum TestDocument {
    struct PageSpec {
        let number: Int
        let sheet: String
        let isFront: Bool
    }

    static let pages = [
        PageSpec(number: 1, sheet: "A", isFront: true),
        PageSpec(number: 2, sheet: "A", isFront: false),
        PageSpec(number: 3, sheet: "B", isFront: true),
        PageSpec(number: 4, sheet: "B", isFront: false)
    ]

    static let frontInk = NSColor(srgbRed: 0.00, green: 0.38, blue: 0.85, alpha: 1)
    static let frontTint = NSColor(srgbRed: 0.90, green: 0.94, blue: 1.00, alpha: 1)
    static let backInk = NSColor(srgbRed: 0.86, green: 0.62, blue: 0.00, alpha: 1)
    static let backTint = NSColor(srgbRed: 1.00, green: 0.95, blue: 0.70, alpha: 1)

    static func make() throws -> PDFDocument {
        try PDFRendering.makePDF(pageCount: pages.count) { context, index in
            PDFRendering.drawFlipped(in: context) {
                draw(pages[index], size: PDFRendering.a4)
            }
        }
    }

    /// Draws one page in flipped coordinates (y grows downwards).
    private static func draw(_ spec: PageSpec, size: CGSize) {
        let ink = spec.isFront ? frontInk : backInk
        let tint = spec.isFront ? frontTint : backTint
        let width = size.width

        // Tinted page with a thick coloured border.
        let frame = NSBezierPath(roundedRect: NSRect(origin: .zero, size: size).insetBy(dx: 24, dy: 24),
                                 xRadius: 18, yRadius: 18)
        tint.setFill()
        frame.fill()
        ink.setStroke()
        frame.lineWidth = 6
        frame.stroke()

        // Arrow pointing at the top edge.
        let midX = width / 2
        let arrow = NSBezierPath()
        arrow.move(to: NSPoint(x: midX, y: 46))
        arrow.line(to: NSPoint(x: midX + 42, y: 98))
        arrow.line(to: NSPoint(x: midX + 15, y: 98))
        arrow.line(to: NSPoint(x: midX + 15, y: 138))
        arrow.line(to: NSPoint(x: midX - 15, y: 138))
        arrow.line(to: NSPoint(x: midX - 15, y: 98))
        arrow.line(to: NSPoint(x: midX - 42, y: 98))
        arrow.close()
        ink.setFill()
        arrow.fill()

        drawCentered("TOP OF PAGE", top: 146, width: width,
                     font: .systemFont(ofSize: 30, weight: .heavy), color: ink)
        drawCentered("\(spec.number)", top: 215, width: width,
                     font: .systemFont(ofSize: 300, weight: .black), color: ink)
        drawCentered("Sheet \(spec.sheet), \(spec.isFront ? "front" : "back")", top: 590, width: width,
                     font: .systemFont(ofSize: 40, weight: .bold), color: .black)

        let step = spec.isFront ? "Front of the sheet (odd page)" : "Back of the sheet (even page)"
        drawCentered(step, top: 652, width: width,
                     font: .systemFont(ofSize: 20, weight: .semibold), color: .darkGray)
        let hint = spec.isFront
            ? "Page \(spec.number + 1) should be on the back of this sheet."
            : "This should be on the back of page \(spec.number - 1), the same way up."
        drawCentered(hint, top: 684, width: width,
                     font: .systemFont(ofSize: 18), color: .darkGray)
        drawCentered("Duplex Helper test print · page \(spec.number) of 4", top: size.height - 72, width: width,
                     font: .systemFont(ofSize: 13), color: .gray)
    }

    private static func drawCentered(_ text: String, top: CGFloat, width: CGFloat, font: NSFont, color: NSColor) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let string = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ])
        let box = NSSize(width: width - 100, height: 1000)
        let height = ceil(string.boundingRect(with: box, options: [.usesLineFragmentOrigin, .usesFontLeading]).height)
        string.draw(with: NSRect(x: 50, y: top, width: box.width, height: height + 4),
                    options: [.usesLineFragmentOrigin, .usesFontLeading])
    }
}
