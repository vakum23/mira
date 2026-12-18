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
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title).font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            if let detail {
                Text(detail).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            }
            Spacer(minLength: 8)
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
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
                    if let subtitle {
                        Text(subtitle).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                    }
                }
                Spacer()
                actions
            }
            if !sections.isEmpty {
                HStack(spacing: 18) {
                    ForEach(sections, id: \.0) { section, label in
                        Button {
                            withAnimation(MiraTheme.Motion.spring) { selection = section }
                        } label: {
                            Text(label)
                                .font(selection == section ? MiraTheme.Fonts.bodyStrong : MiraTheme.Fonts.body)
                                .foregroundStyle(selection == section ? MiraTheme.ink : MiraTheme.sub)
                                .padding(.bottom, 4)
                                .overlay(alignment: .bottom) {
                                    if selection == section {
                                        Capsule().fill(MiraTheme.accent).frame(height: 2)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selection == section ? .isSelected : [])
                    }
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

    public init(_ text: String, kind: ChipKind = .neutral, systemImage: String? = nil) {
        self.text = text
        self.kind = kind
        self.systemImage = systemImage
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let systemImage { Image(systemName: systemImage).imageScale(.small) }
            Text(text).lineLimit(1)
        }
        .font(kind == .suggested ? MiraTheme.Fonts.callout : MiraTheme.Fonts.caption)
        .foregroundStyle(foreground)
        .padding(.horizontal, 9)
        .frame(minHeight: MiraTheme.Metrics.chipHeight)
        .background(background, in: Capsule())
        .overlay {
            if kind == .suggested {
                Capsule().strokeBorder(MiraTheme.faint, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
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

    public init(isDone: Bool, size: CGFloat = 22, label: String? = nil, action: @escaping () -> Void) {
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
            .contentShape(Circle().inset(by: -10))
            .animation(reduceMotion ? nil : MiraTheme.Motion.ease, value: isDone)
        }
        .buttonStyle(PressScale())
        .sensoryFeedback(.success, trigger: isDone) { _, new in new }
        .accessibilityLabel(label ?? "Done")
        .accessibilityValue(isDone ? "Done" : "Not done")
        .accessibilityAddTraits(.isToggle)
    }
}

struct TickShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY + r.height * 0.05))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY - r.height * 0.1))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.12))
        return p
    }
}

// MARK: - Done stamp

/// The quiet pencil stamp beside a finished item: "done 5:48".
public struct DoneStamp: View {
    let time: Date?

    public init(_ time: Date?) { self.time = time }

    public var body: some View {
        Text(time.map { "done " + $0.formatted(date: .omitted, time: .shortened).lowercased() } ?? "done")
            .font(MiraTheme.Fonts.label)
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(MiraTheme.pencil)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(MiraTheme.pencil.opacity(0.6), lineWidth: 1))
            .rotationEffect(.degrees(-3))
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

/// Mira's orb. It breathes slowly; it holds still with Reduce Motion.
public struct Orb: View {
    let size: CGFloat
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(size: CGFloat = 44) { self.size = size }

    public var body: some View {
        Circle()
            .fill(RadialGradient(colors: [MiraTheme.accent2, MiraTheme.accent], center: .init(x: 0.35, y: 0.3),
                                 startRadius: 1, endRadius: size * 0.7))
            .frame(width: size, height: size)
            .scaleEffect(breathe ? 1.06 : 0.96)
            .shadow(color: MiraTheme.accent.opacity(breathe ? 0.45 : 0.2), radius: breathe ? 14 : 6)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { breathe = true }
            }
            .accessibilityLabel("Mira")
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
            ForEach(expanded ? items : Array(items.prefix(limit))) { row($0) }
            if items.count > limit {
                Button(expanded ? "Show fewer" : "+\(items.count - limit) more") {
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
