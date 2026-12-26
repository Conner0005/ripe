import AppKit
import PomodoroCore
import SwiftUI

/// The tomato that sits on screen and does what the menu bar one does. Click to start or pause, drag to move.
@MainActor
final class DeskTomato: NSObject {
    /// What the view shows beyond the timer itself.
    final class Mood: ObservableObject {
        @Published var patStarted: Date?
        @Published var isHovered = false
        @Published var isBlinking = false
        /// Set only while nodding off or waking up.
        @Published private(set) var drowse: Drowse?
        /// It nodded off straight after a pat, so its eyes start happy rather than open.
        private(set) var wasPatted = false
        private var sleepiness = 0.0

        func sleepiness(at time: Date) -> Double { drowse?.value(at: time) ?? sleepiness }

        @MainActor
        func drift(toSleep isSleeping: Bool, afterPat: Bool = false) {
            let now = Date(), target = isSleeping ? 1.0 : 0.0
            guard (drowse?.to ?? sleepiness) != target else { return }
            let change = Drowse(from: sleepiness(at: now), to: target, start: now)
            wasPatted = afterPat
            sleepiness = target
            drowse = change
            Task {
                try? await Task.sleep(for: .seconds(change.duration))
                if drowse == change { drowse = nil }
            }
        }

        /// Pausing or resuming in any way. A pat finishes before it nods off, so `click` handles that one.
        @MainActor
        func pausedChanged(_ isPaused: Bool) {
            if !isPaused || patStarted == nil { drift(toSleep: isPaused) }
        }
    }

    private static let centreKey = "deskTomato.centre"

    private unowned let model: AppModel
    private let mood = Mood()
    private var panel: FreePanel?
    private var blinking: Task<Void, Never>?
    private var mouseMonitors: [Any] = []
    /// Where the tomato's centre is on screen while it's showing.
    private var lastCentre: NSPoint?
    /// Counts pops, so an earlier one finishing doesn't bring the tomato back during a later one.
    private var pops = 0

    init(model: AppModel) {
        self.model = model
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(windowBecameKey),
                                               name: NSWindow.didBecomeKeyNotification, object: nil)
    }

    /// Shows, hides or resizes the tomato to match the settings.
    func update() {
        guard model.settings.deskTomatoEnabled else {
            blinking?.cancel()
            blinking = nil
            panel?.orderOut(nil)
            panel = nil
            lastCentre = nil
            mouseMonitors.forEach(NSEvent.removeMonitor)
            mouseMonitors = []
            mood.isHovered = false
            return
        }
        let size = DeskTomatoView.frameSize(for: model.settings.deskTomatoSize)
        let spot = lastCentre ?? savedCentre()
        lastCentre = spot
        let window = panel ?? makePanel()
        panel = window
        window.setFrame(NSRect(origin: origin(for: spot, size: size), size: size), display: true)
        window.orderFrontRegardless()
        if blinking == nil { blinking = blinkNowAndThen() }
        if mouseMonitors.isEmpty { watchMouse() }
        followMouse()
    }

    /// The tomato swells and bursts where it is, then comes back. False if it isn't on screen.
    func pop(title: String, subtitle: String) -> Bool {
        guard let panel, panel.isVisible, let centre = lastCentre, let screen = panel.screen else { return false }
        let size = model.settings.deskTomatoSize.points
        let view = PopView(title: title, subtitle: subtitle, start: .onScreen(size: size, bubble: bubbleOffset(from: centre, size: CGFloat(size), on: screen)))
        Overlay.pop.show(size: PopView.size, seconds: view.seconds + 0.3,
                         origin: NSPoint(x: centre.x - PopView.centre.x, y: centre.y - (PopView.size.height - PopView.centre.y))) {
            view.windowAppearance(model.settings.appearance)
        }
        pops += 1
        let pop = pops
        Task {
            try? await Task.sleep(for: .seconds(0.1)) // the bursting one is drawn over it by now
            panel.alphaValue = 0
            followMouse() // or a click on the burst would still reach the hidden tomato
            try? await Task.sleep(for: .seconds(view.seconds))
            guard pop == pops else { return }
            await fadeIn(panel)
            followMouse() // the pointer may have been resting there all along
        }
        return true
    }

    private func fadeIn(_ panel: NSPanel) async {
        await NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            panel.animator().alphaValue = 1
        }
    }

    // MARK: Mouse

    func click() {
        let started = Date()
        mood.patStarted = started // first, so pausing knows there's a pat to finish
        model.togglePause()
        Task {
            try? await Task.sleep(for: .seconds(PatFrame.settled))
            if mood.patStarted == started, case .paused = model.status { mood.drift(toSleep: true, afterPat: true) }
            try? await Task.sleep(for: .seconds(PatFrame.duration - PatFrame.settled))
            guard mood.patStarted == started else { return } // it's being patted again
            mood.patStarted = nil
            if case .paused = model.status { mood.drift(toSleep: true) } // it may have been paused another way since
        }
    }

    /// A window normally catches clicks anywhere in its rectangle. This lets them through to whatever is behind
    /// unless the pointer is on the tomato itself, so it has to know where the pointer is even over other apps.
    private func watchMouse() {
        let elsewhere = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            MainActor.assumeIsolated { self?.followMouse() }
        }
        let here = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            MainActor.assumeIsolated { self?.followMouse() }
            return event
        }
        mouseMonitors = [elsewhere, here].compactMap { $0 }
    }

    fileprivate func followMouse() {
        guard let panel, NSEvent.pressedMouseButtons == 0 else { return } // a drag keeps hold of the tomato
        let isOnTomato = self.isOnTomato(NSEvent.mouseLocation) && panel.alphaValue > 0.5 // not while it's bursting
        if panel.ignoresMouseEvents == isOnTomato { panel.ignoresMouseEvents = !isOnTomato }
        if mood.isHovered != isOnTomato { mood.isHovered = isOnTomato }
    }

    private func isOnTomato(_ point: NSPoint) -> Bool {
        guard let centre = lastCentre else { return false }
        let scale = model.settings.deskTomatoSize.points / 120
        let isGlass = model.status == .running && model.phase?.kind == .rest
        return (isGlass ? DeskShape.glass : DeskShape.tomato).contains(x: 60 + Double(point.x - centre.x) / scale,
                                                              y: 60 - Double(point.y - centre.y) / scale)
    }

    /// Without this, Ripe isn't told about pointer movement while one of its own windows is in front.
    @objc private func windowBecameKey(_ notification: Notification) {
        (notification.object as? NSWindow)?.acceptsMouseMovedEvents = true
    }

    fileprivate func dragEnded() {
        guard let panel else { return }
        let inView = DeskTomatoView.centre(for: model.settings.deskTomatoSize, in: panel.frame.size)
        let spot = NSPoint(x: panel.frame.minX + inView.x, y: panel.frame.maxY - inView.y)
        lastCentre = spot
        UserDefaults.standard.set(NSStringFromPoint(spot), forKey: Self.centreKey)
        followMouse()
    }

    fileprivate func menu() -> NSMenu {
        let menu = NSMenu()
        for size in DeskTomatoSize.allCases {
            let item = NSMenuItem(title: size.rawValue.capitalized, action: #selector(chooseSize), keyEquivalent: "")
            item.target = self
            item.representedObject = size.rawValue
            item.state = size == model.settings.deskTomatoSize ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let hide = NSMenuItem(title: "Hide Tomato", action: #selector(hideTomato), keyEquivalent: "")
        hide.target = self
        menu.addItem(hide)
        return menu
    }

    @objc private func chooseSize(_ item: NSMenuItem) {
        guard let name = item.representedObject as? String, let size = DeskTomatoSize(rawValue: name) else { return }
        model.settings.deskTomatoSize = size
    }

    @objc private func hideTomato() {
        model.settings.deskTomatoEnabled = false
    }

    // MARK: Window

    private func makePanel() -> FreePanel {
        let panel = FreePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        // On every desktop, but not over full-screen apps, where it would be in the way of films and slides.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let mouse = MouseView()
        mouse.tomato = self
        let content = NSHostingView(rootView: DeskTomatoView(model: model, mood: mood) { [weak self] in self?.click() })
        content.autoresizingMask = [.width, .height]
        mouse.addSubview(content)
        panel.contentView = mouse
        content.frame = mouse.bounds
        return panel
    }

    private func blinkNowAndThen() -> Task<Void, Never> {
        Task { [mood] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(.random(in: 3.5...7)))
                guard !Task.isCancelled else { return }
                mood.isBlinking = true
                try? await Task.sleep(for: .seconds(0.14))
                mood.isBlinking = false
            }
        }
    }

    @objc private func screensChanged() {
        guard let panel else { return }
        let spot = savedCentre()
        lastCentre = spot
        panel.setFrameOrigin(origin(for: spot, size: panel.frame.size))
    }

    // MARK: Position, kept as the tomato's centre so changing its size doesn't move it

    private func origin(for centre: NSPoint, size: CGSize) -> NSPoint {
        let inView = DeskTomatoView.centre(for: model.settings.deskTomatoSize, in: size)
        return NSPoint(x: centre.x - inView.x, y: centre.y - (size.height - inView.y))
    }

    /// Where it was last left, or the bottom-right corner if that isn't on any screen now.
    private func savedCentre() -> NSPoint {
        if let saved = UserDefaults.standard.string(forKey: Self.centreKey).map(NSPointFromString),
           NSScreen.screens.contains(where: { $0.frame.insetBy(dx: 10, dy: 10).contains(saved) }) {
            return saved
        }
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return .zero }
        let size = CGFloat(model.settings.deskTomatoSize.points)
        return NSPoint(x: screen.visibleFrame.maxX - size * 0.75 - 24, y: screen.visibleFrame.minY + size * 0.75 + 40)
    }

    /// Below the tomato if there's room, otherwise above, and never past the sides of the screen.
    private func bubbleOffset(from centre: NSPoint, size: CGFloat, on screen: NSScreen) -> CGSize {
        let area = screen.visibleFrame
        let distance = size * 0.5 + 56
        let isRoomBelow = centre.y - distance - 40 > area.minY
        let x = min(max(centre.x, area.minX + 115), area.maxX - 115)
        return CGSize(width: x - centre.x, height: isRoomBelow ? distance : -distance - size * 0.15)
    }
}

/// Handles the mouse itself, because SwiftUI gestures can't tell a click from dragging the whole window.
private final class MouseView: NSView {
    weak var tomato: DeskTomato?
    private var grabbedAt = NSPoint.zero
    private var windowOrigin = NSPoint.zero
    private var isDragging = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }

    override func menu(for event: NSEvent) -> NSMenu? { tomato?.menu() }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control), let menu = tomato?.menu() {
            NSMenu.popUpContextMenu(menu, with: event, for: self)
            return
        }
        grabbedAt = NSEvent.mouseLocation
        windowOrigin = window?.frame.origin ?? .zero
        isDragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        let now = NSEvent.mouseLocation
        let dx = now.x - grabbedAt.x, dy = now.y - grabbedAt.y
        if hypot(dx, dy) > 4 { isDragging = true } // a slightly shaky click is still a click
        if isDragging { window?.setFrameOrigin(NSPoint(x: windowOrigin.x + dx, y: windowOrigin.y + dy)) }
    }

    override func mouseUp(with event: NSEvent) {
        guard !event.modifierFlags.contains(.control) else { return }
        if isDragging { tomato?.dragEnded() } else { tomato?.click() }
        isDragging = false
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) { tomato?.followMouse() }
    override func mouseMoved(with event: NSEvent) { tomato?.followMouse() }
    override func mouseExited(with event: NSEvent) { tomato?.followMouse() }
}
