import SwiftUI
import MiraCore

// MARK: - Card

/// A raised paper card, 22 pt corners and the soft shadow.
public struct Card<Content: View>: View {
    let warm: Bool
    let content: Content

    public init(warm: Bool = false, @ViewBuilder content: () -> Content) {
        self.warm = warm
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(MiraTheme.Metrics.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(warm ? MiraTheme.cardWarm : MiraTheme.card,
                        in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous))
            .miraCardShadow()
    }
}

/// A card's heading row: a serif title, an optional quiet count, and actions on the right.
public struct CardHeader<Trailing: View>: View {
    let title: String
    let detail: String?
    let trailing: Trailing

    public init(_ title: String, detail: String? = nil, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.detail = detail
        self.trailing = trailing()
    }

    public var body: some View {
        // The title keeps the whole width; the count and actions go under it when tight.
        TitleRow {
            Text(title).font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
        } meta: {
            if let detail {
                Text(detail).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            }
        } trailing: {
            trailing
        }
        .padding(.bottom, 6)
    }
}

// MARK: - Page header

/// A page's title with its section tabs (Day · Week · Month · Year) and actions.
public struct PageHeader<Section: Hashable, Actions: View>: View {
    let title: String
    let subtitle: String?
    let sections: [(Section, String)]
    @Binding var selection: Section
    let actions: Actions

    @Environment(\.horizontalSizeClass) private var sizeClass

    private var tabs: some View { SectionTabs(sections, selection: $selection) }

    public init(_ title: String, subtitle: String? = nil, sections: [(Section, String)], selection: Binding<Section>,
                @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.title = title
        self.subtitle = subtitle
        self.sections = sections
        self._selection = selection
        self.actions = actions()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if sections.isEmpty {
                TitleRow {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
                        if let subtitle {
                            Text(subtitle).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
                        }
                    }
                } trailing: {
                    actions
                }
            } else {
                // Places with tabs show the tabs as the header, never the place's name again.
                Group {
                    if sizeClass == .compact {
                        // The tabs have the whole row, always, and the buttons the row under it: a
                        // button beside them once squeezed "Notebook" onto two lines and once hid
                        // the button (astrid, twice). With no buttons there is no second row.
                        VStack(alignment: .leading, spacing: 0) {
                            tabs
                            HStack(spacing: 10) { Spacer(minLength: 0); actions.padding(.top, 12) }
                        }
                    } else {
                        HStack(alignment: .firstTextBaseline) { tabs; Spacer(); actions }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(title)
                if let subtitle {
                    Text(subtitle).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
                }
            }
        }
    }
}

// MARK: - Chip

/// Exactly four kinds of chip.
public enum ChipKind: Sendable {
    /// Plain state, such as "from yesterday".
    case neutral
    /// Mira's guess, dashed, waiting for the user to accept.
    case suggested
    /// Selected, in pickers.
    case on
    /// Something due or needing you.
    case due
}

public struct Chip: View {
    let text: String
    let kind: ChipKind
    let systemImage: String?
    let icon: MiraIcon?

    public init(_ text: String, kind: ChipKind = .neutral, systemImage: String? = nil, icon: MiraIcon? = nil) {
        self.text = text
        self.kind = kind
        self.systemImage = systemImage
        self.icon = icon
    }

    @Environment(\.formControls) private var form

    public var body: some View {
        HStack(spacing: 4) {
            if let icon { LineIcon(icon, size: form ? 13 : 11) }
            else if let systemImage { Image(systemName: systemImage).imageScale(.small) }
            Text(text).lineLimit(1)
        }
        .font(form ? MiraTheme.Fonts.inter(13.5).weight(kind == .on ? .semibold : .medium)
                   : Font.custom("Inter", size: 11, relativeTo: .caption).weight(kind == .suggested ? .medium : .semibold))
        .foregroundStyle(foreground)
        .padding(.horizontal, form ? 13 : 8)
        .frame(minHeight: form ? MiraTheme.Metrics.controlHeight : MiraTheme.Metrics.chipHeight)
        .background(background, in: Capsule())
        .overlay {
            if kind == .suggested {
                Capsule().strokeBorder(MiraTheme.suggestedLine, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
            }
        }
    }

    private var foreground: Color {
        switch kind {
        case .neutral: return MiraTheme.chipInk
        case .suggested: return MiraTheme.sub
        case .on: return MiraTheme.paper
        case .due: return MiraTheme.accentInk
        }
    }

    private var background: Color {
        switch kind {
        case .neutral: return MiraTheme.chip
        case .suggested: return .clear
        case .on: return MiraTheme.ink
        case .due: return MiraTheme.accentSoft
        }
    }
}

extension EnvironmentValues {
    /// Inside a form (an editor sheet) every chip is a control: the same height and shape as the
    /// date button and the dropdowns beside it (UI review 40). Set with `.formControls()`.
    @Entry public var formControls = false
}

extension View {
    /// Chips, the date button and dropdowns inside share one height and shape.
    public func formControls() -> some View { environment(\.formControls, true) }
}

/// A chip that acts as a button. Used by every picker.
public struct ChipButton: View {
    let text: String
    let isOn: Bool
    let action: () -> Void

    public init(_ text: String, isOn: Bool = false, action: @escaping () -> Void) {
        self.text = text
        self.isOn = isOn
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Chip(text, kind: isOn ? .on : .neutral)
                .hitArea(minHeight: HitSize.chip)
        }
        .buttonStyle(PressScale())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Shrinks a little on press, with the shared spring.
public struct PressScale: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(MiraTheme.Motion.spring, value: configuration.isPressed)
    }
}

// MARK: - Check

/// The round check. The tick draws itself in when checked.
public struct Check: View {
    let isDone: Bool
    let size: CGFloat
    /// What VoiceOver reads as the check's name, usually the item's title.
    let label: String?
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(isDone: Bool, size: CGFloat = 20, label: String? = nil, action: @escaping () -> Void) {
        self.isDone = isDone
        self.size = size
        self.label = label
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(isDone ? MiraTheme.checkDone : .clear)
                Circle()
                    .strokeBorder(isDone ? MiraTheme.checkDone : MiraTheme.checkRing, lineWidth: 1.7)
                TickShape()
                    .trim(from: 0, to: isDone ? 1 : 0)
                    .stroke(MiraTheme.checkTick, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    .padding(size * 0.27)
            }
            .frame(width: size, height: size)
            .pop(on: isDone)
            .contentShape(Circle().inset(by: -Check.reach(size)))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: isDone)
        }
        .buttonStyle(PressScale())
        .sensoryFeedback(.success, trigger: isDone) { _, new in new }
        .accessibilityLabel(label ?? "Done")
        .accessibilityValue(isDone ? "Done" : "Not done")
        .accessibilityAddTraits(.isToggle)
    }
}

extension Check {
    /// How far the tap shape reaches past a box of `size`: 10 points, or more on a small box, so
    /// the tap area is never under 44 across. Only the tap area: the box and the row keep their size.
    public static func reach(_ size: CGFloat) -> CGFloat { max(10, (44 - size) / 2) }
}

public struct TickShape: Shape {
    public init() {}
    public func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY + r.height * 0.05))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY - r.height * 0.1))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.12))
        return p
    }
}

// MARK: - Done stamp

/// Mira's pencil under a finished item: "done at 12:40" (`U.doneAt`).
public struct DoneStamp: View {
    let time: Date?

    public init(_ time: Date?) { self.time = time }

    public static func words(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let h12 = ((c.hour ?? 0) + 11) % 12 + 1
        return String(format: "%d:%02d %@", h12, c.minute ?? 0, m < 720 ? "AM" : "PM")
    }

    public var body: some View {
        // 12-hour, as every other time in Mira: "done at 2:12 AM", never "02:12" (UX review N11).
        Text(time.map { "done at " + DoneStamp.words($0) } ?? "done")
            .font(MiraTheme.Fonts.hand(16)).wholeLetters()
            .foregroundStyle(MiraTheme.pencil)
            .writeIn(duration: 0.8)
    }
}

// MARK: - Habit ring

/// A ring that fills toward today's goal. Done habits close the ring.
public struct HabitRing<Center: View>: View {
    let progress: Double
    let tint: Color
    let lineWidth: CGFloat
    let center: Center
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(progress: Double, tint: Color = MiraTheme.accent, lineWidth: CGFloat = 4,
                @ViewBuilder center: () -> Center = { EmptyView() }) {
        self.progress = progress
        self.tint = tint
        self.lineWidth = lineWidth
        self.center = center()
    }

    public var body: some View {
        ZStack {
            Circle().stroke(MiraTheme.line, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : MiraTheme.Motion.ease, value: progress)
            center
        }
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int((min(1, progress) * 100).rounded())) percent")
    }
}

// MARK: - Tracker tile

/// The shell every living tracker widget sits in: a coloured name, a big number, a goal line.
public struct TrackerTile<Art: View>: View {
    let name: String
    let value: String
    let goal: String?
    let note: String?
    let tint: Color
    let art: Art
    let action: (() -> Void)?
    let actionLabel: String?

    public init(name: String, value: String, goal: String? = nil, note: String? = nil, tint: Color,
                actionLabel: String? = nil, action: (() -> Void)? = nil, @ViewBuilder art: () -> Art = { EmptyView() }) {
        self.name = name
        self.value = value
        self.goal = goal
        self.note = note
        self.tint = tint
        self.art = art()
        self.action = action
        self.actionLabel = actionLabel
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 14) {
            art
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(MiraTheme.Fonts.calloutStrong).foregroundStyle(tint)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value).font(MiraTheme.Fonts.number).foregroundStyle(MiraTheme.ink)
                        .contentTransition(.numericText())
                    if let goal {
                        Text(goal).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                    }
                }
                if let note {
                    Text(note).font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.sub)
                }
                if let action, let actionLabel {
                    Button(actionLabel, action: action)
                        .font(MiraTheme.Fonts.caption)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(tint, in: Capsule())
                        .buttonStyle(PressScale())
                        .padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous))
        .miraCardShadow()
    }
}

// MARK: - Orb

/// Mira's orb (`.orb`): a four-stop amber gradient with a soft 3 pt halo, breathing
/// 1 → 1.07 over 4 s. It holds still with Reduce Motion.
public struct Orb: View {
    let size: CGFloat
    let breathes: Bool
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(size: CGFloat = 44, breathes: Bool = true) {
        self.size = size
        self.breathes = breathes
    }

    public var body: some View {
        Circle()
            .fill(Orb.gradient(size))
            .frame(width: size, height: size)
            .background(Circle().fill(Color(red: 232 / 255, green: 170 / 255, blue: 80 / 255).opacity(0.16)).padding(-3))
            .scaleEffect(breathe ? 1.07 : 1)
            .onAppear {
                guard breathes, !reduceMotion, !MiraTheme.Motion.still else { return }
                withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { breathe = true }
            }
            .accessibilityLabel("Mira")
    }

    /// #FFF6E4 → #F3CB8A 38% → #DC9C45 72% → #B97A2A, lit from the top left.
    public static func gradient(_ size: CGFloat) -> RadialGradient {
        RadialGradient(stops: [
            .init(color: Color(red: 1, green: 0xF6 / 255, blue: 0xE4 / 255), location: 0),
            .init(color: Color(red: 0xF3 / 255, green: 0xCB / 255, blue: 0x8A / 255), location: 0.38),
            .init(color: Color(red: 0xDC / 255, green: 0x9C / 255, blue: 0x45 / 255), location: 0.72),
            .init(color: Color(red: 0xB9 / 255, green: 0x7A / 255, blue: 0x2A / 255), location: 1)
        ], center: UnitPoint(x: 0.34, y: 0.3), startRadius: 0, endRadius: size * 0.78)
    }
}

/// The still orb dot used inside switches and chips (`.orb-dot`).
public struct OrbDot: View {
    let size: CGFloat
    public init(size: CGFloat = 13) { self.size = size }
    public var body: some View {
        Circle().fill(Orb.gradient(size)).frame(width: size, height: size).accessibilityHidden(true)
    }
}

// MARK: - "+N more"

/// Shows a few, then "+N more". Never caps what the user can make.
public struct FewThenMore<Item: Identifiable, Row: View>: View {
    let items: [Item]
    let limit: Int
    let row: (Item) -> Row
    @State private var expanded = false

    public init(_ items: [Item], limit: Int = 5, @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items
        self.limit = limit
        self.row = row
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let fold = CountRules.shown(items.count, limit: limit)
            ForEach(expanded ? items : Array(items.prefix(fold))) { row($0) }
            if items.count > fold {
                Button(expanded ? "Show fewer" : "+\(items.count - fold) more") {
                    withAnimation(MiraTheme.Motion.spring) { expanded.toggle() }
                }
                .font(MiraTheme.Fonts.calloutStrong)
                .foregroundStyle(MiraTheme.accent)
                .buttonStyle(.plain)
                .padding(.top, 8)
            }
        }
    }
}
