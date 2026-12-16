import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Left side of the window: choosing files, the summary and the sheet map.
struct DocumentPanel: View {
    @Environment(DuplexJob.self) private var job
    @Environment(AppSettings.self) private var settings
    @Binding var showTestPrint: Bool

    @State private var isImporting = false
    @State private var isDropTargeted = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SectionTitle("Your document", systemImage: "doc.on.doc")
                if job.files.isEmpty {
                    dropZone
                } else {
                    fileList
                    summary
                    SheetMapView()
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay {
            if isDropTargeted && !job.files.isEmpty {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Brand.blue, style: StrokeStyle(lineWidth: 3, dash: [10, 8]))
                    .background(Brand.blue.opacity(0.06))
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            if job.isLoading {
                VStack(spacing: 12) {
                    ProgressView().controlSize(.large)
                    Text("Preparing your document…").font(.title3)
                }
                .padding(28)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            let fileURLs = urls.filter(\.isFileURL)
            guard !fileURLs.isEmpty else { return false }
            Task { await job.add(fileURLs) }
            return true
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
        .fileImporter(isPresented: $isImporting,
                      allowedContentTypes: DocumentConverter.acceptedTypes,
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                Task { await job.add(urls) }
            case .failure(let error):
                job.alert = AppAlert(title: "Couldn't open the files", message: error.localizedDescription)
            }
        }
        .disabled(job.isLoading)
    }

    // MARK: - Empty state

    private var dropZone: some View {
        VStack(spacing: 16) {
            Image(systemName: "arrow.down.doc.fill")
                .font(.system(size: 60))
                .foregroundStyle(Brand.blue)
            Text("Drop files here")
                .font(.title.weight(.bold))
            Text("PDF, pictures, text, RTF, Word, ODT or web pages.\nAdd several files to print them as one job, in the order you add them.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if DocumentConverter.isLibreOfficeInstalled {
                Label("LibreOffice found: Excel, PowerPoint and other files work too.", systemImage: "checkmark.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Button {
                isImporting = true
            } label: {
                Label("Choose Files…", systemImage: "folder")
                    .padding(.horizontal, 24)
            }
            .buttonStyle(BigButtonStyle(color: Brand.blue))
            .frame(maxWidth: 280)
            .keyboardShortcut("o", modifiers: .command)
            Button("Or load the 4-page test print") {
                job.loadTestDocument()
            }
            .buttonStyle(.link)
            .font(.body)
        }
        .padding(36)
        .frame(maxWidth: .infinity, minHeight: 380)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(isDropTargeted ? Brand.blue.opacity(0.12) : Color.secondary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(isDropTargeted ? Brand.blue : Color.secondary.opacity(0.45),
                              style: StrokeStyle(lineWidth: 2.5, dash: [10, 8]))
        )
    }

    // MARK: - Files

    private var fileList: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(job.files.enumerated()), id: \.element.id) { index, file in
                HStack(spacing: 12) {
                    Text("\(index + 1)")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 22)
                    Image(nsImage: icon(for: file))
                        .resizable()
                        .frame(width: 34, height: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(file.name)
                            .font(.headline)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(file.pageCount.counted("page"))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if job.files.count > 1 {
                        Button { job.move(file, by: -1) } label: { Image(systemName: "chevron.up") }
                            .disabled(index == 0)
                            .help("Move up")
                        Button { job.move(file, by: 1) } label: { Image(systemName: "chevron.down") }
                            .disabled(index == job.files.count - 1)
                            .help("Move down")
                    }
                    Button { job.remove(file) } label: {
                        Image(systemName: "xmark.circle.fill").font(.title3)
                    }
                    .help("Remove")
                }
                .buttonStyle(.borderless)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
            }
            HStack {
                Button {
                    isImporting = true
                } label: {
                    Label("Add Files…", systemImage: "plus")
                }
                .keyboardShortcut("o", modifiers: .command)
                Button("Clear", role: .destructive) { job.clear() }
                Spacer()
                Text("Tip: drop more files anywhere here")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .controlSize(.large)
        }
    }

    private func icon(for file: DuplexJob.SourceFile) -> NSImage {
        if let url = file.url {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSApplication.shared.applicationIconImage
    }

    // MARK: - Summary

    @ViewBuilder
    private var summary: some View {
        let plan = job.plan(for: settings)
        HStack(spacing: 32) {
            stat(plan.pageCount, plan.pageCount == 1 ? "page" : "pages")
            stat(plan.sheetCount, plan.sheetCount == 1 ? "sheet of paper" : "sheets of paper")
            Spacer()
        }
        if job.isTestDocument {
            NoteView(systemImage: "checkmark.seal.fill", color: Brand.blue,
                     text: "This is the test print. Follow the three steps on the right, then check the two sheets.")
            Button("How to check the test print") { showTestPrint = true }
                .buttonStyle(.link)
        }
        let batches = job.batchCount(settings: settings)
        if batches > 1 {
            NoteView(systemImage: "square.stack.3d.up.fill", color: Brand.blue,
                     text: "Long document: printed in \(batches) batches of up to \(settings.batchSheets) sheets, so a paper jam only spoils one batch. You can change this in Settings.")
        }
        if plan.pageCount == 1 {
            NoteView(systemImage: "info.circle.fill", color: Brand.blue,
                     text: "This document has only one page, so there's no side 2. Just print side 1.")
        } else if plan.addsBlankPage {
            NoteView(systemImage: "doc.badge.plus", color: Brand.yellow,
                     text: "Odd number of pages: the last sheet gets a blank back, so the whole stack goes through again and comes out together.")
        } else if plan.removeLastSheetBeforeSide2 {
            NoteView(systemImage: "exclamationmark.triangle.fill", color: .orange,
                     text: "Odd number of pages: take the last sheet (page \(plan.pageCount)) out of the stack before you print side 2.")
        }
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(value)")
                .font(.system(size: 44, weight: .bold, design: .rounded))
            Text(label)
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Sheet map

struct SheetMapView: View {
    @Environment(DuplexJob.self) private var job
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let plan = job.plan(for: settings)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle("Sheet map", systemImage: "square.grid.2x2")
                Spacer()
                legend(Brand.blue, "Front (side 1)")
                legend(Brand.yellow, "Back (side 2)")
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 214, maximum: 280), spacing: 16)], spacing: 16) {
                ForEach(plan.sheets) { sheet in
                    SheetCard(sheet: sheet)
                }
            }
        }
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).strokeBorder(color, lineWidth: 3).frame(width: 14, height: 18)
            Text(text).font(.callout).foregroundStyle(.secondary)
        }
    }
}

struct SheetCard: View {
    let sheet: SheetLayout

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Sheet \(sheet.number)")
                .font(.headline)
            HStack(spacing: 12) {
                PageThumb(slot: .page(sheet.front), isFront: true)
                PageThumb(slot: sheet.back, isFront: false)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.secondary.opacity(0.2)))
    }
}

struct PageThumb: View {
    let slot: SideSlot?
    let isFront: Bool

    @Environment(DuplexJob.self) private var job
    @State private var image: NSImage?

    private var color: Color { isFront ? Brand.blue : Brand.yellow }

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                RoundedRectangle(cornerRadius: 4).fill(Color.white)
                switch slot {
                case .some(.page):
                    if let image {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFit()
                            .padding(3)
                    } else {
                        ProgressView().controlSize(.small)
                    }
                case .some(.blank):
                    Text("Blank")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.gray)
                case .none:
                    Text("Nothing\nprinted")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color.gray)
                }
            }
            .frame(width: 88, height: 124)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(color, lineWidth: 3))
            Text(caption)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .onAppear(perform: loadImage)
        .onChange(of: reloadKey) { loadImage() }
    }

    private var reloadKey: String { "\(job.revision)-\(String(describing: slot))" }

    private var caption: String {
        let side = isFront ? "Front" : "Back"
        switch slot {
        case .some(.page(let number)): return "\(side) · page \(number)"
        case .some(.blank): return "\(side) · blank"
        case .none: return "\(side) · none"
        }
    }

    private func loadImage() {
        if case .some(.page(let number)) = slot {
            image = job.thumbnail(forPage: number)
        } else {
            image = nil
        }
    }
}
