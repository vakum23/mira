import SwiftUI
import MiraCore
import MiraDomain

/// One block on the schedule.
public struct ScheduleBlock: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var detail: String
    public var startMinute: Int
    public var durationMinutes: Int
    public var isDone: Bool
    public var kind: EntryKind
    /// A long background event, such as "work from home, 9 to 5", drawn as a band behind the rest.
    public var isBand: Bool

    public init(id: String, title: String, detail: String = "", startMinute: Int, durationMinutes: Int,
                isDone: Bool = false, kind: EntryKind = .task, isBand: Bool = false) {
        self.id = id
        self.title = title
        self.detail = detail
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.isDone = isDone
        self.kind = kind
        self.isBand = isBand
    }

    public var endMinute: Int { startMinute + durationMinutes }
}

extension ScheduleBlock {
    /// A timed day item as a block. Events of four hours or more become bands.
    public init?(_ item: DayItem) {
        guard let start = item.startMinute else { return nil }
        let duration = item.durationMinutes ?? 60
        self.init(id: item.id, title: item.title, detail: item.entry.body, startMinute: start,
                  durationMinutes: duration, isDone: item.isDone, kind: item.kind,
                  isBand: item.kind == .event && duration >= 240)
    }
}

/// The "Stationery" schedule: hour rules on paper, blocks in ink, a margin for Mira's notes.
///
/// Hours with nothing in them compress, so there are no blank bands. Past blocks are not
/// faded and there is no colour wash: only "now" and done state change how a block looks.
public struct ScheduleView: View {
    let blocks: [ScheduleBlock]
    /// Minutes after midnight for the "now" line, or nil on other days.
    let now: Int?
    /// Mira's pencil notes in the margin, by minute.
    let notes: [(minute: Int, text: String)]
    let onToggle: (ScheduleBlock) -> Void
    let onOpen: (ScheduleBlock) -> Void

    private let fullHour: CGFloat = 58
    private let emptyHour: CGFloat = 20
    private let gutter: CGFloat = 46
    /// Room on the right for Mira's pencil notes, so they never sit on a block.
    private var margin: CGFloat { notes.isEmpty ? 0 : 120 }

    public init(blocks: [ScheduleBlock], now: Int? = nil, notes: [(minute: Int, text: String)] = [],
                onToggle: @escaping (ScheduleBlock) -> Void = { _ in },
                onOpen: @escaping (ScheduleBlock) -> Void = { _ in }) {
        self.blocks = blocks
        self.now = now
        self.notes = notes
        self.onToggle = onToggle
        self.onOpen = onOpen
    }

    private var hours: ClosedRange<Int> {
        let starts = blocks.filter { !$0.isBand }.map(\.startMinute) + (now.map { [$0] } ?? [])
        let ends = blocks.filter { !$0.isBand }.map(\.endMinute)
        let first = max(0, (starts.min() ?? 8 * 60) / 60 - 1)
        let last = min(23, ((ends.max() ?? 18 * 60) + 59) / 60)
        return first...max(first, last)
    }

    /// Height of each hour: full where something happens, compressed where nothing does.
    private func height(of hour: Int) -> CGFloat {
        let busy = blocks.contains { !$0.isBand && $0.startMinute < (hour + 1) * 60 && $0.endMinute > hour * 60 }
            || now.map { $0 / 60 == hour } == true
        return busy ? fullHour : emptyHour
    }

    private func y(_ minute: Int) -> CGFloat {
        var y: CGFloat = 0
        for h in hours {
            let start = h * 60
            if minute >= start + 60 { y += height(of: h); continue }
            if minute > start { y += height(of: h) * CGFloat(minute - start) / 60 }
            break
        }
        return y
    }

    private var totalHeight: CGFloat { hours.reduce(0) { $0 + height(of: $1) } }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            // Hour rules
            ForEach(Array(hours), id: \.self) { h in
                HStack(alignment: .top, spacing: 8) {
                    Text(Labels.time(minute: h * 60))
                        .font(MiraTheme.Fonts.label)
                        .foregroundStyle(MiraTheme.faint)
                        .frame(width: gutter - 8, alignment: .trailing)
                        .opacity(height(of: h) == fullHour ? 1 : 0.6)
                    Rectangle().fill(MiraTheme.rule).frame(height: 1)
                }
                .offset(y: y(h * 60) - 6)
            }

            // Bands behind everything
            ForEach(blocks.filter(\.isBand)) { b in
                RoundedRectangle(cornerRadius: 10)
                    .fill(MiraTheme.paper2.opacity(0.7))
                    .overlay(alignment: .topTrailing) {
                        Text(b.title).font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.faint).padding(6)
                    }
                    .frame(height: max(0, y(min(b.endMinute, (hours.upperBound + 1) * 60)) - y(max(b.startMinute, hours.lowerBound * 60))))
                    .offset(x: gutter, y: y(max(b.startMinute, hours.lowerBound * 60)))
                    .padding(.trailing, gutter)
                    .accessibilityLabel("\(b.title), \(Labels.time(minute: b.startMinute)) to \(Labels.time(minute: b.endMinute))")
            }

            // Now, drawn under the blocks so it never crosses a title
            if let now, hours.contains(now / 60) {
                HStack(spacing: 0) {
                    Circle().fill(MiraTheme.accent).frame(width: 7, height: 7)
                    Rectangle().fill(MiraTheme.accent).frame(height: 1.5)
                }
                .padding(.leading, gutter - 4)
                .offset(y: y(now) - 3.5)
                .accessibilityLabel("Now, \(Labels.time(minute: now))")
            }

            // Blocks
            ForEach(blocks.filter { !$0.isBand }) { b in
                BlockRow(block: b, isNow: now.map { b.startMinute <= $0 && $0 < b.endMinute } == true,
                         onToggle: { onToggle(b) })
                    .frame(height: max(26, y(b.endMinute) - y(b.startMinute) - 3), alignment: .top)
                    .padding(.leading, gutter + 4)
                    .padding(.trailing, margin)
                    .offset(y: y(b.startMinute) + 1)
                    .contentShape(Rectangle())
                    .onTapGesture { onOpen(b) }
            }

            // Mira's notes in the margin
            ForEach(Array(notes.enumerated()), id: \.offset) { _, n in
                Text(n.text)
                    .font(MiraTheme.Fonts.hand)
                    .foregroundStyle(MiraTheme.accentInk)
                    .lineLimit(2)
                    .frame(width: margin - 8, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .offset(y: y(n.minute) - 4)
                    .allowsHitTesting(false)
            }

        }
        .frame(height: totalHeight, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct BlockRow: View {
    let block: ScheduleBlock
    let isNow: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if block.kind == .task {
                Check(isDone: block.isDone, size: 18, action: onToggle)
            } else {
                Capsule().fill(isNow ? MiraTheme.accent : MiraTheme.ink).frame(width: 3)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(block.title)
                    .font(MiraTheme.Fonts.bodyStrong)
                    .foregroundStyle(block.isDone ? MiraTheme.pencil : MiraTheme.ink)
                    .strikethrough(block.isDone, color: MiraTheme.pencil)
                    .lineLimit(1)
                if !block.detail.isEmpty {
                    Text(block.detail)
                        .font(MiraTheme.Fonts.caption)
                        .foregroundStyle(MiraTheme.sub)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Text(Labels.time(minute: block.startMinute))
                .font(MiraTheme.Fonts.caption)
                .foregroundStyle(isNow ? MiraTheme.accent : MiraTheme.faint)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 10)
        .background(isNow ? MiraTheme.accentSoft : MiraTheme.card,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(MiraTheme.line))
        .miraHover(.lift)
        .accessibilityElement(children: .combine)
    }
}
