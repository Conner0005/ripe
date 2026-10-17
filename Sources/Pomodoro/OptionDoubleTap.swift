import AppKit
import Carbon.HIToolbox
import PomodoroCore

/// Calls `action` when ⌥ Option is double-tapped in any app. Uses a listen-only event tap, which needs
/// Input Monitoring permission; it only looks at which key changed and never records or alters typing.
final class OptionDoubleTap {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var detector = DoubleTapDetector()
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// Shows macOS's Input Monitoring prompt (only the first time it's asked).
    static func requestPermission() {
        CGRequestListenEventAccess()
    }

    /// Returns false if the tap couldn't be created, i.e. Input Monitoring hasn't been allowed.
    func start() -> Bool {
        guard tap == nil else { return true }
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue) | CGEventMask(1 << CGEventType.keyDown.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly, eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                Unmanaged<OptionDoubleTap>.fromOpaque(userInfo!).takeUnretainedValue().handle(type, event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) // callbacks arrive on the main thread
        self.tap = tap
        self.source = source
        return true
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        source = nil
        detector = DoubleTapDetector()
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        var input = DoubleTapDetector.Input.other
        if type == .flagsChanged {
            let key = Int(event.getIntegerValueField(.keyboardEventKeycode))
            let otherModifiers: CGEventFlags = [.maskCommand, .maskControl, .maskShift]
            if (key == kVK_Option || key == kVK_RightOption) && event.flags.intersection(otherModifiers).isEmpty {
                input = event.flags.contains(.maskAlternate) ? .down : .up
            }
        }
        if detector.handle(input, at: TimeInterval(event.timestamp) / 1_000_000_000) { action() }
    }
}
