import SwiftUI

/// The wide layout when it fits across the space, else the narrow one: what ViewThatFits does,
/// measured on the main thread. iPadOS sizes ViewThatFits' options on SwiftUI's background
/// renderer, which runs each ForEach row (main-actor code) off the main thread and stops the
/// app (Dec 18: turning the iPad on a calendar day). Here the wide one is measured as a hidden
/// copy, so nothing runs away from the main thread.
public struct Fits<Wide: View, Narrow: View>: View {
    let wide: Wide
    let narrow: Narrow
    @State private var room: CGFloat = .infinity
    @State private var need: CGFloat = 0

    public init(@ViewBuilder wide: () -> Wide, @ViewBuilder narrow: () -> Narrow) {
        self.wide = wide()
        self.narrow = narrow()
    }

    public var body: some View {
        Group {
            if need <= room { wide } else { narrow }
        }
        // minWidth 0: the wide version, drawn for a moment before it is measured, must not
        // stretch the room it is measured against (the agenda ran off the iPhone, Dec 20).
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { room = $0 }
        .background(alignment: .topLeading) {
            wide.fixedSize()
                .hidden()
                .accessibilityHidden(true)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { need = $0 }
        }
    }
}
