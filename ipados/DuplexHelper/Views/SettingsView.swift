import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Odd page counts") {
                Toggle(isOn: $settings.addBlankBack) {
                    option("Add a blank back for an odd page count",
                           "The last sheet goes through again, so the whole stack comes out together. When off, you take the last sheet out before printing side 2.")
                }
            }

            Section("Side 2 – use the test print to set these") {
                Toggle(isOn: $settings.reverseSide2) {
                    option("Reverse the order of side 2",
                           "Turn on if the test print shows page 4 behind page 1.")
                }
                Toggle(isOn: $settings.side2TopsUp) {
                    option("Load side 2 with the tops pointing up",
                           "Turn on if the test print shows the backs upside down. The flip instructions change to match.")
                }
            }

            Section("Printing") {
                Toggle(isOn: $settings.showPrintDialog) {
                    option("Show the print options",
                           "When off, each side goes straight to the printer you used last: actual size, portrait, A4. The options still appear until you've picked a printer once.")
                }
            }

            Section {
                Button("Reset to Defaults") { settings.resetPaperOptions() }
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
    }

    private func option(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Settings shown as a sheet from the main window.
struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SettingsView()
                .navigationTitle("Settings")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                            .keyboardShortcut(.defaultAction)
                    }
                }
        }
    }
}
