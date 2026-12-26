import XCTest
@testable import PomodoroCore

final class DeskShapeTests: XCTestCase {
    func testTomatoRespondsOnItsBodyLeavesAndStalk() {
        for (x, y) in [(60.0, 66.0), (16, 66), (104, 66), (60, 107), (32, 27), (68, 10)] {
            XCTAssertTrue(DeskShape.tomato.contains(x: x, y: y), "\(x), \(y)")
        }
    }

    func testSpaceAroundTheTomatoDoesNot() {
        for (x, y) in [(16.0, 30.0), (104, 30), (16, 106), (104, 106), (60, 0), (60, 118), (5, 66), (115, 66), (40, 8)] {
            XCTAssertFalse(DeskShape.tomato.contains(x: x, y: y), "\(x), \(y)")
        }
    }

    func testGlassNarrowsTowardsItsBase() {
        XCTAssertTrue(DeskShape.glass.contains(x: 30, y: 30))
        XCTAssertFalse(DeskShape.glass.contains(x: 30, y: 105))
        XCTAssertTrue(DeskShape.glass.contains(x: 60, y: 110))
        XCTAssertTrue(DeskShape.glass.contains(x: 85, y: 6)) // the straw
        XCTAssertFalse(DeskShape.glass.contains(x: 40, y: 10))
        XCTAssertFalse(DeskShape.glass.contains(x: 16, y: 66))
    }
}
