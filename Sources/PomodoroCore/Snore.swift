import Foundation

/// The z's floating up from the sleeping desk tomato, one after another in an endless loop.
public enum Snore {
    public struct Z: Equatable {
        /// 0 by its head, 1 at the top.
        public let rise: Double
        /// Side to side, from -1 to 1.
        public let sway: Double
        public let opacity: Double
        /// Grows as it rises.
        public let scale: Double
    }

    /// Seconds one z takes from appearing to fading.
    public static let period = 3.6
    static let count = 3

    public static func zs(at time: Double) -> [Z] {
        (0..<count).map { index in
            let rise = (time / period + Double(index) / Double(count)).truncatingRemainder(dividingBy: 1)
            return Z(rise: rise,
                     sway: sin(rise * 2 * .pi * 1.25),
                     opacity: min(1, rise / 0.18, (1 - rise) / 0.35),
                     scale: 0.55 + 0.45 * rise)
        }
    }
}
