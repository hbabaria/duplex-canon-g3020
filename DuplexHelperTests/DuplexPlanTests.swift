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

    func testDescribe() {
        XCTAssertEqual(DuplexPlan.describe([1, 3, 5]), "1, 3, 5")
        XCTAssertEqual(DuplexPlan.describe([1, 3, 5, 7, 9, 11, 13]), "1, 3, 5 … 13")
        XCTAssertEqual(DuplexPlan.describe([]), "none")
    }
}
