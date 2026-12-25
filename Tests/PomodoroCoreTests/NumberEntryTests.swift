import XCTest
@testable import PomodoroCore

final class NumberEntryTests: XCTestCase {
    private func value(_ text: String) -> Int? { NumberEntry.value(from: text, in: 1...180) }

    func testReadsWholeNumbers() {
        XCTAssertEqual(value("50"), 50)
        XCTAssertEqual(value(" 7 "), 7)
        XCTAssertEqual(value("007"), 7)
    }

    func testOutOfRangeMovesToTheNearestLimit() {
        XCTAssertEqual(value("0"), 1)
        XCTAssertEqual(value("-5"), 1)
        XCTAssertEqual(value("500"), 180)
        XCTAssertEqual(value("99999999999999999999999"), 180)
        XCTAssertEqual(value("-99999999999999999999999"), 1)
    }

    func testAnythingElseIsIgnored() {
        for text in ["", " ", "-", "abc", "12.5", "5 min", "1 0"] { XCTAssertNil(value(text), text) }
    }
}
