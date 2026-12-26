import PomodoroCore
import SwiftUI

/// Draws the desk tomato: ripening while you focus, a glass of juice on a break, grey and asleep when paused.
struct DeskTomatoView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var mood: DeskTomato.Mood
    let click: () -> Void

    /// Room above for hearts and below for the time.
    static func frameSize(for size: DeskTomatoSize) -> CGSize {
        let side = CGFloat(size.points)
        return CGSize(width: side * 1.5, height: side * 1.28 + 38)
    }

    /// Centre of the tomato's drawing square, from the top left.
    static func centre(for size: DeskTomatoSize, in frame: CGSize) -> CGPoint {
        CGPoint(x: frame.width / 2, y: CGFloat(size.points) * 0.86)
    }

    private var size: CGFloat { CGFloat(model.settings.deskTomatoSize.points) }

    var body: some View {
        let frame = Self.frameSize(for: model.settings.deskTomatoSize)
        let centre = Self.centre(for: model.settings.deskTomatoSize, in: frame)
        // Redrawn only during a pat or while nodding off, so it costs almost nothing to leave on screen.
        let isMoving = mood.patStarted != nil || mood.drowse != nil
        TimelineView(.animation(paused: !isMoving)) { timeline in
            let pat = mood.patStarted.map { PatFrame(at: max(0, timeline.date.timeIntervalSince($0))) }
            let sleepiness = mood.sleepiness(at: timeline.date)
            Canvas { context, _ in draw(pat, sleepiness: sleepiness, centre: centre, in: context) }
                .overlay {
                    if sleepiness > 0 {
                        SnoreView(centre: centre, scale: size / 120)
                            .id(size) // made again for a new size
                            .opacity(sleepiness)
                    }
                }
        }
        .onChange(of: isPaused, initial: true) { mood.pausedChanged(isPaused) }
        .overlay {
            if mood.isHovered {
                Text(time)
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 4)
                    .background(Theme.window, in: Capsule())
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                    .position(x: centre.x, y: centre.y + size * 0.42 + 19)
            }
        }
        .frame(width: frame.width, height: frame.height)
        .windowAppearance(model.settings.appearance)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ripe tomato, \(stateText), \(time)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { click() }
    }

    private func draw(_ pat: PatFrame?, sleepiness: Double, centre: CGPoint, in context: GraphicsContext) {
        let scale = size / 120
        let ground = CGPoint(x: centre.x, y: centre.y + 48 * scale)
        let width = CGFloat(pat?.scaleX ?? 1), height = CGFloat(pat?.scaleY ?? 1)

        let shadow = CGRect(x: ground.x - 44 * scale * width, y: ground.y - 3 * scale, width: 88 * scale * width, height: 10.4 * scale)
        context.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.22)))

        // Stands on the ground, so a pat pushes the top down.
        var art = context
        art.translateBy(x: ground.x, y: ground.y)
        art.rotate(by: .degrees(pat?.rotation ?? 0))
        art.scaleBy(x: scale * width, y: scale * height)
        art.translateBy(x: -60, y: -108)
        let face = self.face(for: pat, sleepiness: sleepiness)
        if let phase = model.phase, phase.kind == .rest {
            // A paused break is the grey tomato too, so the glass fades into it.
            if sleepiness < 1 {
                var layer = art
                layer.opacity = 1 - sleepiness
                TomatoArt.glass(layer, level: Juice.level(step: Juice.step(progress: progress)), face: face)
            }
            if sleepiness > 0 {
                var layer = art
                layer.opacity = sleepiness
                TomatoArt.tomato(layer, greyness: 1, face: face)
            }
        } else {
            TomatoArt.tomato(art, color: fruitColor, greyness: sleepiness, face: face)
        }

        var above = context
        above.translateBy(x: centre.x, y: centre.y)
        above.scaleBy(x: scale, y: scale)
        if let pat {
            for (heart, spot) in zip(pat.hearts, [CGPoint(x: -44, y: -26), CGPoint(x: 46, y: -34), CGPoint(x: 26, y: -46)]) where heart.opacity > 0 {
                var layer = above
                layer.opacity = heart.opacity
                layer.translateBy(x: spot.x, y: spot.y - 30 * CGFloat(heart.rise))
                layer.scaleBy(x: 1.25 * CGFloat(heart.scale), y: 1.25 * CGFloat(heart.scale))
                TomatoArt.heart(layer)
            }
        }
    }

    private func face(for pat: PatFrame?, sleepiness: Double) -> TomatoArt.Face {
        // Waking up is always quick, and during a pat it's already happy.
        if sleepiness > 0, pat == nil || isPaused { return .dozing(sleepiness, afterPat: mood.wasPatted) }
        if let pat { return .patted(mouthOpen: pat.mouthOpen) }
        return mood.isBlinking ? .blinking : .awake
    }

    private var isPaused: Bool {
        if case .paused = model.status { return true }
        return false
    }

    private var progress: Double {
        guard let phase = model.phase, phase.duration > 0 else { return 0 }
        return 1 - model.remaining / phase.duration
    }

    private var fruitColor: RGB {
        guard model.phase != nil else { return Ripeness.red } // ripe and ready, like the menu bar icon
        return Ripeness.color(step: Ripeness.step(progress: progress))
    }

    private var time: String {
        TimeFormat.clock(model.status == .idle ? TimeInterval(model.settings.workMinutes * 60) : model.remaining)
    }

    private var stateText: String {
        switch model.status {
        case .idle: return "ready"
        case .paused: return "paused"
        case .running: return model.phase?.kind == .rest ? "break" : "focus"
        }
    }
}

/// The z's floating up while it sleeps. macOS moves them by itself, so Ripe does no work however long it's paused;
/// redrawing them 20 times a second took around 10% of a processor core.
private struct SnoreView: NSViewRepresentable {
    /// Centre of the tomato's drawing square, from the top left.
    let centre: CGPoint
    let scale: CGFloat

    private final class FlippedView: NSView {
        override var isFlipped: Bool { true } // y goes down, as in the tomato's drawing
    }

    func makeNSView(context: Context) -> NSView {
        let view = FlippedView()
        view.wantsLayer = true
        let letter = Self.letter
        for index in Snore.zs(at: 0).indices {
            let steps = (0...72).map { Snore.zs(at: Snore.period * Double($0) / 72)[index] }
            let float = CAAnimationGroup()
            float.animations = [
                keyframes("position", steps.map { NSValue(point: CGPoint(x: centre.x + scale * (38 + 22 * $0.rise + 5 * $0.sway),
                                                                         y: centre.y - scale * (36 + 50 * $0.rise))) }),
                keyframes("opacity", steps.map(\.opacity)),
                keyframes("transform.scale", steps.map { $0.scale * scale }),
            ]
            float.duration = Snore.period
            float.repeatCount = .infinity
            float.isRemovedOnCompletion = false
            float.preferredFrameRateRange = Self.frameRate
            let z = CALayer()
            z.bounds.size = letter.size
            z.contents = letter.layerContents(forContentsScale: 3)
            z.opacity = 0 // only seen while it floats
            z.add(float, forKey: nil)
            view.layer?.addSublayer(z)
        }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}

    /// Slow enough to save battery, fast enough for something that drifts.
    private static let frameRate = CAFrameRateRange(minimum: 10, maximum: 20, preferred: 20)

    private func keyframes(_ property: String, _ values: [Any]) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: property)
        animation.values = values
        animation.duration = Snore.period
        animation.preferredFrameRateRange = Self.frameRate
        return animation
    }

    /// White with a dark edge below, so it's readable on a pale desktop too.
    private static let letter: NSImage = {
        let plain = NSFont.systemFont(ofSize: 22, weight: .heavy)
        let font = plain.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 22) } ?? plain
        let size = ("z" as NSString).size(withAttributes: [.font: font])
        return NSImage(size: NSSize(width: size.width, height: size.height + 1.5), flipped: false) { _ in
            ("z" as NSString).draw(at: .zero, withAttributes: [.font: font, .foregroundColor: NSColor.black.withAlphaComponent(0.35)])
            ("z" as NSString).draw(at: NSPoint(x: 0, y: 1.5), withAttributes: [.font: font, .foregroundColor: NSColor.white])
            return true
        }
    }()
}
