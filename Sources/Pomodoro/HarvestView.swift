import PomodoroCore
import SwiftUI

/// A basket holding one tomato per finished session. The pile sits above the rim so every tomato can be counted.
struct HarvestBasketView: View {
    let count: Int
    let width: CGFloat

    private var basketHeight: CGFloat { width * 0.34 }
    private var height: CGFloat { width * 1.1 }

    var body: some View {
        let pile = HarvestPile(count: count)
        let diameter = width * 0.88 / CGFloat(pile.columns)
        let base = height - basketHeight + diameter * 0.25 // the bottom row sinks slightly behind the rim
        ZStack {
            ForEach(pile.slots.indices, id: \.self) { index in
                let slot = pile.slots[index]
                Image(nsImage: TomatoImage.image(for: .idle))
                    .resizable()
                    .frame(width: diameter, height: diameter)
                    .position(x: width / 2 + (CGFloat(slot.x) - CGFloat(pile.columns) / 2) * diameter,
                              y: base - CGFloat(slot.y) * diameter)
            }
            basket
                .frame(width: width, height: basketHeight)
                .position(x: width / 2, y: height - basketHeight / 2)
        }
        .frame(width: width, height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Basket with \(count) \(count == 1 ? "tomato" : "tomatoes")")
    }

    private var basket: some View {
        let wicker = Color(red: 0.79, green: 0.56, blue: 0.32)
        let shade = Color(red: 0.62, green: 0.41, blue: 0.21)
        return ZStack(alignment: .top) {
            ZStack {
                wicker
                VStack(spacing: basketHeight * 0.13) {
                    ForEach(0..<4, id: \.self) { _ in
                        Rectangle().fill(shade.opacity(0.55)).frame(height: basketHeight * 0.05)
                    }
                }
                .padding(.top, basketHeight * 0.12)
                HStack(spacing: width * 0.1) {
                    ForEach(0..<8, id: \.self) { _ in
                        Rectangle().fill(shade.opacity(0.35)).frame(width: width * 0.015)
                    }
                }
            }
            .clipShape(BasketShape())
            Capsule().fill(shade).frame(height: basketHeight * 0.17)
        }
    }
}

/// Wider at the rim than at the base.
private struct BasketShape: Shape {
    func path(in rect: CGRect) -> Path {
        let inset = rect.width * 0.11
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.02, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.02, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + inset, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// 1080×1920 Instagram Story card of the week's basket.
struct HarvestCardView: View {
    let data: ShareCardData
    private let ink = Color(red: 0.32, green: 0.13, blue: 0.10)

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 24) {
                Image(nsImage: TomatoImage.image(for: .idle)).resizable().frame(width: 96, height: 96)
                Text("Ripe").font(.system(size: 88, weight: .bold, design: .rounded))
            }
            Text("This week's harvest")
                .font(.system(size: 56, weight: .medium, design: .rounded))
                .padding(.top, 28)
            Spacer()
            HarvestBasketView(count: data.weekSessions, width: 840)
            Spacer()
            Text("\(data.weekSessions) \(data.weekSessions == 1 ? "tomato" : "tomatoes")")
                .font(.system(size: 130, weight: .bold, design: .rounded))
            Text("\(TimeFormat.duration(data.weekSeconds)) focused")
                .font(.system(size: 56, weight: .semibold, design: .rounded))
                .padding(.top, 8)
            Text("One tomato for every finished session")
                .font(.system(size: 38, weight: .medium, design: .rounded))
                .opacity(0.7)
                .padding(.top, 32)
        }
        .foregroundStyle(ink)
        .padding(.vertical, 200) // clear of the Story controls
        .frame(width: 1080, height: 1920)
        .background(LinearGradient(colors: [Color(red: 1, green: 0.97, blue: 0.91), Color(red: 0.98, green: 0.87, blue: 0.74)],
                                   startPoint: .top, endPoint: .bottom))
    }
}

extension ShareCard {
    /// Renders the basket card to a PNG in a temporary folder; nil if rendering fails.
    static func harvestPNG(for data: ShareCardData, now: Date) -> URL? {
        png(of: HarvestCardView(data: data), name: "Ripe-harvest", now: now)
    }
}
