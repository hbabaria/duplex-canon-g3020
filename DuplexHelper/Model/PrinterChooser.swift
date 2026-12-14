import Foundation

/// Picks which printer to select. Kept free of AppKit so it can be unit tested.
enum PrinterChooser {
    /// True for Canon G30x0 models such as "Canon G3020 series".
    static func isCanonG30x0(_ name: String) -> Bool {
        name.range(of: "G30[0-9]0", options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The remembered printer if it still exists, else a G30x0, else the
    /// system default, else the first printer. `nil` when there are none.
    static func choose(saved: String?, available: [String], systemDefault: String?) -> String? {
        guard !available.isEmpty else { return nil }
        if let saved, !saved.isEmpty, available.contains(saved) {
            return saved
        }
        if let canon = available.first(where: isCanonG30x0) {
            return canon
        }
        if let systemDefault, available.contains(systemDefault) {
            return systemDefault
        }
        return available.first
    }
}
