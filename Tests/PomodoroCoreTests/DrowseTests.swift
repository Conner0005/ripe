import XCTest
@testable import PomodoroCore

final class DrowseTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    func testNodsOffGraduallyAndStaysAsleep() {
        let drowse = Drowse(from: 0, to: 1, start: start)
        XCTAssertEqual(drowse.value(at: start - 5), 0)
        XCTAssertEqual(drowse.value(at: start), 0)
        XCTAssertEqual(drowse.value(at: start + Drowse.nodOff / 2), 0.5, accuracy: 1e-6)
        XCTAssertEqual(drowse.value(at: start + Drowse.nodOff), 1, accuracy: 1e-6)
        XCTAssertEqual(drowse.value(at: start + 60), 1)
    }

    func testWakingPartWayCarriesOnFromThere() {
        let half = Drowse(from: 0, to: 1, start: start).value(at: start + Drowse.nodOff / 2)
        let waking = Drowse(from: half, to: 0, start: start + Drowse.nodOff / 2)
        XCTAssertEqual(waking.value(at: waking.start), half)
        XCTAssertEqual(waking.value(at: waking.start + Drowse.wakeUp), 0, accuracy: 1e-6)
        XCTAssertLessThan(Drowse.wakeUp, Drowse.nodOff)
    }

    func testMixingColours() {
        let black = RGB(red: 0, green: 0, blue: 0), white = RGB(red: 1, green: 1, blue: 1)
        XCTAssertEqual(black.mixed(with: white, by: 0), black)
        XCTAssertEqual(black.mixed(with: white, by: 0.5), RGB(red: 0.5, green: 0.5, blue: 0.5))
        XCTAssertEqual(black.mixed(with: white, by: 7), white)
    }
}
