import PomodoroCore
import SwiftUI

struct MenuBarLabel: View {
    @ObservedObject var model: AppModel

    var body: some View {
        // Side by side, not "\(image) \(clock)" in one Text: the menu bar drops a custom image inside text.
        HStack {
            Image(nsImage: TomatoImage.image(for: state)).renderingMode(.original)
            if model.status != .idle {
                Text(TimeFormat.clock(model.remaining)).monospacedDigit()
            }
        }
    }

    private var state: TomatoState {
        switch model.status {
        case .idle: return .idle
        case .paused: return .paused
        case .running:
            guard let phase = model.phase, phase.kind == .work, phase.duration > 0 else { return .rest }
            return .ripening(Ripeness.step(progress: 1 - model.remaining / phase.duration))
        }
    }
}
