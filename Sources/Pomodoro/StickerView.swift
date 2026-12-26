import AppKit
import PomodoroCore
import SwiftUI

/// Text colour for the transparent sticker; each has a shadow that keeps it readable on photos.
enum StickerStyle: CaseIterable, Identifiable {
    case white, black, red

    var id: Self { self }

    var title: String {
        switch self {
        case .white: "White"
        case .black: "Black"
        case .red: "Ripe Red"
        }
    }

    var color: Color {
        switch self {
        case .white: .white
        case .black: .black
        case .red: Color(red: 0.90, green: 0.25, blue: 0.22)
        }
    }

    var shadow: Color {
        switch self {
        case .white, .red: .black.opacity(0.35)
        case .black: .white.opacity(0.5)
        }
    }
}

/// The week as seven tomatoes on a vine, on a transparent background, to paste over a photo in an Instagram Story.
/// The more focus a day had, the bigger and redder its tomato. A day without any is still a flower.
struct StickerView: View {
    let data: ShareCardData
    let style: StickerStyle

    var body: some View {
        VStack(spacing: 0) {
            TimeFormat.styled(data.weekSeconds, size: 236, units: 0.55) { .system(size: $0, weight: .heavy, design: .rounded) }
                .tracking(-5)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 214)
            Canvas { context, size in draw(in: context, size: size) }.frame(height: 336)
            HStack(alignment: .firstTextBaseline) {
                Text("focused this week").font(.system(size: 52, weight: .semibold, design: .rounded))
                Spacer()
                Text("Ripe").font(.system(size: 60, weight: .heavy, design: .rounded))
            }
            .padding(.horizontal, 26)
        }
        .foregroundStyle(style.color)
        .frame(width: 960)
        .shadow(color: style.shadow, radius: 12)
        .padding(40) // room for the shadow so it isn't clipped
    }

    private func draw(in context: GraphicsContext, size: CGSize) {
        let most = Double(max(data.days.map(\.seconds).max() ?? 0, 1))
        let shares = data.days.map { Double($0.seconds) / most }
        var widths = shares.map { max(66, 168 * CGFloat($0.squareRoot())) } // so the area matches the time
        let room = size.width - 60, shrink = min(room * 1.08 / widths.reduce(0, +), 1) // neighbours only just overlap
        widths = widths.map { $0 * shrink }
        let gap = (room - widths.reduce(0, +)) / CGFloat(widths.count - 1)

        context.stroke(vine(width: size.width), with: .color(TomatoArt.leafGreen), style: StrokeStyle(lineWidth: 13, lineCap: .round, lineJoin: .round))
        let symbols = Calendar.current.veryShortWeekdaySymbols
        var left: CGFloat = 30
        for (index, day) in data.days.enumerated() {
            let width = widths[index], x = left + width / 2
            left += width + gap
            let letter = Text(symbols[Calendar.current.component(.weekday, from: day.day) - 1])
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .foregroundColor(style.color)
            context.draw(letter, at: CGPoint(x: x, y: 312))
            guard day.seconds > 0 else {
                TomatoArt.flower(context, at: CGPoint(x: x, y: vineHeight(x) + 44), width: width)
                continue
            }
            let scale = width / 92, stalk = x + 8 * scale // its stalk leans right
            let centre = CGPoint(x: x, y: vineHeight(stalk) + 22 + 59 * scale)
            var branch = Path()
            branch.move(to: CGPoint(x: stalk, y: vineHeight(stalk)))
            branch.addLine(to: CGPoint(x: stalk, y: centre.y - 58 * scale))
            context.stroke(branch, with: .color(TomatoArt.stemGreen), style: StrokeStyle(lineWidth: 6 * scale, lineCap: .round))
            TomatoArt.tomato(context, at: centre, width: width, color: Ripeness.color(fraction: 0.12 + 0.88 * shares[index]),
                             face: shares[index] == 1 ? .patted(mouthOpen: 0) : .awake)
        }
    }

    private func vineHeight(_ x: CGFloat) -> CGFloat { 46 + 26 * sin(x / 150 + 0.4) }

    /// Ends in a curl.
    private func vine(width: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 8, y: vineHeight(8)))
        for x in stride(from: 8, through: width - 40, by: 4) { path.addLine(to: CGPoint(x: x, y: vineHeight(x))) }
        let curl = CGPoint(x: width - 40, y: vineHeight(width - 40) - 19)
        for turn in stride(from: 0, through: 1, by: 0.04) {
            let angle = .pi / 2 - turn * 4.4, radius = 19 * (1 - 0.5 * turn)
            path.addLine(to: CGPoint(x: curl.x + radius * cos(angle), y: curl.y + radius * sin(angle)))
        }
        return path
    }
}

extension ShareCard {
    /// Puts the sticker on the clipboard as a transparent PNG (TIFF too, for Mac apps); false if rendering fails.
    /// With Universal Clipboard it can be pasted straight into an Instagram Story on an iPhone.
    static func copySticker(for data: ShareCardData, style: StickerStyle) -> Bool {
        let renderer = ImageRenderer(content: StickerView(data: data, style: style))
        renderer.scale = 1
        guard let cgImage = renderer.cgImage else { return false }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let png = rep.representation(using: .png, properties: [:]), let tiff = rep.tiffRepresentation else { return false }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.declareTypes([.png, .tiff], owner: nil)
        return pasteboard.setData(png, forType: .png) && pasteboard.setData(tiff, forType: .tiff)
    }
}
