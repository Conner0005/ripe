import PomodoroCore
import SwiftUI

/// Draws the break-time animation. Shapes are in a 120-point square, like the app's other tomato drawings.
struct PopView: View {
    static let size = CGSize(width: 440, height: 460)

    let title: String
    let subtitle: String
    /// Centre of the menu bar icon in this view, where the tomato starts.
    let icon: CGPoint

    /// Set once the view is on screen, so the drop isn't partly over before anyone can see it.
    @State private var started: Date?

    private let centre = CGPoint(x: 220, y: 262)
    private let artScale: CGFloat = 150 / 120

    var body: some View {
        TimelineView(.animation) { timeline in
            let frame = PopFrame(at: started.map { max(0, timeline.date.timeIntervalSince($0)) } ?? 0)
            ZStack {
                Canvas { context, _ in draw(frame, in: context) }
                bubble
                    .scaleEffect(CGFloat(frame.bubble.scaleX))
                    .opacity(frame.bubble.opacity)
                    .position(x: centre.x, y: centre.y + 131)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .onAppear { started = Date() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(subtitle)")
    }

    private var bubble: some View {
        VStack(spacing: 1) {
            Text(title).font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.ink)
            Text(subtitle).font(.system(size: 13)).foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(Theme.window, in: RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
    }

    private func draw(_ frame: PopFrame, in context: GraphicsContext) {
        drawShadow(frame, in: context)
        TomatoArt.splat(place(frame.splat, in: context))
        for drop in Self.drops where frame.dropOpacity > 0 {
            var layer = context
            layer.opacity = frame.dropOpacity
            let x = centre.x + drop.x * CGFloat(frame.dropSpread)
            let y = centre.y + 3 + drop.y * CGFloat(frame.dropSpread) + CGFloat(frame.dropFall)
            let circle = CGRect(x: x - drop.size / 2, y: y - drop.size / 2, width: drop.size, height: drop.size)
            layer.fill(Path(ellipseIn: circle), with: .color(drop.isSeed ? TomatoArt.seed : TomatoArt.red))
        }
        TomatoArt.leaf(place(frame.leaf, in: context))
        TomatoArt.tomato(place(frame.tomato, in: context, at: tomatoCentre(frame)))
    }

    private func tomatoCentre(_ frame: PopFrame) -> CGPoint {
        let fall = CGFloat(frame.fall)
        // Squashing happens against the ground, so the bottom stays put and the top comes down.
        let squash = fall * 48 * artScale * CGFloat(1 - min(frame.tomato.scaleY, 1))
        return CGPoint(x: icon.x + (centre.x - icon.x) * fall, y: icon.y + (centre.y - icon.y) * fall + squash)
    }

    /// Darkens and spreads as the tomato gets close, which makes the fall and bounces read as depth.
    private func drawShadow(_ frame: PopFrame, in context: GraphicsContext) {
        guard frame.tomato.opacity > 0, frame.fall > 0 else { return }
        let nearness = CGFloat(frame.fall * frame.fall)
        let width = 110 * nearness * CGFloat(frame.tomato.scaleX)
        let oval = CGRect(x: centre.x - width / 2, y: centre.y + 56, width: width, height: 13 * nearness)
        context.fill(Path(ellipseIn: oval), with: .color(.black.opacity(0.22 * Double(nearness))))
    }

    /// A drawing context whose 120-point square is moved, turned and stretched as `part` says.
    private func place(_ part: PopFrame.Part, in context: GraphicsContext, at point: CGPoint? = nil) -> GraphicsContext {
        let point = point ?? centre
        var layer = context
        layer.opacity = part.opacity
        layer.translateBy(x: point.x, y: point.y + CGFloat(part.y))
        layer.rotate(by: .degrees(part.rotation))
        layer.scaleBy(x: artScale * CGFloat(part.scaleX), y: artScale * CGFloat(part.scaleY))
        layer.translateBy(x: -60, y: -60)
        return layer
    }

    private struct Drop {
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat
        let isSeed: Bool
    }

    private static let drops: [Drop] = (0..<12).map { index in
        let angle = Double(index * 30 + 12) * .pi / 180
        let distance = 112 + 22 * sin(Double(index) * 1.9)
        return Drop(x: CGFloat(cos(angle) * distance), y: CGFloat(sin(angle) * distance * 0.72),
                    size: [15, 9, 12][index % 3], isSeed: index % 4 == 0)
    }
}

/// The tomato character, drawn in a 120-point square.
enum TomatoArt {
    static let red = Color(red: 0.90, green: 0.25, blue: 0.22)
    static let seed = Color(red: 1, green: 0.88, blue: 0.54)
    private static let green = Color(red: 0.25, green: 0.62, blue: 0.34)
    private static let stem = Color(red: 0.18, green: 0.48, blue: 0.26)
    private static let ink = Color(red: 0.20, green: 0.07, blue: 0.05)

    static func tomato(_ context: GraphicsContext) {
        guard context.opacity > 0 else { return }
        var body = Path()
        body.move(to: p(60, 28))
        body.addCurve(to: p(106, 66), control1: p(84, 22), control2: p(106, 38))
        body.addCurve(to: p(60, 108), control1: p(106, 92), control2: p(86, 108))
        body.addCurve(to: p(14, 66), control1: p(34, 108), control2: p(14, 92))
        body.addCurve(to: p(60, 28), control1: p(14, 38), control2: p(36, 22))
        context.fill(body, with: .color(red))
        var shine = Path()
        shine.move(to: p(27, 55))
        shine.addCurve(to: p(42, 38), control1: p(29, 46), control2: p(35, 40))
        context.stroke(shine, with: .color(Color(red: 1, green: 0.62, blue: 0.57)), style: line(5))
        leaf(context)
        face(context, y: 70, isWinking: false)
    }

    static func leaf(_ context: GraphicsContext) {
        guard context.opacity > 0 else { return }
        var leaves = Path()
        leaves.move(to: p(60, 32))
        leaves.addCurve(to: p(26, 28), control1: p(50, 20), control2: p(36, 20))
        leaves.addCurve(to: p(55, 36), control1: p(34, 38), control2: p(46, 40))
        leaves.addCurve(to: p(60, 55), control1: p(54, 44), control2: p(56, 50))
        leaves.addCurve(to: p(65, 36), control1: p(64, 50), control2: p(66, 44))
        leaves.addCurve(to: p(94, 28), control1: p(74, 40), control2: p(86, 38))
        leaves.addCurve(to: p(60, 32), control1: p(84, 20), control2: p(70, 20))
        context.fill(leaves, with: .color(green))
        var stalk = Path()
        stalk.move(to: p(60, 32))
        stalk.addCurve(to: p(68, 9), control1: p(59, 22), control2: p(61, 14))
        context.stroke(stalk, with: .color(stem), style: line(6))
    }

    static func splat(_ context: GraphicsContext) {
        guard context.opacity > 0 else { return }
        context.fill(oval(60, 68, 46, 37), with: .color(red))
        let blobs: [(reach: Double, radius: CGFloat)] = [(1.02, 13), (1.2, 8), (1, 15), (1.16, 10), (1.02, 12), (1.22, 8), (1, 14), (1.18, 9), (1.02, 12)]
        for (index, blob) in blobs.enumerated() {
            let angle = Double(index * 40 + 15) * .pi / 180
            let x = CGFloat(60 + 46 * blob.reach * cos(angle)), y = CGFloat(68 + 38 * blob.reach * sin(angle))
            var arm = Path()
            arm.move(to: p(60, 68))
            arm.addLine(to: p(x, y))
            context.stroke(arm, with: .color(red), style: line(blob.radius * 1.3))
            context.fill(oval(x, y, blob.radius, blob.radius), with: .color(red))
        }
        for spot in [p(34, 84), p(88, 56), p(80, 90), p(32, 54)] {
            context.fill(oval(spot.x, spot.y, 3, 2), with: .color(seed))
        }
        face(context, y: 66, isWinking: true)
    }

    /// The same simple face as the menu bar icon: bead eyes set wide apart and a tiny smile.
    private static func face(_ context: GraphicsContext, y: CGFloat, isWinking: Bool) {
        context.fill(oval(40, y, 6, 6), with: .color(ink))
        if isWinking {
            var wink = Path()
            wink.move(to: p(74, y + 2))
            wink.addQuadCurve(to: p(86, y + 2), control: p(80, y - 6))
            context.stroke(wink, with: .color(ink), style: line(4.5))
        } else {
            context.fill(oval(80, y, 6, 6), with: .color(ink))
        }
        var smile = Path()
        smile.move(to: p(52, y + 6))
        smile.addQuadCurve(to: p(68, y + 6), control: p(60, y + 17))
        context.stroke(smile, with: .color(ink), style: line(4.5))
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    private static func line(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
    }
}
