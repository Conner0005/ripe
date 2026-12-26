import Foundation

/// A value that moves between points in time, with an optional ease into each next point.
struct Keyframes {
    enum Ease { case linear, accelerate, settle }

    let points: [(time: Double, value: Double, ease: Ease)]

    init(_ points: [(Double, Double, Ease)]) {
        self.points = points.map { (time: $0.0, value: $0.1, ease: $0.2) }
    }

    func value(at time: Double) -> Double {
        guard let next = points.firstIndex(where: { $0.time > time }) else { return points[points.count - 1].value }
        guard next > 0 else { return points[0].value }
        let from = points[next - 1], to = points[next]
        let t = (time - from.time) / (to.time - from.time)
        let eased = switch from.ease {
        case .linear: t
        case .accelerate: t * t
        case .settle: 1 - (1 - t) * (1 - t)
        }
        return from.value + (to.value - from.value) * eased
    }
}

/// The break-time animation: the menu bar tomato wiggles, falls out of the bar, bounces, swells and bursts,
/// and its leaf lands on the splat.
/// Everything on screen is worked out from the seconds since it started, so it can be tested and drawn at any moment.
public struct PopFrame: Equatable {
    public struct Part: Equatable {
        public var opacity = 1.0
        public var y = 0.0
        public var scaleX = 1.0
        public var scaleY = 1.0
        /// Degrees clockwise.
        public var rotation = 0.0
    }

    public static let duration = 6.4
    public static let burst = 3.2
    /// It has stopped bouncing and is about to swell.
    public static let landed = 2.2

    /// Where the tomato is between the menu bar icon (0) and its landing place (1).
    public let fall: Double
    public let tomato: Part
    public let splat: Part
    public let leaf: Part
    public let bubble: Part
    /// 0 at the splat's centre, 1 at the droplets' resting places.
    public let dropSpread: Double
    public let dropFall: Double
    public let dropOpacity: Double

    public init(at time: Double) {
        let hasBurst = time >= Self.burst
        let fadeOut = Keyframes([(6.1, 1, .linear), (6.4, 0, .linear)]).value(at: time)
        let shown = hasBurst ? fadeOut : 0

        fall = Self.fallen.value(at: time)
        tomato = Part(
            opacity: hasBurst ? 0 : 1,
            scaleX: Self.tomatoScaleX.value(at: time),
            scaleY: Self.tomatoScaleY.value(at: time),
            rotation: Self.tomatoRotation.value(at: time)
        )
        let splatScale = Self.splatScale.value(at: time)
        splat = Part(opacity: shown, scaleX: splatScale, scaleY: splatScale)
        leaf = Part(opacity: shown, y: Self.leafY.value(at: time), rotation: Self.leafRotation.value(at: time))
        let bubbleScale = Self.bubbleScale.value(at: time)
        bubble = Part(opacity: min(Self.bubbleOpacity.value(at: time), fadeOut), scaleX: bubbleScale, scaleY: bubbleScale)
        dropSpread = Self.dropSpread.value(at: time)
        dropFall = Self.dropFall.value(at: time)
        dropOpacity = hasBurst ? Self.dropFade.value(at: time) : 0
    }

    // Wiggle in the menu bar, fall like a dropped thing, then two smaller bounces.
    private static let fallen = Keyframes([(0.55, 0, .accelerate), (1.15, 1, .linear), (1.25, 1, .settle), (1.49, 0.78, .accelerate),
                                           (1.73, 1, .linear), (1.8, 1, .settle), (1.92, 0.93, .accelerate), (2.04, 1, .linear)])
    /// The same size as the 18-point icon, against the 150-point tomato.
    private static let iconScale = 0.12
    private static let tomatoScaleX = Keyframes([(0, iconScale, .linear), (0.45, iconScale, .linear), (0.55, 0.13, .accelerate), (1.13, 0.9, .linear),
                                                 (1.2, 1.24, .linear), (1.27, 0.98, .linear), (1.49, 0.94, .linear), (1.72, 0.98, .linear), (1.77, 1.12, .linear),
                                                 (1.83, 0.99, .linear), (2.03, 1, .linear), (2.08, 1.04, .linear), (2.16, 1, .linear)] + swelling)
    private static let tomatoScaleY = Keyframes([(0, iconScale, .linear), (0.45, iconScale, .linear), (0.55, 0.15, .accelerate), (1.13, 1.16, .linear),
                                                 (1.2, 0.72, .linear), (1.27, 1.04, .linear), (1.49, 1.08, .linear), (1.72, 1.04, .linear), (1.77, 0.87, .linear),
                                                 (1.83, 1.02, .linear), (2.03, 1, .linear), (2.08, 0.96, .linear), (2.16, 1, .linear)] + swelling)
    private static let swelling: [(Double, Double, Keyframes.Ease)] = [
        (2.35, 1, .linear), (2.55, 1.08, .linear), (2.75, 1.1, .linear), (2.95, 1.18, .linear), (3.08, 1.2, .linear), (3.2, 1.42, .linear),
    ]
    private static let tomatoRotation = Keyframes([(0, 0, .linear), (0.1, -16, .linear), (0.22, 16, .linear), (0.34, -12, .linear), (0.45, 0, .linear),
                                                   (2.35, 0, .linear), (2.55, -4, .linear), (2.75, 4, .linear), (2.95, -5, .linear), (3.08, 5, .linear), (3.2, 0, .linear)])
    private static let splatScale = Keyframes([(3.2, 0.7, .settle), (3.4, 1.16, .linear), (3.6, 1, .linear)])
    private static let leafY = Keyframes([(3.2, 0, .settle), (3.55, -44, .accelerate), (3.9, 3, .linear), (4.05, 0, .linear)])
    private static let leafRotation = Keyframes([(3.2, 0, .settle), (3.55, 24, .linear), (3.9, 0, .linear)])
    private static let bubbleScale = Keyframes([(3.7, 0.5, .settle), (3.95, 1.06, .linear), (4.1, 1, .linear)])
    private static let bubbleOpacity = Keyframes([(3.7, 0, .linear), (3.95, 1, .linear)])
    private static let dropSpread = Keyframes([(3.2, 0, .settle), (3.7, 1, .linear)])
    private static let dropFall = Keyframes([(5.5, 0, .accelerate), (6, 18, .linear)])
    private static let dropFade = Keyframes([(5.5, 1, .linear), (6, 0, .linear)])
}
