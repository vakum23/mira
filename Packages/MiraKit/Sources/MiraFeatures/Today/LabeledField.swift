import SwiftUI
import MiraDesign

/// A field with its name kept above it: a placeholder is the only label until she types, then
/// it's gone (UX review N10: the goal and unit fields lost their labels once filled).
struct LabeledField<Field: View>: View {
    let label: String
    @ViewBuilder var field: Field

    init(_ label: String, @ViewBuilder field: () -> Field) {
        self.label = label
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(MiraTheme.Fonts.inter(11.5))
                .foregroundStyle(MiraTheme.sub)
                .lineLimit(1)
            field
        }
        .accessibilityElement(children: .contain)
    }
}
