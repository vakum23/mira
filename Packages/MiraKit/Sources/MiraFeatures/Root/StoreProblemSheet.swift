import SwiftUI
import MiraModel
import MiraDesign

/// Said once, at launch, when Mira couldn't open her data (audit item 2, Dec 18): what
/// happened, that nothing was deleted, and the copy to share with whoever helps her.
struct StoreProblemSheet: View {
    let problem: StoreProblem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader("Mira couldn't open your data") { EmptyView() }
            switch problem {
            case .keptAside(let copy):
                Text("Nothing was deleted. What was there is kept as a copy on this device, and Mira started a fresh notebook so you can keep going.")
                    .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                Text("Send the copy to whoever helps you with Mira, and it can be put back.")
                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                FlowLayout(spacing: 10) {
                    ShareLink(item: copy) { Text("Share the copy") }
                        .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    Button("Got it") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            case .memoryOnly:
                Text("Mira is open, but what you add now won't be kept after it closes. Your data on this device wasn't touched. Try opening Mira again later.")
                    .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                Button("Got it") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            case .syncOff:
                EmptyView()
            }
        }
        .miraSheet(.small)
    }
}
