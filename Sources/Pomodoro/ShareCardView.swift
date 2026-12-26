import AppKit
import PomodoroCore
import SwiftUI

/// 1080×1920 Instagram Story card for the past week: the food label on a box of tomatoes.
struct ShareCardView: View {
    let data: ShareCardData

    var body: some View {
        VStack(spacing: 40) {
            label
            HStack(alignment: .firstTextBaseline) {
                Text("Ripe").font(.system(size: 60, weight: .black)).tracking(-1)
                Spacer()
                Text(data.dates).font(.system(size: 42, weight: .heavy))
            }
        }
        .foregroundStyle(.black)
        .lineLimit(1)
        .minimumScaleFactor(0.6) // for very long weeks
        .frame(width: 880)
        .padding(.top, 552)
        .frame(width: 1080, height: 1920, alignment: .top)
        .background {
            Canvas { context, _ in TomatoArt.tomato(context, at: CGPoint(x: 540, y: 438), width: 560) } // looks over the label
                .background(Color(red: 1, green: 0.82, blue: 0.30))
        }
    }

    private var label: some View {
        VStack(spacing: 0) {
            Text("Focus Facts").font(.system(size: 183, weight: .black)).tracking(-7).frame(height: 176)
            rule(3)
            row(Text("\(data.weekSessions) \(data.weekSessions == 1 ? "serving" : "servings") this week").font(.system(size: 43)), height: 58)
            row(Text("Serving size").font(.system(size: 43, weight: .heavy)), Text("1 tomato").font(.system(size: 43, weight: .heavy)), height: 54)
            rule(26).padding(.top, 6)
            row(Text("Focus").font(.system(size: 88, weight: .black)),
                TimeFormat.styled(data.weekSeconds, size: 124, units: 0.7) { .system(size: $0, weight: .black) }.tracking(-3), height: 126)
            rule(13)
            row(Text(""), Text("% of week").font(.system(size: 33, weight: .heavy)), height: 46)
            ForEach(data.days) { day in
                rule(2)
                row(Text(day.day.formatted(.dateTime.weekday(.wide))).font(.system(size: 41, weight: .heavy))
                        + Text("  \(TimeFormat.duration(day.seconds))").font(.system(size: 41)),
                    Text("\(data.percent(of: day.seconds))%").font(.system(size: 41, weight: .heavy)), height: 52)
            }
            rule(26)
            if !data.smallPrint.isEmpty {
                Text(data.smallPrint)
                    .font(.system(size: 35, weight: .medium))
                    .lineSpacing(3)
                    .lineLimit(6)
                    .minimumScaleFactor(1)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 14)
            }
        }
        .padding(EdgeInsets(top: 6, leading: 34, bottom: 26, trailing: 34))
        .background(.white)
        .overlay(Rectangle().strokeBorder(.black, lineWidth: 7))
    }

    private func row(_ left: Text, _ right: Text? = nil, height: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline) {
            left
            Spacer()
            right
        }
        .frame(height: height)
    }

    private func rule(_ height: CGFloat) -> some View {
        Rectangle().frame(height: height)
    }
}

extension ShareCardData {
    /// "20 – 26 Dec". Only breaks at the dash.
    var dates: String {
        guard let first = days.first?.day, let last = days.last?.day else { return "" }
        return (first..<last).formatted(.interval.day().month(.abbreviated)).replacingOccurrences(of: " ", with: "\u{A0}")
    }
}

extension TimeFormat {
    /// A duration with its units smaller than its numbers; `units` is how much smaller.
    static func styled(_ seconds: Int, size: CGFloat, units: CGFloat, font: (CGFloat) -> Font) -> Text {
        duration(seconds).reduce(Text("")) { text, character in
            text + Text(String(character)).font(font(character.isNumber ? size : character == " " ? size * 0.7 : size * units))
        }
    }
}

@MainActor
enum ShareCard {
    /// Renders the card to a PNG in a temporary folder; nil if rendering fails.
    static func png(for data: ShareCardData, now: Date) -> URL? {
        png(of: ShareCardView(data: data), name: "Ripe-week", now: now)
    }

    static func png(of card: some View, name: String, now: Date) -> URL? {
        let renderer = ImageRenderer(content: card)
        renderer.scale = 1
        guard let cgImage = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name)-\(formatter.string(from: now)).png")
        do {
            try png.write(to: url)
            return url
        } catch {
            NSLog("Ripe: failed to write share card: \(error)")
            return nil
        }
    }
}
