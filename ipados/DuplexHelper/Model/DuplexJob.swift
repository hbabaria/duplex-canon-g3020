import Observation
import PDFKit
import SwiftUI
import UIKit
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
    let id = UUID()
    let title: String
    let message: String
}

/// A question for the user: the password of a protected PDF.
struct PasswordRequest: Identifiable {
    let id = UUID()
    let fileName: String
    let isRetry: Bool
}

/// A side PDF waiting to be saved with the Files picker.
struct ExportRequest {
    let file: PDFFile
    let name: String
}

/// PDF data in the form the Files "Save" picker needs.
struct PDFFile: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }

    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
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
    private(set) var isPrinting = false
    var step: Step = .side1
    var alert: AppAlert?
    var passwordRequest: PasswordRequest?
    var exportRequest: ExportRequest?

    @ObservationIgnored private var thumbnailCache: [Int: UIImage] = [:]
    @ObservationIgnored private var passwordContinuation: CheckedContinuation<String?, Never>?

    var pageCount: Int { document?.pageCount ?? 0 }
    var hasDocument: Bool { pageCount > 0 }

    /// A name for print jobs and saved files.
    var jobName: String {
        guard let first = files.first else { return "Document" }
        let base = (first.name as NSString).deletingPathExtension
        return files.count == 1 ? base : "\(base) and \(files.count - 1) more"
    }

    func plan(for settings: AppSettings) -> DuplexPlan {
        DuplexPlan(pageCount: pageCount,
                   addBlankBack: settings.addBlankBack,
                   reverseSide2: settings.reverseSide2)
    }

    // MARK: - Files

    /// Converts and appends files, in the order given.
    @MainActor
    func add(_ urls: [URL]) async {
        guard !urls.isEmpty, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        var problems: [String] = []
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let pdf = try await DocumentConverter.convert(url) { [weak self] name, isRetry in
                    await self?.askPassword(for: name, isRetry: isRetry)
                }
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
        report(problems)
    }

    /// Adds files dragged in from Files, Mail, Photos and other apps.
    @MainActor
    func add(_ providers: [NSItemProvider]) async {
        isLoading = true
        let (urls, problems) = await DocumentConverter.copyFiles(from: providers)
        isLoading = false
        report(problems)
        await add(urls)
    }

    private func report(_ problems: [String]) {
        guard !problems.isEmpty else { return }
        alert = AppAlert(
            title: problems.count == 1 ? "A file couldn't be added" : "\(problems.count) files couldn't be added",
            message: problems.joined(separator: "\n\n")
        )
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

    // MARK: - Passwords

    @MainActor
    private func askPassword(for name: String, isRetry: Bool) async -> String? {
        await withCheckedContinuation { continuation in
            passwordContinuation = continuation
            passwordRequest = PasswordRequest(fileName: name, isRetry: isRetry)
        }
    }

    /// Called by the password alert; `nil` means Cancel.
    func answerPassword(_ password: String?) {
        passwordRequest = nil
        let continuation = passwordContinuation
        passwordContinuation = nil
        continuation?.resume(returning: password)
    }

    // MARK: - Thumbnails

    func thumbnail(forPage number: Int) -> UIImage? {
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
            return SidePDFBuilder.build(from: document, slots: plan.side1.map { SideSlot.page($0) })
        case .two:
            guard plan.needsSecondSide else { return nil }
            return SidePDFBuilder.build(from: document, slots: plan.side2)
        }
    }

    /// Prints one side and moves to the next step if it went to the printer.
    @MainActor
    func printSide(_ side: PrintSide, settings: AppSettings, printers: PrinterStore) async {
        guard !isPrinting, let pdf = sideDocument(side, settings: settings) else { return }
        isPrinting = true
        defer { isPrinting = false }

        let savedPrinter = printers.url
        let outcome = await PrintService.print(pdf,
                                               printerURL: savedPrinter,
                                               showDialog: settings.showPrintDialog || savedPrinter == nil,
                                               jobName: "\(jobName) – side \(side.number)")
        if let used = outcome.printerURL {
            await printers.remember(used, settings: settings)
        }

        switch outcome.result {
        case .printed:
            switch side {
            case .one: step = plan(for: settings).needsSecondSide ? .flip : .done
            case .two: step = .done
            }
        case .cancelled:
            break
        case .printerMissing:
            let name = printers.name ?? "The printer"
            alert = AppAlert(
                title: "Can't reach \(name)",
                message: "Make sure the printer is switched on and connected to the same Wi-Fi as this iPad. Or turn on “Show print options” and pick another printer."
            )
        case .failed(let reason):
            alert = AppAlert(title: "Printing didn't start",
                             message: (reason.map { $0 + "\n\n" } ?? "")
                                + "Try again, or save the side as a PDF and print it from the Files app.")
        }
    }

    func save(_ side: PrintSide, settings: AppSettings) {
        guard let pdf = sideDocument(side, settings: settings), let data = pdf.dataRepresentation() else {
            alert = AppAlert(title: "Couldn't make the PDF", message: "Try again after adding the document once more.")
            return
        }
        exportRequest = ExportRequest(file: PDFFile(data: data), name: "\(jobName) – side \(side.number)")
    }
}
