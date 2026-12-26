import Foundation

/// Which parts of the desk tomato's drawing are the tomato itself, so the empty space around it ignores the mouse.
/// Points are in its 120-point drawing square, with y going down.
public enum DeskShape {
    case tomato, glass

    public func contains(x: Double, y: Double) -> Bool {
        switch self {
        case .tomato:
            let body = Self.isInside(x, y, centreX: 60, centreY: 67, radiusX: 48, radiusY: 43)
            let leaves = Self.isInside(x, y, centreX: 60, centreY: 28, radiusX: 36, radiusY: 13)
            let stalk = (54...74).contains(x) && (4...30).contains(y)
            return body || leaves || stalk
        case .glass:
            let depth = (y - 24) / 90 // 0 at the rim, 1 at the base
            let glass = (0...1).contains(depth) && abs(x - 60) <= 34 - 8 * depth
            let straw = (70...98).contains(x) && (2...26).contains(y)
            return glass || straw
        }
    }

    private static func isInside(_ x: Double, _ y: Double, centreX: Double, centreY: Double, radiusX: Double, radiusY: Double) -> Bool {
        let dx = (x - centreX) / radiusX, dy = (y - centreY) / radiusY
        return dx * dx + dy * dy <= 1
    }
}
