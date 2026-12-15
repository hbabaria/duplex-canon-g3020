import SwiftUI

@main
struct DuplexHelperApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var settings = AppSettings()
    @State private var job = DuplexJob()
    @State private var printers = PrinterStore()

    var body: some Scene {
        Window("Duplex Helper", id: "main") {
            ContentView()
                .environment(settings)
                .environment(job)
                .environment(printers)
        }
        .defaultSize(width: 1200, height: 820)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        Settings {
            SettingsView()
                .environment(settings)
                .frame(width: 560, height: 480)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
