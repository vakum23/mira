import SwiftUI

/// The two row sizes in Mira, used on purpose (astrid, Dec 21: the same tasks looked "smushed" in
/// Calendar and spread out on Today). Compact is for screens that show many things: Calendar and
/// long lists. Comfortable is for Today and detail pages. A row takes every size from here.
public enum RowDensity: Sendable, Equatable {
    case compact, comfortable

    /// The title's serif size.
    public var title: CGFloat { self == .compact ? 15.5 : 17 }
    /// The line under or beside it.
    public var note: CGFloat { self == .compact ? 12 : 12.5 }
    /// Room above and below the words.
    public var vertical: CGFloat { self == .compact ? 8 : 11 }
    /// Between the box and the words.
    public var gap: CGFloat { self == .compact ? 10 : 12 }
    /// The tick box.
    public var box: CGFloat { self == .compact ? 16 : 18 }
}

/// Which folding sections are open, kept on this device only.
public enum FoldMemory {
    private static let key = "mira.openFolds"
    public static func isOpen(_ id: String, startsOpen: Bool, in defaults: UserDefaults = .standard) -> Bool {
        (defaults.dictionary(forKey: key)?[id] as? Bool) ?? startsOpen
    }
    /// How a fold starts: as last left, or as `startsOpen` says for one that doesn't remember.
    public static func starts(_ id: String, startsOpen: Bool, remembers: Bool, in defaults: UserDefaults = .standard) -> Bool {
        remembers ? isOpen(id, startsOpen: startsOpen, in: defaults) : startsOpen
    }
    public static func set(_ id: String, open: Bool, in defaults: UserDefaults = .standard) {
        var all = defaults.dictionary(forKey: key) ?? [:]
        all[id] = open
        defaults.set(all, forKey: key)
    }
}

/// A section that folds: a header with its count, and the rows under it when it's open. It
/// remembers on this device whether it was open. Every long list uses this one.
///
/// The rows are only built while it's open, and they switch without a cross-fade, so two lists
/// never show over each other.
public struct FoldSection<Content: View>: View {
    let id: String
    let title: String
    let count: Int?
    /// Words in the count's place, such as "2 of 5 done": kept whole on one line beside the title.
    let meta: String?
    let dot: Color?
    let forceOpen: Bool
    let remembers: Bool
    @ViewBuilder let content: () -> Content
    @State private var open: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameter id: a stable name for remembering it, such as "anytime.area.<uuid>".
    /// - Parameter forceOpen: open whatever she last chose, while a search has matches in it. What
    ///   she chose is kept for when the search is cleared.
    /// - Parameter remembers: false for a list made fresh each time (Plan my day's moves), which
    ///   then always starts as `startsOpen` says (UX final recheck F7).
    public init(_ title: String, id: String, count: Int? = nil, meta: String? = nil, dot: Color? = nil, startsOpen: Bool = false,
                forceOpen: Bool = false, remembers: Bool = true,
                @ViewBuilder content: @escaping () -> Content) {
        self.id = id
        self.title = title
        self.count = count
        self.meta = meta
        self.dot = dot
        self.forceOpen = forceOpen
        self.remembers = remembers
        self.content = content
        _open = State(initialValue: FoldMemory.starts(id, startsOpen: startsOpen, remembers: remembers))
    }

    public var body: some View {
        let open = self.open || forceOpen
        VStack(alignment: .leading, spacing: 0) {
            Button {
                guard !forceOpen else { return }
                self.open.toggle()
                if remembers { FoldMemory.set(id, open: self.open) }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let dot { Circle().fill(dot).frame(width: 8, height: 8).alignmentGuide(.firstTextBaseline) { $0[.bottom] } }
                    if let meta, typeSize.isAccessibilitySize {
                        // At the accessibility sizes the words go under the name: beside it they
                        // squeezed it until it broke mid-word ("exfoliatin / g", final recheck F2).
                        VStack(alignment: .leading, spacing: 2) {
                            EmojiTitle(title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                                .multilineTextAlignment(.leading)
                            Text(meta).font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else if let meta {
                        // Below them, the TitleRow rule: beside the name while both fit whole on one
                        // line, else under it. Beside, they squeezed a long name to extra lines.
                        Fits {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                EmojiTitle(title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(meta).font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                                    .lineLimit(1).fixedSize()
                            }
                        } narrow: {
                            VStack(alignment: .leading, spacing: 2) {
                                EmojiTitle(title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(meta).font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else {
                        EmojiTitle(title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if meta != nil {
                        EmptyView()
                    } else if let count {
                        // Never one digit per line, however long the title is.
                        Text("\(count)").font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                            .monospacedDigit().lineLimit(1).fixedSize()
                    }
                    LineIcon(.chevR, size: 12).foregroundStyle(MiraTheme.faint)
                        .rotationEffect(.degrees(open ? 90 : 0))
                        .animation(MiraTheme.Motion.ease, value: open)
                }
                .padding(.vertical, 11)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(meta.map { "\(title), \($0)" } ?? count.map { "\(title), \($0)" } ?? title)
            .accessibilityValue(open ? "Open" : "Closed")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { guard !forceOpen else { return }; self.open.toggle(); if remembers { FoldMemory.set(id, open: self.open) } }
            if open { content().transition(.identity) }
        }
        .sensoryFeedback(.selection, trigger: open)
    }
}
