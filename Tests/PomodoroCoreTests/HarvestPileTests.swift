import XCTest
@testable import PomodoroCore

final class HarvestPileTests: XCTestCase {
    private func pile(_ count: Int) -> HarvestPile {
        HarvestPile(count: count, width: 1080, height: 1100, largest: 210)
    }

    private static let piles = (1...45).map { ($0, HarvestPile(count: $0, width: 1080, height: 1100, largest: 210).tomatoes) }

    func testOneTomatoPerSession() {
        for count in [0, 1, 2, 3, 10, 36, 75, 150] { XCTAssertEqual(pile(count).tomatoes.count, count) }
    }

    func testTheSameCountAlwaysLandsTheSameWay() {
        XCTAssertEqual(pile(36), pile(36))
    }

    func testOneTomatoStandsUprightInTheMiddle() {
        let tomato = pile(1).tomatoes[0]
        XCTAssertEqual(tomato.x, 540)
        XCTAssertEqual(tomato.y, tomato.radius)
        XCTAssertEqual(tomato.tilt, 0)
    }

    func testTomatoesStayInTheBoxAndNeverOverlap() {
        for (count, tomatoes) in Self.piles {
            for (index, a) in tomatoes.enumerated() {
                XCTAssertGreaterThanOrEqual(a.x - a.radius, -0.1, "count \(count)")
                XCTAssertLessThanOrEqual(a.x + a.radius, 1080.1, "count \(count)")
                XCTAssertGreaterThanOrEqual(a.y - a.radius, -0.1, "count \(count)")
                XCTAssertLessThanOrEqual(a.y + a.radius, 1100, "count \(count)")
                for b in tomatoes.dropFirst(index + 1) {
                    XCTAssertGreaterThan(hypot(a.x - b.x, a.y - b.y), a.radius + b.radius - 0.1, "count \(count)")
                }
            }
        }
    }

    func testNoTomatoFloats() {
        for (count, tomatoes) in Self.piles {
            for a in tomatoes {
                let isOnFloor = a.y - a.radius < 0.1
                let isOnAnother = tomatoes.contains { $0.y < a.y && hypot(a.x - $0.x, a.y - $0.y) < a.radius + $0.radius + 0.1 }
                XCTAssertTrue(isOnFloor || isOnAnother, "count \(count)")
            }
        }
    }

    func testMoreTomatoesAreSmaller() {
        let sizes = [5, 20, 60, 150].map { pile($0).tomatoes.map(\.radius).max()! }
        XCTAssertEqual(sizes, sizes.sorted(by: >))
    }
}
