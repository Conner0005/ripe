import Foundation

/// Recognises a quick double tap of one key (Ripe uses ⌥ Option) from its presses and releases.
/// A tap is a press and release within `window`; the second press must follow the first release within `window`.
/// Any other key in between cancels, so using the key in a chord (⌥E, ⌥⌘P) never counts.
public struct DoubleTapDetector {
    public enum Input {
        case down, up
        /// Any other key or modifier.
        case other
    }

    public static let window: TimeInterval = 0.35

    private var downAt: TimeInterval?
    private var firstTapUpAt: TimeInterval?

    public init() {}

    /// Returns true when this input completes a double tap.
    public mutating func handle(_ input: Input, at time: TimeInterval) -> Bool {
        switch input {
        case .other:
            reset()
        case .down:
            guard downAt == nil else { break } // key repeat while held
            if let firstUp = firstTapUpAt, time - firstUp > Self.window { firstTapUpAt = nil }
            downAt = time
        case .up:
            guard let down = downAt else { break }
            downAt = nil
            guard time - down <= Self.window else {
                reset() // held, not tapped
                break
            }
            if firstTapUpAt != nil {
                reset()
                return true
            }
            firstTapUpAt = time
        }
        return false
    }

    private mutating func reset() {
        downAt = nil
        firstTapUpAt = nil
    }
}
