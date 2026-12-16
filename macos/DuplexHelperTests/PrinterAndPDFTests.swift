import PDFKit
import XCTest
@testable import DuplexHelper

final class PrinterChooserTests: XCTestCase {
    func testRememberedPrinterWins() {
        let chosen = PrinterChooser.choose(saved: "Office Laser",
                                           available: ["Canon G3020 series", "Office Laser"],
                                           systemDefault: "Canon G3020 series")
        XCTAssertEqual(chosen, "Office Laser")
    }

    func testPicksG3020WhenNothingRemembered() {
        let chosen = PrinterChooser.choose(saved: "",
                                           available: ["Office Laser", "Canon_G3020_series"],
                                           systemDefault: "Office Laser")
        XCTAssertEqual(chosen, "Canon_G3020_series")
    }

    func testPicksOtherG30x0Models() {
        XCTAssertTrue(PrinterChooser.isCanonG30x0("Canon G3010 series"))
        XCTAssertTrue(PrinterChooser.isCanonG30x0("canon g3060"))
        XCTAssertFalse(PrinterChooser.isCanonG30x0("Canon G6020"))
        XCTAssertFalse(PrinterChooser.isCanonG30x0("HP LaserJet"))
    }

    func testForgottenPrinterFallsBackToDefault() {
        let chosen = PrinterChooser.choose(saved: "Old Printer",
                                           available: ["Office Laser", "Home Inkjet"],
                                           systemDefault: "Home Inkjet")
        XCTAssertEqual(chosen, "Home Inkjet")
    }

    func testFallsBackToFirstPrinter() {
        XCTAssertEqual(PrinterChooser.choose(saved: nil, available: ["A", "B"], systemDefault: nil), "A")
    }

    func testNoPrinters() {
        XCTAssertNil(PrinterChooser.choose(saved: "Canon G3020", available: [], systemDefault: nil))
    }
}

final class SidePDFBuilderTests: XCTestCase {
    func testTestDocumentHasFourA4Pages() throws {
        let document = try TestDocument.make()
        XCTAssertEqual(document.pageCount, 4)
        let size = try XCTUnwrap(document.page(at: 0)).bounds(for: .mediaBox).size
        XCTAssertEqual(size.width, PDFRendering.a4.width, accuracy: 0.5)
        XCTAssertEqual(size.height, PDFRendering.a4.height, accuracy: 0.5)
    }

    func testSidesOfTestDocument() throws {
        let document = try TestDocument.make()
        let plan = DuplexPlan(pageCount: document.pageCount)
        let side1 = SidePDFBuilder.build(from: document, slots: plan.side1.map { SideSlot.page($0) })
        let side2 = SidePDFBuilder.build(from: document, slots: plan.side2)
        XCTAssertEqual(side1.pageCount, 2)
        XCTAssertEqual(side2.pageCount, 2)
        XCTAssertTrue(side1.page(at: 0)?.string?.contains("front") ?? false)
        XCTAssertTrue(side2.page(at: 0)?.string?.contains("Sheet A, back") ?? false)
        XCTAssertTrue(side2.page(at: 1)?.string?.contains("Sheet B, back") ?? false)
    }

    func testReversedSide2OfTestDocument() throws {
        let document = try TestDocument.make()
        let plan = DuplexPlan(pageCount: 4, reverseSide2: true)
        let side2 = SidePDFBuilder.build(from: document, slots: plan.side2)
        XCTAssertTrue(side2.page(at: 0)?.string?.contains("Sheet B, back") ?? false)
    }

    func testBlankPageIsAddedForOddPageCount() throws {
        let document = try PDFRendering.makePDF(pageCount: 5) { _, _ in }
        let plan = DuplexPlan(pageCount: 5, addBlankBack: true)
        let side2 = SidePDFBuilder.build(from: document, slots: plan.side2)
        XCTAssertEqual(side2.pageCount, 3)
        let blank = try XCTUnwrap(side2.page(at: 2))
        XCTAssertEqual(blank.bounds(for: .mediaBox).size.width, PDFRendering.a4.width, accuracy: 0.5)

        let withoutBlank = SidePDFBuilder.build(from: document,
                                                slots: DuplexPlan(pageCount: 5, addBlankBack: false).side2)
        XCTAssertEqual(withoutBlank.pageCount, 2)
    }

    func testReloadMarkKeepsPagesAndSkipsBlanks() throws {
        let document = try TestDocument.make()
        let plan = DuplexPlan(pageCount: 3, pageOneOnTop: true)
        let marked = SidePDFBuilder.build(from: document, slots: plan.firstRun, reloadMark: true)
        XCTAssertEqual(marked.pageCount, 2)
        let size = try XCTUnwrap(marked.page(at: 1)).bounds(for: .mediaBox).size
        XCTAssertEqual(size.width, PDFRendering.a4.width, accuracy: 0.5)
        XCTAssertEqual(size.height, PDFRendering.a4.height, accuracy: 0.5)
        XCTAssertTrue(marked.page(at: 1)?.string?.contains("Sheet A, back") ?? false, "page text survives")
    }

    func testPlainTextBecomesA4PDF() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("duplex-test-\(UUID()).txt")
        try String(repeating: "Hello, two-sided world.\n", count: 200).write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try DocumentConverter.textPDF(url)
        XCTAssertGreaterThan(document.pageCount, 1)
        XCTAssertTrue(document.page(at: 0)?.string?.contains("Hello") ?? false)
    }
}
