import Foundation

/// The desk tomato being patted: two soft squashes with an "o" mouth on each, happy eyes, and hearts floating up.
/// Like `PopFrame`, everything is worked out from the seconds since it started.
public struct PatFrame: Equatable {
    public struct Heart: Equatable {
        /// 0 where it appears, 1 at the top of its rise.
        public let rise: Double
        public let opacity: Double
        public let scale: Double
    }

    public static let duration = 1.6
    /// The squashing is over, though hearts are still floating; if it was paused, it nods off from here.
    public static let settled = 1.0

    public let scaleX: Double
    public let scaleY: Double
    /// Degrees clockwise.
    public let rotation: Double
    /// 0 is a smile, 1 a round "o".
    public let mouthOpen: Double
    public let hearts: [Heart]

    public init(at time: Double) {
        scaleX = Self.widths.value(at: time)
        scaleY = Self.heights.value(at: time)
        rotation = Self.tilts.value(at: time)
        mouthOpen = Self.mouth.value(at: time)
        hearts = [0.12, 0.34, 0.52].map { delay in
            let t = min(max((time - delay) / 0.95, 0), 1)
            return Heart(rise: 1 - (1 - t) * (1 - t),
                         opacity: Keyframes([(0, 0, .linear), (0.12, 1, .linear), (0.6, 1, .linear), (1, 0, .linear)]).value(at: t),
                         scale: Keyframes([(0, 0.3, .settle), (0.3, 1.15, .linear), (0.45, 1, .linear)]).value(at: t))
        }
    }

    private static let heights = Keyframes([(0, 1, .settle), (0.12, 0.79, .settle), (0.3, 1.05, .linear), (0.36, 1.04, .settle),
                                            (0.48, 0.82, .settle), (0.68, 1.05, .linear), (0.82, 0.98, .linear), (0.94, 1, .linear)])
    private static let widths = Keyframes([(0, 1, .settle), (0.12, 1.14, .settle), (0.3, 0.97, .linear), (0.36, 0.975, .settle),
                                           (0.48, 1.12, .settle), (0.68, 0.97, .linear), (0.82, 1.01, .linear), (0.94, 1, .linear)])
    private static let tilts = Keyframes([(0, 0, .linear), (0.12, -3, .linear), (0.36, 0, .linear), (0.48, 3, .linear), (0.68, 0, .linear)])
    private static let mouth = Keyframes([(0, 0, .linear), (0.1, 1, .linear), (0.2, 1, .linear), (0.32, 0, .linear),
                                          (0.38, 0, .linear), (0.47, 1, .linear), (0.62, 1, .linear), (0.76, 0, .linear)])
}
