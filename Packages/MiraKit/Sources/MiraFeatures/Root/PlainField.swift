import SwiftUI
import MiraDesign

/// A plain text field on paper, flagged red when its value is refused.
struct PlainField: View {
    let placeholder: String
    @Binding var text: String
    var failed: Bool = false
    var submit: () -> Void = {}

    var body: some View {
        TextField(placeholder, text: $text)
            .font(MiraTheme.Fonts.body)
            .foregroundStyle(MiraTheme.ink)
            .textFieldStyle(.plain)
            .padding(.horizontal, 12)
            .frame(height: MiraTheme.Metrics.controlHeight)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
            .overlay {
                RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius)
                    .stroke(failed ? MiraTheme.danger : MiraTheme.line)
            }
            .shake(when: failed)
            .onSubmit(submit)
    }
}
