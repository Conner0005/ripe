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

    func testTomatoStartsAsTheMenuBarIconAndLandsBeforeSwelling() {
        for time in [0, 0.3, 0.55] {
            XCTAssertEqual(PopFrame(at: time).fall, 0)
            XCTAssertEqual(PopFrame(at: time).tomato.scaleX, 0.12, accuracy: 0.011)
        }
        XCTAssertEqual(PopFrame(at: 1.15).fall, 1)
        XCTAssertLessThan(PopFrame(at: 1.49).fall, 0.8) // the first bounce
        for squash in [1.2, 1.77] { XCTAssertEqual(PopFrame(at: squash).fall, 1) } // stays on the ground while squashed
        XCTAssertEqual(PopFrame(at: PopFrame.landed).fall, 1)
        XCTAssertEqual(PopFrame(at: PopFrame.landed).tomato, PopFrame.Part())
    }

    func testSplatLeafAndMessageSettleInPlace() {
        let frame = PopFrame(at: 4.9)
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
        for step in 1...Int(PopFrame.duration * 120) {
            let frame = PopFrame(at: Double(step) / 120)
            XCTAssertLessThan(abs(frame.fall - last.fall), 0.03)
            XCTAssertLessThan(abs(frame.tomato.scaleY - last.tomato.scaleY), 0.06)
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
