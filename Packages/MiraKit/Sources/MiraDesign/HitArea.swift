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
    @State private var id = UUID()
    @Environment(\.hitAreaReport) private var report

    public func body(content: Content) -> some View {
        let o = HitSize.outset(for: size, minWidth: minWidth, minHeight: minHeight)
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .background {
                // Only the component tests set a report: they read where a tap lands from it.
                if let report {
                    Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                        let grown = HitSize.outset(for: frame.size, minWidth: minWidth, minHeight: minHeight)
                        report(HitReach(frame: CGRect(x: frame.minX - grown.leading, y: frame.minY - grown.top,
                                                      width: frame.width + grown.leading + grown.trailing,
                                                      height: frame.height + grown.top + grown.bottom),
                                        minHeight: minHeight, id: id))
                    }
                }
            }
            .padding(o)
            .contentShape(Rectangle())
            .padding(EdgeInsets(top: -o.top, leading: -o.leading, bottom: -o.bottom, trailing: -o.trailing))
    }
}

/// Where a hit area takes taps, in window coordinates, and the height it was asked for
/// (`HitSize.chip` marks a dense pill). Reported to `\.hitAreaReport`, which only tests set.
public struct HitReach: Equatable, Sendable {
    public let frame: CGRect
    public let minHeight: CGFloat
    /// Which hit area reported: one moves and reports again as it settles.
    public var id = UUID()
}

/// For a control that grows its own tap shape (the round check): tells the component tests how far
/// it reaches past its frame, the same way `HitArea` does. Draws and changes nothing.
struct ReachReport: ViewModifier {
    let outset: CGFloat
    @State private var id = UUID()
    @Environment(\.hitAreaReport) private var report

    func body(content: Content) -> some View {
        content.background {
            if let report {
                Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    report(HitReach(frame: frame.insetBy(dx: -outset, dy: -outset), minHeight: HitSize.full, id: id))
                }
            }
        }
    }
}

extension EnvironmentValues {
    /// Set by the component tests to read every hit area's reach; nil in the app.
    @Entry public var hitAreaReport: (@MainActor (HitReach) -> Void)? = nil
}

extension View {
    /// A hit area at least `minWidth` × `minHeight` (default 44×44) that leaves the look and the
    /// layout as they are. Use `HitSize.chip` for the height of a dense pill inside a row.
    public func hitArea(minWidth: CGFloat = HitSize.full, minHeight: CGFloat = HitSize.full) -> some View {
        modifier(HitArea(minWidth: minWidth, minHeight: minHeight))
    }
}
