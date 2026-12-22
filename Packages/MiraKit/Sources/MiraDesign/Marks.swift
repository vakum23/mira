import SwiftUI

// The small drawn marks screens share: rules, dots, rings, progress lines, round and icon
// buttons, a step track. Each has its size from `MiraTheme.Metrics` (or a size it is given), so a
// screen never sets a drawing size with a bare `.frame` (design guard, build 10).

// MARK: - Rules

/// A straight line `weight` thick: across its room (`.horizontal`) or down it (`.vertical`), or
/// `length` long when given.
public struct Rule: View {
    let color: Color
    let weight: CGFloat
    let axis: Axis
    let length: CGFloat?

    public init(_ color: Color = MiraTheme.line, weight: CGFloat = MiraTheme.Metrics.hairline, axis: Axis = .horizontal,
                length: CGFloat? = nil) {
        self.color = color
        self.weight = weight
        self.axis = axis
        self.length = length
    }

    public var body: some View {
        Rectangle().fill(color)
            .frame(width: axis == .vertical ? weight : length, height: axis == .horizontal ? weight : length)
            .accessibilityHidden(true)
    }
}

extension View {
    /// A rule drawn over one edge (a row's bottom line, a column's left line). It takes no room.
    /// `when: false` draws nothing, for the last row of a list.
    public func edgeRule(_ edge: Edge = .bottom, _ color: Color = MiraTheme.line,
                         weight: CGFloat = MiraTheme.Metrics.hairline, when shown: Bool = true) -> some View {
        overlay(alignment: Self.alignment(edge)) {
            if shown { Rule(color, weight: weight, axis: edge == .top || edge == .bottom ? .horizontal : .vertical) }
        }
    }

    static func alignment(_ edge: Edge) -> Alignment {
        switch edge {
        case .top: .top
        case .bottom: .bottom
        case .leading: .leading
        case .trailing: .trailing
        }
    }
}

// MARK: - Dots and rings

/// A filled dot: an area's colour, "in focus", an event in a month cell, a page dot.
public struct Dot: View {
    let color: Color
    let size: CGFloat

    public init(_ color: Color, size: CGFloat = MiraTheme.Metrics.dot) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        Circle().fill(color).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// A ring drawn inside its size: a deadline's mark, an event's legend, a milestone to add. `dash`
/// makes it dashed (soft); `fill` fills it (hard).
public struct Ring: View {
    let color: Color
    let lineWidth: CGFloat
    let dash: [CGFloat]
    let fill: Color
    let size: CGFloat

    public init(_ color: Color, lineWidth: CGFloat = 1.4, dash: [CGFloat] = [], fill: Color = .clear, size: CGFloat) {
        self.color = color
        self.lineWidth = lineWidth
        self.dash = dash
        self.fill = fill
        self.size = size
    }

    public var body: some View {
        Circle().strokeBorder(color, style: StrokeStyle(lineWidth: lineWidth, dash: dash))
            .background(Circle().fill(fill))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Calendar's mark for something due: a filled ring when the deadline is hard, a dashed one when
/// it's soft.
public struct DueRing: View {
    let hard: Bool
    let size: CGFloat

    public init(hard: Bool, size: CGFloat = MiraTheme.Metrics.dueMark) {
        self.hard = hard
        self.size = size
    }

    public var body: some View {
        Ring(MiraTheme.sub, dash: hard ? [] : [2, 2], fill: hard ? MiraTheme.ink : .clear, size: size)
    }
}

// MARK: - Progress

/// How far along something is, as a thin rounded line on its track. `grows` lets it grow in from
/// empty once when it first shows (prototype `.vbar i.grow`); otherwise it's drawn as it is, so
/// rows that move as they scroll into view never look late.
public struct ProgressLine: View {
    let fraction: Double
    let fill: Color
    let track: Color
    let weight: CGFloat
    let grows: Bool
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ fraction: Double, fill: Color = MiraTheme.Vision.fill, track: Color = MiraTheme.Vision.barTrack,
                weight: CGFloat = MiraTheme.Metrics.progressLine, grows: Bool = false) {
        self.fraction = fraction
        self.fill = fill
        self.track = track
        self.weight = weight
        self.grows = grows
    }

    public var body: some View {
        let f = min(1, max(0, fraction))
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(fill).frame(width: g.size.width * (!grows || shown || reduceMotion ? f : 0))
            }
        }
        .frame(height: weight)
        .onAppear {
            guard grows, !shown else { return }
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2).delay(0.2)) { shown = true }
        }
        .accessibilityHidden(true)
    }
}

/// The steps of a short flow (Weekly reset's four), as a line of segments with each step's name
/// under it: done steps and the one you're on are dark, the one you're on is named in ink. Tapping
/// a step goes to it.
public struct StepTrack: View {
    let steps: [String]
    let current: Int
    let select: (Int) -> Void

    public init(_ steps: [String], current: Int, select: @escaping (Int) -> Void) {
        self.steps = steps
        self.current = current
        self.select = select
    }

    public var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, name in
                Button { select(i) } label: {
                    VStack(spacing: 4) {
                        Capsule().fill(i <= current ? MiraTheme.ink : MiraTheme.line).frame(height: MiraTheme.Metrics.stepLine)
                        Text(name).font(MiraTheme.Fonts.inter(11)).foregroundStyle(Self.ink(on: i == current))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Step \(i + 1): \(name)")
                .accessibilityAddTraits(i == current ? .isSelected : [])
            }
        }
    }

    static func ink(on: Bool) -> Color { on ? MiraTheme.ink : MiraTheme.faint }
}

// MARK: - Buttons' faces

/// The round dark button's face (+ New project, + New habit): an icon in a filled circle.
public struct RoundIcon: View {
    let icon: MiraIcon
    let iconSize: CGFloat
    let diameter: CGFloat

    public init(_ icon: MiraIcon, iconSize: CGFloat = 16, diameter: CGFloat = MiraTheme.Metrics.roundButton) {
        self.icon = icon
        self.iconSize = iconSize
        self.diameter = diameter
    }

    public var body: some View {
        LineIcon(icon, size: iconSize).foregroundStyle(MiraTheme.onDark)
            .frame(width: diameter, height: diameter)
            .background(MiraTheme.dark, in: Circle())
    }
}

/// A line icon centred in a box that is all tappable: a clear (×), a row's chevron, a ⋯ menu.
/// The box is `MiraTheme.Metrics.iconTap` square unless given.
public struct IconTap: View {
    let icon: MiraIcon
    let size: CGFloat
    let color: Color
    let box: CGSize

    public init(_ icon: MiraIcon, size: CGFloat, color: Color = MiraTheme.faint,
                box: CGSize = CGSize(width: MiraTheme.Metrics.iconTap, height: MiraTheme.Metrics.iconTap)) {
        self.icon = icon
        self.size = size
        self.color = color
        self.box = box
    }

    /// A square box `side` points each way.
    public init(_ icon: MiraIcon, size: CGFloat, color: Color = MiraTheme.faint, side: CGFloat) {
        self.init(icon, size: size, color: color, box: CGSize(width: side, height: side))
    }

    public var body: some View {
        LineIcon(icon, size: size).foregroundStyle(color)
            .frame(width: box.width, height: box.height)
            .contentShape(Rectangle())
    }
}

// MARK: - Find field

extension View {
    /// The find field's box: paper-2, small corners, a line round it, at least `minHeight` tall.
    public func findFieldBox(fill: Color = MiraTheme.paper2, minHeight: CGFloat = MiraTheme.Metrics.findField) -> some View {
        padding(.horizontal, 12)
            .frame(minHeight: minHeight)
            .background(fill, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
            .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).strokeBorder(MiraTheme.line))
    }
}

/// A list's find field: a magnifier, the words, and a × that clears them once there are some.
public struct FindField: View {
    let prompt: String
    @Binding var text: String

    public init(_ prompt: String, text: Binding<String>) {
        self.prompt = prompt
        self._text = text
    }

    public var body: some View {
        HStack(spacing: 8) {
            LineIcon(.search, size: 14).foregroundStyle(MiraTheme.sub)
            TextField(prompt, text: $text)
                .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: { IconTap(.close, size: 11) }
                    .buttonStyle(.plain).accessibilityLabel("Clear search")
            }
        }
        .findFieldBox()
    }
}
