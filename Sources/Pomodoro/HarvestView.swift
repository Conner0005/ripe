import PomodoroCore
import SwiftUI

/// 1080×1920 Instagram Story card with one tomato for every finished session, dropped into a pile.
struct HarvestCardView: View {
    let data: ShareCardData

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(red: 0.86, green: 0.92, blue: 0.88)
            Canvas { context, size in draw(in: context, size: size) }
            VStack(alignment: .leading, spacing: 0) {
                Text("\(data.weekSessions)").font(.system(size: 330, weight: .heavy, design: .rounded)).tracking(-10).frame(height: 300)
                Text("\(data.weekSessions == 1 ? "tomato" : "tomatoes") picked")
                    .font(.system(size: 92, weight: .heavy, design: .rounded))
                    .tracking(-1)
                Text("One for every finished session, \(TimeFormat.duration(data.weekSeconds)) in all")
                    .font(.system(size: 42, weight: .semibold, design: .rounded))
                    .padding(.top, 16)
            }
            .offset(x: 80, y: 212) // clear of the Story controls
            VStack(alignment: .trailing, spacing: 4) {
                Text("Ripe").font(.system(size: 56, weight: .heavy, design: .rounded))
                Text(data.dates).font(.system(size: 40, weight: .semibold, design: .rounded))
            }
            .multilineTextAlignment(.trailing)
            .frame(width: 320, alignment: .trailing) // dates that cross the new year wrap, clear of a three-digit count
            .offset(x: 680, y: 250)
        }
        .foregroundStyle(Color(red: 0.09, green: 0.24, blue: 0.17))
        .frame(width: 1080, height: 1920)
    }

    private func draw(in context: GraphicsContext, size: CGSize) {
        let pile = HarvestPile(count: data.weekSessions, width: size.width - 32, height: 1090, largest: 210)
        for tomato in pile.tomatoes.sorted(by: { $0.y > $1.y }) { // lowest last, so no leaves are hidden
            TomatoArt.tomato(context, at: CGPoint(x: tomato.x + 16, y: size.height - tomato.y), width: tomato.radius * 2.14,
                             tilt: tomato.tilt, color: Ripeness.color(fraction: 0.84 + 0.16 * tomato.shade), face: face(tomato))
        }
    }

    /// Only tomatoes that are nearly upright close their eyes. Tilted, the lines run into the mouth.
    private func face(_ tomato: HarvestPile.Tomato) -> TomatoArt.Face {
        switch (abs(tomato.tilt) < 12, tomato.mood) {
        case (true, ..<0.3): .patted(mouthOpen: 0)
        case (true, ..<0.5): .dozing(1, afterPat: false)
        default: .awake
        }
    }
}

extension ShareCard {
    /// Renders the harvest card to a PNG in a temporary folder; nil if rendering fails.
    static func harvestPNG(for data: ShareCardData, now: Date) -> URL? {
        png(of: HarvestCardView(data: data), name: "Ripe-harvest", now: now)
    }
}
