import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Finished stack") {
                Toggle(isOn: $settings.pageOneOnTop) {
                    option("Finish with page 1 on top",
                           "Prints the even pages first and the odd pages last, so the stack comes out in order with page 1 on top. Turn off to print the odd pages first.")
                }
            }

            Section("Odd page counts") {
                Toggle(isOn: $settings.addBlankBack) {
                    option("Add a blank back for an odd page count",
                           "The last sheet goes through again, so the whole stack comes out together. When off, you take the last sheet out before printing side 2. Always on while Finish with page 1 on top is on.")
                }
                .disabled(settings.pageOneOnTop)
            }

            Section("Checks and long documents") {
                Toggle(isOn: $settings.reloadMark) {
                    option("Print a reload arrow",
                           "Adds a small grey arrow in the top-left corner of the pages printed in step 1, so you can check the stack is turned the right way before step 3.")
                }
                Picker(selection: $settings.batchSheets) {
                    ForEach(AppSettings.batchChoices, id: \.self) { sheets in
                        Text(sheets == 0 ? "Never" : "\(sheets) sheets").tag(sheets)
                    }
                } label: {
                    option("Print long documents in batches of",
                           "A paper jam then only spoils one batch. Batches are printed last first, so the finished pile ends up in order.")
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
                    option("Show the macOS print dialog",
                           "When off, each side goes straight to the selected printer: actual size, portrait, A4 plain paper.")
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
        VStack(spacing: 0) {
            SettingsView()
            Divider()
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.large)
            }
            .padding(16)
        }
        .frame(width: 560, height: 540)
    }
}
