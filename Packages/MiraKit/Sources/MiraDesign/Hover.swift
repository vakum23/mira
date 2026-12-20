import SwiftUI

/// How a thing answers the pointer on the Mac (Mac review 3, from the prototype's `:hover` rules).
public enum HoverKind: Sendable {
    /// A soft paper wash behind it: title-bar words, list rows, search rows (`.mw:hover`).
    case wash
    /// Lifts a little with a deeper shadow: tracker tiles and schedule blocks.
    case lift
}

extension View {
    /// The prototype's hover state, on the Mac only (iPhone and iPad keep their own pointer
    /// effects). Uses MiraTheme colours, so dark mode follows.
    public func miraHover(_ kind: HoverKind, radius: CGFloat = 9) -> some View {
        modifier(MiraHover(kind: kind, radius: radius))
    }
}

private struct MiraHover: ViewModifier {
    let kind: HoverKind
    let radius: CGFloat
    @State private var over = false

    func body(content: Content) -> some View {
        #if os(macOS)
        switch kind {
        case .wash:
            content
                .background {
                    if over {
                        RoundedRectangle(cornerRadius: radius, style: .continuous).fill(MiraTheme.paper2)
                    }
                }
                .onHover { over = $0 }
        case .lift:
            content
                .offset(y: over ? -2 : 0)
                .shadow(color: MiraTheme.ink.opacity(over ? 0.12 : 0), radius: 8, y: 6)
                .animation(MiraTheme.Motion.ease, value: over)
                .onHover { over = $0 }
        }
        #else
        content
        #endif
    }
}

/// The pointer state for a button style, so `MiraButtonStyle` can change its own fill.
struct HoverReader<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    @State private var over = false

    var body: some View {
        #if os(macOS)
        content(over).onHover { over = $0 }
        #else
        content(false)
        #endif
    }
}
