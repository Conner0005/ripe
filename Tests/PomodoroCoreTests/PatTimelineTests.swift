import XCTest
@testable import PomodoroCore

final class PatTimelineTests: XCTestCase {
    func testStartsAndEndsAtRest() {
        for time in [0, PatFrame.settled, PatFrame.duration, 60] {
            let frame = PatFrame(at: time)
            XCTAssertEqual([frame.scaleX, frame.scaleY, frame.rotation, frame.mouthOpen], [1, 1, 0, 0])
            guard time != PatFrame.settled else { continue }
            XCTAssertEqual(frame.hearts.map(\.opacity), [0, 0, 0])
        }
    }

    func testMouthIsRoundWhileSquashedAndSmilesBetween() {
        for press in [0.12, 0.48] {
            XCTAssertLessThan(PatFrame(at: press).scaleY, 0.85)
            XCTAssertGreaterThan(PatFrame(at: press).scaleX, 1.1)
            XCTAssertEqual(PatFrame(at: press).mouthOpen, 1)
        }
        XCTAssertEqual(PatFrame(at: 0.35).mouthOpen, 0)
    }

    func testMovementHasNoJumps() {
        var last = PatFrame(at: 0)
        for step in 1...Int(PatFrame.duration * 120) {
            let frame = PatFrame(at: Double(step) / 120)
            XCTAssertLessThan(abs(frame.scaleY - last.scaleY), 0.05)
            XCTAssertLessThan(abs(frame.mouthOpen - last.mouthOpen), 0.11)
            for (heart, before) in zip(frame.hearts, last.hearts) { XCTAssertLessThan(abs(heart.rise - before.rise), 0.03) }
            last = frame
        }
    }
}
