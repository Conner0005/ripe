import AppKit
import PomodoroCore
import SwiftUI

/// Colours for the menu bar window and Statistics; each switches with the Mac's light or dark mode.
enum Theme {
    static let window = Color(light: 0xFBFCFC, dark: 0x1E2322)
    static let track = Color(light: 0xEDF1F2, dark: 0x2D3432)
    static let button = Color(light: 0xE6ECEE, dark: 0x363F3C)
    static let line = Color(light: 0xDDE4E6, dark: 0x38403E)
    static let band = Color(light: 0xDCEBE0, dark: 0x284132)
    static let ink = Color(light: 0x1C2321, dark: 0xEEF2F0)
    static let muted = Color(light: 0x54615F, dark: 0xA7B3B0)
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(light: RGB(hex: light), dark: RGB(hex: dark))
    }

    init(_ label: LabelColor) {
        self.init(light: label.light, dark: label.dark)
    }

    private init(light: RGB, dark: RGB) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
    }
}

extension View {
    /// Applies the Appearance setting to the window this view is in. The menu bar itself keeps the Mac's own look.
    func windowAppearance(_ mode: AppearanceMode) -> some View {
        background(WindowAppearance(mode: mode))
    }
}

private struct WindowAppearance: NSViewRepresentable {
    let mode: AppearanceMode

    func makeNSView(context: Context) -> AppearanceView { AppearanceView() }

    func updateNSView(_ view: AppearanceView, context: Context) { view.mode = mode }

    final class AppearanceView: NSView {
        var mode = AppearanceMode.system {
            didSet { apply() }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        private func apply() {
            let appearance: NSAppearance? = switch mode {
            case .system: nil // follow the Mac
            case .light: NSAppearance(named: .aqua)
            case .dark: NSAppearance(named: .darkAqua)
            }
            if window?.appearance != appearance { window?.appearance = appearance }
        }
    }
}

/// For a button that opens a menu. It never looks pressed, because the menu swallows the end of the click
/// and SwiftUI would leave the button dimmed long after the menu closed.
struct SteadyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

/// A button in Statistics: solid for the main action, outlined otherwise.
struct PillButtonStyle: ButtonStyle {
    var solid = false
    /// Never looks pressed, for the same reason as `SteadyButtonStyle`.
    var opensMenu = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(solid ? .semibold : .regular)
            .foregroundStyle(solid ? Theme.window : Theme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(solid ? Theme.ink : Theme.window, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(solid ? Color.clear : Theme.line))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed && !opensMenu ? 0.7 : 1)
    }
}
