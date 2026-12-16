import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(DuplexJob.self) private var job
    @Environment(PrinterStore.self) private var printers
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.scenePhase) private var scenePhase

    @State private var showTestPrint = false
    @State private var showSettings = false
    @State private var tab = Tab.document
    @State private var password = ""

    enum Tab { case document, steps }

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar(showTestPrint: $showTestPrint, showSettings: $showSettings)
            Divider()
            if sizeClass == .compact {
                // Narrow window (Split View or Slide Over): one panel at a time.
                TabView(selection: $tab) {
                    DocumentPanel(showTestPrint: $showTestPrint)
                        .tabItem { Label("Document", systemImage: "doc.on.doc") }
                        .tag(Tab.document)
                    StepsPanel(showTestPrint: $showTestPrint)
                        .tabItem { Label("Print", systemImage: "printer") }
                        .tag(Tab.steps)
                }
            } else {
                HStack(spacing: 0) {
                    DocumentPanel(showTestPrint: $showTestPrint)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Divider()
                    StepsPanel(showTestPrint: $showTestPrint)
                        .frame(width: 440)
                        .frame(maxHeight: .infinity)
                }
            }
        }
        .sheet(isPresented: $showTestPrint) {
            TestPrintView()
                .environment(settings)
                .environment(job)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
                .environment(settings)
        }
        .alert(job.alert?.title ?? "", isPresented: alertIsPresented, presenting: job.alert) { _ in
            Button("OK", role: .cancel) {}
        } message: { alert in
            Text(alert.message)
        }
        .background {
            // A second alert needs its own view.
            Color.clear
                .alert(passwordTitle, isPresented: passwordIsPresented, presenting: job.passwordRequest) { _ in
                    SecureField("Password", text: $password)
                    Button("Open") {
                        job.answerPassword(password)
                        password = ""
                    }
                    Button("Cancel", role: .cancel) {
                        job.answerPassword(nil)
                        password = ""
                    }
                } message: { _ in
                    Text("Enter the password to open it for printing.")
                }
        }
        .fileExporter(isPresented: exportIsPresented,
                      document: job.exportRequest?.file,
                      contentType: .pdf,
                      defaultFilename: job.exportRequest?.name ?? "Duplex Helper") { result in
            if case .failure(let error) = result {
                job.alert = AppAlert(title: "Couldn't save the PDF", message: error.localizedDescription)
            }
            job.exportRequest = nil
        }
        .onChange(of: job.revision) {
            if sizeClass == .compact && job.hasDocument { tab = .steps }
        }
        .onAppear {
            printers.load(settings: settings)
            Task { await printers.check() }
            if !settings.hasSeenWelcome {
                settings.hasSeenWelcome = true
                showTestPrint = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await printers.check() } }
        }
    }

    private var passwordTitle: String {
        guard let request = job.passwordRequest else { return "" }
        return request.isRetry ? "That password didn't work" : "“\(request.fileName)” is password-protected"
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(get: { job.alert != nil },
                set: { if !$0 { job.alert = nil } })
    }

    /// The alert's buttons answer the request; dismissing does nothing more.
    private var passwordIsPresented: Binding<Bool> {
        Binding(get: { job.passwordRequest != nil }, set: { _ in })
    }

    private var exportIsPresented: Binding<Bool> {
        Binding(get: { job.exportRequest != nil },
                set: { if !$0 { job.exportRequest = nil } })
    }
}

struct HeaderBar: View {
    @Binding var showTestPrint: Bool
    @Binding var showSettings: Bool
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        HStack(spacing: 14) {
            Image("Logo")
                .resizable()
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
            if sizeClass != .compact {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Duplex Helper")
                        .font(.title2.weight(.bold))
                    Text("Print on both sides, one side at a time")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            PrinterButton()
            Button {
                showTestPrint = true
            } label: {
                Label("Test Print", systemImage: "checkmark.seal")
            }
            Button {
                showSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
        }
        .labelStyle(AdaptiveLabelStyle(compact: sizeClass == .compact))
        .buttonStyle(.bordered)
        .controlSize(.large)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

/// Icon only in narrow windows, icon and title otherwise.
struct AdaptiveLabelStyle: LabelStyle {
    let compact: Bool

    func makeBody(configuration: Configuration) -> some View {
        if compact {
            Label(configuration).labelStyle(.iconOnly)
        } else {
            Label(configuration).labelStyle(.titleAndIcon)
        }
    }
}

/// Shows the chosen printer and opens the iPadOS printer list.
struct PrinterButton: View {
    @Environment(PrinterStore.self) private var printers
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Button {
            Task { await printers.choose(settings: settings) }
        } label: {
            Label {
                Text(printers.name ?? "Choose Printer")
                    .lineLimit(1)
            } icon: {
                Image(systemName: printers.status == .unreachable ? "exclamationmark.triangle.fill" : "printer.fill")
                    .foregroundStyle(printers.status == .unreachable ? .orange : Brand.blue)
            }
        }
        .accessibilityLabel(Text(printers.name.map { "Printer: \($0). Choose another printer." } ?? "Choose a printer"))
    }
}

/// One line under the Print button saying where the job will go.
struct PrinterStatusLine: View {
    @Environment(PrinterStore.self) private var printers
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch printers.status {
            case .notChosen:
                NoteView(systemImage: "printer", color: Brand.blue,
                         text: "Pick your Canon G3020 in the print options the first time. Duplex Helper remembers it after that.")
            case .checking:
                Label("Looking for \(printers.name ?? "the printer")…", systemImage: "printer")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            case .ready:
                Label("Printer: \(printers.name ?? "ready")", systemImage: "printer")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            case .unreachable:
                NoteView(systemImage: "exclamationmark.triangle.fill", color: .orange,
                         text: "Can't reach \(printers.name ?? "the printer"). Check it's switched on and on the same Wi-Fi as this iPad.")
                HStack {
                    Button("Look Again") { Task { await printers.check() } }
                    Button("Choose Another Printer") { Task { await printers.choose(settings: settings) } }
                }
                .buttonStyle(.bordered)
            }
            if printers.status != .notChosen, printers.name != nil, !printers.isCanonG30x0 {
                Text("This isn't a Canon G3000-series printer. Run the test print once to check how it handles paper.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
