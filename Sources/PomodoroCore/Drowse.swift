import Foundation

/// The desk tomato nodding off or waking up: how asleep it is, from 0 (awake) to 1 (asleep), as time passes.
public struct Drowse: Equatable {
    public static let nodOff = 0.55
    public static let wakeUp = 0.22

    public let from: Double
    public let to: Double
    public let start: Date

    public init(from: Double, to: Double, start: Date) {
        self.from = from
        self.to = to
        self.start = start
    }

    public var duration: Double { to > from ? Self.nodOff : Self.wakeUp }

    /// Eases in and out, so neither end of the change is sudden.
    public func value(at time: Date) -> Double {
        let t = min(max(time.timeIntervalSince(start) / duration, 0), 1)
        return from + (to - from) * t * t * (3 - 2 * t)
    }
}

extension RGB {
    /// This colour at 0, `other` at 1, and a blend between.
    public func mixed(with other: RGB, by amount: Double) -> RGB {
        let t = min(max(amount, 0), 1)
        return RGB(red: red + (other.red - red) * t, green: green + (other.green - green) * t, blue: blue + (other.blue - blue) * t)
    }
}
