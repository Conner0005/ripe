import XCTest
@testable import PomodoroCore

final class HarvestPileTests: XCTestCase {
    func testOneSlotPerSession() {
        for count in 0...200 { XCTAssertEqual(HarvestPile(count: count).slots.count, count) }
    }

    func testSmallCountsShareAFixedScale() {
        XCTAssertEqual(HarvestPile(count: 0).columns, 5)
        XCTAssertEqual(HarvestPile(count: 15).columns, 5)
        XCTAssertEqual(HarvestPile(count: 16).columns, 6)
    }

    func testOneTomatoIsCentred() {
        XCTAssertEqual(HarvestPile(count: 1).slots, [HarvestPile.Slot(x: 2.5, y: 0.5)])
    }

    func testTomatoesStayInsideAndNeverOverlap() {
        for count in 1...120 {
            let pile = HarvestPile(count: count)
            for (index, a) in pile.slots.enumerated() {
                XCTAssertGreaterThanOrEqual(a.x, 0.5)
                XCTAssertLessThanOrEqual(a.x, Double(pile.columns) - 0.5)
                for b in pile.slots.dropFirst(index + 1) {
                    XCTAssertGreaterThan(hypot(a.x - b.x, a.y - b.y), 0.999, "count \(count)")
                }
            }
        }
    }
}
