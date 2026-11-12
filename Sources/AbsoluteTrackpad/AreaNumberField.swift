import SwiftUI

/// Commit complete edits, not transient keystrokes such as the "1" in "1800".
struct AreaNumberField: View {
    var label: String
    var value: Double
    var onCommit: (Double) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            TextField(label, text: $text)
                .textFieldStyle(.roundedBorder).monospacedDigit().focused($focused)
                .accessibilityLabel(label)
                .onSubmit { focused = false }
                .onChange(of: focused) { _, active in if !active { commit() } }
                .onChange(of: value) { _, _ in if !focused { refresh() } }
                .onAppear { refresh() }
        }
    }

    private func refresh() { text = value.formatted(.number.precision(.fractionLength(1)).grouping(.never)) }
    private func commit() {
        let formatter = NumberFormatter(); formatter.numberStyle = .decimal
        if let number = formatter.number(from: text)?.doubleValue, number.isFinite, number != value { onCommit(number) }
        refresh()
    }
}
