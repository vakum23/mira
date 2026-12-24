import SwiftUI
import MiraCore
#if canImport(UIKit)
import UIKit
#endif

// The prototype's shared pieces (Design/prototype/css/components.css, js/components.js):
// highlighter words, section tabs, the segmented switch, the monogram, kind glyphs, the
// pencil note, sheet chrome and the ink-in motion. Every screen builds from these.

// MARK: - Highlighter

/// The yellow highlighter stroke behind a selected word: a band from 58% to 90% of the line.
public struct Highlighter: ViewModifier {
    let isOn: Bool
    var opacity: Double = 0.55
    @Environment(\.colorScheme) private var scheme

    public func body(content: Content) -> some View {
        content.background {
            if isOn {
                GeometryReader { g in
                    Rectangle()
                        .fill(scheme == .dark ? Color(red: 200 / 255, green: 150 / 255, blue: 60 / 255).opacity(0.45)
                                              : Color(red: 244 / 255, green: 206 / 255, blue: 120 / 255).opacity(opacity))
                        .frame(height: g.size.height * 0.32)
                        .offset(y: g.size.height * 0.58)
                }
                .transition(.opacity)
            }
        }
    }
}

extension View {
    /// The highlighter behind the current tab, rail word or key fact.
    public func highlighter(_ isOn: Bool = true, opacity: Double = 0.55) -> some View {
        modifier(Highlighter(isOn: isOn, opacity: opacity))
    }
}

// MARK: - Section tabs

/// Serif section words with the highlighter on the current one (`U.tabs`, `.tab`).
public struct SectionTabs<Section: Hashable>: View {
    let sections: [(Section, String)]
    @Binding var selection: Section
    let size: CGFloat

    public init(_ sections: [(Section, String)], selection: Binding<Section>, size: CGFloat = 21) {
        self.sections = sections
        self._selection = selection
        self.size = size
        _scale = ScaledMetric(wrappedValue: 1, relativeTo: TypeStep.style(for: size))
    }

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var wide: CGFloat = 0
    @State private var shown: CGFloat = 0
    /// Whether there is more past the leading and the trailing edge.
    @State private var edges = [false, false]
    /// Dynamic Type, as the words' own style grows.
    @ScaledMetric private var scale: CGFloat

    /// The words' size: as large as the text size asks, but at the largest sizes only as large as
    /// lets every word show across the row, never below the default size; past that the row
    /// scrolls and its edges fade (final recheck: "Day Week Month" with Year off screen, Vision's
    /// "jects … Hc" cut at both edges).
    private var base: CGFloat { tight ? min(size, 18) : size }
    private var fitted: CGFloat { min(base * scale, fit ?? .infinity) }
    /// Set only when the words run past the row: worked out from the row's width then, so a row
    /// that fits is never measured against itself (it is as wide as its words).
    @State private var fit: CGFloat?

    private func refit() {
        guard sizeClass == .compact, shown > 0, wide > shown + 1 else { return }
        let next = SectionTabsFit.size(words: sections.map(\.1), width: shown, wanted: fitted, floor: base,
                                       gap: tight ? 14 : 22)
        if next < fitted { fit = next }
    }

    /// iPhone with four words or more: the prototype's smaller words, closer together
    /// (library.css:552, 18 px and 14 px apart).
    private var tight: Bool { sizeClass == .compact && sections.count > 3 }

    /// Above and below the words inside the iPhone's scrolling row, for their hit area.
    private static var touchRoom: CGFloat { (HitSize.full - 24) / 2 }

    public var body: some View {
        Group {
            if sizeClass == .compact {
                // A word never breaks ("Noteboo / k", astrid's iPhone, Dec 20): where the row is
                // wider than the screen, at large text, it scrolls instead.
                ScrollViewReader { reader in
                    ScrollView(.horizontal, showsIndicators: false) {
                        words.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wide = $0 }
                            .padding(.vertical, Self.touchRoom)
                    }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    // When the words run past the edge (the largest text), the edge fades, so the
                    // row reads as one that scrolls, not as cut off (UI recheck R5).
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { shown = $0 }
                    .onScrollGeometryChange(for: [Bool].self) { g in
                        [g.contentOffset.x > 1, g.contentOffset.x + g.containerSize.width < g.contentSize.width - 1]
                    } action: { _, e in edges = e }
                    .edgeFade(32, leading: edges[0], trailing: edges[1])
                    .onChange(of: wide) { refit() }
                    .onChange(of: shown) { refit() }
                    .onChange(of: scale) { fit = nil }
                    .frame(maxWidth: wide > 0 ? wide : .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                    // The scroll view clips touches to its bounds: room inside it for the words'
                    // 44-point hit area, taken back outside so the layout doesn't move.
                    .padding(.vertical, -Self.touchRoom)
                    .alignmentGuide(.firstTextBaseline) { $0.height * 0.76 }
                    .onAppear { reader.scrollTo(selection) }
                    .onChange(of: selection) { _, s in withAnimation(MiraTheme.Motion.ease) { reader.scrollTo(s) } }
                }
                .layoutPriority(1)
            } else {
                words
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private var words: some View {
        // No gap between the words that a tap can fall into (build 10): each word's tap area
        // reaches half the gap to each side, and the row is pulled back by that much at its ends.
        let half: CGFloat = (tight ? 14 : 22) / 2
        return HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(sections, id: \.0) { section, label in
                let on = selection == section
                Button {
                    // The words change at once and only the highlighter moves: animating the choice
                    // itself cross-faded two whole pages over each other (astrid, Dec 21).
                    selection = section
                } label: {
                    Text(label)
                        .font(Font.custom("Fraunces", fixedSize: fitted).italic().weight(on ? .medium : .regular))
                        .foregroundStyle(on ? MiraTheme.ink : MiraTheme.faint)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 2)
                        .highlighter(on)
                        .padding(.horizontal, half)
                        .hitArea()
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                .id(section)
            }
        }
        .padding(.horizontal, -half)
        .animation(MiraTheme.Motion.ease, value: selection)
    }
}

/// The size at which a row of tab words fits its width (`SectionTabs`).
public enum SectionTabsFit {
    /// The largest size up to `wanted`, and not below `floor`, at which `words` fit `width`.
    public static func size(words: [String], width: CGFloat, wanted: CGFloat, floor: CGFloat, gap: CGFloat) -> CGFloat {
        var size = (wanted * 2).rounded(.down) / 2
        while size > floor {
            if WordBarFit.needed(words: words, size: size, extra: 4, fixed: 0, gap: gap) <= width { return size }
            size -= 0.5
        }
        return min(wanted, floor)
    }
}

// MARK: - Segmented switch

/// The paper-2 capsule switch (`U.seg`): Page | Day, Agenda | Blocks | Journal.
public struct MiraSegment<Value: Hashable & Sendable>: View {
    public struct Option: Sendable {
        let value: Value
        let label: String
        let icon: MiraIcon?
        let orb: Bool
        /// Shown after the words while this option is the chosen one (the `fill` style).
        let count: Int?
        /// The count as VoiceOver says it, "20 projects".
        let said: String?
        public init(_ value: Value, _ label: String, icon: MiraIcon? = nil, orb: Bool = false, count: Int? = nil, said: String? = nil) {
            self.value = value; self.label = label; self.icon = icon; self.orb = orb; self.count = count; self.said = said
        }
    }

    let options: [Option]
    @Binding var selection: Value
    let small: Bool
    /// Icons without their words, where the words don't fit; the words are still spoken.
    let iconsOnly: Bool
    /// The page header's switch (build 10): the whole width, 44 tall, options sharing it equally;
    /// it scrolls sideways where large text doesn't fit, never cut or wrapped.
    let fill: Bool

    public init(_ options: [Option], selection: Binding<Value>, small: Bool = false, iconsOnly: Bool = false, fill: Bool = false) {
        self.options = options
        self._selection = selection
        self.small = small
        self.iconsOnly = iconsOnly
        self.fill = fill
    }

    @Namespace private var ns
    @Environment(\.colorScheme) private var scheme
    @Environment(\.touchSizes) private var touch
    /// The small switch's option: 36 to look at on a touch screen, 28 with a pointer (4.2).
    private var smallHeight: CGFloat { touch ? MiraTheme.Metrics.Touch.segmentSmall : MiraTheme.Metrics.Touch.segmentSmallMac }
    @State private var width: CGFloat = 0
    @ScaledMetric(relativeTo: .subheadline) private var textScale: CGFloat = 1

    public var body: some View {
        if fill { filled } else { capsule }
    }

    private var counts: [Int?] { options.map { $0.value == selection ? $0.count : nil } }

    private var filled: some View {
        let scrolls = HeaderFit.scrolls(options.map(\.label), counts: counts, width: width, scale: textScale)
        return Group {
            if scrolls {
                ScrollView(.horizontal, showsIndicators: false) { fillRow }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            } else {
                fillRow
            }
        }
        .frame(maxWidth: .infinity, minHeight: HeaderFit.row)
        .background(MiraTheme.paper2, in: Capsule())
        .overlay(Capsule().strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.06)))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .animation(MiraTheme.Motion.spring, value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private var fillRow: some View {
        ShareRow(spacing: HeaderFit.spacing) {
            ForEach(Array(options.enumerated()), id: \.offset,
                    content: Self.rows(.fill, selection: $selection, ns: ns, scheme: scheme, small: small,
                                       iconsOnly: iconsOnly, smallHeight: smallHeight, textScale: textScale))
        }
        .padding(HeaderFit.inset)
    }

    private var capsule: some View {
        HStack(spacing: 2) {
            ForEach(Array(options.enumerated()), id: \.offset,
                    content: Self.rows(.capsule, selection: $selection, ns: ns, scheme: scheme, small: small,
                                       iconsOnly: iconsOnly, smallHeight: smallHeight, textScale: textScale))
        }
        .animation(MiraTheme.Motion.spring, value: selection)
        .padding(small ? 3 : 4)
        .background(MiraTheme.paper2, in: Capsule())
        .overlay(Capsule().strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.06)))
        .sensoryFeedback(.selection, trigger: selection)
    }

    /// Builds each option. SwiftUI can lay the switch out on its own render thread while the
    /// chosen card slides; a row closure written in `body` belongs to the main actor and Swift 6
    /// stops the app when it runs there (Mac, Dec 24, `_swift_task_checkIsolatedSwift` in this
    /// ForEach). Made here, outside the actor, the closure only gathers what the row shows.
    nonisolated static func rows(
        _ style: SegmentOption<Value>.Style, selection: Binding<Value>, ns: Namespace.ID, scheme: ColorScheme,
        small: Bool, iconsOnly: Bool, smallHeight: CGFloat, textScale: CGFloat
    ) -> ((offset: Int, element: Option)) -> SegmentOption<Value> {
        { pair in
            SegmentOption(style: style, option: pair.element, selection: selection, ns: ns, scheme: scheme,
                          small: small, iconsOnly: iconsOnly, smallHeight: smallHeight, textScale: textScale)
        }
    }
}

/// One option of `MiraSegment`, chosen or not.
struct SegmentOption<Value: Hashable & Sendable>: View {
    enum Style: Sendable { case capsule, fill }
    let style: Style
    let option: MiraSegment<Value>.Option
    @Binding var selection: Value
    let ns: Namespace.ID
    let scheme: ColorScheme
    let small: Bool
    let iconsOnly: Bool
    let smallHeight: CGFloat
    let textScale: CGFloat

    nonisolated init(style: Style, option: MiraSegment<Value>.Option, selection: Binding<Value>, ns: Namespace.ID,
                     scheme: ColorScheme, small: Bool, iconsOnly: Bool, smallHeight: CGFloat, textScale: CGFloat) {
        self.style = style; self.option = option; self._selection = selection; self.ns = ns; self.scheme = scheme
        self.small = small; self.iconsOnly = iconsOnly; self.smallHeight = smallHeight; self.textScale = textScale
    }

    private var on: Bool { option.value == selection }

    var body: some View {
        switch style {
        case .fill: filled
        case .capsule: capsule
        }
    }

    /// The chosen option's lifted card.
    private var pill: some View {
        // In dark mode the card is barely lighter than the well, so the chosen
        // half is lifted with the ink and edged (UI review 45).
        Capsule().fill(MiraTheme.card)
            .overlay(Capsule().fill(MiraTheme.ink.opacity(scheme == .dark ? 0.12 : 0)))
            .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.18), radius: 4, y: 2)
            .overlay(Capsule().strokeBorder(scheme == .dark ? MiraTheme.ink.opacity(0.22)
                                            : Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.05)))
            .matchedGeometryEffect(id: "seg", in: ns)
    }

    private var filled: some View {
        let o = option
        return Button { selection = o.value } label: {
            HStack(alignment: .firstTextBaseline, spacing: HeaderFit.countGap * textScale) {
                Text(o.label).font(MiraTheme.Fonts.inter(14).weight(on ? .semibold : .medium))
                    .foregroundStyle(on ? MiraTheme.ink : MiraTheme.sub)
                if on, let n = o.count {
                    Text("\(n)").font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(MiraTheme.sub)
                }
            }
            .lineLimit(1).fixedSize()
            .padding(.horizontal, HeaderFit.side)
            .frame(maxWidth: .infinity, minHeight: HeaderFit.pill)
            .background { if on { pill } }
            .contentShape(Capsule())
            .hitArea(minWidth: MiraButtonStyle.tapSize, minHeight: HeaderFit.row)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(on && o.said != nil ? "\(o.label), \(o.said!)" : o.label)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private var capsule: some View {
        let o = option
        return Button {
            // Only the switch itself moves; what it shows swaps at once.
            selection = o.value
        } label: {
            HStack(spacing: small ? 5 : 7) {
                if o.orb { OrbDot(size: small ? 11 : 13) }
                else if let icon = o.icon { LineIcon(icon, size: 14) }
                if !iconsOnly || (o.icon == nil && !o.orb) {
                    Text(o.label)
                        .font(Font.custom("Inter", size: small ? 13 : 14, relativeTo: .callout).weight(on ? .semibold : .medium))
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .foregroundStyle(on ? MiraTheme.ink : MiraTheme.sub)
            .padding(.horizontal, small ? 11 : 18)
            .frame(height: small ? smallHeight : MiraTheme.Metrics.Touch.pill)
            .background { if on { pill } }
            .contentShape(Capsule())
            // Drawn 36 (28 on the Mac) or 34 tall; the tap reaches 44 (build 9, build 14 4.2).
            .hitArea(minWidth: MiraButtonStyle.tapSize, minHeight: MiraButtonStyle.tapSize)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(o.label)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }
}

// MARK: - Monogram

/// The user's initial on a golden coin. It opens Settings and rings while Settings is open.
public struct Monogram: View {
    let initial: String
    let size: CGFloat
    let isOn: Bool

    public init(name: String?, size: CGFloat = 34, isOn: Bool = false) {
        self.initial = name.flatMap { $0.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } } ?? ""
        self.size = size
        self.isOn = isOn
    }

    public var body: some View {
        ZStack {
            Circle().fill(RadialGradient(stops: [
                .init(color: Color(red: 1, green: 0xF4 / 255, blue: 0xDE / 255), location: 0),
                .init(color: Color(red: 0xF1 / 255, green: 0xD3 / 255, blue: 0x9E / 255), location: 0.6),
                .init(color: Color(red: 0xD9 / 255, green: 0xA8 / 255, blue: 0x5A / 255), location: 1)
            ], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.75))
            Circle().strokeBorder(Color(red: 160 / 255, green: 110 / 255, blue: 40 / 255).opacity(0.25), lineWidth: 1)
            Text(initial)
                .font(Font.custom("Fraunces", size: size * 0.44, relativeTo: .body).italic().weight(.semibold))
                .foregroundStyle(Color(red: 0x5A / 255, green: 0x3A / 255, blue: 0x12 / 255))
        }
        .frame(width: size, height: size)
        .shadow(color: Color(red: 160 / 255, green: 110 / 255, blue: 40 / 255).opacity(0.5), radius: 5, y: 4)
        .padding(isOn ? 3.5 : 0)
        .overlay { if isOn { Circle().strokeBorder(MiraTheme.ink, lineWidth: 1.5) } }
    }
}

// MARK: - Kind glyphs

/// The small ink glyph per kind (`U.glyph`): ● event, ▢ task, loop habit, ≡ routine.
public struct KindGlyph: View {
    public enum Kind: Sendable { case event, task, habit, routine }
    let kind: Kind
    let size: CGFloat

    public init(_ kind: Kind, size: CGFloat = 10) {
        self.kind = kind
        self.size = size
    }

    public var body: some View {
        Group {
            switch kind {
            case .event:
                SVGPath("M1.8 5a3.2 3.2 0 1 0 6.4 0a3.2 3.2 0 1 0-6.4 0z", viewBox: CGRect(x: 0, y: 0, width: 10, height: 10))
                    .fill().frame(width: size, height: size)
            case .task:
                RoundedRectangle(cornerRadius: (size + 1) * 2.2 / 11)
                    .stroke(lineWidth: 1.3 * (size + 1) / 11)
                    .padding((size + 1) / 11)
                    .frame(width: size + 1, height: size + 1)
            case .habit:
                SVGPath("M10 6a4 4 0 1 1-1.2-2.85M10 1.6v2.6H7.4", viewBox: CGRect(x: 0, y: 0, width: 12, height: 12))
                    .stroke(style: StrokeStyle(lineWidth: 1.3 * (size + 1) / 12, lineCap: .round, lineJoin: .round))
                    .frame(width: size + 1, height: size + 1)
            case .routine:
                SVGPath("M2 3h8M2 6h8M2 9h5", viewBox: CGRect(x: 0, y: 0, width: 12, height: 12))
                    .stroke(style: StrokeStyle(lineWidth: 1.3 * (size + 1) / 12, lineCap: .round))
                    .frame(width: size + 1, height: size + 1)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Pencil

/// Mira's pencil note in Caveat, amber ink (`.pencil`), optionally with a small pencil arrow.
public struct PencilNote: View {
    let text: String
    let size: CGFloat
    let arrow: Bool

    public init(_ text: String, size: CGFloat = 18, arrow: Bool = false) {
        self.text = text
        self.size = size
        self.arrow = arrow
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 4) {
            if arrow {
                SVGPath("M2 8c3-1 6-1 9 0M8 5l3 3-3 3", viewBox: CGRect(x: 0, y: 0, width: 14, height: 14))
                    .stroke(style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
                    .frame(width: 13, height: 13)
                    .padding(.top, 4)
            }
            Text(text).font(MiraTheme.Fonts.hand(size)).wholeLetters().lineSpacing(-2)
        }
        .foregroundStyle(MiraTheme.accentInk)
    }
}

/// The small-caps kicker over a page or card.
public struct Kicker: View {
    let text: String
    let color: Color
    public init(_ text: String, color: Color = MiraTheme.sub) { self.text = text; self.color = color }
    public var body: some View {
        Text(text.uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.5).foregroundStyle(color)
    }
}

// MARK: - Sheets

/// The top of every sheet: an italic serif title and a ✕ in a paper-2 circle at the top right.
public struct SheetHeader<Sub: View>: View {
    let title: String
    let struck: Bool
    let sub: Sub
    @Environment(\.dismiss) private var dismiss

    public init(_ title: String, struck: Bool = false, @ViewBuilder sub: () -> Sub = { EmptyView() }) {
        self.title = title
        self.struck = struck
        self.sub = sub()
    }

    public var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(MiraTheme.Fonts.sheetTitle)
                    .foregroundStyle(struck ? MiraTheme.pencil : MiraTheme.ink)
                    .strikethrough(struck, color: MiraTheme.accent)
                sub.font(Font.custom("Inter", size: 13.5, relativeTo: .callout)).foregroundStyle(MiraTheme.sub)
            }
            Spacer(minLength: 36)
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
    }
}

/// A form sheet's title (build 14, spec 5.10, final): the italic serif title at the top left, as
/// `SheetHeader` draws it, with no ✕. A form's Cancel and its main button are in `FormFooter`,
/// pinned at the bottom through `.formButtonBar`; the ✕ is only for cards that show something.
public struct FormSheetTitle: View {
    let title: String
    public init(_ title: String) { self.title = title }
    public var body: some View {
        Text(title)
            .font(MiraTheme.Fonts.sheetTitle)
            .foregroundStyle(MiraTheme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The one exception to the footer (astrid's accepted Question 3): making and editing a tracker
/// keep Cancel and Save at the top, as the tracker steps always have. Every other form uses
/// `FormFooter` in `.formButtonBar`; `FormButtonBarGuardTests` lists where this may appear.
public struct TrackerTopBar: View {
    let title: String
    let canSave: Bool
    let save: () -> Void
    @Environment(\.dismiss) private var dismiss

    public init(_ title: String, canSave: Bool = true, save: @escaping () -> Void) {
        self.title = title
        self.canSave = canSave
        self.save = save
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Button(FormFooter.cancelDefault) { dismiss() }
                .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                .fixedSize()
                .accessibilityIdentifier(FormFooter.cancelID)
                .miraShortcut(.cancelAction)
            Spacer(minLength: 4)
            Text(title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                .lineLimit(2).multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            Button(FormFooter.saveDefault, action: save)
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                .fixedSize()
                .disabled(!canSave)
                .accessibilityIdentifier(FormFooter.saveID)
                .miraShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Every form's footer (build 14, spec 5.10, final): Cancel and the main button at the bottom
/// right, on paper with a rule above, as the event form's bar looks. Put it in the form's
/// `.formButtonBar { }`, so it stays pinned above the keyboard and never scrolls with the form.
public struct FormFooter: View {
    let cancelWord: String
    let saveWord: String?
    let canSave: Bool
    let onCard: Bool
    let cancel: (() -> Void)?
    let save: () -> Void
    @Environment(\.dismiss) private var dismiss

    /// The words every form uses, kept here so no form drifts from them.
    public static let cancelDefault = "Cancel"
    public static let saveDefault = "Save"
    /// The UI tests find the two buttons by these.
    public static let cancelID = "form.cancel"
    public static let saveID = "form.save"

    /// - Parameters:
    ///   - saveWord: "Save", "Add", "Create"; nil for a sheet that only reads (its Cancel says "Close").
    ///   - onCard: the form is a small card sheet (`.miraSheet`), which pads it already and is warm paper.
    ///   - cancel: what Cancel does besides closing; nil closes the sheet.
    public init(cancelWord: String = FormFooter.cancelDefault, saveWord: String? = FormFooter.saveDefault,
                canSave: Bool = true, onCard: Bool = false, cancel: (() -> Void)? = nil, save: @escaping () -> Void = {}) {
        self.cancelWord = cancelWord
        self.saveWord = saveWord
        self.canSave = canSave
        self.onCard = onCard
        self.cancel = cancel
        self.save = save
    }

    public var body: some View {
        // Side by side where they fit; with the largest text on a small phone, the main button
        // above Cancel, so neither runs past the edge.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                Spacer(minLength: 0)
                cancelButton
                saveButton
            }
            VStack(alignment: .trailing, spacing: 10) {
                saveButton
                cancelButton
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, onCard ? 0 : 24).padding(.vertical, 10)
        .background(onCard ? MiraTheme.cardWarm : MiraTheme.paper)
        .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
    }

    private var cancelButton: some View {
        Button(cancelWord) { if let cancel { cancel() } else { dismiss() } }
            .buttonStyle(MiraButtonStyle(kind: .ghost))
            .fixedSize()
            .accessibilityIdentifier(Self.cancelID)
            .miraShortcut(.cancelAction)
    }

    @ViewBuilder private var saveButton: some View {
        if let saveWord {
            Button(saveWord, action: save)
                .buttonStyle(MiraButtonStyle(kind: .dark))
                .fixedSize()
                .disabled(!canSave)
                .accessibilityIdentifier(Self.saveID)
                .miraShortcut(.defaultAction)
        }
    }
}

/// The ✕ that closes a sheet.
public struct SheetClose: View {
    @Environment(\.dismiss) private var dismiss
    public init() {}
    public var body: some View {
        Button { dismiss() } label: {
            LineIcon(.close, size: 16)
                .foregroundStyle(MiraTheme.sub)
                .frame(width: 30, height: 30)
                .background(MiraTheme.paper2, in: Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("Close")
        .miraShortcut(.cancelAction)
    }
}

/// How big a centred sheet is on iPad and Mac: 440, 580 or 780 points wide.
public enum SheetSize: Sendable {
    case small, medium, large
    var width: CGFloat { switch self { case .small: 440; case .medium: 580; case .large: 780 } }
}

extension View {
    /// The prototype's sheet: card-warm paper, 26 pt corners centred on iPad and Mac, a bottom
    /// sheet with a grabber and 28 pt corners on iPhone. Put it on the sheet's root view.
    public func miraSheet(_ size: SheetSize = .medium) -> some View {
        modifier(MiraSheetModifier(size: size))
    }
}

/// A phone sheet's own height: what it holds, and a little room under it.
public enum SheetFit {
    public static func detent(content height: CGFloat) -> PresentationDetent { .height(height + 12) }
    /// Before it is measured, the medium detent; after, its own height alone.
    public static func detents(content height: CGFloat) -> Set<PresentationDetent> {
        height > 0 ? [detent(content: height)] : [.medium]
    }
}

private struct MiraSheetModifier: ViewModifier {
    let size: SheetSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var fitted: CGFloat = 0
    /// The detent it shows at. Held here so it opens at its own height, not at full height while
    /// it is measured, and stays there when the keyboard comes up (UI 37, QA N4); a drag to the
    /// top is kept.
    @State private var detent: PresentationDetent = .medium
    /// The keyboard is up. A form at its own height then gets only the room above the keys: held at
    /// its own height it ran under them, and on a small iPhone at the largest text the number pad
    /// covered Set the total's Save (build 14). Unheld, it scrolls under its bar, which sits on
    /// the keys. It isn't measured meanwhile, or it would read short.
    @State private var keyboardUp = false
    /// Whether a form of this height shows at its own height. Taller than the tallest sheet the
    /// screen holds (the largest text sizes), it opens full height instead and its form scrolls
    /// under the bar (`formButtonBar`), not running off the foot with no Save (build 14, 5.10).
    private func fits(_ height: CGFloat) -> Bool { height <= Self.tallest }

    /// The tallest a sheet can be: the window less the status bar and the gap above a full sheet.
    @MainActor private static var tallest: CGFloat {
        #if os(iOS)
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard let window = scene?.keyWindow ?? scene?.windows.first else { return .infinity }
        return window.bounds.height - window.safeAreaInsets.top - 10
        #else
        return .infinity
        #endif
    }

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .padding(EdgeInsets(top: 28, leading: 30, bottom: 26, trailing: 30))
            .frame(width: size.width)
            .background(MiraTheme.cardWarm)
        #else
        if sizeClass == .compact {
            // A bottom sheet as tall as what it holds (prototype `.sheet` on phone), never centred
            // in a full-height page; taller content gets the large detent and scrolls.
            content
                .padding(EdgeInsets(top: 26, leading: 22, bottom: 40, trailing: 22))
                .fixedSize(horizontal: false, vertical: fits(fitted) && !keyboardUp)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
                    // Measured only at its own height: held to the screen, it would read short.
                    guard fits(fitted), !keyboardUp else { return }
                    fitted = h
                    detent = fits(h) ? SheetFit.detent(content: h) : .large
                }
                #if os(iOS)
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardUp = true }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardUp = false }
                #endif
                .frame(maxHeight: .infinity, alignment: .top)
                .environment(\.inCardSheet, true)
                // Its own height only, no .large beside it: with a larger detent on offer, the
                // sheet went to it whenever the keyboard came up, leaving ~430 pt of blank paper
                // over the keys (UI 37, QA N4, iPad narrow window #9). The system lifts a sheet of
                // one height above the keyboard instead, and a height taller than the screen is
                // held to full height, where the content scrolls.
                .presentationDetents(fits(fitted) ? SheetFit.detents(content: fitted) : [.large], selection: $detent)
                .presentationBackground(MiraTheme.cardWarm)
                .presentationCornerRadius(28)
                .presentationDragIndicator(.visible)
        } else {
            // Its width is what it asks for, not a demand: where the system gives it less room
            // (a narrow window, or a sheet over another), it takes that, instead of the two
            // sizing each other without end (Dec 19 freeze, 0x8BADF00D in updatePreferredContentSize).
            // A form taller than the screen (the largest text sizes) scrolls under its bar at the
            // tallest the sheet can be, as on the iPhone, instead of losing its top and its
            // main button (build 14, iPad run of 5.10).
            content
                .padding(EdgeInsets(top: 28, leading: 30, bottom: 26, trailing: 30))
                .fixedSize(horizontal: false, vertical: fits(fitted))
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
                    guard fits(fitted) else { return }
                    fitted = h
                }
                .environment(\.inCardSheet, !fits(fitted))
                .frame(minWidth: 0, idealWidth: size.width, maxWidth: size.width,
                       idealHeight: fits(fitted) ? nil : Self.tallest)
                .presentationSizing(.fitted)
                .presentationBackground(MiraTheme.cardWarm)
                .presentationCornerRadius(26)
        }
        #endif
    }
}

// MARK: - Motion

/// Entries "ink in" from the left with a stagger (`inkin` .9 s, 0.08 s apart).
private struct InkIn: ViewModifier {
    let delay: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .mask(alignment: .leading) {
                GeometryReader { g in
                    Rectangle().frame(width: shown || reduceMotion ? g.size.width + 40 : 0)
                }
            }
            .opacity(shown || reduceMotion ? 1 : 0.2)
            .onAppear {
                guard !shown else { return }
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.9).delay(delay)) { shown = true }
            }
    }
}

/// Handwriting and Mira's pencil "write" in: a left-to-right reveal (`write` 1.3 s).
private struct WriteIn: ViewModifier {
    let delay: Double
    let duration: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .mask(alignment: .leading) {
                GeometryReader { g in
                    Rectangle().frame(width: shown || reduceMotion ? g.size.width + 20 : 0)
                }
            }
            .onAppear {
                guard !shown else { return }
                withAnimation(.easeOut(duration: duration).delay(delay)) { shown = true }
            }
    }
}

/// Ritual cards "rise": up 12 pt and fade in.
private struct Rise: ViewModifier {
    let delay: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 12)
            .onAppear {
                guard !shown else { return }
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.6).delay(delay)) { shown = true }
            }
    }
}

/// The "pop": scale .6 → 1.14 → 1 with a small rotate, when something is done.
public struct PopEffect: ViewModifier {
    let trigger: Bool
    @State private var phase = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public func body(content: Content) -> some View {
        content
            .scaleEffect(phase == 1 ? 0.6 : phase == 2 ? 1.14 : 1)
            .rotationEffect(.degrees(phase == 1 ? -10 : phase == 2 ? 4 : 0))
            .onChange(of: trigger) { _, new in
                guard new, !reduceMotion else { return }
                phase = 1
                withAnimation(.easeOut(duration: 0.19)) { phase = 2 }
                withAnimation(.easeOut(duration: 0.16).delay(0.19)) { phase = 0 }
            }
    }
}

extension View {
    public func inkIn(index: Int = 0, base: Double = 0) -> some View { modifier(InkIn(delay: base + Double(index) * 0.08)) }
    public func writeIn(delay: Double = 0, duration: Double = 1.3) -> some View { modifier(WriteIn(delay: delay, duration: duration)) }
    public func rise(delay: Double = 0) -> some View { modifier(Rise(delay: delay)) }
    /// Pops when `trigger` turns true.
    public func pop(on trigger: Bool) -> some View { modifier(PopEffect(trigger: trigger)) }
}

// MARK: - Confetti

/// A small burst of confetti: the day's list cleared, steps at goal.
public struct Confetti: View {
    let trigger: Int
    @State private var bursts: [Int] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let colors: [Color] = [
        Color(red: 0xE9 / 255, green: 0xA8 / 255, blue: 0x4A / 255), Color(red: 0xE0 / 255, green: 0x6A / 255, blue: 0x9B / 255),
        Color(red: 0x5E / 255, green: 0x97 / 255, blue: 0xE0 / 255), Color(red: 0x4F / 255, green: 0xA8 / 255, blue: 0x7E / 255),
        Color(red: 0x87 / 255, green: 0x76 / 255, blue: 0xC9 / 255)
    ]

    public init(trigger: Int) { self.trigger = trigger }

    public var body: some View {
        ZStack {
            ForEach(bursts, id: \.self) { b in
                ForEach(0..<18, id: \.self) { i in
                    ConfettiBit(color: Self.colors[i % Self.colors.count], index: i)
                }
                .id(b)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, t in
            guard !reduceMotion else { return }
            bursts.append(t)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.6))
                bursts.removeAll { $0 == t }
            }
        }
    }
}

private struct ConfettiBit: View {
    let color: Color
    let index: Int
    @State private var fallen = false
    var body: some View {
        let dx = CGFloat([40, -50, 10][index % 3]) + CGFloat(index * 7 % 30) - 15
        let rot = Double([560, -480, 720][index % 3])
        RoundedRectangle(cornerRadius: 1.5)
            .fill(color)
            .frame(width: 6, height: 9)
            .offset(x: (fallen ? dx : 0) + CGFloat(index * 13 % 120) - 60, y: fallen ? 220 : -30)
            .rotationEffect(.degrees(fallen ? rot : 0))
            .opacity(fallen ? 0 : 1)
            .onAppear {
                withAnimation(.easeIn(duration: 1.2 + Double(index % 4) * 0.1).delay(Double(index % 6) * 0.03)) { fallen = true }
            }
    }
}

// MARK: - Hex colours

extension Color {
    /// "#2E3A5A" as a colour, for the prototype's ink palettes.
    public init(miraHex hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt64(h, radix: 16) ?? 0
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    /// Her handwriting's ink: navy #2E3A5A, pale blue in dark mode. The same as `MiraTheme.handInk`.
    public static var miraNavy: Color { MiraTheme.handInk }
}

/// A soft breathing dot: the "not parsed yet" mark beside a line.
public struct BreathDot: View {
    let size: CGFloat
    let color: Color
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(size: CGFloat = 7, color: Color = MiraTheme.accent2) { self.size = size; self.color = color }
    public var body: some View {
        Circle().fill(color).frame(width: size, height: size)
            .scaleEffect(on ? 1.1 : 0.85)
            .opacity(on ? 1 : 0.45)
            .onAppear {
                guard !reduceMotion, !MiraTheme.Motion.still else { return }
                withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) { on = true }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Watch-safe modifiers

/// Escape or Return, for sheets' buttons.
public enum MiraShortcut { case cancelAction, defaultAction }

extension View {
    /// A keyboard shortcut where there is a keyboard; nothing on the Watch.
    @ViewBuilder
    public func miraShortcut(_ shortcut: MiraShortcut) -> some View {
        #if os(watchOS)
        self
        #else
        self.keyboardShortcut(shortcut == .cancelAction ? .cancelAction : .defaultAction)
        #endif
    }

    /// Sheet heights where sheets have detents; nothing on the Watch.
    @ViewBuilder
    public func miraDetents(_ detents: Set<PresentationDetent>) -> some View {
        #if os(watchOS)
        self
        #else
        self.presentationDetents(detents)
        #endif
    }
}
