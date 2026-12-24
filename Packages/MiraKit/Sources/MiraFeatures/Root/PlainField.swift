import SwiftUI
import MiraDesign

/// A plain text field on paper, flagged red when its value is refused. `wraps` is for a name (a
/// project's, a collection's, a person's): it wraps instead of being cut off, and Return saves it
/// without adding a line break (build 14, 5.30).
struct PlainField: View {
    let placeholder: String
    @Binding var text: String
    var failed: Bool = false
    var wraps: Bool = false
    var submit: () -> Void = {}

    var body: some View {
        field
            .font(MiraTheme.Fonts.body)
            .foregroundStyle(MiraTheme.ink)
            .textFieldStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, wraps ? 8 : 0)
            .frame(minHeight: MiraTheme.Metrics.controlHeight, maxHeight: wraps ? nil : MiraTheme.Metrics.controlHeight)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
            .overlay {
                RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius)
                    .stroke(failed ? MiraTheme.danger : MiraTheme.line)
            }
            .shake(when: failed)
    }

    @ViewBuilder private var field: some View {
        if wraps {
            TitleField(placeholder, text: $text, submit: submit)
        } else {
            TextField(placeholder, text: $text).onSubmit(submit)
        }
    }
}
