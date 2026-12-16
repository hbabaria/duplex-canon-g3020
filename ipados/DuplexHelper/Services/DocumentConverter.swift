import ImageIO
import PDFKit
import UIKit
import UniformTypeIdentifiers

/// Problems turning a file into printable PDF pages.
enum ConversionError: LocalizedError {
    case unreadable(String)
    case passwordProtected(String)
    case printingNotAllowed(String)
    case empty(String)
    case unsupported(String)
    case webFailed(String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let name):
            return "“\(name)” couldn't be read. It may be damaged, still downloading from iCloud, or not the kind of file its name suggests."
        case .passwordProtected(let name):
            return "“\(name)” is protected with a password, and Duplex Helper didn't get the right one. Try adding it again."
        case .printingNotAllowed(let name):
            return "“\(name)” doesn't allow printing. Ask whoever sent it for a copy without restrictions."
        case .empty(let name):
            return "“\(name)” has no pages to print."
        case .unsupported(let name):
            return "Duplex Helper can't open “\(name)”. Open it in the app that made it, export or share it as a PDF, and add the PDF."
        case .webFailed(let name):
            return "“\(name)” couldn't be turned into pages. Open it in Word, Pages or the app that made it, export it as a PDF, and add the PDF instead."
        }
    }
}

/// Turns supported files into PDF documents.
enum DocumentConverter {
    /// Margin used for text documents: 2 cm.
    static let textMargin: CGFloat = 56.69
    /// Margin around pictures: 1 cm.
    static let imageMargin: CGFloat = 28.35

    /// Office and iWork files, which iPadOS can show but not edit.
    /// They are laid out on A4 by the system's web view.
    static let officeExtensions: Set<String> = [
        "doc", "docx", "xls", "xlsx", "ppt", "pptx", "pages", "numbers", "key"
    ]

    /// Types offered in the Files picker and accepted by drag and drop.
    static var acceptedTypes: [UTType] {
        var types: [UTType] = [.pdf, .image, .plainText, .rtf, .rtfd, .flatRTFD, .html, .webArchive]
        let named = ["com.microsoft.word.doc",
                     "org.openxmlformats.wordprocessingml.document",
                     "com.microsoft.excel.xls",
                     "org.openxmlformats.spreadsheetml.sheet",
                     "com.microsoft.powerpoint.ppt",
                     "org.openxmlformats.presentationml.presentation",
                     "com.apple.iwork.pages.sls-document",
                     "com.apple.iwork.pages.pages",
                     "com.apple.iwork.numbers.sffnumbers",
                     "com.apple.iwork.numbers.numbers",
                     "com.apple.iwork.keynote.sffkey",
                     "com.apple.iwork.keynote.key"].compactMap { UTType($0) }
        types.append(contentsOf: named)
        types.append(contentsOf: officeExtensions.sorted().compactMap { UTType(filenameExtension: $0) })
        var unique: [UTType] = []
        for type in types where !unique.contains(type) { unique.append(type) }
        return unique
    }

    enum Kind {
        case pdf
        case image
        case plainText
        case attributed(NSAttributedString.DocumentType)
        case web
    }

    static func kind(of url: URL) -> Kind? {
        let ext = url.pathExtension.lowercased()
        if officeExtensions.contains(ext) { return .web }
        let type = (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType
            ?? UTType(filenameExtension: ext)
        guard let type else { return nil }
        if type.conforms(to: .pdf) { return .pdf }
        if type.conforms(to: .image) { return .image }
        if type.conforms(to: .rtfd) || type.conforms(to: .flatRTFD) { return .attributed(.rtfd) }
        if type.conforms(to: .rtf) { return .attributed(.rtf) }
        if type.conforms(to: .html) || type.conforms(to: .webArchive) { return .web }
        if type.conforms(to: .plainText) { return .plainText }
        if acceptedTypes.contains(where: { type.conforms(to: $0) && $0 != .image }) { return .web }
        return nil
    }

    /// Converts one file. `askPassword` is called with the file name and
    /// whether an earlier try failed; it returns `nil` if the user cancels.
    @MainActor
    static func convert(_ url: URL,
                        askPassword: @escaping (String, Bool) async -> String?) async throws -> PDFDocument {
        let name = url.lastPathComponent
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            throw ConversionError.unreadable(name)
        }
        guard let kind = kind(of: url) else { throw ConversionError.unsupported(name) }

        let document: PDFDocument
        switch kind {
        case .pdf:
            document = try await openPDF(url, askPassword: askPassword)
        case .image:
            document = try imagePDF(url)
        case .plainText:
            document = try textPDF(url)
        case .attributed(let type):
            document = try attributedPDF(url, type: type)
        case .web:
            document = try await WebDocumentRenderer.pdf(from: url)
        }
        guard document.pageCount > 0 else { throw ConversionError.empty(name) }
        return document
    }

    // MARK: - PDF

    @MainActor
    static func openPDF(_ url: URL,
                        askPassword: (String, Bool) async -> String?) async throws -> PDFDocument {
        let name = url.lastPathComponent
        guard let document = PDFDocument(url: url) else { throw ConversionError.unreadable(name) }

        if document.isLocked, !document.unlock(withPassword: "") {
            var unlocked = false
            for attempt in 1...3 {
                guard let password = await askPassword(name, attempt > 1) else { break }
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

    // MARK: - Text and RTF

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
            .font: UIFont.monospacedSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.black,
            .paragraphStyle: paragraph
        ])
        return try paginate(attributed)
    }

    static func attributedPDF(_ url: URL, type: NSAttributedString.DocumentType) throws -> PDFDocument {
        let name = url.lastPathComponent
        let attributed: NSAttributedString
        do {
            attributed = try NSAttributedString(url: url,
                                                options: [.documentType: type],
                                                documentAttributes: nil)
        } catch {
            throw ConversionError.unreadable(name)
        }
        let hasPictures = attributed.containsAttachments(in: NSRange(location: 0, length: attributed.length))
        guard attributed.string.contains(where: { !$0.isWhitespace }) || hasPictures else {
            throw ConversionError.empty(name)
        }
        return try paginate(attributed)
    }

    /// Lays text out on A4 pages with 2 cm margins.
    static func paginate(_ text: NSAttributedString) throws -> PDFDocument {
        let storage = NSTextStorage(attributedString: text)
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

        let origin = CGPoint(x: textMargin, y: textMargin)
        return try PDFRendering.makePDF(pageCount: containers.count) { context, index in
            PDFRendering.drawFlipped(in: context) {
                let range = layout.glyphRange(for: containers[index])
                layout.drawBackground(forGlyphRange: range, at: origin)
                layout.drawGlyphs(forGlyphRange: range, at: origin)
            }
        }
    }

    // MARK: - Drag and drop

    /// Where dropped files are copied while they are converted.
    static var temporaryFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("DuplexHelper", isDirectory: true)
    }

    static func clearTemporaryFiles() {
        try? FileManager.default.removeItem(at: temporaryFolder)
    }

    /// Copies dropped items to temporary files, keeping their names.
    @MainActor
    static func copyFiles(from providers: [NSItemProvider]) async -> (urls: [URL], problems: [String]) {
        var urls: [URL] = []
        var problems: [String] = []
        let accepted = acceptedTypes
        for provider in providers {
            let registered = provider.registeredTypeIdentifiers.compactMap { UTType($0) }
            // Prefer a PDF if the item offers one, then the item's own order.
            let candidates = registered.filter { type in accepted.contains { type.conforms(to: $0) } }
            guard let type = candidates.first(where: { $0.conforms(to: .pdf) }) ?? candidates.first else {
                problems.append(ConversionError.unsupported(provider.suggestedName ?? "That item").localizedDescription)
                continue
            }
            do {
                urls.append(try await copy(provider, as: type))
            } catch {
                problems.append(ConversionError.unreadable(provider.suggestedName ?? "That item").localizedDescription)
            }
        }
        return (urls, problems)
    }

    private static func copy(_ provider: NSItemProvider, as type: UTType) async throws -> URL {
        let folder = temporaryFolder.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let suggested = provider.suggestedName

        return try await withCheckedThrowingContinuation { continuation in
            _ = provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { temporary, error in
                guard let temporary else {
                    continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown))
                    return
                }
                // The temporary file is deleted when this handler returns, so copy it now.
                var name = suggested ?? temporary.deletingPathExtension().lastPathComponent
                let ext = temporary.pathExtension.isEmpty
                    ? (type.preferredFilenameExtension ?? "")
                    : temporary.pathExtension
                if !ext.isEmpty, (name as NSString).pathExtension.lowercased() != ext.lowercased() {
                    name += "." + ext
                }
                name = name.replacingOccurrences(of: "/", with: "-")
                let destination = folder.appendingPathComponent(name)
                do {
                    try FileManager.default.copyItem(at: temporary, to: destination)
                    continuation.resume(returning: destination)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
