import AppKit
import Observation
import PDFKit
import UniformTypeIdentifiers

/// The four stages of a manual duplex job.
enum Step: Int, CaseIterable, Identifiable, Comparable {
    case side1, flip, side2, done

    var id: Int { rawValue }

    static func < (lhs: Step, rhs: Step) -> Bool { lhs.rawValue < rhs.rawValue }
}

enum PrintSide {
    case one, two

    var number: Int { self == .one ? 1 : 2 }
}

/// An error or notice shown to the user.
struct AppAlert: Identifiable {
    enum Action { case none, openPrinterSettings }

    let id = UUID()
    let title: String
    let message: String
    var action: Action = .none

    static let noPrinter = AppAlert(
        title: "No printer found",
        message: "Duplex Helper can't find a printer. Add your Canon G3020 in System Settings > Printers & Scanners, then come back and try again.",
        action: .openPrinterSettings
    )
}

/// The document being printed and where the user is in the steps.
@Observable
final class DuplexJob {
    struct SourceFile: Identifiable {
        let id = UUID()
        let url: URL?
        let name: String
        let pdf: PDFDocument

        var pageCount: Int { pdf.pageCount }
    }

    private(set) var files: [SourceFile] = []
    private(set) var document: PDFDocument?
    /// Bumped whenever `document` changes, so thumbnails reload.
    private(set) var revision = 0
    private(set) var isTestDocument = false
    private(set) var isLoading = false
    var step: Step = .side1
    var alert: AppAlert?

    @ObservationIgnored private var thumbnailCache: [Int: NSImage] = [:]

    var pageCount: Int { document?.pageCount ?? 0 }
    var hasDocument: Bool { pageCount > 0 }

    /// A name for print jobs and saved files.
    var jobName: String {
        guard let first = files.first else { return "Document" }
        let base = first.url?.deletingPathExtension().lastPathComponent ?? first.name
        return files.count == 1 ? base : "\(base) and \(files.count - 1) more"
    }

    func plan(for settings: AppSettings) -> DuplexPlan {
        DuplexPlan(pageCount: pageCount,
                   addBlankBack: settings.addBlankBack,
                   reverseSide2: settings.reverseSide2,
                   pageOneOnTop: settings.pageOneOnTop)
    }

    // MARK: - Files

    /// Converts and appends files, in the order given.
    @MainActor
    func add(_ urls: [URL]) async {
        guard !urls.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }

        var problems: [String] = []
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let pdf = try await DocumentConverter.convert(url)
                if isTestDocument {
                    files.removeAll()
                    isTestDocument = false
                }
                files.append(SourceFile(url: url, name: url.lastPathComponent, pdf: pdf))
            } catch {
                problems.append(error.localizedDescription)
            }
        }
        rebuild()

        if !problems.isEmpty {
            alert = AppAlert(
                title: problems.count == 1 ? "A file couldn't be added" : "\(problems.count) files couldn't be added",
                message: problems.joined(separator: "\n\n")
            )
        }
    }

    func remove(_ file: SourceFile) {
        files.removeAll { $0.id == file.id }
        if files.isEmpty { isTestDocument = false }
        rebuild()
    }

    func move(_ file: SourceFile, by offset: Int) {
        guard let index = files.firstIndex(where: { $0.id == file.id }) else { return }
        let target = index + offset
        guard files.indices.contains(target) else { return }
        files.swapAt(index, target)
        rebuild()
    }

    func clear() {
        files.removeAll()
        isTestDocument = false
        rebuild()
    }

    func loadTestDocument() {
        do {
            let pdf = try TestDocument.make()
            files = [SourceFile(url: nil, name: "Test print", pdf: pdf)]
            isTestDocument = true
            rebuild()
        } catch {
            alert = AppAlert(title: "Couldn't make the test print", message: error.localizedDescription)
        }
    }

    private func rebuild() {
        if files.isEmpty {
            document = nil
        } else {
            let combined = PDFDocument()
            for file in files {
                for index in 0..<file.pdf.pageCount {
                    if let page = file.pdf.page(at: index)?.copy() as? PDFPage {
                        combined.insert(page, at: combined.pageCount)
                    }
                }
            }
            document = combined
        }
        thumbnailCache.removeAll()
        revision += 1
        step = .side1
    }

    // MARK: - Thumbnails

    func thumbnail(forPage number: Int) -> NSImage? {
        if let cached = thumbnailCache[number] { return cached }
        guard let page = document?.page(at: number - 1) else { return nil }
        let image = page.thumbnail(of: CGSize(width: 180, height: 254), for: .mediaBox)
        thumbnailCache[number] = image
        return image
    }

    // MARK: - Printing

    func sideDocument(_ side: PrintSide, settings: AppSettings) -> PDFDocument? {
        guard let document, hasDocument else { return nil }
        let plan = plan(for: settings)
        switch side {
        case .one:
            return SidePDFBuilder.build(from: document, slots: plan.firstRun)
        case .two:
            guard plan.needsSecondSide else { return nil }
            return SidePDFBuilder.build(from: document, slots: plan.secondRun)
        }
    }

    /// Prints one side and moves to the next step if it went to the printer.
    func printSide(_ side: PrintSide, settings: AppSettings, printerName: String?) {
        guard let pdf = sideDocument(side, settings: settings) else { return }
        guard let printerName, !printerName.isEmpty else {
            alert = .noPrinter
            return
        }
        let result = PrintService.print(pdf,
                                        printerName: printerName,
                                        showDialog: settings.showPrintDialog,
                                        jobTitle: "\(jobName) – side \(side.number)")
        switch result {
        case .printed:
            switch side {
            case .one: step = plan(for: settings).needsSecondSide ? .flip : .done
            case .two: step = .done
            }
        case .cancelled:
            break
        case .printerMissing:
            alert = AppAlert(
                title: "“\(printerName)” isn't available",
                message: "The printer may have been removed. Pick another printer at the top of the window, or add it again in System Settings > Printers & Scanners.",
                action: .openPrinterSettings
            )
        case .failed:
            alert = AppAlert(title: "Printing didn't start",
                             message: "macOS couldn't set up the print job. Try again, or save the side as a PDF and print it from Preview.")
        }
    }

    func save(_ side: PrintSide, settings: AppSettings) {
        guard let pdf = sideDocument(side, settings: settings) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "\(jobName) – side \(side.number).pdf"
        let plan = plan(for: settings)
        let odd = "the odd pages (1, 3, 5 …)"
        let even = "the even pages (2, 4, 6 …)"
        panel.message = "Step \(side == .one ? 1 : 3): "
            + ((side == .one) != plan.evenPagesFirst ? odd : even) + ", in print order"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if !pdf.write(to: url) {
            alert = AppAlert(title: "Couldn't save the PDF",
                             message: "Duplex Helper couldn't write to “\(url.lastPathComponent)”. Try another folder.")
        }
    }
}
