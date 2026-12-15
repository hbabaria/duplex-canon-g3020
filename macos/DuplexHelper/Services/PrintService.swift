import AppKit
import Observation
import PDFKit

/// Sends a PDF to a printer at actual size, portrait, on A4.
enum PrintService {
    enum Result { case printed, cancelled, printerMissing, failed }

    static func print(_ document: PDFDocument,
                      printerName: String,
                      showDialog: Bool,
                      jobTitle: String) -> Result {
        guard let printer = NSPrinter(name: printerName) else { return .printerMissing }

        let info = NSPrintInfo()
        info.printer = printer
        info.paperSize = PDFRendering.a4
        info.orientation = .portrait
        info.topMargin = 0
        info.bottomMargin = 0
        info.leftMargin = 0
        info.rightMargin = 0
        info.isHorizontallyCentered = true
        info.isVerticallyCentered = true
        info.scalingFactor = 1.0
        info.jobDisposition = .spool
        // Ask for plain paper. "MediaType"/"stationery" is the CUPS name used by
        // AirPrint queues; drivers that don't know it simply ignore it.
        info.printSettings["MediaType"] = "stationery"

        guard let operation = document.printOperation(for: info,
                                                      scalingMode: .pageScaleNone,
                                                      autoRotate: false) else {
            return .failed
        }
        operation.jobTitle = jobTitle
        operation.showsPrintPanel = showDialog
        operation.showsProgressPanel = true
        if showDialog {
            operation.printPanel.options.insert([.showsCopies, .showsPaperSize, .showsOrientation, .showsPreview])
        }
        return operation.run() ? .printed : .cancelled
    }
}

/// The list of installed printers and the one that is selected.
@Observable
final class PrinterStore {
    private(set) var names: [String] = []
    private(set) var selected: String?

    func refresh(settings: AppSettings) {
        names = NSPrinter.printerNames
        selected = PrinterChooser.choose(saved: settings.printerName,
                                         available: names,
                                         systemDefault: NSPrintInfo.defaultPrinter?.name)
    }

    func select(_ name: String, settings: AppSettings) {
        selected = name
        settings.printerName = name
    }

    static func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Print-Scanner-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
