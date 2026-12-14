import AppKit
import ImageIO
import PDFKit
import UniformTypeIdentifiers

/// Problems turning a file into printable PDF pages.
enum ConversionError: LocalizedError {
    case unreadable(String)
    case passwordProtected(String)
    case printingNotAllowed(String)
    case empty(String)
    case unsupported(String)
    case libreOfficeFailed(String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let name):
            return "“\(name)” couldn't be read. It may be damaged, still downloading, or not the kind of file its name suggests."
        case .passwordProtected(let name):
            return "“\(name)” is protected with a password. Open it in Preview, enter the password, choose File > Export as PDF, and add the exported copy."
        case .printingNotAllowed(let name):
            return "“\(name)” doesn't allow printing. Ask whoever sent it for a copy without restrictions."
        case .empty(let name):
            return "“\(name)” has no pages to print."
        case .unsupported(let name):
            return "Duplex Helper can't open “\(name)”. Save it as a PDF first, or install LibreOffice (in Applications) to open Excel, PowerPoint and other files."
        case .libreOfficeFailed(let name):
            return "LibreOffice couldn't convert “\(name)”. Open it in LibreOffice, choose File > Export as PDF, and add the PDF instead."
        }
    }
}

/// Turns supported files into PDF documents.
enum DocumentConverter {
    static let libreOfficeExecutable = URL(fileURLWithPath: "/Applications/LibreOffice.app/Contents/MacOS/soffice")

    static var isLibreOfficeInstalled: Bool {
        FileManager.default.isExecutableFile(atPath: libreOfficeExecutable.path)
    }

    /// Margin used for text documents: 2 cm.
    static let textMargin: CGFloat = 56.69
    /// Margin around pictures: 1 cm.
    static let imageMargin: CGFloat = 28.35

    /// Types offered in the Open panel.
    static var acceptedTypes: [UTType] {
        var types: [UTType] = [.pdf, .image, .plainText, .rtf, .rtfd, .flatRTFD, .html]
        let wordTypes = ["com.microsoft.word.doc",
                         "org.openxmlformats.wordprocessingml.document",
                         "org.oasis-open.opendocument.text"].compactMap { UTType($0) }
        types.append(contentsOf: wordTypes)
        types.append(contentsOf: ["doc", "docx", "odt"].compactMap { UTType(filenameExtension: $0) })
        if isLibreOfficeInstalled {
            types.append(contentsOf: [.spreadsheet, .presentation, .content, .data])
        }
        return types
    }

    enum Kind {
        case pdf
        case image
        case plainText
        case attributed(NSAttributedString.DocumentType)
        case libreOffice
    }

    static func kind(of url: URL) -> Kind? {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "doc": return .attributed(.docFormat)
        case "docx": return .attributed(.officeOpenXML)
        case "odt": return .attributed(.openDocument)
        default: break
        }
        let type = (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType
            ?? UTType(filenameExtension: ext)
        if let type {
            if type.conforms(to: .pdf) { return .pdf }
            if type.conforms(to: .image) { return .image }
            if type.conforms(to: .rtfd) || type.conforms(to: .flatRTFD) { return .attributed(.rtfd) }
            if type.conforms(to: .rtf) { return .attributed(.rtf) }
            if type.conforms(to: .html) { return .attributed(.html) }
            if type.conforms(to: .plainText) { return .plainText }
        }
        return isLibreOfficeInstalled ? .libreOffice : nil
    }

    /// Converts one file. Runs on the main actor because HTML and Word
    /// import in AppKit must happen there.
    @MainActor
    static func convert(_ url: URL) async throws -> PDFDocument {
        let name = url.lastPathComponent
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            throw ConversionError.unreadable(name)
        }
        guard let kind = kind(of: url) else { throw ConversionError.unsupported(name) }

        let document: PDFDocument
        switch kind {
        case .pdf:
            document = try openPDF(url)
        case .image:
            document = try imagePDF(url)
        case .plainText:
            document = try textPDF(url)
        case .attributed(let type):
            do {
                document = try attributedPDF(url, type: type)
            } catch let error as ConversionError {
                throw error
            } catch {
                guard isLibreOfficeInstalled else { throw ConversionError.unreadable(name) }
                document = try await libreOfficePDF(url)
            }
        case .libreOffice:
            document = try await libreOfficePDF(url)
        }
        guard document.pageCount > 0 else { throw ConversionError.empty(name) }
        return document
    }

    // MARK: - PDF

    @MainActor
    static func openPDF(_ url: URL) throws -> PDFDocument {
        let name = url.lastPathComponent
        guard let document = PDFDocument(url: url) else { throw ConversionError.unreadable(name) }

        if document.isLocked, !document.unlock(withPassword: "") {
            var unlocked = false
            for attempt in 1...3 {
                guard let password = askPassword(for: name, retry: attempt > 1) else { break }
                if document.unlock(withPassword: password) {
                    unlocked = true
                    break
                }
            }
            guard unlocked else { throw ConversionError.passwordProtected(name) }
        }
        guard document.allowsPrinting else { throw ConversionError.printingNotAllowed(name) }
        guard document.pageCount > 0 else { throw ConversionError.empty(name) }
        return document
    }

    @MainActor
    private static func askPassword(for name: String, retry: Bool) -> String? {
        let alert = NSAlert()
        alert.messageText = retry ? "That password didn't work" : "“\(name)” is password-protected"
        alert.informativeText = "Enter the password to open it for printing."
        alert.addButton(withTitle: "Open")
        alert.addButton(withTitle: "Cancel")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        return alert.runModal() == .alertFirstButtonReturn ? field.stringValue : nil
    }

    // MARK: - Images

    /// One picture per A4 page, centred; turned sideways if wider than tall.
    static func imagePDF(_ url: URL) throws -> PDFDocument {
        let name = url.lastPathComponent
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4000
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              CGImageSourceGetCount(source) > 0,
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw ConversionError.unreadable(name)
        }

        let page = CGRect(origin: .zero, size: PDFRendering.a4)
        let area = page.insetBy(dx: imageMargin, dy: imageMargin)
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        let landscape = width > height
        // Size of the picture once it is turned to fit the portrait page.
        let turnedWidth = landscape ? height : width
        let turnedHeight = landscape ? width : height
        let scale = min(area.width / turnedWidth, area.height / turnedHeight)
        let drawSize = CGSize(width: width * scale, height: height * scale)

        return try PDFRendering.makePDF(pageCount: 1) { context, _ in
            context.interpolationQuality = .high
            context.translateBy(x: page.midX, y: page.midY)
            if landscape { context.rotate(by: .pi / 2) }
            context.draw(image, in: CGRect(x: -drawSize.width / 2, y: -drawSize.height / 2,
                                           width: drawSize.width, height: drawSize.height))
        }
    }

    // MARK: - Text and Word

    static func textPDF(_ url: URL) throws -> PDFDocument {
        let name = url.lastPathComponent
        var encoding = String.Encoding.utf8
        let text: String
        if let decoded = try? String(contentsOf: url, usedEncoding: &encoding) {
            text = decoded
        } else if let latin = try? String(contentsOf: url, encoding: .windowsCP1252) {
            text = latin
        } else {
            throw ConversionError.unreadable(name)
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ConversionError.empty(name)
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        let attributed = NSAttributedString(string: text, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: NSColor.black,
            .paragraphStyle: paragraph
        ])
        return try paginate(attributed)
    }

    @MainActor
    static func attributedPDF(_ url: URL, type: NSAttributedString.DocumentType) throws -> PDFDocument {
        let attributed = try NSAttributedString(url: url,
                                                options: [.documentType: type],
                                                documentAttributes: nil)
        let hasPictures = attributed.containsAttachments(in: NSRange(location: 0, length: attributed.length))
        guard attributed.string.contains(where: { !$0.isWhitespace }) || hasPictures else {
            throw ConversionError.empty(url.lastPathComponent)
        }
        return try paginate(attributed)
    }

    /// Lays text out on A4 pages with 2 cm margins.
    static func paginate(_ text: NSAttributedString) throws -> PDFDocument {
        let storage = NSTextStorage(attributedString: printable(text))
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)

        let pageSize = PDFRendering.a4
        let textSize = CGSize(width: pageSize.width - 2 * textMargin,
                              height: pageSize.height - 2 * textMargin)
        let totalGlyphs = layout.numberOfGlyphs
        var containers: [NSTextContainer] = []

        repeat {
            let container = NSTextContainer(size: textSize)
            container.lineFragmentPadding = 0
            layout.addTextContainer(container)
            containers.append(container)
            let range = layout.glyphRange(for: container)
            // Stop if nothing fits (e.g. a picture taller than the page) to avoid looping forever.
            if range.length == 0 && containers.count > 1 {
                layout.removeTextContainer(at: containers.count - 1)
                containers.removeLast()
                break
            }
            if NSMaxRange(range) >= totalGlyphs { break }
        } while containers.count < 5000

        let origin = NSPoint(x: textMargin, y: textMargin)
        return try PDFRendering.makePDF(pageCount: containers.count) { context, index in
            PDFRendering.drawFlipped(in: context) {
                let range = layout.glyphRange(for: containers[index])
                layout.drawBackground(forGlyphRange: range, at: origin)
                layout.drawGlyphs(forGlyphRange: range, at: origin)
            }
        }
    }

    /// Replaces system colours that follow dark mode (like "text colour")
    /// with black, so text never prints white.
    static func printable(_ text: NSAttributedString) -> NSAttributedString {
        let result = NSMutableAttributedString(attributedString: text)
        let whole = NSRange(location: 0, length: result.length)
        result.enumerateAttribute(.foregroundColor, in: whole) { value, range, _ in
            if let color = value as? NSColor, color.type == .catalog {
                result.addAttribute(.foregroundColor, value: NSColor.black, range: range)
            }
        }
        result.enumerateAttribute(.backgroundColor, in: whole) { value, range, _ in
            if let color = value as? NSColor, color.type == .catalog {
                result.removeAttribute(.backgroundColor, range: range)
            }
        }
        return result
    }

    // MARK: - LibreOffice

    @MainActor
    static func libreOfficePDF(_ url: URL) async throws -> PDFDocument {
        let name = url.lastPathComponent
        let data = try await runLibreOffice(on: url)
        guard let document = PDFDocument(data: data) else { throw ConversionError.libreOfficeFailed(name) }
        return document
    }

    /// Converts a file with LibreOffice in headless mode and returns the PDF data.
    static func runLibreOffice(on url: URL) async throws -> Data {
        let name = url.lastPathComponent
        let fileManager = FileManager.default
        let workDir = fileManager.temporaryDirectory
            .appendingPathComponent("DuplexHelper-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: workDir, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workDir) }

        // A private profile lets this run even while LibreOffice is open.
        let profile = workDir.appendingPathComponent("profile", isDirectory: true)
        let process = Process()
        process.executableURL = libreOfficeExecutable
        process.arguments = [
            "-env:UserInstallation=\(profile.absoluteString)",
            "--headless", "--norestore", "--nolockcheck",
            "--convert-to", "pdf",
            "--outdir", workDir.path,
            url.path
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        let timeout = Task.detached {
            try await Task.sleep(nanoseconds: 180 * 1_000_000_000)
            if process.isRunning { process.terminate() }
        }
        defer { timeout.cancel() }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            process.terminationHandler = { _ in continuation.resume() }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: ConversionError.libreOfficeFailed(name))
            }
        }

        guard process.terminationStatus == 0,
              let output = try? fileManager.contentsOfDirectory(at: workDir, includingPropertiesForKeys: nil)
                .first(where: { $0.pathExtension.lowercased() == "pdf" }),
              let data = try? Data(contentsOf: output) else {
            throw ConversionError.libreOfficeFailed(name)
        }
        return data
    }
}
