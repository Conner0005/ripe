import Foundation

/// Where tomatoes end up when they're dropped one at a time into a box. The same count always lands
/// the same way, so a week's picture doesn't change each time it's drawn.
public struct HarvestPile: Equatable {
    public struct Tomato: Equatable {
        /// Its centre: x from the left side of the box, y up from the floor.
        public let x: Double
        public let y: Double
        public let radius: Double
        /// In degrees.
        public let tilt: Double
        /// Two numbers from 0 to 1 that tell the tomatoes apart, for their shade and their face.
        public let shade: Double
        public let mood: Double
    }

    /// In the order they were dropped.
    public let tomatoes: [Tomato]

    /// The more there are, the smaller they get, so the pile never reaches above `height`.
    public init(count: Int, width: Double, height: Double, largest: Double) {
        guard count > 0 else {
            tomatoes = []
            return
        }
        var radius = min(largest, (width * height * 0.72 / (Double(count) * .pi)).squareRoot())
        var pile = Self.drop(count, radius: radius, width: width)
        while pile.contains(where: { $0.y + $0.radius > height }) {
            radius *= 0.97
            pile = Self.drop(count, radius: radius, width: width)
        }
        tomatoes = pile
    }

    private static func drop(_ count: Int, radius: Double, width: Double) -> [Tomato] {
        var dice = Dice(state: UInt64(count))
        var pile: [Tomato] = []
        for _ in 0..<count {
            let r = radius * Double.random(in: 0.9...1.1, using: &dice)
            let aim = count == 1 ? width / 2 : Double.random(in: r...(width - r), using: &dice)
            // It rolls to the lowest free spot near where it was dropped.
            let spot = restingSpots(for: r, aimedAt: aim, on: pile, width: width)
                .filter { spot in
                    spot.x >= r - 0.01 && spot.x <= width - r + 0.01
                        && pile.allSatisfy { hypot($0.x - spot.x, $0.y - spot.y) >= $0.radius + r - 0.01 }
                }
                .min { $0.y + abs($0.x - aim) * 0.45 < $1.y + abs($1.x - aim) * 0.45 }
                ?? (x: aim, y: (pile.map { $0.y + $0.radius }.max() ?? 0) + r)
            pile.append(Tomato(x: spot.x, y: spot.y, radius: r,
                               tilt: count == 1 ? 0 : Double.random(in: -38...38, using: &dice),
                               shade: Double.random(in: 0...1, using: &dice), mood: Double.random(in: 0...1, using: &dice)))
        }
        return pile
    }

    /// Everywhere a tomato could sit still: on the floor, or wedged between two others or one and a side.
    private static func restingSpots(for r: Double, aimedAt aim: Double, on pile: [Tomato], width: Double) -> [(x: Double, y: Double)] {
        var spots = [(x: aim, y: r), (x: r, y: r), (x: width - r, y: r)]
        for a in pile {
            let reach = a.radius + r
            let across = (reach * reach - (a.y - r) * (a.y - r)).squareRoot() // not a number if it's too high up to touch
            if across.isFinite { spots += [(x: a.x - across, y: r), (x: a.x + across, y: r)] }
            for side in [r, width - r] {
                let up = (reach * reach - (a.x - side) * (a.x - side)).squareRoot()
                if up.isFinite { spots.append((x: side, y: a.y + up)) }
            }
            for b in pile where b.x > a.x {
                let dx = b.x - a.x, dy = b.y - a.y, apart = hypot(dx, dy), otherReach = b.radius + r
                guard apart < reach + otherReach else { continue }
                let along = (reach * reach - otherReach * otherReach + apart * apart) / (2 * apart)
                let off = max(reach * reach - along * along, 0).squareRoot()
                let x = a.x + (along * dx - off * dy) / apart
                if x > a.x, x < b.x { spots.append((x: x, y: a.y + (along * dy + off * dx) / apart)) }
            }
        }
        return spots
    }
}

/// Random numbers that come out the same every time.
private struct Dice: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state ^ (state >> 31)
    }
}
