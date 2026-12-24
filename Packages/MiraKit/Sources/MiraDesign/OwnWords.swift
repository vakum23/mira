import SwiftUI

/// Build 14, 5.99: words someone wrote are never cut to one line where they could wrap. A
/// title, a line or a name gets up to three lines and the quiet line under it up to two at the
/// default text size and smaller; above it neither has a cap, since an 80-letter title needs a
/// fourth line on the smallest iPhone from the next size up, and nothing may be cut. One line
/// with "…" is kept only for a fixed slot on a time grid (`WordsWrapGuardTests`).
extension View {
    /// A title, line or name she wrote: three lines, no cap above the default text size.
    public func ownWords() -> some View { modifier(OwnWordsLimit(lines: 3)) }
    /// The quiet line under it: two lines, no cap above the default text size.
    public func quietWords() -> some View { modifier(OwnWordsLimit(lines: 2)) }
}

struct OwnWordsLimit: ViewModifier {
    let lines: Int
    @Environment(\.dynamicTypeSize) private var size

    func body(content: Content) -> some View {
        content
            .lineLimit(Self.limit(lines, size))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    static func limit(_ lines: Int, _ size: DynamicTypeSize) -> Int? { size > .large ? nil : lines }
}
