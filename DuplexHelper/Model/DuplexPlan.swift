import Foundation

/// What goes on one side of a sheet during a print run.
enum SideSlot: Equatable, Hashable {
    /// A page of the combined document, numbered from 1.
    case page(Int)
    /// A blank page, added so the last sheet of an odd-length document goes through again.
    case blank
}

/// One physical sheet of paper: a front page and (usually) a back.
struct SheetLayout: Equatable, Identifiable {
    /// Sheet number, counted from 1.
    let number: Int
    /// The page printed on the front in side 1.
    let front: Int
    /// The back: a page, a blank page, or `nil` when nothing is printed on it.
    let back: SideSlot?

    var id: Int { number }
}

/// Works out which pages go in each of the two print runs.
///
/// Side 1 prints the odd pages (1, 3, 5 …) in order.
/// Side 2 prints the even pages (2, 4, 6 …), optionally followed by a blank
/// page for the last sheet of an odd-length document, and optionally reversed.
struct DuplexPlan: Equatable {
    let pageCount: Int
    let addBlankBack: Bool
    let reverseSide2: Bool

    init(pageCount: Int, addBlankBack: Bool = true, reverseSide2: Bool = false) {
        self.pageCount = max(0, pageCount)
        self.addBlankBack = addBlankBack
        self.reverseSide2 = reverseSide2
    }

    /// Number of sheets of paper the job uses.
    var sheetCount: Int { (pageCount + 1) / 2 }

    var hasOddPageCount: Bool { pageCount % 2 == 1 }

    /// A one-page (or empty) document has nothing to print on side 2.
    var needsSecondSide: Bool { pageCount >= 2 }

    /// True when side 2 ends (or, reversed, starts) with an added blank page.
    var addsBlankPage: Bool { needsSecondSide && hasOddPageCount && addBlankBack }

    /// True when the user must take the last sheet out before printing side 2.
    var removeLastSheetBeforeSide2: Bool { needsSecondSide && hasOddPageCount && !addBlankBack }

    /// Pages for side 1: 1, 3, 5 …
    var side1: [Int] {
        guard pageCount > 0 else { return [] }
        return Array(stride(from: 1, through: pageCount, by: 2))
    }

    /// Slots for side 2: 2, 4, 6 … (+ blank), reversed if asked.
    var side2: [SideSlot] {
        guard needsSecondSide else { return [] }
        var slots: [SideSlot] = stride(from: 2, through: pageCount, by: 2).map { SideSlot.page($0) }
        if addsBlankPage { slots.append(.blank) }
        return reverseSide2 ? Array(slots.reversed()) : slots
    }

    /// The sheet-by-sheet layout, for the sheet map.
    var sheets: [SheetLayout] {
        (0..<sheetCount).map { index in
            let front = index * 2 + 1
            let backPage = front + 1
            let back: SideSlot?
            if backPage <= pageCount {
                back = .page(backPage)
            } else if addsBlankPage {
                back = .blank
            } else {
                back = nil
            }
            return SheetLayout(number: index + 1, front: front, back: back)
        }
    }
}

extension DuplexPlan {
    /// A short, readable list like "1, 3, 5" or "1, 3, 5 … 21".
    static func describe(_ pages: [Int]) -> String {
        guard !pages.isEmpty else { return "none" }
        if pages.count <= 5 {
            return pages.map(String.init).joined(separator: ", ")
        }
        let head = pages.prefix(3).map(String.init).joined(separator: ", ")
        return "\(head) … \(pages[pages.count - 1])"
    }
}
