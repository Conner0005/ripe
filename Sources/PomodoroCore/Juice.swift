import Foundation

/// How full the menu bar's glass of tomato juice is: full as a break starts, nearly empty as it ends.
public enum Juice {
    /// Quantised so the image changes about 12 times a break rather than every second.
    public static let steps = 12

    public static func step(progress: Double) -> Int {
        guard progress.isFinite else { return 0 }
        return min(Int(min(max(progress, 0), 1) * Double(steps)), steps - 1)
    }

    /// 1 for the first step down to a last sip.
    public static func level(step: Int) -> Double {
        1 - 0.92 * Double(min(max(step, 0), steps - 1)) / Double(steps - 1)
    }
}
