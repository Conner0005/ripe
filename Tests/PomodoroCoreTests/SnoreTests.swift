import XCTest
@testable import PomodoroCore

final class SnoreTests: XCTestCase {
    func testLoopsWithoutAJump() {
        for (a, b) in zip(Snore.zs(at: 1), Snore.zs(at: 1 + Snore.period)) {
            XCTAssertEqual(a.rise, b.rise, accuracy: 1e-9)
        }
        // Each z is invisible when it goes from the top back to the start.
        for step in 0..<720 {
            let now = Snore.zs(at: Double(step) / 100), next = Snore.zs(at: Double(step + 1) / 100)
            for (a, b) in zip(now, next) {
                XCTAssertTrue((0...1).contains(a.opacity))
                XCTAssertLessThan(abs(a.opacity - b.opacity), 0.05)
                if b.rise < a.rise { XCTAssertLessThan(max(a.opacity, b.opacity), 0.03) }
            }
        }
    }

    func testAlwaysAtLeastOneToSee() {
        for step in 0..<360 {
            XCTAssertGreaterThan(Snore.zs(at: Double(step) / 100).map(\.opacity).max() ?? 0, 0.6)
        }
    }

    func testFineWithTodaysDate() {
        XCTAssertTrue(Snore.zs(at: Date().timeIntervalSinceReferenceDate).allSatisfy { (0...1).contains($0.rise) })
    }
}
