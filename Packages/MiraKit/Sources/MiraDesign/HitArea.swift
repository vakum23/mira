import SwiftUI

/// Finger-sized hit areas (build 8 crawl of real data: "All" at 15×15, "+" at 9×9).
/// A tappable thing is at least 44×44; a dense pill or chip inside a row may be 30 tall.
public enum HitSize {
    /// Apple's minimum: 44 points each way.
    public static let full: CGFloat = 44
    /// A pill or chip packed inside a row.
    public static let chip: CGFloat = 30

    /// How far the hit area reaches past each edge of something `size` big so it is at least
    /// `minWidth` × `minHeight`. Zero on a side that is already large enough.
    public static func outset(for size: CGSize, minWidth: CGFloat, minHeight: CGFloat) -> EdgeInsets {
        let dx = max(0, (minWidth - size.width) / 2)
        let dy = max(0, (minHeight - size.height) / 2)
        return EdgeInsets(top: dy, leading: dx, bottom: dy, trailing: dx)
    }
}

/// Grows where a tap lands without moving or resizing anything drawn: the content is padded out
/// to the minimum, given a rectangular content shape, then the padding is taken back, so the
/// layout keeps the content's own size. Put it on a button's label (inside the `label:` closure)
/// so the larger shape is the button's.
public struct HitArea: ViewModifier {
    let minWidth: CGFloat
    let minHeight: CGFloat
    @State private var size: CGSize = .zero

    public func body(content: Content) -> some View {
        let o = HitSize.outset(for: size, minWidth: minWidth, minHeight: minHeight)
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .padding(o)
            .contentShape(Rectangle())
            .padding(EdgeInsets(top: -o.top, leading: -o.leading, bottom: -o.bottom, trailing: -o.trailing))
    }
}

extension View {
    /// A hit area at least `minWidth` × `minHeight` (default 44×44) that leaves the look and the
    /// layout as they are. Use `HitSize.chip` for the height of a dense pill inside a row.
    public func hitArea(minWidth: CGFloat = HitSize.full, minHeight: CGFloat = HitSize.full) -> some View {
        modifier(HitArea(minWidth: minWidth, minHeight: minHeight))
    }
}
