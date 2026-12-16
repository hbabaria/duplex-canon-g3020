import PDFKit
import UIKit
import WebKit

/// Lays out Word, Excel, PowerPoint, Pages, Numbers, Keynote and web pages
/// on A4 using the system web view, which can display these files on iPadOS.
@MainActor
final class WebDocumentRenderer: NSObject, WKNavigationDelegate {
    /// Margin around web content: 1.5 cm.
    static let margin: CGFloat = 42.5

    private var continuation: CheckedContinuation<Void, Error>?

    static func pdf(from url: URL) async throws -> PDFDocument {
        try await WebDocumentRenderer().render(url)
    }

    private func render(_ source: URL) async throws -> PDFDocument {
        let name = source.lastPathComponent
        let fileManager = FileManager.default

        // Work on a private copy so the web view may read it.
        let folder = DocumentConverter.temporaryFolder
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: folder) }
        let copy = folder.appendingPathComponent(name)
        do {
            try fileManager.copyItem(at: source, to: copy)
        } catch {
            throw ConversionError.unreadable(name)
        }

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let webView = WKWebView(frame: CGRect(origin: .zero, size: PDFRendering.a4), configuration: configuration)
        webView.navigationDelegate = self
        webView.isUserInteractionEnabled = false
        webView.alpha = 0.01
        // Some formats only lay out inside a window, so add it out of sight.
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        window?.insertSubview(webView, at: 0)
        defer { webView.removeFromSuperview() }

        let timeout = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 90 * 1_000_000_000)
            if !Task.isCancelled { self?.finish(ConversionError.webFailed(name)) }
        }
        defer { timeout.cancel() }
        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                self.continuation = continuation
                webView.loadFileURL(copy, allowingReadAccessTo: folder)
            }
        } catch {
            throw ConversionError.webFailed(name)
        }
        // Office files finish drawing a moment after loading.
        try? await Task.sleep(nanoseconds: 1_500_000_000)

        let paper = CGRect(origin: .zero, size: PDFRendering.a4)
        let renderer = FixedPaperRenderer(paper: paper,
                                          printable: paper.insetBy(dx: Self.margin, dy: Self.margin))
        renderer.addPrintFormatter(webView.viewPrintFormatter(), startingAtPageAt: 0)
        let pageCount = renderer.numberOfPages
        guard pageCount > 0 else { throw ConversionError.empty(name) }

        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, paper, nil)
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: pageCount))
        for index in 0..<pageCount {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: index, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()

        guard let document = PDFDocument(data: data as Data), document.pageCount > 0 else {
            throw ConversionError.webFailed(name)
        }
        return document
    }

    private func finish(_ error: Error?) {
        guard let continuation else { return }
        self.continuation = nil
        if let error {
            continuation.resume(throwing: error)
        } else {
            continuation.resume()
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finish(nil)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(error)
    }

    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        finish(error)
    }
}

/// A page renderer with a fixed A4 paper size, for making PDFs.
final class FixedPaperRenderer: UIPrintPageRenderer {
    private let paper: CGRect
    private let printable: CGRect

    init(paper: CGRect, printable: CGRect) {
        self.paper = paper
        self.printable = printable
        super.init()
    }

    override var paperRect: CGRect { paper }
    override var printableRect: CGRect { printable }
}
