import SwiftUI

extension View {
    /// Swipe left on iPhone and iPad: a "Delete" shows at the row's end; tap it, or swipe all the
    /// way, to delete (build 14, 5.24). The caller's action makes the change, with its Undo. The
    /// row's menu and VoiceOver still offer Delete, and the Mac uses those.
    public func swipeToDelete(_ label: String = "Delete", action: @escaping () -> Void) -> some View {
        modifier(SwipeToDelete(label: label, action: action))
    }
}

/// Where a swipe lands, from how far it went: back, open on its Delete, or all the way.
public enum SwipeReach: Equatable, Sendable {
    case closed, open, delete

    /// The Delete button's width, when it shows.
    public static let button: CGFloat = HitSize.full * 2
    /// Past this (leftwards, in points) the row deletes as the finger lifts.
    public static let all: CGFloat = HitSize.full * 4

    /// `dx` is the swipe's run, negative to the left; `dy` its rise. A swipe that runs more up or
    /// down than across is a scroll, and leaves the row alone.
    public static func reach(dx: CGFloat, dy: CGFloat) -> SwipeReach {
        guard abs(dx) > abs(dy) else { return .closed }
        if dx <= -all { return .delete }
        if dx <= -button / 2 { return .open }
        return .closed
    }
}

struct SwipeToDelete: ViewModifier {
    let label: String
    let action: () -> Void
    @State private var offset: CGFloat = 0
    @State private var resting: CGFloat = 0
    /// The row's own buttons are off while it's swiped and a moment after, so lifting the finger
    /// doesn't also open the row (review Q, as `rowSwipe`).
    @State private var swiping = false
    @State private var swallowEnd: Task<Void, Never>?

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .disabled(swiping)
            // With its Delete showing, a tap on the row puts it back.
            .overlay { if resting < 0 { Color.clear.contentShape(Rectangle()).onTapGesture { settle(0) } } }
            .offset(x: offset)
            .background(alignment: .trailing) {
                if offset < 0 {
                    Button(role: .destructive) { settle(0); action() } label: {
                        Text(label).font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.onDark)
                            .frame(minWidth: max(SwipeReach.button, -offset), maxHeight: .infinity)
                            .background(MiraTheme.danger)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .clipped()
            .simultaneousGesture(
                DragGesture(minimumDistance: 16)
                    .onChanged { v in
                        let dx = v.translation.width, dy = v.translation.height
                        guard abs(dx) > abs(dy) else { return }
                        if !swiping, abs(dx) >= SwipeRule.pressSlop {
                            swallowEnd?.cancel()
                            swiping = true
                        }
                        offset = min(0, resting + dx)
                    }
                    .onEnded { v in
                        if swiping {
                            swallowEnd?.cancel()
                            swallowEnd = Task { @MainActor in
                                try? await Task.sleep(for: SwipeRule.swallow)
                                if !Task.isCancelled { swiping = false }
                            }
                        }
                        switch SwipeReach.reach(dx: resting + v.translation.width, dy: v.translation.height) {
                        case .delete: settle(0); action()
                        case .open: settle(-SwipeReach.button)
                        case .closed: settle(0)
                        }
                    }
            )
        #else
        content
        #endif
    }

    private func settle(_ x: CGFloat) {
        withAnimation(MiraTheme.Motion.ease) { offset = x }
        resting = x
    }
}
