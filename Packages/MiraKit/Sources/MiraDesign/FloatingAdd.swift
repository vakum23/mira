import SwiftUI

/// The one + (build 10, astrid on Dec 21): a round dark button at the bottom right of the page,
/// above the tab bar and clear of the home indicator, the way Apple's own apps put their add
/// button. What it adds follows the page ("New project", "New event"); the shell decides that and
/// hands over the words and the action. Pressed and held, it opens a short menu of everything
/// there is to add (the same items are VoiceOver actions on it).
public struct FloatingAdd: View {
    /// One row of the press-and-hold menu.
    public struct MenuItem: Identifiable {
        public let label: String
        public let action: () -> Void
        public var id: String { label }
        public init(_ label: String, action: @escaping () -> Void) {
            self.label = label
            self.action = action
        }
    }

    /// What it says to VoiceOver, naming the action: "New project", "Add anything".
    let label: String
    let menu: [MenuItem]
    @Binding var menuOpen: Bool
    let action: () -> Void

    /// Apple's 56-point floating button.
    public static let size: CGFloat = 56
    /// The plus inside it, and its stroke in the 24-unit box.
    public static let glyph: CGFloat = 25
    public static let glyphWeight: CGFloat = 2
    /// From the trailing edge and the tab bar's top: 16 on iPhone, 24 on iPad.
    public static let phoneInset: CGFloat = 16
    public static let padInset: CGFloat = 24
    /// The menu: rows 54 tall, 264 wide, 12 above the button.
    public static let menuRow: CGFloat = 54
    public static let menuWidth: CGFloat = 264
    public static let menuGap: CGFloat = 12
    /// Extra room at the foot of a scrolling page, so its last row is never under the button.
    public static let pageRoom: CGFloat = 88
    /// iPad: a page's trailing inset while the + shows, so the words at a row's right edge end
    /// clear of it (its inset and size, and a gap; build 14, 5.81).
    public static let padRowClear: CGFloat = padInset + size + 8

    /// The room a page leaves at its foot: the button's own, plus however far it has been lifted
    /// (over Calendar's floating tray), so the last row always scrolls clear of it (build 14, 5.23).
    public static func room(lift: CGFloat) -> CGFloat { pageRoom + max(0, lift) }

    /// How far the button reaches above the bar (or the foot): its inset, its height and the lift.
    public static func reach(inset: CGFloat, lift: CGFloat) -> CGFloat { inset + size + max(0, lift) }

    /// A long press opened the menu, so the release that follows isn't a tap.
    @State private var held = false
    @State private var taps = 0

    public init(label: String, menu: [MenuItem] = [], menuOpen: Binding<Bool>, action: @escaping () -> Void) {
        self.label = label
        self.menu = menu
        self._menuOpen = menuOpen
        self.action = action
    }

    public var body: some View {
        Button {
            if held { held = false; return }
            if menuOpen { menuOpen = false; return }
            taps += 1
            action()
        } label: {
            LineIcon(.plus, size: Self.glyph, weight: Self.glyphWeight)
                .foregroundStyle(MiraTheme.paper)
                .frame(width: Self.size, height: Self.size)
                .background(MiraTheme.dark, in: Circle())
                // A soft, wide shadow and a tight one under it, warm brown on paper.
                .shadow(color: MiraTheme.shadow.opacity(0.5), radius: 12, y: 10)
                .shadow(color: MiraTheme.shadow.opacity(0.3), radius: 2, y: 1)
                .contentShape(Circle())
        }
        .buttonStyle(PressScale())
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.35).onEnded { _ in
            guard !menu.isEmpty else { return }
            held = true
            taps += 1
            withAnimation(MiraTheme.Motion.spring) { menuOpen = true }
        })
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        // The button's own name and actions, set before the menu is added beside it, so each
        // menu row is a button of its own to VoiceOver and to tests, not part of the +.
        .accessibilityLabel(label)
        .accessibilityIdentifier("add.floating")
        .accessibilityActions {
            ForEach(menu) { item in Button(item.label, action: item.action) }
        }
        #if os(iOS)
        .hoverEffect(.lift)
        #endif
        .overlay(alignment: .bottomTrailing) {
            if menuOpen && !menu.isEmpty {
                FloatingAddMenu(items: menu) { menuOpen = false }
                    .padding(.bottom, Self.size + Self.menuGap)
                    .fixedSize()
                    .transition(.scale(scale: 0.85, anchor: .bottomTrailing).combined(with: .opacity))
                    .accessibilityElement(children: .contain)
            }
        }
    }
}

/// The + menu's card: one row per thing to add, 54 tall, 264 wide.
struct FloatingAddMenu: View {
    let items: [FloatingAdd.MenuItem]
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                Button {
                    close()
                    item.action()
                } label: {
                    Text(item.label)
                        .font(MiraTheme.Fonts.inter(16).weight(i == 0 ? .semibold : .regular))
                        .foregroundStyle(MiraTheme.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .padding(.horizontal, 18)
                        .frame(maxWidth: .infinity, minHeight: FloatingAdd.menuRow, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("add.menu.\(i)")
                if i < items.count - 1 { Rectangle().fill(MiraTheme.line).frame(height: MiraTheme.Metrics.hairline) }
            }
        }
        .frame(width: FloatingAdd.menuWidth)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous).strokeBorder(MiraTheme.line))
        .shadow(color: MiraTheme.shadow.opacity(0.35), radius: 14, y: 8)
    }
}
