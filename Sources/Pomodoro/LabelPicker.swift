import PomodoroCore
import SwiftUI

/// Picks what the session is for. The choice applies to the session that's running and stays until changed.
struct LabelPicker: View {
    @Binding var settings: PomodoroSettings
    /// Shared with the popover, which gives up its Space shortcut while a name is being typed.
    @Binding var isAdding: Bool
    @State private var newLabel = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack { // not a Group: that would run onDisappear when the menu swaps for the field
            if isAdding { field } else { menu }
        }
        .onDisappear { cancel() }
    }

    private var menu: some View {
        Menu {
            Picker("Label", selection: $settings.currentLabel) {
                Text("No Label").tag(String?.none)
                ForEach(settings.labels, id: \.self) { Text($0).tag(String?.some($0)) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
            Divider()
            Button("New Label…") { isAdding = true }
        } label: {
            HStack(spacing: 5) {
                Text(settings.currentLabel ?? "Add a label").fontWeight(.semibold)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
            }
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(SteadyButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .help("What this session is for")
    }

    private var field: some View {
        HStack(spacing: 6) {
            TextField("New label", text: $newLabel)
                .textFieldStyle(.roundedBorder)
                .focused($fieldFocused)
                .onSubmit(add)
                .onExitCommand(perform: cancel)
                .onAppear { fieldFocused = true }
            Button("Add", action: add)
                .disabled(newLabel.allSatisfy(\.isWhitespace))
            Button("Cancel", action: cancel)
        }
        .controlSize(.small)
    }

    private func add() {
        settings.addLabel(newLabel)
        cancel()
    }

    private func cancel() {
        newLabel = ""
        isAdding = false
    }
}
