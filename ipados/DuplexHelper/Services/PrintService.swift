import Observation
import PDFKit
import UIKit

/// Sends a PDF to an AirPrint printer at actual size, portrait, on A4.
@MainActor
enum PrintService {
    enum Result {
        case printed, cancelled, printerMissing
        case failed(String?)
    }

    struct Outcome {
        let result: Result
        /// The printer the job went to, if iPadOS says.
        let printerURL: URL?
    }

    private static let paperChooser = A4PaperChooser()

    /// Prints `document`. With `showDialog` the iPadOS print options appear,
    /// with `printerURL` selected; without it the job goes straight there.
    static func print(_ document: PDFDocument,
                      printerURL: URL?,
                      showDialog: Bool,
                      jobName: String) async -> Outcome {
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo()
        info.outputType = .general
        info.orientation = .portrait
        info.duplex = .none
        info.jobName = jobName
        if let printerURL { info.printerID = printerURL.absoluteString }

        controller.printInfo = info
        controller.printingItem = nil
        controller.printingItems = nil
        controller.printFormatter = nil
        controller.printPageRenderer = ActualSizePDFRenderer(document: document)
        controller.showsNumberOfCopies = true
        controller.showsPaperOrientation = false
        controller.delegate = paperChooser

        if !showDialog, let printerURL {
            let printer = UIPrinter(url: printerURL)
            guard await contact(printer) else { return Outcome(result: .printerMissing, printerURL: nil) }
            return await withCheckedContinuation { continuation in
                let once = Once(continuation)
                let started = controller.print(to: printer) { _, completed, error in
                    once.resume(outcome(completed, error, printerURL: printerURL))
                }
                if !started { once.resume(Outcome(result: .failed(nil), printerURL: nil)) }
            }
        }

        guard let anchor = Presenter.anchor() else {
            return Outcome(result: .failed("The print options couldn't be shown."), printerURL: nil)
        }
        return await withCheckedContinuation { continuation in
            let once = Once(continuation)
            let shown = controller.present(from: anchor.rect, in: anchor.view, animated: true) { controller, completed, error in
                let used = controller.printInfo?.printerID.flatMap(URL.init(string:))
                once.resume(outcome(completed, error, printerURL: used))
            }
            if !shown {
                once.resume(Outcome(result: .failed("The print options couldn't be shown."), printerURL: nil))
            }
        }
    }

    private static func outcome(_ completed: Bool, _ error: Error?, printerURL: URL?) -> Outcome {
        if let error {
            return Outcome(result: .failed(error.localizedDescription), printerURL: nil)
        }
        return Outcome(result: completed ? .printed : .cancelled, printerURL: completed ? printerURL : nil)
    }

    /// Asks the printer whether it is there; also fills in its name.
    static func contact(_ printer: UIPrinter) async -> Bool {
        await withCheckedContinuation { continuation in
            printer.contactPrinter { available in
                continuation.resume(returning: available)
            }
        }
    }

    /// Shows the iPadOS printer list. Returns the printer picked, or `nil`.
    static func pickPrinter(current: URL?) async -> UIPrinter? {
        guard let anchor = Presenter.anchor(corner: .topTrailing) else { return nil }
        let picker = UIPrinterPickerController(initiallySelectedPrinter: current.map { UIPrinter(url: $0) })
        return await withCheckedContinuation { continuation in
            let once = Once(continuation)
            let shown = picker.present(from: anchor.rect, in: anchor.view, animated: true) { picker, selected, _ in
                once.resume(selected ? picker.selectedPrinter : nil)
            }
            if !shown { once.resume(nil) }
        }
    }
}

/// Resumes a continuation at most once, whichever UIKit callback comes first.
private final class Once<Value> {
    private var continuation: CheckedContinuation<Value, Never>?

    init(_ continuation: CheckedContinuation<Value, Never>) {
        self.continuation = continuation
    }

    func resume(_ value: Value) {
        continuation?.resume(returning: value)
        continuation = nil
    }
}

/// Draws each PDF page at 100 % in the middle of the paper, never scaled to fit.
final class ActualSizePDFRenderer: UIPrintPageRenderer {
    private let document: PDFDocument

    init(document: PDFDocument) {
        self.document = document
        super.init()
    }

    override var numberOfPages: Int { document.pageCount }

    override func drawPage(at pageIndex: Int, in printableRect: CGRect) {
        guard let page = document.page(at: pageIndex),
              let context = UIGraphicsGetCurrentContext() else { return }
        PDFRendering.drawActualSize(page, centeredIn: paperRect, context: context)
    }
}

/// Picks A4 from the papers the printer offers.
final class A4PaperChooser: NSObject, UIPrintInteractionControllerDelegate {
    func printInteractionController(_ printInteractionController: UIPrintInteractionController,
                                    choosePaper paperList: [UIPrintPaper]) -> UIPrintPaper {
        UIPrintPaper.bestPaper(forPageSize: PDFRendering.a4, withPapersFrom: paperList)
    }
}

/// Finds a view to show UIKit popovers from.
@MainActor
enum Presenter {
    enum Corner { case center, topTrailing }

    static func anchor(corner: Corner = .center) -> (view: UIView, rect: CGRect)? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.first(where: { $0.activationState == .foregroundActive })?.keyWindow
            ?? scenes.compactMap(\.keyWindow).first
        guard var controller = window?.rootViewController else { return nil }
        while let presented = controller.presentedViewController { controller = presented }
        let view: UIView = controller.view
        let bounds = view.bounds
        let rect: CGRect
        switch corner {
        case .center:
            rect = CGRect(x: bounds.midX, y: bounds.midY, width: 1, height: 1)
        case .topTrailing:
            rect = CGRect(x: bounds.maxX - 200, y: view.safeAreaInsets.top + 50, width: 1, height: 1)
        }
        return (view, rect)
    }
}

/// The printer Duplex Helper sends jobs to.
///
/// iPadOS doesn't let apps list printers, so the printer is the one the
/// user picks (or last printed to), remembered by its AirPrint address.
@Observable
@MainActor
final class PrinterStore {
    enum Status { case notChosen, checking, ready, unreachable }

    private(set) var url: URL?
    private(set) var name: String?
    private(set) var status: Status = .notChosen

    /// True when the chosen printer looks like a Canon G3000-series model.
    var isCanonG30x0: Bool { name.map(PrinterChooser.isCanonG30x0) ?? false }

    func load(settings: AppSettings) {
        url = settings.printerURL.isEmpty ? nil : URL(string: settings.printerURL)
        name = settings.printerName.isEmpty ? nil : settings.printerName
        status = url == nil ? .notChosen : status
    }

    /// Checks the remembered printer is switched on and reachable.
    func check() async {
        guard let url else {
            status = .notChosen
            return
        }
        status = .checking
        let printer = UIPrinter(url: url)
        let available = await PrintService.contact(printer)
        guard url == self.url else { return }
        status = available ? .ready : .unreachable
        if available, !printer.displayName.isEmpty { name = printer.displayName }
    }

    func choose(settings: AppSettings) async {
        guard let printer = await PrintService.pickPrinter(current: url) else { return }
        await remember(printer.url, settings: settings, displayName: printer.displayName)
    }

    func remember(_ printerURL: URL, settings: AppSettings, displayName: String? = nil) async {
        if printerURL != url || name == nil {
            url = printerURL
            let printer = UIPrinter(url: printerURL)
            var newName = displayName ?? ""
            if newName.isEmpty, await PrintService.contact(printer) { newName = printer.displayName }
            name = newName.isEmpty ? printerURL.host ?? "Printer" : newName
        }
        status = .ready
        settings.printerURL = printerURL.absoluteString
        settings.printerName = name ?? ""
    }
}
