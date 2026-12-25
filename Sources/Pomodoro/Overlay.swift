import AppKit
import PomodoroCore
import SwiftUI

/// Briefly shows a view under Ripe's menu bar icon. The window lets clicks through and never takes the keyboard,
/// so it can't interrupt whatever the user is doing.
@MainActor
final class Overlay {
    /// The tomato that pops when a focus session ends.
    static let pop = Overlay()
    /// The play or pause sign shown after a keyboard shortcut.
    static let sign = Overlay()

    private var panel: NSPanel?

    var isShowing: Bool { panel != nil }

    /// `coversMenuBar` starts the view at the top of the screen, over the icon, instead of just below the menu bar.
    func show(_ view: some View, size: CGSize, seconds: Double, coversMenuBar: Bool) {
        hide()
        guard let origin = Self.origin(for: size, coversMenuBar: coversMenuBar) else { return }
        let panel = NSPanel(contentRect: NSRect(origin: origin, size: size),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        panel.orderFrontRegardless()
        self.panel = panel
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            if self.panel === panel { hide() } // otherwise something newer has already replaced it
        }
    }

    private func hide() {
        panel?.orderOut(nil)
        panel = nil
    }

    /// Bottom-left corner that centres the view under the menu bar icon, kept on screen.
    private static func origin(for size: CGSize, coversMenuBar: Bool) -> NSPoint? {
        let icon = NSApp.windows.first { String(describing: type(of: $0)).contains("StatusBarWindow") }?.frame
        let iconScreen = icon.flatMap { icon in
            // An icon hidden behind the notch, or by a menu bar manager, can report a place that isn't on any screen.
            NSScreen.screens.first { $0.frame.contains(NSPoint(x: icon.midX, y: icon.midY)) }
        }
        guard let screen = iconScreen ?? NSScreen.main ?? NSScreen.screens.first else { return nil }
        var centre = screen.frame.maxX - size.width / 2
        if iconScreen != nil, let icon { centre = icon.midX }
        let x = min(max(centre - size.width / 2, screen.frame.minX), screen.frame.maxX - size.width)
        let top = coversMenuBar ? screen.frame.maxY : screen.visibleFrame.maxY
        return NSPoint(x: x, y: top - size.height)
    }
}
