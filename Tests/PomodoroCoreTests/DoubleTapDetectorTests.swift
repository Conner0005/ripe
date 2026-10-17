import XCTest
@testable import PomodoroCore

final class DoubleTapDetectorTests: XCTestCase {
    private var detector = DoubleTapDetector()

    private func feed(_ inputs: [(DoubleTapDetector.Input, TimeInterval)]) -> [Bool] {
        inputs.map { detector.handle($0.0, at: $0.1) }
    }

    func testTwoQuickTapsFireOnTheSecondRelease() {
        XCTAssertEqual(feed([(.down, 0), (.up, 0.08), (.down, 0.2), (.up, 0.28)]), [false, false, false, true])
    }

    func testSecondTapTooLateDoesNotFire() {
        XCTAssertEqual(feed([(.down, 0), (.up, 0.08), (.down, 0.6), (.up, 0.68)]), [false, false, false, false])
    }

    func testHoldingTheKeyIsNotATap() {
        XCTAssertEqual(feed([(.down, 0), (.up, 0.08), (.down, 0.2), (.up, 0.9)]), [false, false, false, false])
    }

    func testAnotherKeyInBetweenCancels() {
        XCTAssertEqual(feed([(.down, 0), (.up, 0.08), (.other, 0.12), (.down, 0.2), (.up, 0.28)]),
                       [false, false, false, false, false])
    }

    func testOptionUsedInAChordDoesNotCount() {
        // ⌥E then a quick ⌥ tap: the chord isn't a tap, so a single tap after it must not fire.
        XCTAssertEqual(feed([(.down, 0), (.other, 0.05), (.up, 0.1), (.down, 0.2), (.up, 0.28)]),
                       [false, false, false, false, false])
    }

    func testTripleTapFiresOnceAndStartsOver() {
        let fired = feed([(.down, 0), (.up, 0.05), (.down, 0.15), (.up, 0.2), (.down, 0.3), (.up, 0.35)])
        XCTAssertEqual(fired, [false, false, false, true, false, false])
    }

    func testRepeatedDownWhileHeldIsIgnored() {
        XCTAssertEqual(feed([(.down, 0), (.down, 0.02), (.up, 0.08), (.down, 0.2), (.up, 0.28)]),
                       [false, false, false, false, true])
    }
}
