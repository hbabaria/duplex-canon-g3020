import Foundation
import Observation

/// User choices that are remembered between launches.
@Observable
final class AppSettings {
    enum Key {
        static let addBlankBack = "addBlankBack"
        static let reverseSide2 = "reverseSide2"
        static let side2TopsUp = "side2TopsUp"
        static let showPrintDialog = "showPrintDialog"
        static let printerURL = "printerURL"
        static let printerName = "printerName"
        static let hasSeenWelcome = "hasSeenWelcome"
    }

    @ObservationIgnored private let defaults: UserDefaults

    /// Add a blank back to the last sheet of an odd-length document (default on).
    var addBlankBack: Bool {
        didSet { defaults.set(addBlankBack, forKey: Key.addBlankBack) }
    }

    /// Print side 2 last page first (default off).
    var reverseSide2: Bool {
        didSet { defaults.set(reverseSide2, forKey: Key.reverseSide2) }
    }

    /// Reload the stack for side 2 with the tops pointing up (default off).
    var side2TopsUp: Bool {
        didSet { defaults.set(side2TopsUp, forKey: Key.side2TopsUp) }
    }

    /// Show the print options before each print (default on).
    var showPrintDialog: Bool {
        didSet { defaults.set(showPrintDialog, forKey: Key.showPrintDialog) }
    }

    /// The AirPrint address of the printer used last ("" if none yet).
    var printerURL: String {
        didSet { defaults.set(printerURL, forKey: Key.printerURL) }
    }

    /// That printer's name, for showing before it has been contacted.
    var printerName: String {
        didSet { defaults.set(printerName, forKey: Key.printerName) }
    }

    /// Whether the first-run test print sheet has been shown.
    var hasSeenWelcome: Bool {
        didSet { defaults.set(hasSeenWelcome, forKey: Key.hasSeenWelcome) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        addBlankBack = defaults.object(forKey: Key.addBlankBack) as? Bool ?? true
        reverseSide2 = defaults.object(forKey: Key.reverseSide2) as? Bool ?? false
        side2TopsUp = defaults.object(forKey: Key.side2TopsUp) as? Bool ?? false
        showPrintDialog = defaults.object(forKey: Key.showPrintDialog) as? Bool ?? true
        printerURL = defaults.string(forKey: Key.printerURL) ?? ""
        printerName = defaults.string(forKey: Key.printerName) ?? ""
        hasSeenWelcome = defaults.bool(forKey: Key.hasSeenWelcome)
    }

    /// Put the paper-handling options back to their defaults.
    func resetPaperOptions() {
        addBlankBack = true
        reverseSide2 = false
        side2TopsUp = false
        showPrintDialog = true
    }
}
