import SwiftUI

/// A "•••" that stands alone (a list's actions, a page's More): a full 44-point tap, drawn in
/// the same ink as the search icon, so it's neither faint nor small (build 14, 5.32). Use it as
/// a `Menu`'s or `Button`'s label; the caller says what it's for to VoiceOver.
public struct MoreDots: View {
    public static let side: CGFloat = HitSize.full
    public static let ink: Color = MiraTheme.ink
    let size: CGFloat

    public init(size: CGFloat = 18) { self.size = size }

    public var body: some View {
        IconTap(.dots, size: size, color: Self.ink, side: Self.side)
    }
}
