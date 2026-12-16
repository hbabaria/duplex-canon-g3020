import SwiftUI

/// First-run sheet: explains the 4-page test and how to read the result.
struct TestPrintView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(DuplexJob.self) private var job

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(alignment: .top, spacing: 16) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(Brand.blue)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Start with a test print")
                                .font(.largeTitle.weight(.bold))
                            Text("Canon doesn't say exactly how the G3020 feeds and stacks paper. This 4-page test on 2 sheets shows how yours does it, so your real documents come out right.")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    HStack(spacing: 28) {
                        testSheet("A", front: "1", back: "2")
                        testSheet("B", front: "3", back: "4")
                        Spacer()
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("How it works").font(.title2.weight(.bold))
                        Text("1. Click Use Test Print below.")
                        Text("2. Follow steps 1, 2 and 3 on the right of the main window.")
                        Text("3. Hold each sheet up to the light and compare it with the list below.")
                    }
                    .font(.title3)

                    TroubleshootingPanel()
                }
                .padding(28)
            }
            Divider()
            HStack {
                Button("Not Now") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button {
                    job.loadTestDocument()
                    dismiss()
                } label: {
                    Label("Use Test Print", systemImage: "printer.fill")
                        .padding(.horizontal, 8)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(20)
        }
        .frame(width: 680, height: 720)
    }

    private func testSheet(_ name: String, front: String, back: String) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                PaperSheet(fill: Brand.blue.opacity(0.14), accent: Brand.blue, label: front, showsTopArrow: true)
                    .frame(width: 56, height: 78)
                PaperSheet(fill: Brand.yellow.opacity(0.2), accent: Brand.yellow, label: back, showsTopArrow: true)
                    .frame(width: 56, height: 78)
            }
            Text("Sheet \(name): front and back")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

/// What the test result means and which setting fixes it.
struct TroubleshootingPanel: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        VStack(alignment: .leading, spacing: 14) {
            Text("Check the result")
                .font(.title2.weight(.bold))

            ResultRow(icon: "checkmark.circle.fill", color: Brand.green,
                      title: "2 is behind 1, 4 is behind 3, all upright",
                      detail: "Perfect. Your settings are right and you're ready to print.")

            ResultRow(icon: "arrow.up.arrow.down.circle.fill", color: Brand.red,
                      title: "4 is behind 1",
                      detail: "The backs came out in the wrong order. Turn on Reverse side 2.") {
                Toggle("Reverse side 2", isOn: $settings.reverseSide2)
                    .toggleStyle(.switch)
            }

            ResultRow(icon: "arrow.uturn.down.circle.fill", color: Brand.red,
                      title: "The backs are upside down",
                      detail: "Load side 2 with the tops pointing up. Turn on Tops up and the flip instructions change to match.") {
                Toggle("Tops up", isOn: $settings.side2TopsUp)
                    .toggleStyle(.switch)
            }

            ResultRow(icon: "square.stack.3d.up.fill", color: Brand.blue,
                      title: "Page 1 isn't on top of the finished stack",
                      detail: "Your printer stacks pages differently. Switch Page 1 on top and run the test again.") {
                Toggle("Page 1 on top", isOn: $settings.pageOneOnTop)
                    .toggleStyle(.switch)
            }

            ResultRow(icon: "exclamationmark.circle.fill", color: .orange,
                      title: "The second run printed over the first",
                      detail: "The stack went back in facing the wrong way. When you reload it, the printed side must face away from you.")

            Text("After changing a setting, run the test again to make sure.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.secondary.opacity(0.08)))
    }
}

struct ResultRow<Accessory: View>: View {
    let icon: String
    let color: Color
    let title: String
    let detail: String
    let accessory: Accessory

    init(icon: String, color: Color, title: String, detail: String,
         @ViewBuilder accessory: () -> Accessory) {
        self.icon = icon
        self.color = color
        self.title = title
        self.detail = detail
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title3.weight(.semibold))
                Text(detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            accessory
        }
    }
}

extension ResultRow where Accessory == EmptyView {
    init(icon: String, color: Color, title: String, detail: String) {
        self.init(icon: icon, color: color, title: title, detail: detail) { EmptyView() }
    }
}
