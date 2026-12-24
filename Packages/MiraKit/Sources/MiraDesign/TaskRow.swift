import SwiftUI

/// The one row for a task or an event, in Calendar and on Today: the box, then the title, with
/// its date, project and tag beside it where they fit whole and under it where they don't. Every
/// size comes from its `RowDensity`.
///
/// The title takes up to two lines (four at the largest text sizes), and one, ending in "…", when
/// a word in it is longer than the row, so a word is never broken.
public struct MiraTaskRow<Box: View, Beside: View, Under: View>: View {
    let title: String
    let done: Bool
    let density: RowDensity
    let strong: Bool
    let actions: [MiraRowAction]
    let open: () -> Void
    let box: Box
    let beside: Beside
    let under: Under
    @ScaledMetric(relativeTo: .body) private var hundred: CGFloat = 100
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var room: CGFloat = .infinity

    /// - Parameters:
    ///   - strong: a little heavier, for what is happening now.
    ///   - actions: what VoiceOver offers besides opening it.
    ///   - box: the tick box or mark; give it `.onFirstLine(density)`.
    public init(_ title: String, done: Bool, density: RowDensity, strong: Bool = false, actions: [MiraRowAction] = [],
                open: @escaping () -> Void, @ViewBuilder box: () -> Box, @ViewBuilder beside: () -> Beside = { EmptyView() },
                @ViewBuilder under: () -> Under = { EmptyView() }) {
        self.title = title
        self.done = done
        self.density = density
        self.strong = strong
        self.actions = actions
        self.open = open
        self.box = box()
        self.beside = beside()
        self.under = under()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: density.gap) {
            box
            VStack(alignment: .leading, spacing: 2) {
                if Beside.self == EmptyView.self {
                    whole
                } else {
                    Fits {
                        HStack(alignment: .firstTextBaseline, spacing: 8) { words.lineLimit(1).fixedSize(); beside }
                    } narrow: {
                        VStack(alignment: .leading, spacing: 2) {
                            whole
                            // Under the title it has the row's width and may wrap (`.besideWords()`).
                            beside.environment(\.besideIsUnder, true)
                        }
                    }
                }
                under
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { room = $0 }
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(action: open)
            .accessibilityHint("Opens it")
            .accessibilityAction(.default, open)
            .accessibilityActions { ForEach(actions) { a in Button(a.name, action: a.run) } }
        }
        .padding(.vertical, density.vertical)
    }

    private var whole: some View {
        let most = typeSize.isAccessibilitySize ? 4 : 2
        let size = density.title * hundred / 100
        return words.lineLimit(WordWidth.fits(title.emojiSpaced, in: room, serif: size) ? most : 1)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var words: some View {
        EmojiTitle(title).font(MiraTheme.Fonts.serif(density.title).weight(strong ? .medium : .regular))
            .foregroundStyle(done ? MiraTheme.pencil : MiraTheme.ink)
            .strikethrough(done, color: MiraTheme.ink.opacity(0.55))
            .multilineTextAlignment(.leading)
    }
}

/// Something else a row can do, by name.
public struct MiraRowAction: Identifiable {
    public let name: String
    public let run: () -> Void
    public var id: String { name }
    public init(_ name: String, _ run: @escaping () -> Void) {
        self.name = name
        self.run = run
    }
}

extension View {
    /// Centres a box, a mark or a time on the first line of the row's title, at every text size.
    public func onFirstLine(_ density: RowDensity) -> some View { modifier(OnFirstLine(density: density)) }
}

private struct OnFirstLine: ViewModifier {
    let density: RowDensity
    @ScaledMetric(relativeTo: .body) private var hundred: CGFloat = 100
    func body(content: Content) -> some View {
        content.frame(minHeight: density.title * 1.3 * hundred / 100)
    }
}

extension EnvironmentValues {
    /// True when a row's beside part has moved under its title, where it has the row's width.
    @Entry public var besideIsUnder = false
}

extension View {
    /// Words beside a row's title: one whole line while beside it, wrapping to the row's width
    /// once they move under it (they ran past the row at the largest text sizes).
    public func besideWords() -> some View { modifier(BesideWords()) }
}

private struct BesideWords: ViewModifier {
    @Environment(\.besideIsUnder) private var under
    func body(content: Content) -> some View {
        content.lineLimit(under ? nil : 1)
            .fixedSize(horizontal: !under, vertical: under)
    }
}

/// The small ↻ after a repeating thing's title.
public struct RepeatMark: View {
    public init() {}
    public var body: some View {
        LineIcon(.loop, size: 12).foregroundStyle(MiraTheme.faint)
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1.5 }
            .accessibilityElement().accessibilityLabel("Repeats")
    }
}
