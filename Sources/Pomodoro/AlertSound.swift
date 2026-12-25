import AppKit
import AudioToolbox

/// Plays the built-in macOS alert sounds through the system sound service rather than NSSound.
/// NSSound opens the output device inside Ripe, and if that device also has a microphone (many headsets
/// and audio interfaces do), macOS can ask the user to give Ripe microphone access.
enum AlertSound {
    private static var ids: [String: SystemSoundID] = [:]

    /// Call on the main thread.
    static func play(_ name: String) {
        guard let id = ids[name] ?? load(name) else {
            NSSound.beep() // also played by the system
            return
        }
        ids[name] = id
        AudioServicesPlaySystemSound(id)
    }

    private static func load(_ name: String) -> SystemSoundID? {
        let url = URL(fileURLWithPath: "/System/Library/Sounds/\(name).aiff")
        var id = SystemSoundID(0)
        guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else {
            NSLog("Ripe: could not load the sound \(name)")
            return nil
        }
        // Otherwise it's silent for anyone who has turned off "Play user interface sound effects".
        var isUISound: UInt32 = 0
        AudioServicesSetProperty(kAudioServicesPropertyIsUISound, UInt32(MemoryLayout<SystemSoundID>.size), &id,
                                 UInt32(MemoryLayout<UInt32>.size), &isUISound)
        return id
    }
}
