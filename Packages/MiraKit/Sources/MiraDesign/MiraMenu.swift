import SwiftUI

// Menus don't exist on the Watch, which builds MiraDesign too; no Watch screen uses one.
#if !os(watchOS)
/// Mira's one menu: a `Menu` that draws only its own label. Without a style a Mac draws a menu as
/// a grey system button, and a menu whose label is an icon as an empty grey box (build 14, 5.93).
/// Every menu goes through this, so none can be missed; `MenuStyleGuardTests` holds that.
public struct MiraMenu<Content: View, Label: View>: View {
    let content: Content
    let label: Label

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    public var body: some View {
        Menu { content } label: { label }
            .menuStyle(.button)
            .buttonStyle(.plain)
            #if os(macOS)
            .menuIndicator(.hidden)
            #endif
    }
}
#endif
