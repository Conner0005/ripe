import PomodoroCore
import SwiftUI

/// A settings row whose number can be typed or stepped with the arrows.
struct NumberRow: View {
    let title: String
    let unit: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step = 1

    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 6) {
                TextField(title, text: $text)
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(width: 50)
                    .focused($isFocused)
                    .onSubmit(finish)
                Text(unit)
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .leading)
                Stepper(title, value: $value, in: range, step: step)
                    .labelsHidden()
            }
            .help("\(range.lowerBound) to \(range.upperBound)")
        }
        .onAppear { text = String(value) }
        .onChange(of: text) {
            // Allowed numbers apply as they're typed; anything else waits until typing is finished.
            if isFocused, let typed = NumberEntry.value(from: text, in: range), typed == Int(text), typed != value {
                value = typed
            }
        }
        .onChange(of: value) {
            if Int(text) != value { text = String(value) }
        }
        .onChange(of: isFocused) {
            if !isFocused { finish() }
        }
    }

    /// Moves an out-of-range number to the nearest limit, and puts the old number back if it isn't one.
    private func finish() {
        if let typed = NumberEntry.value(from: text, in: range), typed != value { value = typed }
        text = String(value)
    }
}
