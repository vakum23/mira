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
        let (w, h) = (minWidth, minHeight)
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .modifier(ReachReport(minHeight: minHeight) { frame in
                let grown = HitSize.outset(for: frame.size, minWidth: w, minHeight: h)
                return CGRect(x: frame.minX - grown.leading, y: frame.minY - grown.top,
                              width: frame.width + grown.leading + grown.trailing,
                              height: frame.height + grown.top + grown.bottom)
            })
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

/// Tells the component tests where a control takes taps (`reach` of its frame), each time it moves.
/// Draws and changes nothing, and does nothing at all in the app, where no report is set. A
/// control that grows its own tap shape (the round check) uses it directly; `HitArea` uses it.
struct ReachReport: ViewModifier {
    let minHeight: CGFloat
    let reach: @Sendable (CGRect) -> CGRect
    /// Set when it appears, never at init: a view placed twice (`Fits` shows one copy and
    /// measures a hidden one) must report as two.
    @State private var id: UUID?
    @Environment(\.hitAreaReport) private var report

    private struct Seen: Equatable { var frame: CGRect; var id: UUID? }

    func body(content: Content) -> some View {
        let current = id
        return content.background {
            if let report {
                Color.clear
                    .onAppear { if id == nil { id = UUID() } }
                    .onGeometryChange(for: Seen.self) { Seen(frame: $0.frame(in: .global), id: current) } action: { seen in
                        guard let id = seen.id else { return }
                        report(HitReach(frame: reach(seen.frame), minHeight: minHeight, id: id))
                    }
            }
        }
    }
}

extension ReachReport {
    /// A tap shape reaching `outset` past the frame on every side.
    init(outset: CGFloat) {
        self.init(minHeight: HitSize.full) { $0.insetBy(dx: -outset, dy: -outset) }
    }
}

extension EnvironmentValues {
    /// Set by the component tests to read every hit area's reach; nil in the app.
    @Entry public var hitAreaReport: (@MainActor (HitReach) -> Void)? = nil
    /// Sizes for a finger (iPhone, iPad): 44-point lines and cells where a pointer makes do with
    /// less (build 14, 4.1–4.3). The Mac, with a pointer, keeps its own sizes. The component
    /// tests set it to measure the touch layout on the Mac they run on.
    @Entry public var touchSizes: Bool = !MiraDevice.isMac
}

extension View {
    /// A hit area at least `minWidth` × `minHeight` (default 44×44) that leaves the look and the
    /// layout as they are. Use `HitSize.chip` for the height of a dense pill inside a row.
    public func hitArea(minWidth: CGFloat = HitSize.full, minHeight: CGFloat = HitSize.full) -> some View {
        modifier(HitArea(minWidth: minWidth, minHeight: minHeight))
    }
}
