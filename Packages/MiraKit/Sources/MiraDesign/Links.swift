import SwiftUI

/// The one back link (UI review 31): "‹ Today", "‹ Settings", "‹ Projects" all look alike,
/// in the accent's ink at 14, as the prototype's `.ph-back`. Where it leads is its only word.
public struct MiraBackLink: View {
    let label: String
    let spoken: String?
    let trim: CGFloat
    let action: () -> Void
    /// The word's own height, so trimming never cuts into it.
    @State private var lineHeight: CGFloat = 0

    /// - Parameter spoken: what VoiceOver reads, when not the word itself ("Back to Today").
    /// - Parameter trim: how much of the 44-point tap height may tuck under its neighbours above
    ///   and below. Only the empty part is trimmed: at the largest sizes the word fills the
    ///   height, and "Today" was cut to "Todav" by the page under it (final recheck F6).
    public init(_ label: String, spoken: String? = nil, trim: CGFloat = 0, action: @escaping () -> Void) {
        self.label = label
        self.spoken = spoken
        self.trim = trim
        self.action = action
    }

    @Environment(\.backOverride) private var override

    public var body: some View {
        let shown = override?.label ?? label
        Button { if let override { override.action() } else { action() } } label: {
            HStack(spacing: 3) {
                LineIcon(.chevL, size: 14)
                Text(shown).font(MiraTheme.Fonts.inter(14).weight(.medium)).lineLimit(1)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { lineHeight = $0 }
            }
            .foregroundStyle(MiraTheme.accentInk)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(override.map { "Back to \($0.label)" } ?? spoken ?? label)
        .preference(key: InnerBackLinkShown.self, value: override != nil)
        .padding(.vertical, -MiraBackLink.trimmed(trim, lineHeight: lineHeight))
    }

    /// The part of the trim that falls in the empty space above and below the word.
    public static func trimmed(_ trim: CGFloat, lineHeight: CGFloat) -> CGFloat {
        max(0, min(trim, (44 - lineHeight) / 2))
    }
}

/// A page opened from somewhere else (a search result) takes over the page's own back link,
/// so there's one link and it names where she came from (final recheck F10): a project opened
/// from Search says "‹ Search", not "‹ Search" over "‹ Projects".
public struct BackOverride {
    public let label: String
    public let action: @MainActor () -> Void
    public init(_ label: String, action: @escaping @MainActor () -> Void) {
        self.label = label
        self.action = action
    }
}

extension EnvironmentValues {
    @Entry public var backOverride: BackOverride? = nil
}

/// True when a page's own back link is showing the override, so the app doesn't add another.
public struct InnerBackLinkShown: PreferenceKey {
    public static let defaultValue = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// The one link on a card's header that opens the whole list (UI review 7): always "All".
/// "+N more" is for showing the rest inside the card itself (`FewThenMore`), never for leaving it.
public struct AllLink: View {
    let what: String
    let action: () -> Void

    /// - Parameter what: what it opens, for VoiceOver: "habits" reads "All habits".
    public init(_ what: String, action: @escaping () -> Void) {
        self.what = what
        self.action = action
    }

    public var body: some View {
        Button(action: action) { Text("All").hitArea() }
            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            .accessibilityLabel("All \(what)")
    }
}

extension View {
    /// A row that scrolls sideways fades out at its trailing edge, so a chip cut by the edge
    /// reads as "more this way", not as clipped (UI review 12). The mask only uses alpha.
    /// `when`: only while there is more than shows (a row that fits has nothing to hint at).
    public func trailingFade(_ width: CGFloat = 28, when: Bool = true) -> some View {
        mask {
            HStack(spacing: 0) {
                Rectangle()
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(when ? 0 : 1), location: 1)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: width)
            }
        }
    }

    /// Both edges of a sideways row fade where there is more past them: the leading one once it
    /// has scrolled, the trailing one until its end shows.
    public func edgeFade(_ width: CGFloat = 28, leading: Bool, trailing: Bool) -> some View {
        mask {
            HStack(spacing: 0) {
                LinearGradient(stops: [.init(color: .black.opacity(leading ? 0 : 1), location: 0), .init(color: .black, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: width)
                Rectangle()
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(trailing ? 0 : 1), location: 1)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: width)
            }
        }
    }
}

/// How far off a day is, in the one style every list uses (UI recheck R8): small Inter, the
/// accent's ink when it is within a week, quiet otherwise. The words are `RelativeDay`'s.
public struct RelativeDate: View {
    let words: String
    let soon: Bool

    public init(_ words: String, soon: Bool) {
        self.words = words
        self.soon = soon
    }

    public var body: some View {
        Text(words).font(MiraTheme.Fonts.inter(12).weight(.semibold))
            .foregroundStyle(soon ? MiraTheme.accentInk : MiraTheme.sub)
            .lineLimit(1).fixedSize()
    }
}
