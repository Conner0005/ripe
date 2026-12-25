import AppKit
import PomodoroCore

enum TomatoState: Hashable {
    case ripening(Int) // Ripeness step
    case juice(Int) // Juice step, during a break
    case paused, idle
}

/// The menu bar tomato and its little face, drawn in code (SF Symbols has no tomato) and cached per state.
@MainActor
enum TomatoImage {
    private static var cache: [TomatoState: NSImage] = [:]

    static func image(for state: TomatoState) -> NSImage {
        if let cached = cache[state] { return cached }
        if case .juice(let step) = state {
            let image = glass(level: Juice.level(step: step))
            cache[state] = image
            return image
        }
        let fruit = fruitColor(for: state)
        let leaf = state == .paused ? NSColor.secondaryLabelColor : NSColor(red: 0.13, green: 0.47, blue: 0.24, alpha: 1)
        let isAsleep = state == .paused
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            fruit.setFill()
            NSBezierPath(ovalIn: NSRect(x: 1.5, y: 0.5, width: 15, height: 14)).fill()
            leaf.setFill()
            NSBezierPath(ovalIn: NSRect(x: 4, y: 12, width: 5, height: 3)).fill()
            NSBezierPath(ovalIn: NSRect(x: 9, y: 12, width: 5, height: 3)).fill()
            NSBezierPath(rect: NSRect(x: 8.25, y: 13, width: 1.5, height: 4.5)).fill()
            face(eyes: (5.7, 12.3), eyeY: 7.3, eyeRadius: 1.05, smileWidth: 2.6, isAsleep: isAsleep)
            return true
        }
        image.isTemplate = false // keep the colour; a template image would be drawn monochrome
        cache[state] = image
        return image
    }

    /// A glass of tomato juice with a straw; `level` is how full it is, from 0 to 1.
    private static func glass(level: Double) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let straw = NSBezierPath()
            straw.move(to: NSPoint(x: 10, y: 8))
            straw.line(to: NSPoint(x: 11.8, y: 16.8))
            straw.line(to: NSPoint(x: 14.2, y: 16.8))
            straw.lineWidth = 1.2
            straw.lineCapStyle = .round
            straw.lineJoinStyle = .round
            NSColor(red: 0.25, green: 0.62, blue: 0.34, alpha: 1).setStroke()
            straw.stroke()

            let glass = NSBezierPath()
            glass.move(to: NSPoint(x: 3.6, y: 14))
            glass.line(to: NSPoint(x: 14.4, y: 14))
            glass.line(to: NSPoint(x: 13, y: 1))
            glass.line(to: NSPoint(x: 5, y: 1))
            glass.close()
            glass.lineWidth = 1.1
            glass.lineJoinStyle = .round
            NSColor(white: 1, alpha: 0.75).setFill()
            glass.fill()
            NSGraphicsContext.saveGraphicsState()
            glass.addClip()
            NSColor(red: Ripeness.red.red, green: Ripeness.red.green, blue: Ripeness.red.blue, alpha: 1).setFill()
            NSBezierPath(rect: NSRect(x: 0, y: 1, width: 18, height: 11.5 * level)).fill()
            NSGraphicsContext.restoreGraphicsState()
            NSColor(red: 0.60, green: 0.33, blue: 0.28, alpha: 1).setStroke()
            glass.stroke()
            face(eyes: (6.6, 11.4), eyeY: 7.6, eyeRadius: 0.95, smileWidth: 2.2, isAsleep: false)
            return true
        }
        image.isTemplate = false
        return image
    }

    /// Two bead eyes set wide apart with a tiny smile between them; closed eyes when asleep.
    /// Kept this simple because it has to read at 18 points.
    nonisolated private static func face(eyes: (CGFloat, CGFloat), eyeY: CGFloat, eyeRadius: CGFloat, smileWidth: CGFloat, isAsleep: Bool) {
        let ink = NSColor(red: 0.20, green: 0.07, blue: 0.05, alpha: 1)
        ink.setFill()
        ink.setStroke()
        for x in [eyes.0, eyes.1] {
            if isAsleep {
                curve(centre: NSPoint(x: x, y: eyeY + 0.2), width: 2.5, depth: 0.65)
            } else {
                NSBezierPath(ovalIn: NSRect(x: x - eyeRadius, y: eyeY - eyeRadius, width: eyeRadius * 2, height: eyeRadius * 2)).fill()
            }
        }
        curve(centre: NSPoint(x: (eyes.0 + eyes.1) / 2, y: eyeY - 0.95), width: smileWidth, depth: 0.85)
    }

    /// A line that dips by `depth` in the middle.
    nonisolated private static func curve(centre: NSPoint, width: CGFloat, depth: CGFloat) {
        let path = NSBezierPath()
        let dip = centre.y - depth * 4 / 3 // a cubic's middle reaches 3/4 of the way to its control points
        path.move(to: NSPoint(x: centre.x - width / 2, y: centre.y))
        path.curve(to: NSPoint(x: centre.x + width / 2, y: centre.y),
                   controlPoint1: NSPoint(x: centre.x - width / 6, y: dip),
                   controlPoint2: NSPoint(x: centre.x + width / 6, y: dip))
        path.lineWidth = 0.9
        path.lineCapStyle = .round
        path.stroke()
    }

    private static func fruitColor(for state: TomatoState) -> NSColor {
        let rgb: RGB
        switch state {
        case .ripening(let step): rgb = Ripeness.color(step: step)
        case .juice, .idle: rgb = Ripeness.red
        case .paused: return .secondaryLabelColor
        }
        return NSColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }
}
