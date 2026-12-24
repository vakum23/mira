import SwiftUI
import MiraCore
import MiraDomain
import MiraDesign
import MiraServices

/// Year › Ahead (prototype `timeline`): from today for about a year, deadlines, birthdays,
/// dated tasks and plans that run several days, by month, with how far off each is. A row opens
/// what it names (2.3): a deadline its project, a birthday its person, a task itself; a
/// calendar's plan opens its day.
/// On a phone the first eight show until "+N more".
struct AheadTimeline: View {
    let today: LocalDay
    let layout: CalLayout
    let reader: CalendarReader
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    @State private var all = false
    /// Bumped when the year ahead's events arrive from the background read (architect 4).
    @State private var loaded = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let _ = session.revision
        let _ = loaded
        let end = today.adding(days: Ahead.days)
        let spans = (reader.loadedEvents(from: today, through: end) ?? []).filter { $0.extraDays > 0 }.map { e in
            AheadItem(id: "ev-\(e.id)", day: e.day, title: e.title, kind: .span,
                      detail: "multi-day · \(Labels.monthDay(e.day)) – \(Labels.monthDay(e.day.adding(days: e.extraDays)))")
        }
        let (months, more) = Ahead.months(session.queries.ahead(today: today) + spans, today: today,
                                          cap: layout == .phone && !all ? Ahead.phoneCap : nil)
        Card {
            // The bead and a white-on-amber pill, as the agenda's now line (designer 13).
            HStack(spacing: 8) {
                BreathDot(size: 8, color: MiraTheme.accent)
                Text("today · \(Labels.monthDay(today))").font(MiraTheme.Fonts.inter(11).weight(.bold)).foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 2).background(MiraTheme.accent, in: Capsule())
                    .fixedSize()
                Rule(MiraTheme.accent.opacity(0.5), weight: MiraTheme.Metrics.marginRule)
            }
            .accessibilityElement().accessibilityLabel("Today, \(Labels.monthDay(today))")
            if months.isEmpty {
                Text("Nothing coming up yet.").font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            }
            ForEach(months) { m in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Labels.monthName(m.month)).font(MiraTheme.Fonts.serifItalic(20)).foregroundStyle(MiraTheme.ink)
                    if m.showsYear { Text(String(m.year)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint) }
                }
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
                ForEach(m.items) { item in row(item) }
            }
            if more > 0 {
                MoreButton(count: more, size: 12) { withAnimation(MiraTheme.Motion.ease) { all = true } }
            }
        }
        .task(id: today) {
            await reader.load(from: today, through: end)
            loaded += 1
        }
    }

    private func open(_ item: AheadItem) {
        switch item.opens {
        case .project(let id)?: session.opening = .project(id); openPlace(.vision)
        case .person(let id)?: session.opening = .person(id); openPlace(.library)
        case .entry(let id)?: session.opening = .entry(id)
        case nil: openDay(item.day)
        }
    }

    private func row(_ item: AheadItem) -> some View {
        let soon = today.days(until: item.day) <= 30
        let rel = Ahead.relative(item.day, today: today)
        // At accessibility sizes the "in 7 days" column took half the row (UI final recheck F1):
        // it goes under the title, as Due has it, and the date keeps its letters whole.
        let stacked = typeSize.isAccessibilitySize
        return Button { open(item) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                // The date in serif over its weekday in small caps (`.tl-d`).
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(item.day.day)").font(MiraTheme.Fonts.serif(22)).foregroundStyle(MiraTheme.ink)
                    Text(item.day.weekday.short.uppercased()).font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1)
                        .foregroundStyle(MiraTheme.faint)
                }
                .fixedSize()
                .frame(minWidth: 36, alignment: .leading)
                mark(item.kind).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
                VStack(alignment: .leading, spacing: 2) {
                    EmojiTitle(item.title).font(MiraTheme.Fonts.serif(16).weight(soon ? .medium : .regular)).foregroundStyle(MiraTheme.ink).lineLimit(stacked ? 3 : 2)
                    if !item.detail.isEmpty {
                        Text(item.detail).font(MiraTheme.Fonts.serifItalic(12.5)).foregroundStyle(MiraTheme.faint).lineLimit(stacked ? 2 : 1)
                    }
                    if stacked { RelativeDate(rel, soon: today.days(until: item.day) <= 7) }
                }
                Spacer(minLength: stacked ? 0 : 8)
                if !stacked { RelativeDate(rel, soon: today.days(until: item.day) <= 7) }
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .miraHover(.wash, radius: 6)
        .accessibilityLabel("\(item.title), \(Labels.monthDay(item.day)), \(rel)\(item.kind == .soft ? ", " + DeadlineWords.spokenKind(hard: false) : "")\(item.detail.isEmpty ? "" : ", \(item.detail)")")
        .accessibilityHint("Opens the day")
        .edgeRule(.bottom, MiraTheme.rule)
    }

    /// Marks by what a thing is, never colour (designer 13): a birthday is an event, a hollow
    /// ink ring; hard is the ink disc with its double ring; soft a dashed ring.
    @ViewBuilder private func mark(_ kind: AheadItem.Kind) -> some View {
        switch kind {
        case .hard:
            Dot(MiraTheme.ink, size: MiraTheme.Metrics.dueMark)
                .padding(2).overlay(Circle().strokeBorder(MiraTheme.ink, lineWidth: 1.2))
                .frame(width: MiraTheme.Metrics.Calendar.aheadMark, height: MiraTheme.Metrics.Calendar.aheadMark)
        case .soft: Ring(MiraTheme.sub, dash: [2, 2], size: MiraTheme.Metrics.Calendar.aheadMark)
        case .birthday, .event: Ring(MiraTheme.ink, size: MiraTheme.Metrics.Calendar.aheadMark)
        // Squares are tasks (house rule 2).
        case .task: RoundedRectangle(cornerRadius: MiraTheme.Metrics.Calendar.aheadMark / 4)
            .strokeBorder(MiraTheme.ink, lineWidth: 1.4)
            .frame(width: MiraTheme.Metrics.Calendar.aheadMark, height: MiraTheme.Metrics.Calendar.aheadMark)
        case .span: Capsule().fill(MiraTheme.ink.opacity(0.15)).frame(width: MiraTheme.Metrics.Calendar.spanMark.width, height: MiraTheme.Metrics.Calendar.spanMark.height)
        }
    }
}
