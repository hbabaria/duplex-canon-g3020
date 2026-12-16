import XCTest
@testable import DuplexHelper

final class DuplexPlanTests: XCTestCase {

    // MARK: - Even page counts

    func testEvenPageCountPrintsOddsThenEvens() {
        let plan = DuplexPlan(pageCount: 6)
        XCTAssertEqual(plan.side1, [1, 3, 5])
        XCTAssertEqual(plan.side2, [.page(2), .page(4), .page(6)])
        XCTAssertEqual(plan.sheetCount, 3)
        XCTAssertFalse(plan.addsBlankPage)
        XCTAssertFalse(plan.removeLastSheetBeforeSide2)
    }

    func testEvenPageCountNeverAddsBlankEvenWhenSettingIsOn() {
        let plan = DuplexPlan(pageCount: 4, addBlankBack: true)
        XCTAssertFalse(plan.side2.contains(.blank))
        XCTAssertEqual(plan.side2.count, plan.side1.count)
    }

    func testTwoPages() {
        let plan = DuplexPlan(pageCount: 2)
        XCTAssertEqual(plan.side1, [1])
        XCTAssertEqual(plan.side2, [.page(2)])
        XCTAssertEqual(plan.sheetCount, 1)
    }

    // MARK: - Odd page counts

    func testOddPageCountAddsBlankBackByDefault() {
        let plan = DuplexPlan(pageCount: 5)
        XCTAssertEqual(plan.side1, [1, 3, 5])
        XCTAssertEqual(plan.side2, [.page(2), .page(4), .blank])
        XCTAssertTrue(plan.addsBlankPage)
        XCTAssertFalse(plan.removeLastSheetBeforeSide2)
        XCTAssertEqual(plan.side2.count, plan.side1.count, "Every sheet should go through twice")
    }

    func testOddPageCountWithoutBlankBack() {
        let plan = DuplexPlan(pageCount: 5, addBlankBack: false)
        XCTAssertEqual(plan.side1, [1, 3, 5])
        XCTAssertEqual(plan.side2, [.page(2), .page(4)])
        XCTAssertFalse(plan.addsBlankPage)
        XCTAssertTrue(plan.removeLastSheetBeforeSide2)
    }

    func testThreePages() {
        let plan = DuplexPlan(pageCount: 3)
        XCTAssertEqual(plan.side1, [1, 3])
        XCTAssertEqual(plan.side2, [.page(2), .blank])
    }

    // MARK: - Reverse

    func testReverseEvenPageCount() {
        let plan = DuplexPlan(pageCount: 6, reverseSide2: true)
        XCTAssertEqual(plan.side1, [1, 3, 5], "Side 1 is never reversed")
        XCTAssertEqual(plan.side2, [.page(6), .page(4), .page(2)])
    }

    func testReverseOddPageCountPutsBlankFirst() {
        let plan = DuplexPlan(pageCount: 5, addBlankBack: true, reverseSide2: true)
        XCTAssertEqual(plan.side2, [.blank, .page(4), .page(2)])
    }

    func testReverseOddPageCountWithoutBlank() {
        let plan = DuplexPlan(pageCount: 7, addBlankBack: false, reverseSide2: true)
        XCTAssertEqual(plan.side1, [1, 3, 5, 7])
        XCTAssertEqual(plan.side2, [.page(6), .page(4), .page(2)])
        XCTAssertTrue(plan.removeLastSheetBeforeSide2)
    }

    // MARK: - Single page and empty

    func testSinglePageHasNoSecondSide() {
        for blank in [true, false] {
            for reverse in [true, false] {
                let plan = DuplexPlan(pageCount: 1, addBlankBack: blank, reverseSide2: reverse)
                XCTAssertEqual(plan.side1, [1])
                XCTAssertEqual(plan.side2, [])
                XCTAssertFalse(plan.needsSecondSide)
                XCTAssertFalse(plan.addsBlankPage)
                XCTAssertFalse(plan.removeLastSheetBeforeSide2)
                XCTAssertEqual(plan.sheets, [SheetLayout(number: 1, front: 1, back: nil)])
            }
        }
    }

    func testEmptyDocument() {
        let plan = DuplexPlan(pageCount: 0)
        XCTAssertEqual(plan.side1, [])
        XCTAssertEqual(plan.side2, [])
        XCTAssertEqual(plan.sheetCount, 0)
        XCTAssertEqual(plan.sheets, [])
    }

    // MARK: - Sheet map

    func testSheetsWithBlankBack() {
        let plan = DuplexPlan(pageCount: 5, addBlankBack: true)
        XCTAssertEqual(plan.sheets, [
            SheetLayout(number: 1, front: 1, back: .page(2)),
            SheetLayout(number: 2, front: 3, back: .page(4)),
            SheetLayout(number: 3, front: 5, back: .blank)
        ])
    }

    func testSheetsWithoutBlankBack() {
        let plan = DuplexPlan(pageCount: 5, addBlankBack: false)
        XCTAssertEqual(plan.sheets.last, SheetLayout(number: 3, front: 5, back: nil))
    }

    // MARK: - Properties over many sizes

    func testEveryPageIsPrintedExactlyOnce() {
        for count in 1...41 {
            for blank in [true, false] {
                for reverse in [true, false] {
                    let plan = DuplexPlan(pageCount: count, addBlankBack: blank, reverseSide2: reverse)
                    let side2Pages = plan.side2.compactMap { slot -> Int? in
                        if case .page(let n) = slot { return n }
                        return nil
                    }
                    let all = (plan.side1 + side2Pages).sorted()
                    XCTAssertEqual(all, Array(1...count), "pages \(count), blank \(blank), reverse \(reverse)")
                    XCTAssertTrue(plan.side1.allSatisfy { $0 % 2 == 1 })
                    XCTAssertTrue(side2Pages.allSatisfy { $0 % 2 == 0 })
                    XCTAssertEqual(plan.side2.filter { $0 == .blank }.count,
                                   (count > 1 && count % 2 == 1 && blank) ? 1 : 0)
                }
            }
        }
    }

    func testEachBackLinesUpWithItsFront() {
        // Not reversed: the n-th page of side 2 goes on the n-th sheet of side 1.
        for count in 2...30 {
            let plan = DuplexPlan(pageCount: count, addBlankBack: true)
            XCTAssertEqual(plan.side2.count, plan.side1.count)
            for (front, back) in zip(plan.side1, plan.side2) {
                if case .page(let n) = back {
                    XCTAssertEqual(n, front + 1)
                } else {
                    XCTAssertEqual(front, count, "Only the last sheet gets a blank back")
                }
            }
            // Reversed is the exact mirror image.
            let reversed = DuplexPlan(pageCount: count, addBlankBack: true, reverseSide2: true)
            XCTAssertEqual(reversed.side2, Array(plan.side2.reversed()))
        }
    }

    // MARK: - Page 1 on top

    func testPageOneOnTopPrintsEvensFirstAndEndsWithPageOne() {
        let plan = DuplexPlan(pageCount: 6, pageOneOnTop: true)
        XCTAssertEqual(plan.firstRun, [.page(6), .page(4), .page(2)])
        XCTAssertEqual(plan.secondRun, [.page(5), .page(3), .page(1)])
        XCTAssertTrue(plan.evenPagesFirst)
    }

    func testPageOneOnTopReversed() {
        let plan = DuplexPlan(pageCount: 6, reverseSide2: true, pageOneOnTop: true)
        XCTAssertEqual(plan.firstRun, [.page(2), .page(4), .page(6)])
        XCTAssertEqual(plan.secondRun, [.page(5), .page(3), .page(1)])
    }

    func testPageOneOnTopOddCountAlwaysAddsBlank() {
        for blank in [true, false] {
            let plan = DuplexPlan(pageCount: 5, addBlankBack: blank, pageOneOnTop: true)
            XCTAssertEqual(plan.firstRun, [.blank, .page(4), .page(2)])
            XCTAssertEqual(plan.secondRun, [.page(5), .page(3), .page(1)])
            XCTAssertTrue(plan.addsBlankPage)
            XCTAssertFalse(plan.removeLastSheetBeforeSide2)
        }
    }

    func testPageOneOnTopSinglePage() {
        let plan = DuplexPlan(pageCount: 1, pageOneOnTop: true)
        XCTAssertFalse(plan.evenPagesFirst)
        XCTAssertEqual(plan.firstRun, [.page(1)])
        XCTAssertEqual(plan.secondRun, [])
    }

    func testClassicRunsMatchSides() {
        let plan = DuplexPlan(pageCount: 5, reverseSide2: true)
        XCTAssertEqual(plan.firstRun, [.page(1), .page(3), .page(5)])
        XCTAssertEqual(plan.secondRun, plan.side2)
    }

    /// Whatever the settings, the n-th page of the second run lands on the sheet
    /// that took the n-th page of the first run (or the mirror image when
    /// Reverse side 2 is on), so each page must share a sheet with its partner.
    func testRunsPairUpOnTheSameSheets() {
        func sheet(_ slot: SideSlot, pageCount: Int) -> Int? {
            if case .page(let n) = slot { return (n + 1) / 2 }
            return (pageCount + 1) / 2 // a blank page backs the last sheet
        }
        for count in 2...30 {
            for blank in [true, false] {
                for reverse in [true, false] {
                    for onTop in [true, false] {
                        let plan = DuplexPlan(pageCount: count, addBlankBack: blank,
                                              reverseSide2: reverse, pageOneOnTop: onTop)
                        let first = plan.firstRun
                        let second = plan.secondRun
                        let label = "pages \(count), blank \(blank), reverse \(reverse), on top \(onTop)"
                        if plan.removeLastSheetBeforeSide2 {
                            XCTAssertEqual(second.count, first.count - 1, label)
                        } else {
                            XCTAssertEqual(second.count, first.count, label)
                        }
                        for (index, slot) in second.enumerated() {
                            let partner = reverse ? second.count - 1 - index : index
                            XCTAssertEqual(sheet(slot, pageCount: count), sheet(first[partner], pageCount: count), label)
                        }
                        let printed = (first + second).compactMap { slot -> Int? in
                            if case .page(let n) = slot { return n }
                            return nil
                        }
                        XCTAssertEqual(printed.sorted(), Array(1...count), label)
                        if onTop { XCTAssertEqual(second.last, .page(1), label) }
                    }
                }
            }
        }
    }

    // MARK: - Batches

    func testShortJobIsOneBatch() {
        let planner = BatchPlanner(sheetCount: 20, batchSheets: 20, lastFirst: true)
        XCTAssertEqual(planner.batchCount, 1)
        XCTAssertEqual(planner.pages(ofBatch: 0, pageCount: 40), 1...40)
        XCTAssertEqual(BatchPlanner(sheetCount: 99, batchSheets: 0, lastFirst: true).batchCount, 1)
    }

    func testLongJobIsSplitAndPrintedLastBatchFirst() {
        // 45 pages = 23 sheets, in batches of 10 sheets: pages 1–20, 21–40, 41–45.
        let planner = BatchPlanner(sheetCount: 23, batchSheets: 10, lastFirst: true)
        XCTAssertEqual(planner.batchCount, 3)
        XCTAssertEqual((0..<3).map { planner.batch(atTurn: $0) }, [2, 1, 0])
        XCTAssertEqual(planner.pages(ofBatch: 0, pageCount: 45), 1...20)
        XCTAssertEqual(planner.pages(ofBatch: 1, pageCount: 45), 21...40)
        XCTAssertEqual(planner.pages(ofBatch: 2, pageCount: 45), 41...45)

        let forwards = BatchPlanner(sheetCount: 23, batchSheets: 10, lastFirst: false)
        XCTAssertEqual((0..<3).map { forwards.batch(atTurn: $0) }, [0, 1, 2])
    }

    func testBatchPlanUsesDocumentPageNumbers() {
        let plan = DuplexPlan(pageCount: 5, pageOneOnTop: true, firstPage: 41)
        XCTAssertEqual(plan.lastPage, 45)
        XCTAssertEqual(plan.firstRun, [.blank, .page(44), .page(42)])
        XCTAssertEqual(plan.secondRun, [.page(45), .page(43), .page(41)])
        XCTAssertEqual(plan.sheets.first, SheetLayout(number: 21, front: 41, back: .page(42)))
        XCTAssertEqual(plan.sheets.last, SheetLayout(number: 23, front: 45, back: .blank))
    }

    /// Printing every batch, in turn, prints every page of the document exactly once.
    func testBatchesCoverTheDocument() {
        for count in 1...90 {
            for size in [0, 10, 20] {
                let sheets = (count + 1) / 2
                let planner = BatchPlanner(sheetCount: sheets, batchSheets: size, lastFirst: true)
                var printed: [Int] = []
                for turn in 0..<planner.batchCount {
                    let pages = planner.pages(ofBatch: planner.batch(atTurn: turn), pageCount: count)
                    XCTAssertEqual(pages.lowerBound % 2, 1, "batches start on a front")
                    let plan = DuplexPlan(pageCount: pages.count, pageOneOnTop: true, firstPage: pages.lowerBound)
                    printed += (plan.firstRun + plan.secondRun).compactMap { slot -> Int? in
                        if case .page(let n) = slot { return n }
                        return nil
                    }
                }
                XCTAssertEqual(printed.sorted(), Array(1...count), "pages \(count), batches of \(size)")
            }
        }
    }

    func testDescribe() {
        XCTAssertEqual(DuplexPlan.describe([1, 3, 5]), "1, 3, 5")
        XCTAssertEqual(DuplexPlan.describe([1, 3, 5, 7, 9, 11, 13]), "1, 3, 5 … 13")
        XCTAssertEqual(DuplexPlan.describe([]), "none")
    }
}
