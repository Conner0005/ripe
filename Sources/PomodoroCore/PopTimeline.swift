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

/// The break-time animation: a tomato drops from the menu bar, swells, bursts, and its leaf lands on the splat.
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

    public static let duration = 5.0
    public static let burst = 1.8
    /// A moment with the splat, leaf and message all in place; shown still when Reduce Motion is on.
    public static let still = 3.5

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
        let fadeOut = Keyframes([(4.7, 1, .linear), (5, 0, .linear)]).value(at: time)
        let shown = hasBurst ? fadeOut : 0

        tomato = Part(
            opacity: hasBurst ? 0 : 1,
            y: Self.tomatoY.value(at: time),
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

    private static let tomatoY = Keyframes([(0, -140, .accelerate), (0.5, 8, .linear), (0.7, 0, .linear)])
    private static let tomatoScaleX = Keyframes([(0, 0.12, .accelerate), (0.5, 1.12, .linear), (0.7, 0.97, .linear), (0.9, 1, .linear),
                                                 (1.1, 1.08, .linear), (1.3, 1.1, .linear), (1.5, 1.18, .linear), (1.65, 1.2, .linear), (1.8, 1.42, .linear)])
    private static let tomatoScaleY = Keyframes([(0, 0.12, .accelerate), (0.5, 0.86, .linear), (0.7, 1.04, .linear), (0.9, 1, .linear),
                                                 (1.1, 1.08, .linear), (1.3, 1.1, .linear), (1.5, 1.18, .linear), (1.65, 1.2, .linear), (1.8, 1.42, .linear)])
    private static let tomatoRotation = Keyframes([(0.9, 0, .linear), (1.1, -4, .linear), (1.3, 4, .linear), (1.5, -5, .linear), (1.65, 5, .linear), (1.8, 0, .linear)])
    private static let splatScale = Keyframes([(1.8, 0.7, .settle), (2, 1.16, .linear), (2.2, 1, .linear)])
    private static let leafY = Keyframes([(1.8, 0, .settle), (2.15, -44, .accelerate), (2.5, 3, .linear), (2.65, 0, .linear)])
    private static let leafRotation = Keyframes([(1.8, 0, .settle), (2.15, 24, .linear), (2.5, 0, .linear)])
    private static let bubbleScale = Keyframes([(2.3, 0.5, .settle), (2.55, 1.06, .linear), (2.7, 1, .linear)])
    private static let bubbleOpacity = Keyframes([(2.3, 0, .linear), (2.55, 1, .linear)])
    private static let dropSpread = Keyframes([(1.8, 0, .settle), (2.3, 1, .linear)])
    private static let dropFall = Keyframes([(4.1, 0, .accelerate), (4.6, 18, .linear)])
    private static let dropFade = Keyframes([(4.1, 1, .linear), (4.6, 0, .linear)])
}
