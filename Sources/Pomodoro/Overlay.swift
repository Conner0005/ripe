import AppKit
import PomodoroCore
import SwiftUI

/// Stays exactly where it's put; macOS may otherwise move a window down so it doesn't cover the menu bar.
final class FreePanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Briefly shows a view, usually under Ripe's menu bar icon. The window lets clicks through and never takes the keyboard,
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
    /// `view` is given the centre of the icon, measured from the view's top-left corner.
    func show<Content: View>(size: CGSize, seconds: Double, coversMenuBar: Bool, view: (CGPoint) -> Content) {
        guard let (origin, icon) = Self.place(size, coversMenuBar: coversMenuBar) else { return hide() }
        show(size: size, seconds: seconds, origin: origin) { view(icon) }
    }

    /// Shows a view with its bottom-left corner at `origin` on screen.
    func show<Content: View>(size: CGSize, seconds: Double, origin: NSPoint, view: () -> Content) {
        hide()
        let panel = FreePanel(contentRect: NSRect(origin: origin, size: size),
                              styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: view().frame(width: size.width, height: size.height))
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
    private static func place(_ size: CGSize, coversMenuBar: Bool) -> (origin: NSPoint, icon: CGPoint)? {
        let icon = NSApp.windows.first { String(describing: type(of: $0)).contains("StatusBarWindow") }?.frame
        let iconScreen = icon.flatMap { icon in
            // An icon hidden behind the notch, or by a menu bar manager, can report a place that isn't on any screen.
            NSScreen.screens.first { $0.frame.contains(NSPoint(x: icon.midX, y: icon.midY)) }
        }
        guard let screen = iconScreen ?? NSScreen.main ?? NSScreen.screens.first else { return nil }
        var centre = screen.frame.maxX - size.width / 2
        var tomato = centre
        if iconScreen != nil, let icon {
            centre = icon.midX
            tomato = icon.minX + min(icon.width / 2, 17) // the clock, when it's showing, is to the tomato's right
        }
        let x = min(max(centre - size.width / 2, screen.frame.minX), screen.frame.maxX - size.width)
        let top = coversMenuBar ? screen.frame.maxY : screen.visibleFrame.maxY
        let barMiddle = (screen.frame.maxY + screen.visibleFrame.maxY) / 2
        return (NSPoint(x: x, y: top - size.height), CGPoint(x: tomato - x, y: top - barMiddle))
    }
}
