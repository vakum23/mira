import SwiftUI
import MiraDesign
import MiraModel

/// ⌘K on the Mac (Q30, prototype `search` sheet): Search over the page she's on. Picking a result
/// or a place closes it and goes there; Esc closes it and leaves the page as it was.
struct QuickSearchSheet: View {
    let go: (Place) -> Void
    let edit: (Entry) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { go(.search) } label: {
                    HStack(spacing: 4) { Text("Open full search"); LineIcon(.chevR, size: 11) }
                }
                .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                Spacer()
                Button("esc") { dismiss() }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("Close search")
            }
            .padding(.horizontal, 28).padding(.top, 14)
            SearchView()
        }
        .frame(width: 680, height: 600)
        .background(MiraTheme.paper)
        // One column: the sheet is narrower than the window behind it.
        .environment(\.miraLayout, .padP)
        .environment(\.openPlace, go)
        .environment(\.editFromQuickSearch, edit)
    }
}
