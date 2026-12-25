import AppKit
import SwiftUI

/// Confirms what a keyboard shortcut just did: a play or pause symbol, what's happening, and the time left.
struct ShortcutSign: View {
    static let size = CGSize(width: 240, height: 96)
    static let seconds = 1.4

    let symbol: String
    let title: String
    let time: String

    @State private var isVisible = false

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .bold))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(time).font(.system(size: 13, design: .monospaced)).foregroundStyle(Theme.muted)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Theme.window, in: RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
        .scaleEffect(isVisible || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : 0.8)
        .opacity(isVisible ? 1 : 0)
        .task {
            withAnimation(.easeOut(duration: 0.15)) { isVisible = true }
            try? await Task.sleep(for: .seconds(Self.seconds - 0.3))
            withAnimation(.easeIn(duration: 0.25)) { isVisible = false }
        }
        .accessibilityHidden(true) // VoiceOver hears it as an announcement instead
    }
}
