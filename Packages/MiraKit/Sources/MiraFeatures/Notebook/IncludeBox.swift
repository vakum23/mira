import SwiftUI
import MiraDesign

/// Whether a line Mira read will be added: a square box, so it never looks like a task ticked
/// done (UX review, Dec 21), and VoiceOver reads it as a switch, "Add …, on".
struct IncludeBox: View {
    let isOn: Bool
    let words: String
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isOn ? MiraTheme.accent : .clear)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(isOn ? MiraTheme.accent : MiraTheme.faint, lineWidth: 1.5)
                if isOn {
                    LineIcon(.check, size: 14).foregroundStyle(MiraTheme.paper)
                }
            }
            .frame(width: 22, height: 22)
            .contentShape(Rectangle().inset(by: -10))
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(words.isEmpty ? "Add this line" : "Add “\(words)”")
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
        .accessibilityHint(isOn ? "Untick to leave it out" : "Tick to add it")
    }
}
