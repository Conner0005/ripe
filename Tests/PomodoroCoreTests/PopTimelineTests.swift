import XCTest
@testable import PomodoroCore

final class PopTimelineTests: XCTestCase {
    func testKeyframesHoldAtTheEndsAndEaseBetween() {
        let line = Keyframes([(1, 10, .linear), (2, 20, .accelerate), (3, 40, .settle), (4, 0, .linear)])
        XCTAssertEqual([0, 1, 1.5, 2, 2.5, 3, 3.5, 4, 9].map(line.value), [10, 10, 15, 20, 25, 40, 10, 0, 0])
    }

    func testTomatoIsSwappedForTheSplatAtTheBurst() {
        let before = PopFrame(at: PopFrame.burst - 0.01), after = PopFrame(at: PopFrame.burst)
        XCTAssertEqual([before.tomato.opacity, before.splat.opacity, before.leaf.opacity, before.dropOpacity], [1, 0, 0, 0])
        XCTAssertEqual([after.tomato.opacity, after.splat.opacity, after.leaf.opacity, after.dropOpacity], [0, 1, 1, 1])
    }

    func testStillFrameShowsEverythingInPlace() {
        let frame = PopFrame(at: PopFrame.still)
        XCTAssertEqual(frame.splat, PopFrame.Part())
        XCTAssertEqual(frame.leaf, PopFrame.Part())
        XCTAssertEqual(frame.bubble, PopFrame.Part())
        XCTAssertEqual(frame.dropSpread, 1)
    }

    func testNothingIsLeftAtTheEnd() {
        let frame = PopFrame(at: PopFrame.duration)
        XCTAssertEqual([frame.tomato.opacity, frame.splat.opacity, frame.leaf.opacity, frame.bubble.opacity, frame.dropOpacity], [0, 0, 0, 0, 0])
    }

    func testMovementHasNoJumps() {
        var last = PopFrame(at: 0)
        for step in 1...600 {
            let frame = PopFrame(at: Double(step) / 120)
            XCTAssertLessThan(abs(frame.tomato.y - last.tomato.y), 6)
            XCTAssertLessThan(abs(frame.leaf.y - last.leaf.y), 3)
            XCTAssertLessThan(abs(frame.splat.scaleX - last.splat.scaleX), 0.05)
            XCTAssertLessThan(abs(frame.bubble.scaleX - last.bubble.scaleX), 0.05)
            last = frame
        }
    }

    func testJuiceDrainsToALastSip() {
        XCTAssertEqual(Juice.step(progress: 0), 0)
        XCTAssertEqual(Juice.step(progress: 0.5), 6)
        XCTAssertEqual(Juice.step(progress: 1), 11)
        XCTAssertEqual(Juice.step(progress: -.infinity), 0)
        XCTAssertEqual(Juice.level(step: 0), 1)
        XCTAssertEqual(Juice.level(step: 11), 0.08, accuracy: 1e-9)
        let levels = (0..<Juice.steps).map(Juice.level)
        XCTAssertEqual(levels, levels.sorted(by: >))
    }
}
