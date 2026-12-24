import CoreText
import SwiftUI

// MARK: - Page header (build 10)

/// What a section page's header holds besides its tabs: one control at most. Never a count line
/// and never an add button (the floating + adds; counts sit with what they count).
public enum HeaderControl: Equatable, Sendable {
    /// Tabs, then straight to the page.
    case none
    /// A full-width switch (`MiraSegment(fill: true)`). `counted`: the chosen option shows its count.
    case segment([String], counted: Bool)
    /// A search field, with one 44-point icon button beside it when `button` names one.
    case search(button: String?)

    /// Rows the control takes under the tabs on a phone: 0 or 1, never more.
    public var rows: Int { self == .none ? 0 : 1 }
    /// Whether the header holds a button that adds something. Always false: the floating + adds.
    public var adds: Bool { false }
}

/// The header's measurements and the choices made from them, kept out of the view so they can be
/// checked at every width and text size.
public enum HeaderFit {
    /// Above the tabs.
    public static let top: CGFloat = 4
    /// Between the tabs and the control under them.
    public static let below: CGFloat = 8
    /// From the header to the page's content.
    public static let toContent: CGFloat = 18
    /// The control row's height, and its selected pill's.
    public static let row: CGFloat = HitSize.full
    public static let pill: CGFloat = 36
    /// The track's inset around the pills, and the room between two of them.
    public static let inset: CGFloat = 4
    public static let spacing: CGFloat = 2
    /// Inside one option, each side of its words: 9, so Projects' five fit a 375-point iPhone whole.
    public static let side: CGFloat = 9
    /// Between an option's words and its count.
    public static let countGap: CGFloat = 5
    /// The search control beside the tabs: the field's least width and the button.
    public static let searchField: CGFloat = 260
    /// The least room between the tabs and a control beside them.
    public static let besideGap: CGFloat = 24

    /// The tab words' width at `scale` (as `SectionTabs` lays them out at 21 points, 22 apart).
    public static func tabsWidth(_ words: [String], scale: CGFloat) -> CGFloat {
        WordBarFit.needed(words: words, size: 21 * scale, extra: 4, fixed: 0, gap: 22)
    }

    /// One option's natural width: its words, its count if shown, and its sides.
    public static func optionWidth(_ label: String, count: Int?, scale: CGFloat) -> CGFloat {
        let size = 14 * scale
        let words = interWidth(label, size: size)
        let number = count.map { countGap * scale + interWidth("\($0)", size: size) } ?? 0
        return (words + number).rounded(.up) + 2 * side
    }

    /// The whole switch's natural width (track inset included).
    public static func segmentWidth(_ labels: [String], counts: [Int?], scale: CGFloat) -> CGFloat {
        let parts = labels.indices.map { optionWidth(labels[$0], count: $0 < counts.count ? counts[$0] : nil, scale: scale) }
        return parts.reduce(0, +) + spacing * CGFloat(max(parts.count - 1, 0)) + 2 * inset
    }

    /// Whether the switch scrolls sideways at `width` instead of sharing it: only when its words
    /// don't fit whole. Nothing is ever cut or wrapped.
    public static func scrolls(_ labels: [String], counts: [Int?], width: CGFloat, scale: CGFloat) -> Bool {
        width > 0 && segmentWidth(labels, counts: counts, scale: scale) > width - 1
    }

    /// The width a control needs to sit beside the tabs. For a counted switch the widest option is
    /// measured with a three-digit count, so picking another option never moves it to a new row.
    public static func controlWidth(_ control: HeaderControl, scale: CGFloat) -> CGFloat {
        switch control {
        case .none: return 0
        case .segment(let labels, let counted):
            let widest = labels.indices.max { optionWidth(labels[$0], count: nil, scale: scale) < optionWidth(labels[$1], count: nil, scale: scale) }
            return segmentWidth(labels, counts: labels.indices.map { counted && $0 == widest ? 999 : nil }, scale: scale)
        case .search(let button): return searchField + (button == nil ? 0 : HeaderFit.below + HitSize.full)
        }
    }

    /// iPad and Mac: whether the control fits beside the tabs in one row, or takes a row of its own.
    public static func sameRow(tabs: [String], control: HeaderControl, width: CGFloat, tabScale: CGFloat, textScale: CGFloat) -> Bool {
        guard control != .none, width > 0 else { return false }
        return tabsWidth(tabs, scale: tabScale) + besideGap + controlWidth(control, scale: textScale) <= width
    }

    /// Each option's width in a switch `width` wide: equal shares when every option fits its share;
    /// else each its own width plus an equal part of what's left; else (it scrolls) its own width.
    public static func shares(_ ideal: [CGFloat], width: CGFloat, spacing: CGFloat) -> [CGFloat] {
        guard !ideal.isEmpty else { return [] }
        let room = width - spacing * CGFloat(ideal.count - 1)
        let equal = room / CGFloat(ideal.count)
        if (ideal.max() ?? 0) <= equal { return ideal.map { _ in equal } }
        let sum = ideal.reduce(0, +)
        guard sum <= room else { return ideal }
        return ideal.map { $0 + (room - sum) / CGFloat(ideal.count) }
    }

    /// A word's width in Inter at weight 600 (the chosen option's, the widest).
    public static func interWidth(_ text: String, size: CGFloat) -> CGFloat {
        let font = interDescriptor.map { CTFontCreateWithFontDescriptor($0, size, nil) }
            ?? CTFontCreateWithName("Inter" as CFString, size, nil)
        let s = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(s), nil, nil, nil))
    }

    nonisolated(unsafe) private static let interDescriptor: CTFontDescriptor? = {
        guard let url = Bundle.module.url(forResource: "Inter", withExtension: "ttf"),
              let all = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let first = all.first else { return nil }
        let weight = 0x7767_6874 // 'wght'
        return CTFontDescriptorCreateCopyWithAttributes(first, [kCTFontVariationAttribute: [weight: 600]] as CFDictionary)
    }()
}

/// Options side by side, sharing the row as `HeaderFit.shares` says.
struct ShareRow: Layout {
    var spacing: CGFloat

    /// As wide as offered, so the switch measures its room and not its words (which decides whether
    /// it scrolls); in a scroll view, which offers no width, as wide as its words.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        let natural = ideal.map(\.width).reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0))
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? natural
        return CGSize(width: width, height: ideal.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = HeaderFit.shares(subviews.map { $0.sizeThatFits(.unspecified).width }, width: bounds.width, spacing: spacing)
        var x = bounds.minX
        for (view, w) in zip(subviews, widths) {
            view.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: w, height: bounds.height))
            x += w + spacing
        }
    }
}

/// The one header every section page uses: its tabs, then at most one control. On a phone the
/// control has the row under the tabs, the whole width; on iPad and Mac it sits beside the tabs
/// where both fit, else under them. Never a count line, never an add button.
public struct PageHeader<Section: Hashable, Control: View>: View {
    let title: String
    let sections: [(Section, String)]
    @Binding var selection: Section
    let control: HeaderControl
    let content: Control

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var width: CGFloat = 0
    @ScaledMetric(relativeTo: .title2) private var tabScale: CGFloat = 1
    @ScaledMetric(relativeTo: .subheadline) private var textScale: CGFloat = 1

    /// - Parameters:
    ///   - title: what VoiceOver calls the header (the place's name, never drawn again).
    ///   - control: what `content` is, for measuring; `.none` for tabs alone.
    public init(_ title: String, sections: [(Section, String)], selection: Binding<Section>,
                control: HeaderControl = .none, @ViewBuilder content: () -> Control = { EmptyView() }) {
        self.title = title
        self.sections = sections
        self._selection = selection
        self.control = control
        self.content = content()
    }

    public var body: some View {
        let beside = sizeClass != .compact
            && HeaderFit.sameRow(tabs: sections.map(\.1), control: control, width: width, tabScale: tabScale, textScale: textScale)
        Group {
            if beside {
                HStack(alignment: .center, spacing: HeaderFit.besideGap) {
                    tabs
                    Spacer(minLength: 0)
                    content.frame(width: HeaderFit.controlWidth(control, scale: textScale))
                }
            } else {
                VStack(alignment: .leading, spacing: HeaderFit.below) {
                    tabs
                    if control != .none { content.frame(maxWidth: .infinity) }
                }
            }
        }
        .padding(.top, HeaderFit.top)
        // The page's stack puts 16 under it; 2 more make the header's 18.
        .padding(.bottom, HeaderFit.toContent - 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var tabs: some View {
        SectionTabs(sections, selection: $selection).frame(minHeight: HitSize.full)
    }
}

// MARK: - Under the top bar (build 14, 3.19 and 5.17)

/// The edge where a page meets the app's top bar. Pages scrolled up under it were cut straight
/// across ("Projects Areas Habits" and "Data" sliced in half under Search and Inbox): the bar is
/// solid paper, and the page fades into it over the first few points instead.
public enum TopBarEdge {
    /// How tall the fade is: less than any page's own top padding, so nothing at rest is dimmed.
    public static let fade: CGFloat = 8
    /// The bar's fill.
    public static var fill: Color { MiraTheme.paper }
}

/// The fade at the top of a scrolling page, from the bar's paper to clear. Never takes a tap.
public struct TopBarFade: View {
    public init() {}
    public var body: some View {
        LinearGradient(colors: [TopBarEdge.fill, TopBarEdge.fill.opacity(0)], startPoint: .top, endPoint: .bottom)
            .frame(height: TopBarEdge.fade)
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// The app's top bar: solid paper, so nothing scrolled under it shows through.
    public func topBarFill() -> some View { background(TopBarEdge.fill) }

    /// A page under the top bar: its content fades out as it scrolls up to the bar.
    @ViewBuilder
    public func fadesUnderTopBar(_ on: Bool = true) -> some View {
        if on { overlay(alignment: .top) { TopBarFade() } } else { self }
    }
}

/// The search control for a header's second row: a field, and one icon button beside it if the
/// page has one (Library › Notebook has none: the floating + adds a page, build 14, 5.47).
public struct HeaderSearch: View {
    let prompt: String
    @Binding var text: String
    let icon: MiraIcon
    let button: String?
    let action: () -> Void

    public init(_ prompt: String, text: Binding<String>, icon: MiraIcon, button: String, action: @escaping () -> Void) {
        self.prompt = prompt
        self._text = text
        self.icon = icon
        self.button = button
        self.action = action
    }

    /// The field alone.
    public init(_ prompt: String, text: Binding<String>) {
        self.prompt = prompt
        self._text = text
        self.icon = .search
        self.button = nil
        self.action = {}
    }

    public var body: some View {
        HStack(spacing: HeaderFit.below) {
            HStack(spacing: 10) {
                LineIcon(.search, size: 16).foregroundStyle(MiraTheme.sub)
                TextField(prompt, text: $text)
                    .font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                    .autocorrectionDisabled()
                if !text.isEmpty {
                    Button { text = "" } label: { LineIcon(.close, size: 12).foregroundStyle(MiraTheme.faint).hitArea() }
                        .buttonStyle(.plain).accessibilityLabel("Clear")
                }
            }
            .padding(.horizontal, 16).frame(minHeight: HeaderFit.row)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
            .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).strokeBorder(MiraTheme.line))
            if let button {
                Button(action: action) {
                    LineIcon(icon, size: 18).foregroundStyle(MiraTheme.onDark)
                        .frame(width: HitSize.full, height: HitSize.full)
                        .background(MiraTheme.dark, in: Circle())
                }
                .buttonStyle(PressScale())
                .accessibilityLabel(button)
            }
        }
    }
}
