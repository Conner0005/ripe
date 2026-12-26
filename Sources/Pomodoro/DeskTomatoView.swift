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
        // Smooth during a pat or while nodding off, slow while asleep (only the z's move), and still the rest of the
        // time, so it costs almost nothing to leave on screen.
        let isMoving = mood.patStarted != nil || mood.drowse != nil
        TimelineView(.animation(minimumInterval: isMoving ? nil : 0.05, paused: !isMoving && !isPaused)) { timeline in
            let pat = mood.patStarted.map { PatFrame(at: max(0, timeline.date.timeIntervalSince($0))) }
            let sleepiness = mood.sleepiness(at: timeline.date)
            Canvas { context, _ in draw(pat, sleepiness: sleepiness, at: timeline.date, centre: centre, in: context) }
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

    private func draw(_ pat: PatFrame?, sleepiness: Double, at time: Date, centre: CGPoint, in context: GraphicsContext) {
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
        if sleepiness > 0 {
            for z in Snore.zs(at: time.timeIntervalSinceReferenceDate) {
                var layer = above
                layer.opacity = sleepiness * z.opacity
                layer.translateBy(x: 38 + 22 * CGFloat(z.rise) + 5 * CGFloat(z.sway), y: -36 - 50 * CGFloat(z.rise))
                layer.scaleBy(x: CGFloat(z.scale), y: CGFloat(z.scale))
                let letter = Text("z").font(.system(size: 22, weight: .heavy, design: .rounded))
                layer.draw(letter.foregroundStyle(.black.opacity(0.35)), at: CGPoint(x: 0, y: 1.5)) // readable on a pale desktop too
                layer.draw(letter.foregroundStyle(.white), at: .zero)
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
