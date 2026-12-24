import SwiftUI

/// Swipes (build 14, 2.12), on iPhone and iPad only: on a task row, swipe right ticks it and
/// swipe left shows its actions (Move, Delete); on a calendar's header strip, and Today's
/// Schedule header, swipe sideways for the next or previous day, week or month.
///
/// They must not fight the other gestures there: a swipe is clearly sideways (well wider than
/// tall), starts away from the screen's leading edge (the system's back swipe), and a row's
/// drag to reorder starts with a hold, which a swipe never waits for.
public enum SwipeRule {
    /// How far right a row is pulled to tick it.
    public static let tickDistance: CGFloat = 72
    /// How far left a row is pulled to show its actions.
    public static let revealDistance: CGFloat = 44
    /// How far a header is pulled to turn the page.
    public static let pageDistance: CGFloat = 60
    /// A swipe that starts this close to the screen's leading edge is the system's back swipe.
    public static let edge: CGFloat = 24
    /// Wider than tall by this much, or it's a scroll.
    public static let slant: CGFloat = 1.5

    public enum RowOutcome: Equatable, Sendable { case none, tick, reveal }

    public static func sideways(dx: CGFloat, dy: CGFloat) -> Bool { abs(dx) > abs(dy) * slant }

    /// What letting go of a row swipe does.
    public static func row(dx: CGFloat, dy: CGFloat, startX: CGFloat) -> RowOutcome {
        guard startX >= edge, sideways(dx: dx, dy: dy) else { return .none }
        if dx >= tickDistance { return .tick }
        if dx <= -revealDistance { return .reveal }
        return .none
    }

    /// Which way a header swipe turns the page: +1 the next (swiped left), -1 the one before.
    public static func page(dx: CGFloat, dy: CGFloat, startX: CGFloat) -> Int {
        guard startX >= edge, sideways(dx: dx, dy: dy), abs(dx) >= pageDistance else { return 0 }
        return dx < 0 ? 1 : -1
    }
}

/// One action behind a row: its word, and whether it removes.
public struct SwipeAction: Identifiable {
    public let label: String
    public let destructive: Bool
    public let perform: () -> Void
    public var id: String { label }
    public init(_ label: String, destructive: Bool = false, perform: @escaping () -> Void) {
        self.label = label
        self.destructive = destructive
        self.perform = perform
    }
}

extension View {
    /// Swipe right to `tick`, left to show `actions` (2.12). Touch screens only; nothing on the Mac.
    public func rowSwipe(tick: (() -> Void)?, actions: [SwipeAction]) -> some View {
        modifier(RowSwipe(tick: tick, actions: actions))
    }

    /// Swipe sideways to turn the page: `step(+1)` for the next, `step(-1)` for the one before (2.12).
    public func pageSwipe(_ step: @escaping (Int) -> Void) -> some View {
        modifier(PageSwipe(step: step))
    }
}

private struct RowSwipe: ViewModifier {
    let tick: (() -> Void)?
    let actions: [SwipeAction]
    @Environment(\.touchSizes) private var touch
    @State private var pull: CGFloat = 0
    @State private var open = false
    @State private var trayWidth: CGFloat = 0

    func body(content: Content) -> some View {
        if touch && (tick != nil || !actions.isEmpty) {
            content
                .offset(x: open ? -trayWidth : pull)
                .background(alignment: .trailing) { if open || pull < 0 { tray } }
                .simultaneousGesture(drag)
                .animation(MiraTheme.Motion.spring, value: open)
                .sensoryFeedback(.selection, trigger: open)
        } else {
            content
        }
    }

    private var tray: some View {
        HStack(spacing: 6) {
            ForEach(actions) { a in
                Button(a.label) { open = false; a.perform() }
                    .buttonStyle(MiraButtonStyle(kind: a.destructive ? .danger : .soft, small: true))
            }
        }
        .fixedSize()
        .onGeometryChange(for: CGFloat.self) { $0.size.width + 8 } action: { trayWidth = $0 }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .global)
            .onChanged { v in
                guard v.startLocation.x >= SwipeRule.edge,
                      SwipeRule.sideways(dx: v.translation.width, dy: v.translation.height) else { return }
                let dx = v.translation.width
                pull = dx > 0 ? (tick == nil ? 0 : min(dx, SwipeRule.tickDistance * 1.3)) : (actions.isEmpty ? 0 : max(dx, -trayWidth - 20))
            }
            .onEnded { v in
                let outcome = SwipeRule.row(dx: v.translation.width, dy: v.translation.height, startX: v.startLocation.x)
                withAnimation(MiraTheme.Motion.spring) {
                    pull = 0
                    switch outcome {
                    case .tick: open = false; tick?()
                    case .reveal: open = !actions.isEmpty
                    case .none: open = false
                    }
                }
            }
    }
}

private struct PageSwipe: ViewModifier {
    let step: (Int) -> Void
    @Environment(\.touchSizes) private var touch

    func body(content: Content) -> some View {
        if touch {
            content
                .contentShape(Rectangle())
                .simultaneousGesture(DragGesture(minimumDistance: 24, coordinateSpace: .global).onEnded { v in
                    let way = SwipeRule.page(dx: v.translation.width, dy: v.translation.height, startX: v.startLocation.x)
                    if way != 0 { step(way) }
                })
        } else {
            content
        }
    }
}
