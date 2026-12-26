import PomodoroCore
import SwiftUI

/// Draws the break-time animation. Shapes are in a 120-point square, like the app's other tomato drawings.
struct PopView: View {
    static let size = CGSize(width: 440, height: 460)

    let title: String
    let subtitle: String
    let start: Start

    enum Start {
        /// Falls from the menu bar icon, whose centre in this view is given.
        case menuBar(icon: CGPoint)
        /// Swells where the desk tomato is, at its size, with the message off to one side of it.
        case onScreen(size: Double, bubble: CGSize)
    }

    static let centre = CGPoint(x: 220, y: 262)

    /// How long it plays for.
    var seconds: Double { PopFrame.duration - skipped }

    /// Set once the view is on screen, so the drop isn't partly over before anyone can see it.
    @State private var started: Date?

    private var centre: CGPoint { Self.centre }
    private var artScale: CGFloat { unit * 150 / 120 }

    /// 1 for the full-size pop; the droplets and shadow shrink with the tomato.
    private var unit: CGFloat {
        if case .onScreen(let size, _) = start { return CGFloat(size) / 150 }
        return 1
    }

    /// The desk tomato is already on the ground, so its pop begins after the fall.
    private var skipped: Double {
        if case .onScreen = start { return PopFrame.landed }
        return 0
    }

    private var icon: CGPoint {
        if case .menuBar(let icon) = start { return icon }
        return centre
    }

    private var bubbleCentre: CGPoint {
        if case .onScreen(_, let offset) = start { return CGPoint(x: centre.x + offset.width, y: centre.y + offset.height) }
        return CGPoint(x: centre.x, y: centre.y + 131)
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let frame = PopFrame(at: skipped + (started.map { max(0, timeline.date.timeIntervalSince($0)) } ?? 0))
            ZStack {
                Canvas { context, _ in draw(frame, in: context) }
                bubble
                    .scaleEffect(CGFloat(frame.bubble.scaleX))
                    .opacity(frame.bubble.opacity)
                    .position(bubbleCentre)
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
            let x = centre.x + unit * drop.x * CGFloat(frame.dropSpread)
            let y = centre.y + unit * (3 + drop.y * CGFloat(frame.dropSpread) + CGFloat(frame.dropFall))
            let side = unit * drop.size
            let circle = CGRect(x: x - side / 2, y: y - side / 2, width: side, height: side)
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
        let width = unit * 110 * nearness * CGFloat(frame.tomato.scaleX)
        let oval = CGRect(x: centre.x - width / 2, y: centre.y + unit * 56, width: width, height: unit * 13 * nearness)
        context.fill(Path(ellipseIn: oval), with: .color(.black.opacity(0.22 * Double(nearness))))
    }

    /// A drawing context whose 120-point square is moved, turned and stretched as `part` says.
    private func place(_ part: PopFrame.Part, in context: GraphicsContext, at point: CGPoint? = nil) -> GraphicsContext {
        let point = point ?? centre
        var layer = context
        layer.opacity = part.opacity
        layer.translateBy(x: point.x, y: point.y + unit * CGFloat(part.y))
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
    private static let grey = RGB(red: 0.62, green: 0.62, blue: 0.64)
    private static let darkGrey = RGB(red: 0.44, green: 0.44, blue: 0.46)
    static let seed = Color(red: 1, green: 0.88, blue: 0.54)
    private static let green = RGB(red: 0.25, green: 0.62, blue: 0.34)
    private static let stem = RGB(red: 0.18, green: 0.48, blue: 0.26)
    private static let ink = Color(red: 0.20, green: 0.07, blue: 0.05)
    static let leafGreen = paint(green)
    static let stemGreen = paint(stem)

    enum Face {
        case awake, blinking, winking
        /// Eyes closing, from awake (0) to asleep (1); after a pat they start happily shut instead of open.
        case dozing(Double, afterPat: Bool)
        /// Happy eyes and pink cheeks; the mouth goes from a smile (0) to a round "o" (1).
        case patted(mouthOpen: Double)
    }

    static func tomato(_ context: GraphicsContext, color: RGB = Ripeness.red, greyness: Double = 0, face: Face = .awake) {
        guard context.opacity > 0 else { return }
        var body = Path()
        body.move(to: p(60, 28))
        body.addCurve(to: p(106, 66), control1: p(84, 22), control2: p(106, 38))
        body.addCurve(to: p(60, 108), control1: p(106, 92), control2: p(86, 108))
        body.addCurve(to: p(14, 66), control1: p(34, 108), control2: p(14, 92))
        body.addCurve(to: p(60, 28), control1: p(14, 38), control2: p(36, 22))
        context.fill(body, with: .color(paint(color, grey, greyness)))
        var shine = Path()
        shine.move(to: p(27, 55))
        shine.addCurve(to: p(42, 38), control1: p(29, 46), control2: p(35, 40))
        context.stroke(shine, with: .color(.white.opacity(0.42)), style: line(5))
        leaf(context, greyness: greyness)
        draw(face, in: context, y: 70)
    }

    /// A tomato whose fruit is centred on a point and `width` across, for pictures with more than one.
    static func tomato(_ context: GraphicsContext, at centre: CGPoint, width: CGFloat, tilt: Double = 0, color: RGB = Ripeness.red, face: Face = .awake) {
        var context = context
        context.translateBy(x: centre.x, y: centre.y)
        context.rotate(by: .degrees(tilt))
        context.scaleBy(x: width / 92, y: width / 92)
        context.translateBy(x: -60, y: -68)
        tomato(context, color: color, face: face)
    }

    /// The yellow flower a tomato grows from.
    static func flower(_ context: GraphicsContext, at centre: CGPoint, width: CGFloat) {
        for petal in 0..<5 {
            var context = context
            context.translateBy(x: centre.x, y: centre.y)
            context.rotate(by: .degrees(Double(petal) * 72))
            context.scaleBy(x: width / 100, y: width / 100)
            var path = Path()
            path.move(to: p(0, 0))
            path.addCurve(to: p(0, -50), control1: p(22, -14), control2: p(12, -38))
            path.addCurve(to: p(0, 0), control1: p(-12, -38), control2: p(-22, -14))
            context.fill(path, with: .color(seed))
        }
        context.fill(oval(centre.x, centre.y, width * 0.11, width * 0.11), with: .color(Color(red: 0.95, green: 0.66, blue: 0.23)))
    }

    /// A glass of juice with a slice on the rim; `level` is how full it is, from 0 to 1.
    static func glass(_ context: GraphicsContext, level: Double, face: Face) {
        var straw = Path()
        straw.move(to: p(66, 60))
        straw.addLine(to: p(80, 6))
        straw.addLine(to: p(94, 6))
        context.stroke(straw, with: .color(paint(green)), style: line(6))

        var glass = Path()
        glass.move(to: p(28, 26))
        glass.addLine(to: p(92, 26))
        glass.addLine(to: p(84, 104))
        glass.addQuadCurve(to: p(75, 112), control: p(83, 112))
        glass.addLine(to: p(45, 112))
        glass.addQuadCurve(to: p(36, 104), control: p(37, 112))
        glass.closeSubpath()
        context.fill(glass, with: .color(.white.opacity(0.78)))
        var inside = context
        inside.clip(to: glass)
        let top = 112 - 76 * CGFloat(level)
        inside.fill(Path(CGRect(x: 20, y: top, width: 80, height: 90)), with: .color(red))
        inside.fill(Path(CGRect(x: 20, y: top, width: 80, height: 5)), with: .color(Color(red: 1, green: 0.49, blue: 0.44)))
        context.stroke(glass, with: .color(Color(red: 0.60, green: 0.33, blue: 0.28)), style: line(4))
        draw(face, in: context, y: 74, spread: 15, eye: 5)
    }

    static func heart(_ context: GraphicsContext) {
        var heart = Path()
        heart.move(to: p(0, 4))
        heart.addCurve(to: p(-1.5, -9), control1: p(-9, -3), control2: p(-6, -10))
        heart.addCurve(to: p(0, -7), control1: p(-0.5, -8.8), control2: p(0, -7.6))
        heart.addCurve(to: p(1.5, -9), control1: p(0, -7.6), control2: p(0.5, -8.8))
        heart.addCurve(to: p(0, 4), control1: p(6, -10), control2: p(9, -3))
        context.fill(heart, with: .color(Color(red: 1, green: 0.37, blue: 0.49)))
    }

    static func leaf(_ context: GraphicsContext, greyness: Double = 0) {
        guard context.opacity > 0 else { return }
        var leaves = Path()
        leaves.move(to: p(60, 32))
        leaves.addCurve(to: p(26, 28), control1: p(50, 20), control2: p(36, 20))
        leaves.addCurve(to: p(55, 36), control1: p(34, 38), control2: p(46, 40))
        leaves.addCurve(to: p(60, 55), control1: p(54, 44), control2: p(56, 50))
        leaves.addCurve(to: p(65, 36), control1: p(64, 50), control2: p(66, 44))
        leaves.addCurve(to: p(94, 28), control1: p(74, 40), control2: p(86, 38))
        leaves.addCurve(to: p(60, 32), control1: p(84, 20), control2: p(70, 20))
        context.fill(leaves, with: .color(paint(green, darkGrey, greyness)))
        var stalk = Path()
        stalk.move(to: p(60, 32))
        stalk.addCurve(to: p(68, 9), control1: p(59, 22), control2: p(61, 14))
        context.stroke(stalk, with: .color(paint(stem, darkGrey, greyness)), style: line(6))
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
        draw(.winking, in: context, y: 66)
    }

    /// The same simple face as the menu bar icon: eyes set wide apart and a tiny mouth.
    private static func draw(_ face: Face, in context: GraphicsContext, y: CGFloat, spread: CGFloat = 20, eye r: CGFloat = 6) {
        let left = 60 - spread, right = 60 + spread
        /// A line that bows down by `depth`, or up if it's negative.
        func bow(_ x: CGFloat, _ y: CGFloat, width: CGFloat, depth: CGFloat) {
            var path = Path()
            path.move(to: p(x - width / 2, y))
            path.addQuadCurve(to: p(x + width / 2, y), control: p(x, y + depth))
            context.stroke(path, with: .color(ink), style: line(4.5))
        }
        func bead(_ x: CGFloat) { context.fill(oval(x, y, r, r), with: .color(ink)) }
        func cheeks(_ strength: Double) {
            for x in [left - 5, right + 5] {
                context.fill(oval(x, y + 11, 6, 3.6), with: .color(Color(red: 1, green: 0.37, blue: 0.43).opacity(0.55 * strength)))
            }
        }
        func smile() { bow(60, y + 6, width: 16, depth: 11) }

        switch face {
        case .awake:
            bead(left)
            bead(right)
            smile()
        case .blinking:
            bow(left, y + 1, width: r * 2, depth: 1)
            bow(right, y + 1, width: r * 2, depth: 1)
            smile()
        case .winking:
            bead(left)
            bow(right, y + 2, width: r * 2, depth: -8)
            smile()
        case .dozing(let amount, let afterPat):
            let t = CGFloat(amount)
            if afterPat {
                cheeks(1 - amount)
                for x in [left, right] { bow(x, y + 2 * (1 - t), width: r * 2, depth: -9 + 16 * t) }
            } else if t < 0.5 {
                for x in [left, right] { context.fill(oval(x, y, r, max(r * (1 - 1.7 * t), 1)), with: .color(ink)) } // lids coming down
            } else {
                for x in [left, right] { bow(x, y, width: r * 2, depth: 7 * (2 * t - 1)) }
            }
            bow(60, y + 6 + t, width: 16 - 7 * t, depth: 11 - 5 * t)
        case .patted(let mouthOpen):
            cheeks(1)
            for x in [left, right] { bow(x, y + 2, width: r * 2, depth: -9) }
            let open = CGFloat(mouthOpen)
            if open > 0.1 {
                context.fill(oval(60, y + 10, 3 + 2.5 * open, 2.5 + 4.5 * open), with: .color(ink))
            } else {
                smile()
            }
        }
    }

    private static func paint(_ colour: RGB, _ other: RGB = grey, _ amount: Double = 0) -> Color {
        let rgb = colour.mixed(with: other, by: amount)
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    private static func line(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
    }
}
