import SwiftUI

@main
struct DuplexHelperApp: App {
    @State private var settings = AppSettings()
    @State private var job = DuplexJob()
    @State private var printers = PrinterStore()

    init() {
        DocumentConverter.clearTemporaryFiles()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(settings)
                .environment(job)
                .environment(printers)
                .onOpenURL { url in
                    Task { await job.add([url]) }
                }
        }
    }
}
