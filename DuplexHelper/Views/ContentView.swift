import AppKit
import SwiftUI

struct ContentView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(DuplexJob.self) private var job
    @Environment(PrinterStore.self) private var printers

    @State private var showTestPrint = false
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar(showTestPrint: $showTestPrint, showSettings: $showSettings)
            Divider()
            HStack(spacing: 0) {
                DocumentPanel(showTestPrint: $showTestPrint)
                    .frame(minWidth: 440, maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                StepsPanel(showTestPrint: $showTestPrint)
                    .frame(width: 480)
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(minWidth: 960, minHeight: 680)
        .sheet(isPresented: $showTestPrint) {
            TestPrintView()
                .environment(settings)
                .environment(job)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
                .environment(settings)
        }
        .alert(job.alert?.title ?? "", isPresented: alertIsPresented, presenting: job.alert) { alert in
            if alert.action == .openPrinterSettings {
                Button("Open Printers & Scanners") { PrinterStore.openSystemSettings() }
            }
            Button("OK", role: .cancel) {}
        } message: { alert in
            Text(alert.message)
        }
        .onAppear {
            printers.refresh(settings: settings)
            if !settings.hasSeenWelcome {
                settings.hasSeenWelcome = true
                showTestPrint = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            printers.refresh(settings: settings)
        }
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(get: { job.alert != nil },
                set: { if !$0 { job.alert = nil } })
    }
}

struct HeaderBar: View {
    @Binding var showTestPrint: Bool
    @Binding var showSettings: Bool

    var body: some View {
        HStack(spacing: 16) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 46, height: 46)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Duplex Helper")
                    .font(.title.weight(.bold))
                Text("Print on both sides, one side at a time")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 20)
            PrinterPicker()
            Button {
                showTestPrint = true
            } label: {
                Label("Test Print", systemImage: "checkmark.seal")
            }
            .help("Print a 4-page test to check how your printer handles paper")
            Button {
                showSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
        }
        .controlSize(.large)
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(.bar)
    }
}

struct PrinterPicker: View {
    @Environment(PrinterStore.self) private var printers
    @Environment(AppSettings.self) private var settings

    var body: some View {
        HStack(spacing: 8) {
            if printers.names.isEmpty {
                Button {
                    PrinterStore.openSystemSettings()
                } label: {
                    Label("No printer found – add one…", systemImage: "exclamationmark.triangle.fill")
                }
                .tint(.orange)
                .help("Opens System Settings > Printers & Scanners")
                Button {
                    printers.refresh(settings: settings)
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Look for printers again")
            } else {
                Image(systemName: "printer.fill")
                    .foregroundStyle(.secondary)
                Picker("Printer", selection: selection) {
                    ForEach(printers.names, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 260)
                .help("The printer to use. Duplex Helper remembers your choice.")
            }
        }
    }

    private var selection: Binding<String> {
        Binding(get: { printers.selected ?? "" },
                set: { printers.select($0, settings: settings) })
    }
}
