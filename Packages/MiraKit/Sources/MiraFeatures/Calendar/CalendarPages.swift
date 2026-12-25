import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// How wide the calendar is laid out: the prototype's phone, iPad portrait, iPad landscape and Mac.
enum CalLayout { case phone, padP, padL, mac }

/// Multi-day bars: ink at 8%, so dark mode and every theme follow.
let multiFill = MiraTheme.ink.opacity(0.08)
/// The work band's tan, light and dark (the schedule label token).
private let workInk = MiraTheme.Today.schedLabel

private func hourLabel(_ minute: Int, period: Bool = true) -> String { Labels.time(minute: minute, withPeriod: period) }
/// "7:00 AM", always with minutes, as the agenda's time column prints it.
private func clockLabel(_ minute: Int) -> String {
    let h = (minute / 60) % 24, m = minute % 60
    return "\((h + 11) % 12 + 1):\(String(format: "%02d", m)) \(h < 12 ? "AM" : "PM")"
}

extension View {
    /// A Calendar shadow in the shadow token: warm on paper, black in dark mode (designer 2).
    func calShadow(_ opacity: Double, radius: CGFloat, y: CGFloat) -> some View {
        shadow(color: MiraTheme.shadow.opacity(opacity), radius: radius, y: y)
    }
}

/// What a calendar drag carries: "mira.entry:<id>", and "@<day>" for one day of a repeat.
enum CalDrag {
    static let prefix = "mira.entry:"
    static func payload(_ e: Entry, day: LocalDay? = nil) -> String {
        prefix + e.id.uuidString + (e.isRepeating ? day.map { "@\($0.iso)" } ?? "" : "")
    }
    static func parse(_ items: [String]) -> (id: String, from: LocalDay?)? {
        guard let s = items.first(where: { $0.hasPrefix(prefix) }) else { return nil }
        let parts = s.dropFirst(prefix.count).split(separator: "@")
        return (String(parts[0]), parts.count > 1 ? LocalDay(iso: String(parts[1])) : nil)
    }
}

extension MiraSession {
    /// Plans a dragged item onto a day, at `minute` or with no time, through Commands with Undo:
    /// "<title> · Fri at 2 PM" (UI 13, prototype `moveThing`).
    @discardableResult
    func plan(_ items: [String], on day: LocalDay, minute: Int?) -> Bool {
        guard let (id, from) = CalDrag.parse(items), let e = queries.entry(id: id) else { return false }
        let title = e.title
        let when = Labels.dayInSentence(day, today: today) + (minute.map { " at \(Labels.time(minute: $0))" } ?? "")
        let target = MoveTarget.day(day, startMinute: .some(minute))
        perform { c in
            let moved = c.move(e, to: target, scope: e.isRepeating ? .thisDayOnly : .everyTime, from: from)
            return e.state == .inbox ? Undo.combined("\(title) · \(when)", [moved, c.file(e)]) : Undo("\(title) · \(when)", revert: moved.revert)
        }
        return true
    }
}

// MARK: - Day

/// The iPad's Day: the day's card and the side column. In portrait the side column is 300 wide
/// and the schedule takes all the rest, so there's no gap in the middle or at the right (build
/// 14, 5.70: the side column sat centred in an equal half). In landscape the card stops at 500
/// and the side column takes the rest.
struct DayColumns<Main: View, Side: View>: View {
    let portrait: Bool
    @ViewBuilder let main: () -> Main
    @ViewBuilder let side: () -> Side

    static var portraitSide: CGFloat { 300 }
    static func spacing(portrait: Bool) -> CGFloat { portrait ? 16 : 18 }

    var body: some View {
        HStack(alignment: .top, spacing: Self.spacing(portrait: portrait)) {
            main().frame(maxWidth: portrait ? .infinity : 500)
            if portrait {
                side().frame(width: Self.portraitSide)
            } else {
                side().frame(maxWidth: .infinity)
            }
        }
    }
}

/// One day (prototype `renderDay`): the Agenda, Blocks or Journal card, and beside it Open Today and
/// Plan tomorrow, habits with their week, and what was written. Past days show planned next to
/// done; days ahead show what's due and free time to plan into. On iPhone each of those is a view.
struct DayPage: View {
    let day: LocalDay
    let today: LocalDay
    let style: CalendarView.DayStyle
    let layout: CalLayout
    let reader: CalendarReader
    let open: (CalendarThing) -> Void
    let openDay: (LocalDay) -> Void
    let showJournal: () -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let events = reader.events(from: day, through: day)
        let lines = reader.lines(on: day, events: events)
        let spans = reader.spans(from: day, through: day, events: events)
        let main = DayMainCard(day: day, today: today, style: style, layout: layout, lines: lines, spans: spans,
                               headline: reader.queries.daySummary(on: day, calendar: events).headline, open: open)
        switch layout {
        case .phone:
            VStack(spacing: 14) {
                switch style {
                case .todo: sideFirst(lines, alone: true)
                case .habits: CalHabitsCard(day: day, today: today, limit: nil)
                default:
                    main
                    // Today has no Habits view on iPhone, so its habits sit under the day.
                    if day == today { CalHabitsCard(day: day, today: today) }
                }
            }
        case .padP, .padL:
            DayColumns(portrait: layout == .padP) { main } side: { VStack(spacing: 16) { side(lines) } }
        case .mac:
            HStack(alignment: .top, spacing: 22) {
                main.frame(maxWidth: 540)
                VStack(spacing: 16) {
                    // Today too lists what the hours don't draw (build 14, 5.73), links under it.
                    if let rest = beside(lines) { sideFirst(rest) } else { CalHabitsCard(day: day, today: today) }
                    if day == today { TodayLinks(today: today, openDay: openDay) }
                }
                .frame(maxWidth: .infinity)
                VStack(spacing: 16) {
                    if beside(lines) != nil { CalHabitsCard(day: day, today: today) }
                    WrittenCard(day: day, showJournal: showJournal)
                }
                .frame(maxWidth: 380)
            }
        }
    }

    /// A task shows once on the page (UX recheck N7): beside Agenda, which lists every task, there's
    /// no second list; beside Blocks, which draws the timed ones, the side lists only the rest.
    private func beside(_ lines: [CalLine]) -> [CalLine]? { Self.beside(style: style, lines) }

    static func beside(style: CalendarView.DayStyle, _ lines: [CalLine]) -> [CalLine]? {
        switch style {
        case .agenda: return nil
        case .blocks: return lines.filter { $0.start == nil || $0.isBand }
        default: return lines
        }
    }

    /// The tasks the main card shows: all of them in the Agenda, the timed ones in Blocks.
    static func mainTasks(style: CalendarView.DayStyle, _ lines: [CalLine]) -> [CalLine] {
        let tasks = lines.filter { $0.glyph == .task || $0.glyph == .loop }
        switch style {
        case .agenda: return tasks
        case .blocks: return tasks.filter { $0.start != nil && !$0.isBand }
        default: return []
        }
    }

    /// The tasks the side column lists, on any day, today included (build 14, 5.73: today's
    /// card said "6 to do" and showed two). The past and today's open ones in full; ahead, all.
    static func sideTasks(style: CalendarView.DayStyle, _ lines: [CalLine]) -> [CalLine] {
        (beside(style: style, lines) ?? []).filter { $0.glyph == .task || $0.glyph == .loop }
    }

    @ViewBuilder
    private func side(_ lines: [CalLine]) -> some View {
        if let rest = beside(lines) { sideFirst(rest) }
        // One line of links under what's left to do (build 14, 5.73).
        if day == today { TodayLinks(today: today, openDay: openDay) }
        CalHabitsCard(day: day, today: today)
        WrittenCard(day: day, showJournal: showJournal)
        if day > today { FreeTimeCard(day: day, lines: lines) }
    }

    /// "No set time" when the side holds only what the hours don't draw, else "To do".
    static func todaySideTitle(_ lines: [CalLine]) -> String {
        lines.allSatisfy { $0.start == nil || $0.isBand } ? TimeWords.noSetTime : "To do"
    }

    /// - Parameter alone: the iPhone's To do (or Done) view, where this card is the whole page.
    @ViewBuilder
    private func sideFirst(_ lines: [CalLine], alone: Bool = false) -> some View {
        if day < today { PlannedDoneCard(day: day, lines: lines, alone: alone, open: open) }
        else if day > today { DueOnDayCard(day: day, lines: lines, alone: alone, open: open) }
        else if !alone, lines.contains(where: { $0.glyph == .task || $0.glyph == .loop }) {
            // Today: what has no set time, with boxes, above Habits (build 14, 5.73).
            DueOnDayCard(day: day, lines: lines, open: open, title: Self.todaySideTitle(lines))
        }
    }
}

/// Agenda / Schedule / Journal card (prototype `mainCard`).
struct DayMainCard: View {
    let day: LocalDay
    let today: LocalDay
    let style: CalendarView.DayStyle
    let layout: CalLayout
    let lines: [CalLine]
    let spans: [CalSpan]
    /// "6 events · 15 to do", from the query Today's Schedule reads.
    let headline: String
    let open: (CalendarThing) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var sky: SkyReading?

    /// The card's heading: "Schedule" for the day on the hours, as on Today; else "Agenda".
    static func heading(_ style: CalendarView.DayStyle) -> String {
        style == .blocks ? "Schedule" : "Agenda"
    }
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if style == .journal {
            JournalPage(day: day)
        } else {
            let summary = DaySummary(lines)
            Card {
                // The hours are the day's "Schedule", as on Today (build 14, 5.49). Adding is the
                // page's + (build 10).
                CalCardHead(Self.heading(style), meta: headline)
                DayStrip(day: day, spans: spans, open: open)
                if style == .blocks { blocks } else { agenda(summary) }
            }
            .sensoryFeedback(.success, trigger: summary.done) { $1 > $0 }
            // Sunset in the margin, as on Today (designer 1).
            .task(id: day) { if style == .blocks && day == today { sky = await connections?.sky?.reading() } }
        }
    }

    private var nowMinute: Int? { day == today ? session.minuteNow() : nil }

    /// The empty day, in the same words as Today's Schedule on today (designer 1).
    private var empty: some View {
        NothingPlanned(day: day, today: today)
            .padding(.vertical, 6)
    }

    // MARK: Agenda

    /// Events and timed things in time order with the now line, then what can be done any time,
    /// then what is done. A long list folds, so a full day still opens on its events (astrid,
    /// Dec 21: "all my tasks, like, smushed in my calendar view").
    private func agenda(_ s: DaySummary<CalLine>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(s.bands) { bandLine($0) }
            if s.isEmpty { empty }
            ForEach(s.allDay) { l in AgendaRow(line: l, now: nil, open: { tap(l) }) }
            let now = nowMinute
            let nowIndex = now.map { n in s.timed.firstIndex { ($0.start ?? 0) > n } ?? s.timed.count }
            ForEach(Array(s.timed.enumerated()), id: \.element.id) { i, l in
                if i == nowIndex, let now { NowRow(minute: now) }
                AgendaRow(line: l, now: now ?? (day < today ? 24 * 60 : -1), toggle: { toggle(l) }, open: { tap(l) })
                    .miraEntrance(delay: 0.05 * Double(min(i, 8)))
            }
            if let now, nowIndex == s.timed.count, !s.timed.isEmpty { NowRow(minute: now) }
            untimedTail(s)
        }
    }

    /// What can be done any time, then what is done: under the agenda, and under the hours where
    /// there's no side card to hold them (UX final recheck F4: a narrow window's Blocks showed
    /// none of a day's 36 untimed to-dos).
    @ViewBuilder
    private func untimedTail(_ s: DaySummary<CalLine>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if s.foldsAnyTime {
                FoldSection(TimeWords.noSetTime, id: "calendar.anytime", count: s.anyTime.count) { looseRows(s.anyTime, ordered: true) }
                    .padding(.top, 6)
            } else if !s.anyTime.isEmpty {
                Text(TimeWords.noSetTime).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                    .padding(.top, 14).padding(.bottom, 2)
                    .accessibilityAddTraits(.isHeader)
                looseRows(s.anyTime, ordered: true)
            }
            if !s.ticked.isEmpty {
                FoldSection("Done", id: "calendar.done", count: s.ticked.count) { looseRows(s.ticked) }
                    .padding(.top, s.anyTime.isEmpty ? 6 : 0)
            }
        }
    }

    private func looseRows(_ rows: [CalLine], ordered: Bool = false) -> some View {
        // Undated tasks keep her order: drag one onto another, or Move up / down (Dec 21).
        let entries = ordered ? Self.entries(rows) : []
        let reorderMove = { (c: MiraDomain.Commands, e: Entry, _: [Entry], before: Entry?) in c.moveDayTask(e, in: entries, before: before) }
        return VStack(alignment: .leading, spacing: 0) {
            // A ticked one leaves for the Done fold, so it gets its Undo.
            ForEach(rows) { l in
                let row = AgendaRow(line: l, now: nil, toggle: { toggle(l, leaves: true) }, open: { tap(l) })
                if ordered, case .item(let i)? = l.thing {
                    row.reorderable("mira.daytask:", id: i.entry.id.uuidString,
                                    moves: listMoves(session, entries, i.entry, reorderMove)) { id in
                        listDrop(session, entries, id: id, idOf: { $0.id }, before: i.entry, reorderMove)
                    }
                } else {
                    row
                }
            }
        }
    }

    /// The Mira tasks among calendar lines, once each, in the lines' order.
    static func entries(_ rows: [CalLine]) -> [Entry] {
        var seen = Set<UUID>()
        return rows.compactMap { l -> Entry? in
            if case .item(let i)? = l.thing, seen.insert(i.entry.id).inserted { return i.entry }
            return nil
        }
    }

    /// "work from home · 9–5", over the day. A long name ends in "…" and the hours stay whole.
    private func bandLine(_ l: CalLine) -> some View {
        Button { tap(l) } label: {
            // At accessibility sizes the hours go under the name, so neither is cut (UI final recheck F4).
            let hours = "\(hourLabel(l.start ?? 0, period: false))–\(hourLabel(l.end % (24 * 60), period: false))"
            Group { if typeSize.isAccessibilitySize {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    KindGlyph(.event, size: 9)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(l.title.emojiSpaced).fixedSize(horizontal: false, vertical: true)
                        Text(hours).lineLimit(1)
                    }
                }
            } else {
                HStack(spacing: 6) {
                    KindGlyph(.event, size: 9)
                    Text(l.title.emojiSpaced).ownWords()
                    Text("· " + hours).lineLimit(1).fixedSize()
                }
            } }
            .font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(workInk)
            .padding(.top, 6).padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { DashedRule().stroke(workInk.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(height: MiraTheme.Metrics.hairline) }
        .padding(.bottom, 4)
    }

    // MARK: Blocks

    /// Today's hour per device, so a block is the same size here as on Today (designer 1).
    private var hourHeight: CGFloat {
        switch layout { case .phone: 52; case .padP, .padL: 56; case .mac: 52 }
    }

    @ViewBuilder
    private var blocks: some View {
        let timed = lines.filter { $0.start != nil && !$0.isBand }
        let entries = timed.map { l in
            SchedEntry(id: l.id, title: l.title, sub: l.sub, start: l.start ?? 0, duration: l.duration,
                       glyph: l.glyph == .event ? .event : l.glyph == .task ? .task : l.glyph == .loop ? .loop : .routine, done: l.done)
        }
        let asleep = session.preferences.awake.asleepSpans
        // Mira's notes in the margin, as Today draws them; a day with none has no empty margin.
        let notes = scheduleMarginNotes(session.queries, on: day, untimedAt: nowMinute ?? 12 * 60)
        let wide: CGFloat = layout == .padP ? 150 : 120
        let margin: CGFloat = layout == .phone ? 0 : (day == today || !notes.isEmpty ? wide : 0)
        // Late items widen the page rather than fall off its foot (UI 10).
        let lastHour = min(24, max(23, Int(ceil(Double(entries.map(\.end).max() ?? 0) / 60))))
        // A phone (or a narrow window) has no side card, so the rest of the day sits under the hours.
        let summary = layout == .phone ? DaySummary(lines) : nil
        let rest = summary.map { !$0.allDay.isEmpty || !$0.anyTime.isEmpty || !$0.ticked.isEmpty } ?? false
        // An empty day keeps its hours too, so she can hold one to add an event.
        if entries.isEmpty && !rest { empty }
        Group {
            // Things before 7 fold into "Earlier", as on Today (UI 10).
            StationerySchedule(entries: entries, now: nowMinute, day: day, to: lastHour, hourHeight: hourHeight,
                               gutter: layout == .phone ? 44 : 58, marginWidth: margin,
                               // Today opens near now, as Today's own schedule does (UI review 8).
                               compact: layout == .phone, foldBefore: 7, startsNearNow: day == today,
                               sunset: sky?.sunset, asleep: asleep, notes: notes,
                               toggle: { e in if let l = lines.first(where: { $0.id == e.id }) { toggle(l) } },
                               open: { e in if let l = lines.first(where: { $0.id == e.id }) { tap(l) } })
        }
        if let summary, rest {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(summary.allDay) { l in AgendaRow(line: l, now: nil, open: { tap(l) }) }
                untimedTail(summary)
            }
            .padding(.top, entries.isEmpty ? 0 : 8)
        }
    }

    private func toggle(_ l: CalLine, leaves: Bool = false) {
        guard case .item(let i)? = l.thing else { return }
        session.tick(i.entry, on: i.day, leaves: leaves)
    }

    /// An item opens its card, an event its details, a routine its steps (UI 2).
    private func tap(_ l: CalLine) {
        if let t = l.thing { open(t) }
    }
}

struct DashedRule: Shape {
    func path(in rect: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: 0, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) } }
}

/// Calendar's one row, at the compact size: a box to tick for a task, repeating or not, or a mark
/// for the rest, then the title. In the Agenda a time column comes first. In a day card (`brief`)
/// every row starts with the same narrow column and the time follows the title, so titles line up.
struct AgendaRow: View {
    let line: CalLine
    /// The minute now on this page: past rows soften. nil for untimed rows.
    let now: Int?
    var brief = false
    var toggle: () -> Void = {}
    let open: () -> Void
    @ScaledMetric(relativeTo: .footnote) private var timeWidth: CGFloat = 66
    @Environment(\.dynamicTypeSize) private var typeSize
    private let density = RowDensity.compact

    var body: some View {
        let past = now.map { line.end <= $0 } ?? false
        let showsTime = !brief && (line.start != nil || line.glyph == .event)
        // At accessibility sizes the time column kept its width and titles wrapped a word to a
        // line (UI final recheck F4): the time goes over the title instead.
        if showsTime && typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                Text(AgendaRow.timeAbove(start: line.start, end: line.end, duration: line.duration))
                    .font(MiraTheme.Fonts.inter(12).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(past ? MiraTheme.faint : MiraTheme.sub)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, density.vertical)
                    .accessibilityHidden(true)
                row(past: past, timeColumn: false)
                    .padding(.top, -density.vertical + 2)
            }
        } else {
            row(past: past, timeColumn: showsTime)
        }
    }

    /// "9:00 PM – 10:00 PM", "9:15 PM" or "all day", on one line over the title.
    static func timeAbove(start: Int?, end: Int, duration: Int) -> String {
        guard let start else { return "all day" }
        return duration >= 45 ? "\(clockLabel(start)) – \(clockLabel(end))" : clockLabel(start)
    }

    private func row(past: Bool, timeColumn: Bool) -> some View {
        let start = line.start ?? 0
        let isNow = now.map { line.start != nil && start <= $0 && line.end > $0 } ?? false
        return MiraTaskRow(line.title, done: line.done, density: density, strong: isNow, open: open) {
            HStack(alignment: .top, spacing: density.gap) {
                if timeColumn { time(past) }
                box
            }
        } beside: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if line.repeats && line.rowKind != .event { RepeatMark() }
                if brief, let s = line.start {
                    Text(hourLabel(s)).font(MiraTheme.Fonts.inter(density.note).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                        .monospacedDigit().lineLimit(1).fixedSize()
                }
                if !brief, let s = line.sub, !s.isEmpty, !line.done {
                    Text(s).font(MiraTheme.Fonts.serifItalic(density.note)).foregroundStyle(MiraTheme.faint).lineLimit(2)
                }
                if isNow, let now {
                    Text("\(Labels.duration(minutes: line.end - now)) left").font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                        .padding(.horizontal, 8).padding(.vertical, 1)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(MiraTheme.accent.opacity(0.4)))
                        .lineLimit(1).fixedSize()
                }
            }
        }
        .miraHover(.wash, radius: 6)
        .edgeRule(.bottom, MiraTheme.rule)
    }

    private var box: some View {
        Group {
            if line.glyph == .task || line.glyph == .loop {
                Button(action: toggle) {
                    TaskSquare(done: line.done, size: density.box).contentShape(Rectangle().inset(by: -10))
                }
                .buttonStyle(PressScale())
                // Today's words (UI 8): the title, not "Mark done" over and over.
                .accessibilityLabel(line.done ? "Mark \(line.title) not done" : "Mark \(line.title) done")
            } else {
                LineGlyph(glyph: line.glyph, size: density.box - 4).accessibilityHidden(true)
            }
        }
        .frame(width: density.box)
        .onFirstLine(density)
    }

    /// One width for every row, so the titles line up; it grows with the text, never "10:0 / 0".
    private func time(_ past: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(line.start.map { clockLabel($0) } ?? "all day").font(MiraTheme.Fonts.inter(12).weight(.semibold))
                .lineLimit(1).fixedSize()
                .onFirstLine(density)
            if line.start != nil, line.duration >= 45 {
                // The end under the start, no leading dash (UI review 6).
                Text(clockLabel(line.end)).font(MiraTheme.Fonts.inter(10.5).weight(.medium)).foregroundStyle(MiraTheme.faint)
                    .lineLimit(1).fixedSize()
            }
        }
        .foregroundStyle(past ? MiraTheme.faint : MiraTheme.sub).monospacedDigit()
        .frame(minWidth: timeWidth, alignment: .leading)
    }
}

/// The now line in the agenda: an amber "now 2:20" pill, a rule, the glowing bead.
struct NowRow: View {
    let minute: Int
    var body: some View {
        HStack(spacing: 8) {
            Text("now \(hourLabel(minute, period: false))").font(MiraTheme.Fonts.inter(11).weight(.bold)).foregroundStyle(.white)
                .padding(.horizontal, 8).padding(.vertical, 2).background(MiraTheme.accent, in: Capsule())
                .fixedSize()
            Rule(MiraTheme.accent, weight: MiraTheme.Metrics.Calendar.inkLine)
                .overlay(alignment: .leading) { BreathDot(size: 8, color: MiraTheme.accent) }
        }
        .frame(minHeight: 22)
        .accessibilityElement()
        .accessibilityLabel("Now, \(hourLabel(minute))")
    }
}

/// All-day events and deadlines for the day, as soft chips under the card title.
struct DayStrip: View {
    let day: LocalDay
    let spans: [CalSpan]
    /// Each chip opens its own thing (2.3): an event its details, a deadline its project.
    let open: (CalendarThing) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    var body: some View {
        let due = session.queries.deadlines(in: day...day)
        if !spans.isEmpty || !due.isEmpty {
            FlowRow(spacing: 6) {
                ForEach(spans) { s in SpanChip(span: s, day: day, open: { open(.event(s.event)) }) }
                ForEach(due) { d in
                    Button { openProject(d.project.id, session: session, openPlace: openPlace) } label: {
                    HStack(spacing: 6) {
                        Text(d.milestone != nil ? "\(d.project.title): \(d.title)" : d.title).font(MiraTheme.Fonts.serif(13.5)).lineLimit(1)
                        Text(d.kind == .hard && d.milestone == nil ? "due · hard" : "due").font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.accentInk).fixedSize()
                    }
                    // Grows with large text instead of clipping (UI 9).
                    .foregroundStyle(MiraTheme.ink).padding(.horizontal, 10).frame(minHeight: 24)
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(MiraTheme.line))
                    .contentShape(Rectangle())
                    .hitArea(minHeight: HitSize.chip)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the project")
                }
            }
            .padding(.top, 4).padding(.bottom, 4)
        }
    }
}

/// A multi-day or all-day event as a grey chip: "mom visits · day 1 of 5".
struct SpanChip: View {
    let span: CalSpan
    let day: LocalDay
    /// Opens the event (2.3); nil where the chip sits inside something that opens it.
    var open: (() -> Void)? = nil
    var body: some View {
        if let open {
            Button(action: open) { chip.contentShape(Rectangle()).hitArea(minHeight: HitSize.chip) }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the event")
        } else {
            chip
        }
    }

    private var chip: some View {
        HStack(spacing: 4) {
            // One line: a long title ends in "…" and the day count keeps its place.
            Text(span.title.emojiSpaced).font(MiraTheme.Fonts.serif(13.5)).lineLimit(1)
            if span.to > span.from {
                Text("· day \(span.from.days(until: day) + 1) of \(span.from.days(until: span.to) + 1)").font(MiraTheme.Fonts.serifItalic(12)).foregroundStyle(MiraTheme.sub).fixedSize()
            }
        }
        .foregroundStyle(MiraTheme.ink).padding(.horizontal, 10).frame(minHeight: 24)
        .background(multiFill, in: RoundedRectangle(cornerRadius: 7))
    }
}

/// The day's notebook page, as written (prototype `journal`).
struct JournalPage: View {
    let day: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    var body: some View {
        let page = session.queries.page(on: day)
        let lines = FromYourPage.lines(page, max: 40)
        VStack(alignment: .leading, spacing: 0) {
            Text(day.longLabel.lowercased()).font(MiraTheme.Fonts.hand(28)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk)
                .padding(.bottom, 6)
            if lines.isEmpty {
                Text("nothing written").font(MiraTheme.Fonts.hand(23)).wholeLetters().foregroundStyle(MiraTheme.pencil).frame(height: MiraTheme.Metrics.pageLine)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                HStack(spacing: 6) {
                    Text(l.text).font(MiraTheme.Fonts.hand(23)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk).ownWords()
                    if l.done { LineIcon(.check, size: 12).foregroundStyle(MiraTheme.sub) }
                }
                .frame(minHeight: 34, alignment: .bottom)
                .frame(maxWidth: .infinity, alignment: .leading)
                .edgeRule(.bottom, MiraTheme.Today.pageRule)
            }
            Button {
                // That day's page, not today's.
                if let page { session.opening = .page(page.id) }
                openPlace(.notebook)
            } label: {
                HStack(spacing: 5) { LineIcon(.book, size: 13); Text("Open the page") }
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.faint)
            }
            .buttonStyle(.plain).padding(.top, 14)
        }
        .padding(.horizontal, 30).padding(.vertical, 24)
        .frame(maxWidth: .infinity, minHeight: 420, alignment: .topLeading)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 20))
        .calShadow(0.18, radius: 22, y: 14)
    }
}

/// Open Today and Plan tomorrow: one line of links under today's list (build 14, 5.73; it was a
/// card of two rows, prototype `cal-links`).
struct TodayLinks: View {
    let today: LocalDay
    let openDay: (LocalDay) -> Void
    @Environment(\.openPlace) private var openPlace
    /// The two links, in order.
    static let words = ["Open Today", "Plan tomorrow"]
    var body: some View {
        // One line where it fits; at the largest text sizes in the iPad's side column the two go
        // one under the other, or the line made the whole page wider than the screen and pushed
        // the + off it (build 14 iPad run).
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) {
                links
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 6) { links }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(MiraButtonStyle(kind: .link, small: true))
        .padding(.horizontal, 4)
    }

    @ViewBuilder private var links: some View {
        Button(Self.words[0]) { openPlace(.today) }
        Button(Self.words[1]) { openDay(today.adding(days: 1)) }
            .accessibilityHint(today.adding(days: 1).shortLabel)
    }
}

/// What she wrote that day (prototype `writtenCard`): "Pages · {heading}", three lines, and
/// "Pages →" or "+N more" to this day's Pages view (designer 14; build 14, 5.78).
struct WrittenCard: View {
    /// The card and its link say "Pages", the name of the view they open (build 14, 5.78).
    static let title = CalStyleNames.label("Journal")
    static let link = "\(title) →"
    let day: LocalDay
    let showJournal: () -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        let page = session.queries.page(on: day)
        let lines = FromYourPage.lines(page, max: 200)
        let heading = (page?.typedText ?? "").components(separatedBy: "\n").first { $0.hasPrefix("#") }
            .map { $0.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces) } ?? ""
        if !lines.isEmpty {
            Card(warm: true) {
                // One name for the notebook in Calendar, as its view is named (build 14, 5.78).
                CalCardHead(Self.title, meta: heading) {
                    Button(Self.link, action: showJournal)
                        .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
                ForEach(Array(lines.prefix(3).enumerated()), id: \.offset) { _, l in
                    Text(l.text).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).ownWords().padding(.vertical, 3)
                }
                if lines.count > 3 {
                    MoreButton(count: lines.count - 3, action: showJournal)
                }
            }
        }
    }
}

/// "+N more", amber, the same everywhere in Calendar (designer 15). In a narrow cell it is "+N",
/// and VoiceOver still says what there is more of.
struct MoreButton: View {
    let count: Int
    var size: CGFloat = 11.5
    /// What VoiceOver says, such as "4 more on Thursday 17".
    var spoken: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                Text("+\(count) more").lineLimit(1).fixedSize()
                Text("+\(count)").lineLimit(1).fixedSize()
            }
            .font(MiraTheme.Fonts.inter(size).weight(.semibold)).foregroundStyle(MiraTheme.accent)
            // 44 by 44 to tap, however short its words (build 13: "+1 more" was under 44).
            .hitArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken ?? "\(count) more")
    }
}

/// The foot of a day card: "+12 more" opens the rest in place, "20 done" in pencil opens the day.
struct DayCardFoot: View {
    let more: Int
    let done: Int
    @Binding var expanded: Bool
    var openDay: (() -> Void)? = nil

    var body: some View {
        if more > 0 || expanded || done > 0 {
            Fits {
                HStack(spacing: 10) { moreButton; Spacer(minLength: 0); doneLine }
            } narrow: {
                VStack(alignment: .leading, spacing: 0) { moreButton; doneLine }
            }
            .padding(.top, 4)
        }
    }

    @ViewBuilder private var moreButton: some View {
        if more > 0 || expanded {
            Button { expanded.toggle() } label: {
                Text(expanded ? "Show less" : "+\(more) more").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.accent)
                    .lineLimit(1).fixedSize().frame(minHeight: 36).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(expanded ? "Show less" : "\(more) more to do")
        }
    }

    @ViewBuilder private var doneLine: some View {
        if done > 0 {
            let words = HStack(spacing: 4) { LineIcon(.check, size: 11); Text("\(done) done").wholeLetters().lineLimit(1) }
                .font(MiraTheme.Fonts.hand(17)).foregroundStyle(MiraTheme.pencil)
                .fixedSize().frame(minHeight: 36).contentShape(Rectangle())
            if let openDay {
                Button(action: openDay) { words }.buttonStyle(.plain).accessibilityHint("Opens the day")
            } else {
                words
            }
        }
    }
}

/// A past day: what was planned next to what was done (prototype `plannedDone`).
///
/// The bar says how much; under it are the few still open and a fold of what was done, rather
/// than the same tasks twice in two narrow columns (astrid, Dec 21: "some places look crowded").
struct PlannedDoneCard: View {
    let day: LocalDay
    let lines: [CalLine]
    /// The iPhone's Done view: the whole page, so nothing is held back.
    var alone = false
    let open: (CalendarThing) -> Void
    @Environment(MiraSession.self) private var session
    @State private var expanded = false

    var body: some View {
        let tasks = lines.filter { $0.glyph == .task || $0.glyph == .loop }
        let done = tasks.filter(\.done)
        let left = tasks.filter { !$0.done }
        let shown = alone || expanded ? left : Array(left.prefix(DaySummary<CalLine>.cardTasks))
        // Habits due that day, met by goal: the count Close out gave (architect 5).
        let habits = session.queries.habitsMet(on: day)
        Card {
            CalCardHead("Planned and done", meta: "\(done.count) of \(tasks.count) done" + (habits.due.isEmpty ? "" : " · \(habits.met.count) of \(habits.due.count) habits"))
            ProgressLine(tasks.isEmpty ? 0 : Double(done.count) / Double(tasks.count), fill: MiraTheme.ink, track: MiraTheme.line,
                         weight: MiraTheme.Metrics.Calendar.dayBar)
            VStack(alignment: .leading, spacing: 0) {
                if tasks.isEmpty {
                    Text("Nothing was planned.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub).padding(.vertical, 4)
                }
                if !left.isEmpty {
                    Text("Not done").font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).padding(.top, 4)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(shown) { row($0) }
                    if !alone { DayCardFoot(more: left.count - shown.count, done: 0, expanded: $expanded) }
                }
                if !done.isEmpty {
                    FoldSection("Done", id: alone ? "calendar.past.done.alone" : "calendar.past.done", count: done.count, startsOpen: alone) {
                        VStack(alignment: .leading, spacing: 0) { ForEach(done) { row($0) } }
                    }
                }
            }
        }
    }

    private func row(_ l: CalLine) -> some View {
        AgendaRow(line: l, now: nil, brief: true,
                  toggle: { if case .item(let i)? = l.thing { session.tick(i.entry, on: i.day, leaves: true) } },
                  open: { if let t = l.thing { open(t) } })
    }
}

/// A day ahead: its tasks, deadlines on it, and a line to add one (prototype `futureTasks`).
struct DueOnDayCard: View {
    let day: LocalDay
    let lines: [CalLine]
    /// The iPhone's To do view: the whole page, so nothing is held back.
    var alone = false
    let open: (CalendarThing) -> Void
    /// "Due" on a day ahead; today's says "No set time" or "To do" (build 14, 5.73).
    var title = "Due"
    @Environment(MiraSession.self) private var session
    @State private var expanded = false
    @State private var text = ""
    @FocusState private var focused: Bool
    var body: some View {
        let summary = DaySummary(lines.filter { $0.glyph == .task || $0.glyph == .loop })
        let card = summary.card(tasks: alone || expanded ? nil : DaySummary<CalLine>.cardTasks)
        let done = lines.filter { ($0.glyph == .task || $0.glyph == .loop) && $0.done }
        Card {
            CalCardHead(title, meta: summary.tasksLine ?? "")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(card.timed + card.tasks) { row($0) }
                if alone && !done.isEmpty {
                    FoldSection("Done", id: "calendar.done", count: done.count) {
                        VStack(alignment: .leading, spacing: 0) { ForEach(done) { row($0) } }
                    }
                } else {
                    // The heading says "20 done" itself once nothing is left.
                    DayCardFoot(more: card.more, done: summary.toDo > 0 ? card.done : 0, expanded: $expanded)
                }
            }
            HStack(spacing: 8) {
                LineIcon(.plus, size: 14).foregroundStyle(MiraTheme.faint)
                // Wraps as it grows (build 14 review, 5.99); Return still adds it.
                TextField("add to \(day.weekdayName)…", text: ReturnKey.binding($text, onReturn: addTask), axis: .vertical)
                    .font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onSubmit(addTask)
                    .submitLabel(.return)
            }
            .padding(.top, 8)
        }
    }
    private func row(_ l: CalLine) -> some View {
        AgendaRow(line: l, now: nil, brief: true,
                  toggle: { if case .item(let i)? = l.thing { session.tick(i.entry, on: i.day, leaves: true) } },
                  open: { if let t = l.thing { open(t) } })
    }
    private func addTask() {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        var draft = EntryDraft(day: day)
        draft.title = t
        draft.kind = .task
        // Read like every add form: "dentist 3pm to 4pm" is "dentist" at 3 PM for an hour.
        draft = session.queries.readWhen(draft, today: day)
        if let (_, u) = try? session.commands.add(draft) {
            let when = draft.day.map { Labels.dayInSentence($0, today: session.today) } ?? "Anytime"
            session.show(Undo("\(draft.title) · \(when)", revert: u.revert))
        }
        text = ""
        focused = true   // keep typing the next one
    }
}

/// Free time on a day ahead, with Anytime and Inbox lines to plan into it (prototype `planRoom`).
struct FreeTimeCard: View {
    let day: LocalDay
    let lines: [CalLine]
    @Environment(MiraSession.self) private var session
    var body: some View {
        let anytime = session.queries.anytime()
        let inbox = session.queries.inbox()
        let gaps = freeGaps()
        Card {
            CalCardHead("Free time", meta: gaps.prefix(3).map { "\(hourLabel($0.0))–\(hourLabel($0.1))" }.joined(separator: ", "))
            if !anytime.isEmpty { section("Anytime · \(anytime.count)", anytime) }
            if !inbox.isEmpty { section("Inbox · \(inbox.count)", inbox) }
        }
    }
    private func section(_ title: String, _ entries: [Entry]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title.uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.4).foregroundStyle(MiraTheme.faint).padding(.top, 8).padding(.bottom, 2)
            ForEach(entries.prefix(5)) { e in
                TitleRow(spacing: 8) {
                    Text(e.title.emojiSpaced).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(3)
                } trailing: {
                    Button {
                        session.perform { c in
                            e.state == .inbox ? Undo.combined("Planned", [c.move(e, to: .day(day)), c.file(e)]) : c.move(e, to: .day(day))
                        }
                    } label: {
                        HStack(spacing: 3) { LineIcon(.plus, size: 12); Text(String(day.weekdayName.prefix(3))) }
                    }
                    .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                    .accessibilityLabel("Plan \(e.title) on \(day.weekdayName)")
                }
                .padding(.vertical, 6)
                .edgeRule(.bottom)
            }
        }
    }
    private func freeGaps() -> [(Int, Int)] {
        let busy = lines.filter { $0.start != nil && $0.glyph != .routine }.map { ($0.start!, $0.end) }
        return session.preferences.awake.freeGaps(busy: busy)
    }
}

// MARK: - Week

/// A week (prototype `renderWeek`): List (a card per day), Blocks (a 7-day hour grid) or Spread
/// (two notebook pages); then habits this week and focus; and the Anytime · Inbox tray. On
/// iPhone, Habits and Projects are views of their own.
struct WeekPage: View {
    let start: LocalDay
    let today: LocalDay
    let style: CalendarView.WeekStyle
    let layout: CalLayout
    let reader: CalendarReader
    /// iPad portrait: the tray sits in the page under the reset card (designer 11).
    var trayInline = false
    /// iPad landscape and Mac: the tray floats at the foot, so the page leaves room for it.
    var floatingTray = false
    let open: (CalendarThing) -> Void
    let openDay: (LocalDay) -> Void
    /// Opens the weekly reset sheet, which CalendarView presents.
    var startReset: () -> Void = {}
    @Environment(MiraSession.self) private var session
    /// The phone's picked day in the strip; nil follows today (or the week's first day).
    @State private var picked: LocalDay?

    @Environment(\.dynamicTypeSize) private var typeSize
    /// The page's width, for how many days of hours fit on a phone.
    @State private var pageWidth: CGFloat = 0

    var body: some View {
        let days = (0..<7).map { start.adding(days: $0) }
        let events = reader.events(from: start, through: start.adding(days: 6))
        let byDay = reader.lines(from: start, through: start.adding(days: 6), events: events)
        let selected = picked.flatMap { days.contains($0) ? $0 : nil } ?? (days.contains(today) ? today : start)
        let phone = layout == .phone
        VStack(alignment: .leading, spacing: 18) {
            if days.contains(today) && !(phone && (style == .habits || style == .projects)) { WeeklyResetCard(today: today, start: startReset) }
            if trayInline && style != .spread { WeekTray(open: open, inline: true, week: days) }
            switch style {
            case .blocks: blocks(days: days, selected: selected, byDay: byDay, events: events)
            case .list: WeekList(days: days, today: today, layout: layout, reader: reader, byDay: byDay, events: events, open: open, openDay: openDay)
            case .spread: WeekSpread(days: days, today: today, stacked: phone, openDay: openDay)
            case .habits: WeekHabitsCard(days: days, today: today, layout: layout, limit: nil)
            case .projects: FocusCard(title: "Focus this week", showsEmpty: true)
            }
            if !phone {
                WeekHabitsCard(days: days, today: today, layout: layout)
                FocusCard(title: "Focus this week")
            }
            if floatingTray { Color.clear.frame(height: MiraTheme.Metrics.Calendar.trayRoom) }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
    }

    @ViewBuilder
    private func blocks(days: [LocalDay], selected: LocalDay, byDay: [LocalDay: [CalLine]], events: [CalendarEvent]) -> some View {
        // Seven days don't fit a phone's hours: a strip to pick from, then three days of
        // hours, or two where a third is too narrow for a whole short word (UI review 48).
        // An iPad or a narrow window shows seven only while each chip keeps its first word
        // whole, else fewer, with the same strip (UX final recheck, still open 4).
        let n = shownDays(byDay: byDay, days: days)
        if n >= 7 {
            WeekGrid(days: days, today: today, layout: layout, byDay: byDay, events: events, open: open, openDay: openDay)
        } else {
            let first = min(max(0, start.days(until: selected)), 7 - n)
            let shown = Array(days[first..<(first + n)])
            PhoneWeekStrip(days: days, today: today, shown: shown, byDay: byDay, events: events) { d in
                picked = d   // the hours swap at once; only the strip moves
            }
            WeekGrid(days: shown, today: today, layout: layout, byDay: byDay, events: events, open: open, openDay: openDay)
        }
    }

    /// How many days of hours Week › Blocks shows at this width and text size.
    private func shownDays(byDay: [LocalDay: [CalLine]], days: [LocalDay]) -> Int {
        let step = DynamicTypeSize.allCases.firstIndex(of: typeSize) ?? 3
        if layout == .phone {
            let word = WordWidth.whole("planner", serif: PhoneWeekDays.scaled(12.5, step: step))
            return pageWidth > 0 ? PhoneWeekDays.days(page: pageWidth, word: word) : 3
        }
        guard pageWidth > 0 else { return 7 }
        // A block's title, its kind's glyph (16) and its insets (15 inside, 6 between columns).
        let size = PhoneWeekDays.scaled(13, step: step)
        var need: CGFloat = 0
        for d in days {
            for l in byDay[d] ?? [] where l.start != nil && !l.isBand {
                let word: CGFloat = WordWidth.whole(PhoneWeekDays.firstWord(l.title.emojiSpaced), serif: size)
                let glyph: CGFloat = l.glyph == .event ? 0 : 16
                need = max(need, word + 21 + glyph)
            }
        }
        return PhoneWeekDays.days(page: pageWidth, gutter: 52, need: need, most: 7, least: 3)
    }
}

/// The phone's seven-day strip (prototype `wk-strip`): seven small cards, the weekday's letter,
/// the date and a dot for each thing that day, up to four. The days shown below take one quiet
/// raised tint with an ink edge, in light and dark alike; amber is only ever today (UI review 4,
/// 43: solid ink read as "busy", and in dark the near-white tiles outshone today).
struct PhoneWeekStrip: View {
    let days: [LocalDay]
    let today: LocalDay
    let shown: [LocalDay]
    let byDay: [LocalDay: [CalLine]]
    let events: [CalendarEvent]
    let pick: (LocalDay) -> Void

    var body: some View {
        HStack(spacing: 5) {
            ForEach(days, id: \.self) { d in
                // Counted the way the week draws them: lines, not notes or let-go items (UI 8).
                let n = (byDay[d] ?? []).filter { !$0.isBand }.count + events.filter { $0.covers(d) && ($0.extraDays > 0 || $0.isAllDay) }.count
                let on = shown.contains(d)
                let lit = on && d == today
                Button { pick(d) } label: {
                    VStack(spacing: 3) {
                        Text(d.weekday.initial).font(MiraTheme.Fonts.inter(10.5).weight(.semibold))
                            .foregroundStyle(lit ? MiraTheme.card : d == today ? MiraTheme.accentInk : on ? MiraTheme.sub : MiraTheme.faint)
                        Text("\(d.day)").font(MiraTheme.Fonts.serif(18))
                            .foregroundStyle(lit ? MiraTheme.card : d == today ? MiraTheme.accent : d < today ? MiraTheme.faint : MiraTheme.ink)
                        HStack(spacing: 2) {
                            ForEach(0..<min(4, n), id: \.self) { _ in
                                Dot(lit ? MiraTheme.card : MiraTheme.sub, size: MiraTheme.Metrics.pip)
                            }
                        }
                        .frame(height: MiraTheme.Metrics.pip)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 7)
                    .background(lit ? MiraTheme.accent : on ? MiraTheme.paper2 : MiraTheme.card, in: RoundedRectangle(cornerRadius: 12))
                    .overlay { if on && !lit { RoundedRectangle(cornerRadius: 12).strokeBorder(MiraTheme.ink.opacity(0.35), lineWidth: 1) } }
                    .calShadow(on ? 0.2 : 0.1, radius: on ? 8 : 6, y: on ? 5 : 3)
                    .offset(y: on ? -2 : 0)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(d.weekday.fullName) \(d.day), \(n) \(n == 1 ? "thing" : "things")")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.top, 2)
        .animation(MiraTheme.Motion.ease, value: shown)
        // Seven fixed cards: past this size "17" no longer fits across one.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// Seven days of hours (prototype `weekGrid`): day heads with today in an amber disc, an
/// all-day row of bars, a no-time row of task chips and "x done", then the hour grid with blocks
/// that fill as they pass, the work band, and the now line. On iPad and Mac, a block, an untimed
/// task or a tray chip can be dragged onto a day or an hour (UI 13).
struct WeekGrid: View {
    let days: [LocalDay]
    let today: LocalDay
    let layout: CalLayout
    let byDay: [LocalDay: [CalLine]]
    let events: [CalendarEvent]
    let open: (CalendarThing) -> Void
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    @State private var target: LocalDay?

    private var hpx: CGFloat { layout == .padP || layout == .phone ? 44 : 52 }
    private var gutter: CGFloat { layout == .phone ? 40 : 52 }
    private var drags: Bool { layout != .phone }

    var body: some View {
        let now = session.minuteNow()
        // Seven days, or the phone's three: nothing below assumes a whole week.
        let last = days.count - 1
        let spans = CalendarReader.spanBars(events, from: days[0], through: days[last])
        // Bars on different days share a line, so a week of birthdays isn't seven lines tall.
        let lanes = BarLanes.pack(spans.map { max($0.from, days[0])...min($0.to, days[last]) })
        // 7 to 11 PM, widened when a day has something earlier or later (UI 10).
        let timed = days.flatMap { byDay[$0] ?? [] }.filter { $0.start != nil && !$0.isBand }
        let h0 = min(7, (timed.compactMap(\.start).min() ?? 7 * 60) / 60)
        let h1 = min(24, max(23, Int(ceil(Double(timed.map(\.end).max() ?? 0) / 60))))
        let bandDay = days.first { d in (byDay[d] ?? []).contains { $0.isBand } }
        Card {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Color.clear.frame(width: gutter)
                    ForEach(days, id: \.self) { d in
                        Button { openDay(d) } label: {
                            VStack(spacing: 1) {
                                Text(String(d.weekdayName.prefix(3)).uppercased()).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.2)
                                    .foregroundStyle(d == today ? MiraTheme.accent : MiraTheme.sub)
                                Text("\(d.day)").font(MiraTheme.Fonts.serif(d == today ? 22 : 26))
                                    .foregroundStyle(d == today ? .white : d < today ? MiraTheme.pencil : MiraTheme.ink)
                                    .frame(width: MiraTheme.Metrics.Calendar.dayDisc, height: MiraTheme.Metrics.Calendar.dayDisc)
                                    .background { if d == today { Circle().fill(MiraTheme.accent).shadow(color: MiraTheme.accent.opacity(0.5), radius: 8) } }
                            }
                            .frame(maxWidth: .infinity).padding(.top, 4).padding(.bottom, 8).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .miraHover(.wash, radius: 10)
                        .accessibilityLabel("Open \(d.weekday.fullName) \(d.day)")
                    }
                }
                // all day
                HStack(alignment: .top, spacing: 0) {
                    rowLabel("ALL DAY")
                    GeometryReader { g in
                        let w = g.size.width / CGFloat(days.count)
                        ForEach(Array(spans.enumerated()), id: \.element.id) { i, s in
                            let a = max(0, days[0].days(until: s.from)), b = min(last, days[0].days(until: s.to))
                            // The bar opens its event, not the day (2.3).
                            Button { open(.event(s.event)) } label: {
                                // The title keeps its words; "continues to…" shows only where it fits whole.
                                let name = Text(s.title.emojiSpaced).font(MiraTheme.Fonts.serif(13.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                                TitleAndAside(shows: s.to > days[last] && layout != .phone) {
                                    name
                                } aside: {
                                    Text("continues to \(Labels.shortMonthName(s.to.month)) \(s.to.day) →").font(MiraTheme.Fonts.serifItalic(12)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                                }
                                .padding(.horizontal, 10).frame(width: CGFloat(b - a + 1) * w - 6, height: 24, alignment: .leading)
                                .background(multiFill, in: RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(s.title), \(s.to > s.from ? "\(Labels.monthDay(s.from)) to \(Labels.monthDay(s.to))" : "all day")")
                            .offset(x: CGFloat(a) * w + 3, y: 5 + CGFloat(lanes[i]) * 27)
                        }
                    }
                    .frame(height: max(34, CGFloat((lanes.max() ?? 0) + 1) * 27 + 10))
                }
                .edgeRule(.top, MiraTheme.rule)
                // No set time (build 14, 5.76 and 5.38: one name for a day's untimed things)
                HStack(alignment: .top, spacing: 0) {
                    rowLabel(Self.noSetTime.uppercased())
                    let due = Dictionary(grouping: session.queries.deadlines(in: days[0]...days[last]), by: \.day)
                    ForEach(days, id: \.self) { d in
                        untimed(d, lines: byDay[d] ?? [], due: due[d] ?? [])
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .edgeRule(.top, MiraTheme.rule)
                // hours
                HStack(alignment: .top, spacing: 0) {
                    ZStack(alignment: .topTrailing) {
                        ForEach(h0...h1, id: \.self) { h in
                            HStack(alignment: .firstTextBaseline, spacing: 1) {
                                Text("\((h + 11) % 12 + 1)").font(MiraTheme.Fonts.serif(14)).foregroundStyle(MiraTheme.sub)
                                    .lineLimit(1).fixedSize()
                                Text(h % 24 < 12 ? "AM" : "PM").font(MiraTheme.Fonts.inter(7.5).weight(.semibold)).foregroundStyle(MiraTheme.faint)
                                    .lineLimit(1).fixedSize()
                            }
                            .minimumScaleFactor(0.7)
                            .frame(width: gutter - 8, alignment: .trailing)
                            .offset(y: CGFloat(h - h0) * hpx - 1)
                            .accessibilityHidden(true)
                        }
                    }
                    .frame(width: gutter, height: CGFloat(h1 - h0) * hpx, alignment: .topLeading)
                    ForEach(days, id: \.self) { d in
                        column(d, lines: byDay[d] ?? [], now: now, h0: h0, h1: h1, bandLabel: d == bandDay)
                    }
                }
                .background(alignment: .top) {
                    VStack(spacing: 0) {
                        ForEach(h0..<h1, id: \.self) { _ in
                            Rule(MiraTheme.rule).frame(height: hpx, alignment: .top)
                        }
                    }
                }
            }
        }
        // A fixed hour grid: past this size its words can't fit, so it stops growing here, as
        // Today's schedule does (UI 9).
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// The row of a week's things with no set time (5.38's one name for them).
    static let noSetTime = TimeWords.noSetTime

    /// Ticks a Mira task on its day; a ticked one leaves the row, so it gets its Undo.
    private func tick(_ l: CalLine) {
        guard case .item(let i)? = l.thing else { return }
        session.tick(i.entry, on: i.day, leaves: true)
    }

    private func rowLabel(_ s: String) -> some View {
        // Wraps in the narrow gutter ("NO SET / TIME") rather than being cut.
        Text(s).font(MiraTheme.Fonts.inter(9).weight(.semibold)).tracking(1.1).foregroundStyle(MiraTheme.faint)
            .multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
            .frame(width: gutter - 4, alignment: .trailing).padding(.top, 8).padding(.trailing, 4)
            .accessibilityHidden(true)
    }

    private func untimed(_ d: LocalDay, lines: [CalLine], due: [Deadline]) -> some View {
        let day = DaySummary(lines)
        let loose = day.allDay + day.anyTime
        let more = max(0, due.count - 2) + max(0, loose.count - 3)
        return VStack(alignment: .leading, spacing: 3) {
            ForEach(due.prefix(2)) { x in
                // A deadline opens its project (2.3).
                Button { openProject(x.project.id, session: session, openPlace: openPlace) } label: {
                    HStack(spacing: 5) {
                        DueRing(hard: x.kind == .hard)
                        Text(x.title.emojiSpaced).font(MiraTheme.Fonts.serif(12.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    }
                    .padding(.horizontal, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(x.title), due\(x.kind == .hard ? ", hard" : "")")
                .accessibilityHint("Opens the project")
            }
            ForEach(loose.prefix(3)) { t in
                // A task's box ticks it, its name opens it, as in the hours below (build 14, 5.76).
                HStack(alignment: .top, spacing: 4) {
                    WeekTaskBox(line: t, size: 8) { tick(t) }
                    Button { if let th = t.thing { self.open(th) } } label: {
                        WholeWordsTitle(title: t.title.emojiSpaced, size: 12.5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 7).padding(.vertical, 3).frame(maxWidth: .infinity, alignment: .leading)
                .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(MiraTheme.line))
                .miraHover(.lift, radius: 6)
                .modifier(CalDraggable(line: t, on: drags))
            }
            if more > 0 {
                MoreButton(count: more, size: 11, spoken: "\(more) more on \(d.weekday.fullName) \(d.day)") { openDay(d) }
                    .padding(.horizontal, 3).padding(.vertical, 2)
            }
            if day.done > 0 {
                Button { openDay(d) } label: {
                    HStack(spacing: 3) { LineIcon(.check, size: 11); Text("\(day.done) done").wholeLetters().lineLimit(1).fixedSize() }
                        .font(MiraTheme.Fonts.hand(16)).foregroundStyle(MiraTheme.pencil)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 3)
                .accessibilityLabel("\(day.done) done on \(d.weekday.fullName) \(d.day)")
            }
        }
        .padding(.horizontal, 3).padding(.vertical, 5)
        .frame(maxWidth: .infinity, minHeight: 42, maxHeight: .infinity, alignment: .topLeading)
        .edgeRule(.leading, MiraTheme.rule)
        .modifier(CalDrop(on: drags, lit: target == d) { items, _ in
            session.plan(items, on: d, minute: nil)
        } over: { target = $0 ? d : (target == d ? nil : target) })
    }

    private func column(_ d: LocalDay, lines: [CalLine], now: Int, h0: Int, h1: Int, bandLabel: Bool) -> some View {
        // Routines show with their ≡ glyph, as in Day (designer 10).
        let timed = lines.filter { $0.start != nil && !$0.isBand }
        let band: (Int, Int, String)? = lines.first(where: { $0.isBand }).map { ($0.start ?? 0, $0.end, $0.title) }
        let isT = d == today
        let y = { (m: Int) in CGFloat(m - h0 * 60) / 60 * hpx }
        return GeometryReader { g in
            // As many side by side as can still be read; the last one says "+2" for the rest.
            let places = TimeLanes.place(timed.map { ($0.start ?? 0)..<max($0.end, ($0.start ?? 0) + 25) }, max: Int(g.size.width / 60))
            let nowY: CGFloat? = isT && now >= h0 * 60 && now < h1 * 60 ? y(now) : nil
            ZStack(alignment: .topLeading) {
                // The now line runs behind the blocks, never through a title; its bead sits at the edge.
                if let nowY {
                    Rule(MiraTheme.accent, weight: MiraTheme.Metrics.nowLine).offset(y: nowY)
                        .accessibilityHidden(true)
                }
                if let band {
                    // A thin tan rule down the column, the label on the first day only, so the
                    // grid stays paper-white like the Day view (designer 9).
                    Rule(workInk.opacity(0.5), weight: MiraTheme.Metrics.marginRule, axis: .vertical, length: max(0, y(band.1) - y(band.0)))
                        .overlay(alignment: .topLeading) {
                            if bandLabel && layout != .phone {
                                Text(band.2.uppercased()).font(MiraTheme.Fonts.inter(8).weight(.semibold)).tracking(1.3).foregroundStyle(workInk)
                                    .lineLimit(1).frame(width: max(0, g.size.width - 8), alignment: .leading).padding(.leading, 5).padding(.top, 3)
                            }
                        }
                        .offset(x: 1, y: y(band.0))
                        .accessibilityHidden(true)
                }
                EventSlots(day: d, hours: h0..<h1, hourHeight: hpx)
                ForEach(Array(zip(timed, places)).filter { $0.1.lane != nil }, id: \.0.id) { l, place in
                    // Start to end, as on Today and Day › Blocks: a short item is a slim line (designer 10).
                    // Something past midnight stops at the grid's edge.
                    let ht = max(16, CGFloat(min(l.end, h1 * 60) - (l.start ?? 0)) / 60 * hpx - 2)
                    let fin = d < today || (isT && l.end <= now) || l.done
                    let isNow = isT && (l.start ?? 0) <= now && l.end > now
                    let fill = isNow ? Double(now - (l.start ?? 0)) / Double(max(1, l.duration)) : fin ? 1 : 0
                    let w = g.size.width / CGFloat(place.of)
                    Button { if let t = l.thing { open(t) } } label: {
                        // Sized here, inside the button, so what she taps and what VoiceOver
                        // outlines is the block, never the whole day's column (UX review P13).
                        WeekBlock(line: l, width: w - 6, height: ht, fill: fill, isNow: isNow, more: place.more,
                                  showTime: (g.size.width >= 130 && ht >= 36) || ht >= 50, tick: { tick(l) })
                            .frame(width: max(0, w - 6), height: ht)
                            .contentShape(.interaction, Rectangle())
                            .contentShape(.accessibility, Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(l.title), \(hourLabel(l.start ?? 0)) to \(hourLabel(l.end % (24 * 60)))\(l.done ? ", done" : "")\(place.more > 0 ? ", \(place.more) more at the same time" : "")")
                    .miraHover(.lift, radius: 7)
                    .modifier(CalDraggable(line: l, on: drags))
                    .frame(width: w - 6, height: ht)
                    .offset(x: CGFloat(place.lane ?? 0) * w + 3, y: y(l.start ?? 0))
                }
                if let nowY {
                    BreathDot(size: MiraTheme.Metrics.Calendar.nowBead, color: MiraTheme.accent).frame(width: MiraTheme.Metrics.Calendar.nowBead, height: MiraTheme.Metrics.nowLine).offset(x: -4, y: nowY)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(height: CGFloat(h1 - h0) * hpx)
        .frame(maxWidth: .infinity)
        .edgeRule(.leading, MiraTheme.rule)
        .modifier(CalDrop(on: drags, lit: target == d) { items, at in
            // To the quarter hour where it was let go.
            let m = h0 * 60 + Int((at.y / hpx * 60 / 15).rounded(.down)) * 15
            return session.plan(items, on: d, minute: max(0, min(24 * 60 - 15, m)))
        } over: { target = $0 ? d : (target == d ? nil : target) })
    }

}

extension CalendarReader {
    /// Spans and all-day events across a range, from events already read.
    static func spanBars(_ events: [CalendarEvent], from start: LocalDay, through end: LocalDay) -> [CalSpan] {
        events.filter { $0.extraDays > 0 || $0.isAllDay }.map { e in
            CalSpan(id: e.id, title: e.title, from: e.day, to: e.day.adding(days: e.extraDays), event: e)
        }.filter { $0.to >= start && $0.from <= end }
    }
}

/// A Mira item that can be dragged onto the week (iPad and Mac only; device events stay put).
struct CalDraggable: ViewModifier {
    let line: CalLine
    let on: Bool
    func body(content: Content) -> some View {
        if on, case .item(let i)? = line.thing {
            content.draggable(CalDrag.payload(i.entry, day: i.day))
        } else {
            content
        }
    }
}

/// A day or an hour that takes a drop, lit while something is over it.
struct CalDrop: ViewModifier {
    let on: Bool
    let lit: Bool
    let action: ([String], CGPoint) -> Bool
    let over: (Bool) -> Void
    func body(content: Content) -> some View {
        if on {
            content
                .overlay { if lit { Rectangle().fill(MiraTheme.accent.opacity(0.08)).allowsHitTesting(false) } }
                .dropDestination(for: String.self) { items, at in action(items, at) } isTargeted: { over($0) }
        } else {
            content
        }
    }
}

/// A line's glyph on the week: a task's box is a button that ticks it, timed or not (build 14,
/// 5.76: untimed tasks had no box, timed ones had one that did nothing); the rest are marks.
struct WeekTaskBox: View {
    let line: CalLine
    var size: CGFloat = 8
    let tick: () -> Void
    static func ticks(_ line: CalLine) -> Bool { line.glyph == .task || line.glyph == .loop }
    /// A Mira task: a device calendar's line has nothing to tick.
    private var tickable: Bool {
        guard Self.ticks(line), case .item? = line.thing else { return false }
        return true
    }
    var body: some View {
        if tickable {
            Button(action: tick) {
                TaskSquare(done: line.done, size: size + 4).contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(PressScale())
            .accessibilityLabel(line.done ? "Mark \(line.title) not done" : "Mark \(line.title) done")
        } else {
            LineGlyph(glyph: line.glyph, done: line.done, size: size).accessibilityHidden(true)
        }
    }
}

/// A block on the week grid: a bracket that fills as the block passes, the title with its glyph,
/// and the times when there's room. Under half an hour it is a slim line, still tappable.
struct WeekBlock: View {
    let line: CalLine
    let width: CGFloat
    let height: CGFloat
    let fill: Double
    let isNow: Bool
    /// Things at the same time with no room beside it: "+2".
    var more = 0
    let showTime: Bool
    /// Ticks the task: its box is a button, as on the untimed row (build 14, 5.76).
    let tick: () -> Void
    @ScaledMetric(relativeTo: .body) private var titleSize: CGFloat = 13

    /// How the block lays out: the title's lines, whether the time shows, and where the kind's
    /// glyph goes. The glyph sits beside a title of one line; a title that needs more lines takes
    /// the block's whole width and the glyph moves to the line under it, so a title is never
    /// squeezed three lines tall beside it (real-data crawl, Dec 21: a 67 pt title in Week).
    struct Plan: Equatable { var lines: Int; var time: Bool; var glyph: Glyph; enum Glyph { case none, beside, under } }

    static func plan(title: String, hasGlyph: Bool, width: CGFloat, height: CGFloat, serif size: CGFloat, showTime: Bool) -> Plan {
        let full = width - 15
        guard hasGlyph else {
            let f = WordWidth.blockLines(title: title, width: full, height: height, serif: size, wantsTime: showTime)
            return Plan(lines: f.lines, time: f.time, glyph: .none)
        }
        // Beside only when the whole width would still give the title one line: a long word that
        // doesn't fit beside the glyph must not cut the title to one line.
        // Beside also needs every word to fit next to the glyph: a word too long for the column
        // reads as one line from blockLines, which must not put the glyph beside a cut title.
        let beside = WordWidth.blockLines(title: title, width: full - 16, height: height, serif: size, wantsTime: showTime)
        if beside.lines == 1, WordWidth.fits(title, in: full - 16, serif: size),
           WordWidth.blockLines(title: title, width: full - 16, height: 10_000, serif: size, wantsTime: false).lines == 1 {
            return Plan(lines: 1, time: beside.time, glyph: .beside)
        }
        // The line under the title carries the glyph and the time together.
        let under = WordWidth.blockLines(title: title, width: full, height: height, serif: size, wantsTime: true)
        return Plan(lines: under.lines, time: under.time && showTime, glyph: under.time ? .under : .none)
    }

    private var serifSize: CGFloat { height < 22 ? titleSize * 11.5 / 13 : titleSize }
    private var layoutPlan: Plan {
        Self.plan(title: line.title.emojiSpaced, hasGlyph: line.glyph != .event && width >= 56, width: width, height: height,
                  serif: serifSize, showTime: showTime)
    }

    var body: some View {
        let fit = layoutPlan
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .top, spacing: 4) {
                // One glyph per kind everywhere: the Day's LineGlyph (designer 10).
                if fit.glyph == .beside { WeekTaskBox(line: line, size: 8, tick: tick) }
                Text(line.title.emojiSpaced).font(MiraTheme.Fonts.serif(height < 22 ? 11.5 : 13)).foregroundStyle(MiraTheme.ink).lineLimit(fit.lines)
                    .fixedSize(horizontal: false, vertical: fit.lines > 1)
                    .strikethrough(line.done, color: MiraTheme.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if more > 0, height < 36 { moreLabel }
            }
            if fit.time || fit.glyph == .under {
                HStack(spacing: 4) {
                    if fit.glyph == .under { WeekTaskBox(line: line, size: 8, tick: tick) }
                    if fit.time, let s = line.start {
                        let start = hourLabel(s, period: false)
                        // The whole time, else just the start, else none: never "9:3…".
                        ViewThatFits(in: .horizontal) {
                            Text(start + (line.duration >= 60 ? "–" + hourLabel(line.end, period: false) : ""))
                            Text(start)
                            Color.clear.frame(width: MiraTheme.Metrics.hairline, height: MiraTheme.Metrics.hairline)
                        }
                        .font(MiraTheme.Fonts.inter(10.5).weight(.medium)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                    }
                }
            }
            if more > 0, height >= 36 { moreLabel }
        }
        .padding(.leading, 10).padding(.trailing, 5).padding(.vertical, height < 30 ? 0 : 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: height < 30 ? .leading : .topLeading)
        .background(isNow ? MiraTheme.Today.warmB : MiraTheme.card, in: RoundedRectangle(cornerRadius: height < 22 ? 5 : 7))
        .overlay(alignment: .leading) {
            GeometryReader { g in
                ZStack(alignment: .top) {
                    Rule(MiraTheme.Today.bracket, weight: MiraTheme.Metrics.marginRule, axis: .vertical)
                    Rule(isNow ? MiraTheme.accent : MiraTheme.ink, weight: MiraTheme.Metrics.Calendar.inkLine, axis: .vertical, length: g.size.height * fill)
                        .animation(.easeOut(duration: 1), value: fill)
                }
            }
            .frame(width: MiraTheme.Metrics.boldRule).padding(.vertical, height < 22 ? 2 : 4).padding(.leading, 4)
        }
        .overlay(RoundedRectangle(cornerRadius: height < 22 ? 5 : 7).strokeBorder(isNow ? MiraTheme.accent.opacity(0.6) : MiraTheme.line, lineWidth: isNow ? 1.5 : 1))
        .clipShape(RoundedRectangle(cornerRadius: height < 22 ? 5 : 7))
        .calShadow(0.18, radius: 6, y: 6)
        .contentShape(Rectangle())
    }

    private var moreLabel: some View {
        Text("+\(more)").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).lineLimit(1).fixedSize()
    }
}

/// The day card Week › List and the phone's month share (prototype `dayList`, `phone-mid-_calendar_*`):
/// "THU 17 · today · ✎ wrote", grey bars for multi-day events, events and timed things, three open
/// tasks, moved lines, "+12 more" for the rest in place, and a quiet "20 done".
struct CalDayCard: View {
    let day: LocalDay
    let today: LocalDay
    let lines: [CalLine]
    let spans: [CalSpan]
    let open: (CalendarThing) -> Void
    let openDay: (LocalDay) -> Void
    /// Read once for the whole week by WeekList; nil asks for this day alone.
    var wrote: Bool? = nil
    var moved: [DayItem]? = nil
    @Environment(MiraSession.self) private var session
    @State private var expanded = false

    var body: some View {
        let d = day
        let card = DaySummary(lines.filter { $0.glyph != .routine }).card(tasks: expanded ? nil : DaySummary<CalLine>.cardTasks)
        let bands = lines.filter(\.isBand)
        let page: Bool = wrote ?? (session.queries.page(on: d) != nil)
        // Moved on from this day ("↺ call the bank · moved to Anytime"), as the prototype shows (designer 5).
        let moved = movedLines()
        VStack(alignment: .leading, spacing: 0) {
            Button { openDay(d) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(String(d.weekdayName.prefix(3)).uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.4).foregroundStyle(MiraTheme.sub)
                        .lineLimit(1).fixedSize()
                    Text("\(d.day)").font(MiraTheme.Fonts.serif(26)).foregroundStyle(d < today ? MiraTheme.pencil : MiraTheme.ink)
                        .lineLimit(1).fixedSize()
                    if d == today { Chip("today", kind: .due).fixedSize() }
                    Spacer(minLength: 0)
                    if page {
                        HStack(spacing: 3) {
                            LineIcon(.pencil, size: 11)
                            // Only words in here: ViewThatFits around an icon's ForEach stops the iPad.
                            ViewThatFits(in: .horizontal) {
                                Text("wrote").lineLimit(1).fixedSize()
                                Color.clear.frame(width: .zero, height: .zero)
                            }
                        }
                        .font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.faint)
                    }
                }
                .padding(.bottom, 8).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(d.weekday.fullName) \(d.day)\(d == today ? ", today" : "")")
            .edgeRule(.bottom, MiraTheme.margin, weight: MiraTheme.Metrics.markRule)
            .padding(.bottom, 4)
            if !spans.isEmpty {
                FlowRow(spacing: 6) { ForEach(spans) { s in SpanChip(span: s, day: d, open: { open(.event(s.event)) }) } }.padding(.vertical, 4)
            }
            ForEach(bands) { b in
                HStack(spacing: 5) {
                    Text(b.title.emojiSpaced).ownWords()
                    Text("· \(hourLabel(b.start ?? 0, period: false))–\(hourLabel(b.end % (24 * 60), period: false))").lineLimit(1).fixedSize()
                }
                .font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(workInk).padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
            if card.isEmpty && spans.isEmpty && moved.isEmpty && bands.isEmpty {
                Text("open").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil).padding(.vertical, 6)
            }
            ForEach(card.timed + card.tasks) { l in
                AgendaRow(line: l, now: nil, brief: true, toggle: { tick(l) }, open: { if let t = l.thing { open(t) } })
            }
            ForEach(moved, id: \.self) { m in
                Text("↺ \(m)").font(MiraTheme.Fonts.serifItalic(13.5)).foregroundStyle(MiraTheme.faint).quietWords()
                    .frame(minHeight: 26, alignment: .leading)
            }
            DayCardFoot(more: card.more, done: card.done, expanded: $expanded, openDay: { openDay(d) })
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(d < today ? MiraTheme.cardWarm : MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .overlay {
            if d == today { RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius).strokeBorder(MiraTheme.accent.opacity(0.45), lineWidth: 1.5) }
        }
        .calShadow(0.10, radius: 14, y: 8)
        .sensoryFeedback(.success, trigger: card.done) { $1 > $0 }
    }

    /// A ticked task leaves the card for "20 done", so it gets its Undo.
    private func tick(_ l: CalLine) {
        guard case .item(let i)? = l.thing else { return }
        session.tick(i.entry, on: i.day, leaves: true)
    }

    /// Tasks Close out moved on from this day to the next ("↺ call the bank · moved to Fri").
    private func movedLines() -> [String] {
        guard day <= today else { return [] }
        let next = day.adding(days: 1).weekday.short
        let moved = self.moved ?? session.queries.movedOn(from: day)
        // A day that moved many on says how many, not each one.
        if moved.count > 2 { return ["\(moved.count) moved to \(next)"] }
        return moved.map { "\($0.title) · moved to \(next)" }
    }
}

/// A card per day (prototype `dayList`).
struct WeekList: View {
    let days: [LocalDay]
    let today: LocalDay
    let layout: CalLayout
    let reader: CalendarReader
    let byDay: [LocalDay: [CalLine]]
    let events: [CalendarEvent]
    let open: (CalendarThing) -> Void
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        // Read once for the seven cards, not once per card (UX review W1).
        // A week still to come has nothing moved on yet (and no range to read).
        let moved = days[0] <= today ? session.queries.movedOn(in: days[0]...min(days[days.count - 1], today)) : [:]
        let wrote = Set(days.filter { session.queries.page(on: $0) != nil })
        let columns = layout == .phone ? [GridItem(.flexible(), alignment: .top)]
            : layout == .padP ? Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 2)
            : [GridItem(.adaptive(minimum: 240), spacing: 14, alignment: .top)]
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(days, id: \.self) { d in
                // Multi-day events show as grey bars on every day they cover (designer 5).
                CalDayCard(day: d, today: today, lines: byDay[d] ?? [], spans: reader.spans(from: d, through: d, events: events),
                           open: open, openDay: openDay, wrote: wrote.contains(d), moved: d <= today ? (moved[d] ?? []) : [])
            }
        }
    }
}

/// Two notebook pages for the week, in her hand (prototype `weekSpread`).
struct WeekSpread: View {
    let days: [LocalDay]
    let today: LocalDay
    /// iPhone: one page under the other; side by side each line had room for three words.
    var stacked = false
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace

    var body: some View {
        let fold = [MiraTheme.ink.opacity(0.08), Color.clear, Color.clear, MiraTheme.ink.opacity(0.08)]
        // An unwritten week says so, as Month does, with a way to write (UI review 1, 22).
        let blank = days.allSatisfy { session.queries.page(on: $0) == nil }
        VStack(alignment: .leading, spacing: 10) {
        if blank {
            VStack(alignment: .leading, spacing: 2) {
                Text("Nothing written this week.").font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                Button("Write in the Planner") { openPlace(.notebook) }.buttonStyle(MiraButtonStyle(kind: .link, small: true)).fixedSize()
            }
            .padding(.horizontal, 4)
        }
        Group {
            if stacked {
                VStack(spacing: 0) {
                    page(Array(days.prefix(3)))
                    LinearGradient(colors: fold, startPoint: .top, endPoint: .bottom).frame(height: MiraTheme.Metrics.Calendar.fold)
                    page(Array(days.suffix(4)))
                }
            } else {
                HStack(alignment: .top, spacing: 0) {
                    page(Array(days.prefix(3)))
                    LinearGradient(colors: fold, startPoint: .leading, endPoint: .trailing).frame(width: MiraTheme.Metrics.Calendar.fold)
                    page(Array(days.suffix(4)))
                }
                .frame(minHeight: 520, alignment: .top)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 20))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .calShadow(0.2, radius: 24, y: 18)
        }
    }

    private func page(_ ds: [LocalDay]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(ds, id: \.self) { d in
                let p = session.queries.page(on: d)
                let all = FromYourPage.lines(p, max: 200)
                // Five lines, or four and "+7 more".
                let lines = all.count > 5 ? Array(all.prefix(4)) : all
                VStack(alignment: .leading, spacing: 0) {
                    Button { openDay(d) } label: {
                        Text("\(String(d.weekdayName.prefix(3)).lowercased()) \(d.day)")
                            .font(MiraTheme.Fonts.hand(26)).wholeLetters().foregroundStyle(d == today ? MiraTheme.accentInk : MiraTheme.Today.pageInk)
                            .edgeRule(.bottom, d == today ? MiraTheme.accent : MiraTheme.pencil2, weight: MiraTheme.Metrics.boldRule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open \(d.weekday.fullName) \(d.day)")
                    if lines.isEmpty { Color.clear.frame(height: MiraTheme.Metrics.pageLine) }
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                        HStack(spacing: 4) {
                            Text(l.text).font(MiraTheme.Fonts.hand(23)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk).ownWords()
                            if l.done { LineIcon(.check, size: 12).foregroundStyle(MiraTheme.sub) }
                        }
                        .frame(minHeight: 34)
                    }
                    if all.count > lines.count {
                        MoreButton(count: all.count - lines.count, size: 12, spoken: "\(all.count - lines.count) more lines on \(d.weekday.fullName) \(d.day)") { openDay(d) }
                            .frame(minHeight: 34)
                    }
                }
                .padding(.bottom, 8)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 30).padding(.trailing, 26).padding(.vertical, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Ruled to the foot of the page, however much is written.
        .background {
            GeometryReader { g in
                Path { p in
                    var y: CGFloat = 51.5
                    while y < g.size.height { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: g.size.width, y: y)); y += 34 }
                }
                .stroke(MiraTheme.Today.pageRule, lineWidth: 1)
            }
        }
    }
}

/// Habits this week: a widget per habit with ring, how it's going and the week's pips.
struct WeekHabitsCard: View {
    let days: [LocalDay]
    let today: LocalDay
    let layout: CalLayout
    /// How many show until "+N more"; nil on the iPhone's Habits view, which is all habits.
    var limit: Int? = 6
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    @State private var all = false
    var body: some View {
        let cap = all ? nil : limit
        let habits = session.queries.habits().filter { !$0.isPaused }
        if !habits.isEmpty {
            Card {
                CalCardHead("Habits this week") {
                    AllLink("habits") { session.opening = .habits; openPlace(.vision) }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(cap.map { Array(habits.prefix($0)) } ?? habits) { h in widget(h) }
                }
                if let cap, habits.count > cap { MoreButton(count: habits.count - cap, size: 12, spoken: "\(habits.count - cap) more habits") { all = true } }
            }
        }
    }
    private func widget(_ h: Habit) -> some View {
        let q = session.queries
        let st = q.stats(for: h, today: min(today, days[6]), weekStart: session.weekStart)
        let upTo = days.filter { $0 <= today }
        let due = upTo.filter { h.rhythm.isScheduled(on: $0) }
        let met = due.filter { q.isMet(h, on: $0) }.count
        // Counted against the whole week's goal: "1 of 7 days", not "1 of 1" (UI review 2).
        let dueWeek = days.filter { h.rhythm.isScheduled(on: $0) }.count
        let pct: Double = {
            if case .timesPerWeek(let n) = h.rhythm { return min(1, Double(st.countThisWeek) / Double(max(1, n))) }
            return due.isEmpty ? 0 : Double(met) / Double(due.count)
        }()
        let openIt = { session.openedFrom = Place.calendar.rawValue; session.opening = .habit(h.id); openPlace(.vision) }
        return VStack(alignment: .leading, spacing: 8) {
            // The rhythm once, in sentence case, with how it's going: no caps line (UI review 3).
            // Progress over the week is a bar, never a circle: circles are habits to tick
            // (build 13, spec 2.2; house rule 2). The name opens the habit; each day's circle
            // ticks that day (spec 1.6).
            Button(action: openIt) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(h.title.emojiSpaced).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink).ownWords()
                    Text(HabitPeriod.rhythm(h.rhythm, unit: h.unit) + " · " + HabitPeriod.week(h.rhythm, metDays: met, dueDays: dueWeek, times: st.countThisWeek))
                        .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the habit")
            ProgressLine(pct)
            HabitWeekCircles(habit: h, days: days, marked: today)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(pct >= 1 ? LinearGradient(colors: [MiraTheme.Today.warmB, MiraTheme.card], startPoint: .top, endPoint: .bottom) : LinearGradient(colors: [MiraTheme.card], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(MiraTheme.line))
        .miraHover(.lift, radius: 18)
    }
}

/// Projects in focus with their progress (prototype `focusCard`).
struct FocusCard: View {
    let title: String
    /// iPhone's Projects view says so when nothing is in focus, rather than showing nothing.
    var showsEmpty = false
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    var body: some View {
        let projects = session.queries.projects(status: .active).prefix(4)
        if !projects.isEmpty {
            Card {
                CalCardHead(title) {
                    AllLink("projects") { openPlace(.vision) }
                }
                ForEach(Array(projects)) { p in
                    let prog = session.queries.progress(of: p)
                    Button { session.opening = .project(p.id); openPlace(.vision) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            TitleRow {
                                Text(p.title.emojiSpaced).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink).ownWords()
                            } trailing: {
                                // The one measure, named, the same one the bar shows (5.18).
                                if let words = prog.words {
                                    Text(words).font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                                }
                            }
                            if prog.showsBar {
                                ProgressLine(prog.fraction, fill: MiraTheme.ink, track: MiraTheme.line, weight: MiraTheme.Metrics.Calendar.projectBar)
                            }
                        }
                        .padding(.vertical, 6).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .miraHover(.wash, radius: 8)
                }
            }
        } else if showsEmpty {
            Card {
                CalCardHead(title)
                Text("No projects in focus.").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub)
            }
        }
    }
}

/// Anytime and Inbox, in a frosted tray at the foot of the week (prototype `tray`), or in the
/// page on iPad portrait.
struct WeekTray: View {
    let open: (CalendarThing) -> Void
    var inline = false
    var week: [LocalDay] = []
    @Environment(MiraSession.self) private var session
    @State private var isOpen = false

    var body: some View {
        let anytime = session.queries.anytime()
        let inbox = session.queries.inbox()
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(MiraTheme.Motion.spring) { isOpen.toggle() }
            } label: {
                HStack(spacing: 14) {
                    Text(TrayWords.pill(anytime: anytime.count, inbox: inbox.count)).font(MiraTheme.Fonts.serifItalic(17))
                    Spacer()
                    LineIcon(.chev, size: 15).rotationEffect(.degrees(isOpen ? 0 : 180)).foregroundStyle(MiraTheme.sub)
                }
                .foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 18).padding(.vertical, 12)
                .overlay(alignment: .top) { if !inline { Capsule().fill(MiraTheme.line).frame(width: MiraTheme.Metrics.grabber.width, height: MiraTheme.Metrics.grabber.height).padding(.top, 5) } }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(TrayWords.spoken(anytime: anytime.count, inbox: inbox.count))
            .accessibilityHint(isOpen ? "Hides them" : "Shows them, to move to a day")
            .sensoryFeedback(.selection, trigger: isOpen)
            if isOpen {
                WeekTrayRows(anytime: anytime, inbox: inbox, week: week)
                    .padding(.horizontal, 18).padding(.bottom, 14)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background {
            if inline {
                RoundedRectangle(cornerRadius: 22).fill(MiraTheme.card)
            } else {
                RoundedRectangle(cornerRadius: 22).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 22).fill(MiraTheme.card.opacity(0.9))
            }
        }
        .calShadow(inline ? 0.10 : 0.22, radius: inline ? 14 : 24, y: inline ? 8 : 10)
        .frame(maxWidth: 980)
        .frame(maxWidth: .infinity)
    }
}

/// The tray's chips: tap one for Move to; on iPad and Mac drag it onto the week (UI 13).
struct WeekTrayRows: View {
    let anytime: [Entry]
    let inbox: [Entry]
    /// The week on screen, for one-tap days in Move to (UX review W9).
    var week: [LocalDay] = []
    /// How many rows each list starts with; "Show more" adds that many again. The count in the
    /// header and the rows shown always agree: what isn't shown says so.
    var first = 9
    @Environment(MiraSession.self) private var session
    @Environment(\.miraLayout) private var layout
    @State private var moving: Entry?
    @State private var extra: [String: Int] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            row("Anytime", anytime)
            if !inbox.isEmpty { row("Inbox", inbox) }
        }
        .sheet(item: $moving) { e in
            MoveToSheet(title: e.title, today: session.today, current: e.day,
                        startMinute: e.startMinute, durationMinutes: e.durationMinutes,
                        quickDays: TrayDays.quick(week: week, today: session.today), weekStart: session.weekStart,
                        anytime: e.kind != .event) { target in
                session.perform { c in
                    e.state == .inbox ? Undo.combined("Moved", [c.move(e, to: target), c.file(e)]) : c.move(e, to: target)
                }
            }
        }
    }

    private func row(_ label: String, _ entries: [Entry]) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(label.uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.4).foregroundStyle(MiraTheme.faint).lineLimit(1).fixedSize().frame(minWidth: 70, alignment: .leading).padding(.top, 6)
            if entries.isEmpty {
                Text("Nothing here.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub).padding(.top, 5)
            }
            let shown = Array(entries.prefix(first + (extra[label] ?? 0)))
            FlowRow(spacing: 6) {
                ForEach(shown) { e in
                    let chip = Button { moving = e } label: {
                        HStack(spacing: 6) {
                            Text(e.title.emojiSpaced).font(MiraTheme.Fonts.serif(13.5)).foregroundStyle(MiraTheme.ink).ownWords()
                            Text("Move to").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).lineLimit(1).fixedSize()
                        }
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(MiraTheme.line))
                    }
                    .buttonStyle(PressScale())
                    .miraHover(.lift, radius: 8)
                    .accessibilityLabel("Move \(e.title) to a day")
                    if layout.isPhone { chip } else { chip.draggable(CalDrag.payload(e)) }
                }
                if entries.count > shown.count {
                    Button("+\(entries.count - shown.count) more") {
                        withAnimation(MiraTheme.Motion.ease) { extra[label, default: 0] += max(first, 20) }
                    }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    .accessibilityLabel("Show more, \(entries.count - shown.count) not shown")
                }
            }
        }
    }
}

// MARK: - Month

/// A month (prototype `renderMonth`): Grid (days with what's on them), Due (deadlines), or Spread
/// (the pages written this month); then habits in the month, focus, and this month. On iPhone,
/// Habits and Projects are views of their own.
struct MonthPage: View {
    let month: LocalDay
    let selected: LocalDay
    let today: LocalDay
    let style: CalendarView.MonthStyle
    let layout: CalLayout
    let reader: CalendarReader
    let open: (CalendarThing) -> Void
    let select: (LocalDay) -> Void
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let cells = monthCells()
        let events = reader.events(from: cells.first!, through: cells.last!)
        let phone = layout == .phone
        VStack(alignment: .leading, spacing: 18) {
            switch style {
            case .grid:
                let byDay = reader.lines(from: cells.first!, through: cells.last!, events: events)
                MonthGridCard(month: month, cells: cells, today: today, selected: selected, compact: phone,
                              byDay: byDay, events: events, select: select, openDay: openDay)
                if phone {
                    // The same day card as Week › List under the grid (designer 6).
                    CalDayCard(day: selected, today: today, lines: byDay[selected] ?? [], spans: reader.spans(from: selected, through: selected, events: events),
                               open: open, openDay: openDay)
                }
            case .due:
                DueList(range: month...month.adding(days: LocalDay.daysIn(month: month.month, year: month.year) - 1 + 90), today: today, openDay: openDay)
            case .spread:
                MonthSpread(month: month, today: today, openDay: openDay)
            case .habits:
                MonthHabitsCard(month: month, today: today, limit: nil)
            case .projects:
                FocusCard(title: "Focus this month", showsEmpty: true)
                ThisMonthCard(month: month, today: today)
            }
            if !phone {
                HStack(alignment: .top, spacing: 18) {
                    MonthHabitsCard(month: month, today: today)
                    if layout != .padP {
                        VStack(spacing: 18) { FocusCard(title: "Focus this month"); ThisMonthCard(month: month, today: today) }
                            .frame(maxWidth: 360)
                    }
                }
                if layout == .padP {
                    FocusCard(title: "Focus this month")
                    ThisMonthCard(month: month, today: today)
                }
            }
        }
    }

    private func monthCells() -> [LocalDay] {
        let start = month.startOfWeek(session.weekStart)
        let last = month.adding(days: LocalDay.daysIn(month: month.month, year: month.year) - 1)
        let end = last.startOfWeek(session.weekStart).adding(days: 6)
        return (0...start.days(until: end)).map { start.adding(days: $0) }
    }
}

/// The month grid (prototype `monthGrid`): weekday heads, then a cell per day with its number,
/// multi-day bars, events, deadlines, "+2 more" and a task count; days outside the month fade.
/// On iPhone the picked day is an ink disc, amber when it is today, and spans are labelled bands.
struct MonthGridCard: View {
    let month: LocalDay
    let cells: [LocalDay]
    let today: LocalDay
    let selected: LocalDay
    let compact: Bool
    let byDay: [LocalDay: [CalLine]]
    let events: [CalendarEvent]
    let select: (LocalDay) -> Void
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let spans = CalendarReader.spanBars(events, from: cells.first!, through: cells.last!)
        let due = Dictionary(grouping: session.queries.deadlines(in: cells.first!...cells.last!), by: \.day)
        Card {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Weekday.ordered(from: session.weekStart), id: \.self) { w in
                        Text(compact ? w.initial : w.short.uppercased()).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.2)
                            .foregroundStyle(MiraTheme.faint)
                            .frame(maxWidth: .infinity, alignment: compact ? .center : .leading).padding(.horizontal, 8).padding(.bottom, 8)
                            .accessibilityHidden(true)
                    }
                }
                let rows = cells.count / 7
                ForEach(0..<rows, id: \.self) { r in
                    // A bar keeps its line across the week; two lines at most, the rest are counted.
                    let first = cells[r * 7], last = cells[r * 7 + 6]
                    let bars = spans.filter { $0.from <= last && $0.to >= first }
                    let lanes = BarLanes.pack(bars.map { max($0.from, first)...min($0.to, last) })
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(0..<7, id: \.self) { c in
                            let d = cells[r * 7 + c]
                            cell(d, col: c, bars: Array(zip(bars, lanes)).filter { $0.0.from <= d && $0.0.to >= d }, due: due[d] ?? [])
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        // Fixed cells: past this size their words can't fit (UI 9).
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    @ViewBuilder
    private func cell(_ d: LocalDay, col: Int, bars: [(CalSpan, Int)], due: [Deadline]) -> some View {
        let out = d.month != month.month
        let lines = byDay[d] ?? []
        // Repeating things stay off the grid, Mira's and the calendar's alike (architect 9).
        let evs = lines.filter { $0.glyph == .event && !$0.isBand && $0.start != nil && !$0.repeats }
        let day = DaySummary(lines)
        let tasks = day.toDo + day.done
        let shown = bars.filter { $0.1 < (compact ? 1 : 2) }
        let barRows = (shown.map(\.1).max() ?? -1) + 1
        let fits = MonthCellFill(barRows: barRows, hiddenBars: bars.count - shown.count, due: due.count, events: evs.count)
        let isT = d == today
        let on = compact && d == selected
        Button { compact ? select(d) : openDay(d) } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 0) {
                    Text("\(d.day)").font(MiraTheme.Fonts.serif(compact ? 15 : 20))
                        .fontWeight(isT ? .medium : .regular)
                        .foregroundStyle(on ? (isT ? .white : MiraTheme.paper) : out ? MiraTheme.faint.opacity(0.6) : isT ? MiraTheme.accent : d < today ? MiraTheme.pencil : MiraTheme.ink)
                        // The picked day is an ink disc; amber with white when it is today (designer 6).
                        .frame(minWidth: compact ? 26 : nil, minHeight: compact ? 26 : nil)
                        .background { if on { Circle().fill(isT ? MiraTheme.accent : MiraTheme.ink) } }
                    if !compact { Spacer(minLength: 4) }
                    if isT && !compact {
                        Text("TODAY").font(MiraTheme.Fonts.inter(9).weight(.bold)).tracking(1.2).foregroundStyle(MiraTheme.accent)
                    }
                }
                .padding(.horizontal, compact ? 0 : 8)
                .frame(maxWidth: .infinity, alignment: compact ? .center : .leading)
                if compact {
                    // Spans as labelled bands in their own lane under the number (`.mc-band`), then
                    // dots; the band's words stay its size, so they never spill onto the dots (UI
                    // review 18, 49).
                    if let s = shown.first?.0 {
                        bar(s, d, col: col, size: 9.5, height: 12, radius: 4, inset: 3).dynamicTypeSize(...DynamicTypeSize.large)
                    }
                    HStack(spacing: 2) {
                        ForEach(0..<MonthDots.count(events: evs.count, due: due.count, openTasks: day.toDo), id: \.self) { _ in
                            Dot(MiraTheme.ink, size: MiraTheme.Metrics.pip)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: MiraTheme.Metrics.Calendar.pipRow)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(0..<barRows, id: \.self) { lane in
                            if let s = shown.first(where: { $0.1 == lane })?.0 {
                                bar(s, d, col: col, size: 12.5, height: MiraTheme.Metrics.Calendar.monthBar, radius: 6, inset: 8)
                            } else {
                                Color.clear.frame(height: MiraTheme.Metrics.Calendar.monthBar)
                            }
                        }
                        ForEach(Array(due.prefix(fits.due).enumerated()), id: \.element.id) { i, x in
                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                DueRing(hard: x.kind == .hard)
                                Text(x.title.emojiSpaced).font(MiraTheme.Fonts.serif(12.5)).foregroundStyle(MiraTheme.ink).lineLimit(fits.lines(at: i))
                            }
                            .padding(.horizontal, 8)
                        }
                        ForEach(Array(evs.prefix(fits.events).enumerated()), id: \.element.id) { i, e in
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Dot(MiraTheme.ink, size: MiraTheme.Metrics.pip)
                                Text(e.title.emojiSpaced).font(MiraTheme.Fonts.serif(12.5)).foregroundStyle(MiraTheme.ink).lineLimit(fits.lines(at: fits.due + i))
                            }
                            .padding(.horizontal, 8)
                        }
                        if fits.more > 0 {
                            Text("+\(fits.more) more").font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.accent)
                                .lineLimit(1).fixedSize().padding(.horizontal, 8)
                        }
                    }
                    .opacity(out ? 0.45 : 1)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 6).padding(.bottom, compact ? 2 : 22)
            .frame(maxWidth: .infinity, minHeight: compact ? 50 : 112, maxHeight: .infinity, alignment: .topLeading)
            .overlay(alignment: .bottomLeading) {
                if !compact && !out && tasks > 0 {
                    Group {
                        if (d < today && day.done > 0) || day.toDo == 0 {
                            Text("\(day.done) done").font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                        } else {
                            Text("\(day.toDo) to do").font(MiraTheme.Fonts.inter(10).weight(.semibold)).foregroundStyle(MiraTheme.faint)
                        }
                    }
                    .lineLimit(1).fixedSize()
                    .padding(.leading, 8).padding(.bottom, 4)
                }
            }
            // No wash behind today: the amber number marks it (designer 8).
            .edgeRule(.top, MiraTheme.rule)
            .edgeRule(.leading, MiraTheme.rule, when: col > 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .miraHover(.wash, radius: 4)
        // Said the way the cell draws it (UI 8).
        .accessibilityLabel(Self.cellLabel(d, today: today, events: evs.map(\.title), toDo: day.toDo, done: day.done,
                                            due: due.map(\.title), spans: bars.map(\.0.title)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// One day's piece of a bar. The title is written once, on the first day of the week it is
    /// on, across the days it covers and never past its end.
    private func bar(_ s: CalSpan, _ d: LocalDay, col: Int, size: CGFloat, height: CGFloat, radius: CGFloat, inset: CGFloat) -> some View {
        let a = s.from == d || col == 0, b = s.to == d || col == 6
        let days = CGFloat(min(d.days(until: s.to), 6 - col) + 1)
        return UnevenRoundedRectangle(topLeadingRadius: a ? radius : 0, bottomLeadingRadius: a ? radius : 0,
                                      bottomTrailingRadius: b ? radius : 0, topTrailingRadius: b ? radius : 0)
            .fill(multiFill)
            .frame(height: height)
            .overlay {
                if a {
                    GeometryReader { g in
                        Text(s.title.emojiSpaced).font(MiraTheme.Fonts.serif(size)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            .frame(width: max(0, g.size.width * days - inset * 2), height: height, alignment: .leading)
                            .offset(x: inset)
                    }
                }
            }
            .padding(.leading, a && !compact ? 4 : 0).padding(.trailing, b && !compact ? 4 : 0)
    }

    /// The day as VoiceOver reads it, with every event's whole title: a month cell cuts them
    /// short and shows only some (real-data crawl, Dec 21). Tapping the day shows them all.
    static func cellLabel(_ d: LocalDay, today: LocalDay, events: [String], toDo: Int, done: Int, due: [String], spans: [String]) -> String {
        var parts = [d.longLabel + (d == today ? ", today" : "")]
        if !events.isEmpty { parts.append("\(events.count) event\(events.count == 1 ? "" : "s"): " + events.joined(separator: "; ")) }
        if toDo > 0 { parts.append("\(toDo) to do") }
        if done > 0 { parts.append("\(done) done") }
        parts += due.map { "\($0) due" }
        parts += spans
        return parts.joined(separator: ", ")
    }
}

/// The pages written this month, as small notebook thumbnails (prototype `monthSpread`).
struct MonthSpread: View {
    let month: LocalDay
    let today: LocalDay
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    var body: some View {
        let last = month.adding(days: LocalDay.daysIn(month: month.month, year: month.year) - 1)
        let pages = session.queries.pages().filter { p in LocalDay(iso: p.dayISO).map { $0 >= month && $0 <= last } ?? false }
            .sorted { $0.dayISO < $1.dayISO }
        Card(warm: true) {
            Text(Labels.monthName(month.month).lowercased()).font(MiraTheme.Fonts.hand(40)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                .edgeRule(.bottom, MiraTheme.accent, weight: MiraTheme.Metrics.boldRule)
            if pages.isEmpty {
                // The same empty words and way to write as the week's spread (UI review R7).
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nothing written this month.").font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                    Button("Write in the Planner") { openPlace(.notebook) }.buttonStyle(MiraButtonStyle(kind: .link, small: true)).fixedSize()
                }
                .padding(.vertical, 8)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 14)], spacing: 14) {
                ForEach(pages) { p in
                    let d = LocalDay(iso: p.dayISO) ?? today
                    Button { openDay(d) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(String(d.weekdayName.prefix(3)).lowercased()) \(d.day)").font(MiraTheme.Fonts.hand(21)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk)
                            ForEach(Array(FromYourPage.lines(p, max: 4).enumerated()), id: \.offset) { _, l in
                                Text(l.text).font(MiraTheme.Fonts.hand(15)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk.opacity(0.8)).ownWords()
                            }
                            Spacer(minLength: 0)
                            Text("\(p.shownLines.count) line\(p.shownLines.count == 1 ? "" : "s")").lineLimit(1).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.faint)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .aspectRatio(3 / 4, contentMode: .fit)
                        .background(MiraTheme.card, in: UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 6, bottomTrailingRadius: 12, topTrailingRadius: 12))
                        .overlay(UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 6, bottomTrailingRadius: 12, topTrailingRadius: 12).strokeBorder(MiraTheme.line))
                        .calShadow(0.15, radius: 10, y: 8)
                    }
                    .buttonStyle(PressScale())
                    .miraHover(.lift, radius: 12)
                    .accessibilityLabel("\(d.longLabel), \(p.shownLines.count) lines written")
                }
            }
        }
    }
}

/// Habits across the month: ring, how many days, and a strip of 31 days.
struct MonthHabitsCard: View {
    let month: LocalDay
    let today: LocalDay
    /// How many show until "+N more"; nil on the iPhone's Habits view.
    var limit: Int? = 6
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    @State private var all = false
    var body: some View {
        let cap = all ? nil : limit
        let q = session.queries
        let habits = q.habits().filter { !$0.isPaused }
        let n = LocalDay.daysIn(month: month.month, year: month.year)
        let days = (0..<n).map { month.adding(days: $0) }
        if !habits.isEmpty {
            Card {
                CalCardHead("Habits in \(Labels.monthName(month.month))") {
                    AllLink("habits") { session.opening = .habits; openPlace(.vision) }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(cap.map { Array(habits.prefix($0)) } ?? habits) { h in tile(h, days: days) }
                }
                if let cap, habits.count > cap { MoreButton(count: habits.count - cap, size: 12, spoken: "\(habits.count - cap) more habits") { all = true } }
            }
        }
    }

    /// One habit's month: met by goal on the days it was due, or weeks for a weekly habit.
    @ViewBuilder
    private func tile(_ h: Habit, days: [LocalDay]) -> some View {
        let q = session.queries
        // Met by goal, on the days it was due (architect 5).
        let due = days.filter { $0 <= today && h.rhythm.isScheduled(on: $0) }
        let met = due.filter { q.isMet(h, on: $0) }.count
        // A weekly habit counts weeks, with a strip of weeks (UI review 14).
        let weekly: Int? = { if case .timesPerWeek(let n) = h.rhythm { return n } else { return nil } }()
        let weeks = weekly == nil ? [] : HabitPeriod.weeks(in: month, today: today, weekStart: session.weekStart)
        let weekMet = weeks.filter { w in (0..<7).filter { q.isMet(h, on: w.adding(days: $0)) }.count >= (weekly ?? 1) }
        // The tile opens the habit (spec 2.2); its progress is the row of days, not a ring, and
        // no thin bar over it saying the same again (build 14, 5.77).
        Button { session.openedFrom = Place.calendar.rawValue; session.opening = .habit(h.id); openPlace(.vision) } label: {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(h.title.emojiSpaced).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink).ownWords()
                Text(HabitPeriod.rhythm(h.rhythm, unit: h.unit) + " · "
                     + (weekly != nil ? HabitPeriod.monthOfWeeks(met: weekMet.count, weeks: weeks.count) : "\(met) of \(due.count) days"))
                    .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
            }
            if weekly != nil {
                HStack(spacing: 4) {
                    ForEach(weeks, id: \.self) { w in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(weekMet.contains(w) ? MiraTheme.ink : MiraTheme.line)
                            .frame(height: MiraTheme.Metrics.weekBlock)
                    }
                }
                .accessibilityHidden(true)
            } else {
            HStack(spacing: 2) {
                ForEach(days, id: \.self) { d in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(q.isMet(h, on: d) ? MiraTheme.ink : d > today ? Color.clear : MiraTheme.line)
                        .overlay { if d == today { RoundedRectangle(cornerRadius: 2).strokeBorder(MiraTheme.accent, lineWidth: 1.2) } else if d > today { RoundedRectangle(cornerRadius: 2).strokeBorder(MiraTheme.line) } }
                        .frame(height: MiraTheme.Metrics.weekBlock)
                }
            }
            .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(MiraTheme.line))
        .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .miraHover(.lift, radius: 18)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the habit")
    }
}

/// This month at a glance: tasks done, pages written, deadlines ahead.
struct ThisMonthCard: View {
    let month: LocalDay
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    var body: some View {
        let last = month.adding(days: LocalDay.daysIn(month: month.month, year: month.year) - 1)
        let items = session.queries.items(in: month...last).values.flatMap { $0 }.filter { $0.kind == .task }
        let done = items.filter(\.isDone).count
        let pages = session.queries.pages().filter { p in LocalDay(iso: p.dayISO).map { $0 >= month && $0 <= last } ?? false }.count
        // Counted as Due counts "this month": from today to the month's end (UI review 19).
        let due = today <= last ? DueWords.counts(session.queries.deadlines(in: max(month, today)...last).map(\.day), today: today, monthEnd: last).thisMonth : 0
        let stats = [("\(done)", "done", done), ("\(items.count - done)", "open", items.count - done),
                     ("\(pages)", pages == 1 ? "page" : "pages", pages), ("\(due)", "due this month", due)].filter { $0.2 > 0 }
        Card {
            CalCardHead("This month")
            // Zeros say nothing: only what there is shows (UI review 19).
            if stats.isEmpty {
                Text("Nothing yet this month.").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub)
            }
            HStack(spacing: 0) {
                ForEach(stats, id: \.1) { stat($0.0, $0.1) }
            }
        }
    }
    private func stat(_ n: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(n).font(MiraTheme.Fonts.number).foregroundStyle(MiraTheme.ink)
            Text(l).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Project deadlines and milestones, soonest first, soft or hard labelled (prototype `dueList`).
/// A row opens its day (UI 11).
struct DueList: View {
    let range: ClosedRange<LocalDay>
    let today: LocalDay
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace

    var body: some View {
        let due = session.queries.deadlines(in: range)
        let monthEnd = range.lowerBound.adding(days: LocalDay.daysIn(month: range.lowerBound.month, year: range.lowerBound.year) - 1)
        let counts = DueWords.counts(due.map(\.day), today: today, monthEnd: monthEnd)
        // Overdue first, under its own word, so a past date never reads as one to come (UI review 15).
        let overdue = due.filter { $0.day < today }
        let ahead = due.filter { $0.day >= today }
        Card {
            CalCardHead("Due", meta: DueWords.header(counts))
            if due.isEmpty {
                Text("No deadlines ahead.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            if !overdue.isEmpty {
                Kicker("Overdue").padding(.top, 4)
                ForEach(Array(overdue.enumerated()), id: \.element.id) { i, d in row(d, i: i, late: true) }
            }
            if !ahead.isEmpty {
                if !overdue.isEmpty { Kicker("Ahead").padding(.top, 10) }
                ForEach(Array(ahead.enumerated()), id: \.element.id) { i, d in row(d, i: i + overdue.count, late: false) }
            }
        }
    }

    /// The date, then the title with when under it: the title keeps the row's width at every
    /// text size (UI review 50). "hard" is said where it is; soft is the dashed ring, not a word
    /// on every row (UI review 16).
    private func row(_ d: Deadline, i: Int, late: Bool) -> some View {
        // A deadline opens its project, not the day (2.3).
        Button { session.opening = .project(d.project.id); openPlace(.vision) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                // The date as Year › Ahead draws one: the day large, the weekday under it; the month
                // joins the weekday, as this list runs past the month (UI review 17).
                VStack(spacing: 0) {
                    Text("\(d.day.day)").font(MiraTheme.Fonts.serif(22)).foregroundStyle(late ? MiraTheme.accentInk : MiraTheme.ink)
                    Text("\(d.day.weekday.short.uppercased()) · \(Labels.shortMonthName(d.day.month).uppercased())")
                        .font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1).foregroundStyle(MiraTheme.faint)
                        .lineLimit(1).fixedSize()
                }
                .frame(minWidth: 64)
                DueRing(hard: d.kind == .hard, size: MiraTheme.Metrics.largeDot)
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.title.emojiSpaced).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                    if d.milestone != nil {
                        Text(d.project.title).font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(MiraTheme.sub)
                    }
                    Text([d.kind == .hard ? "hard" : nil, relativeWords(d.day, today: today)].compactMap { $0 }.joined(separator: " · "))
                        .font(MiraTheme.Fonts.inter(12)).foregroundStyle(late ? MiraTheme.accentInk : MiraTheme.sub)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .miraHover(.wash, radius: 6)
        .accessibilityLabel("\(d.title), \(late ? "overdue, " : "")deadline, \(DeadlineWords.spokenKind(hard: d.kind == .hard)), \(Labels.day(d.day, today: today))")
        .accessibilityHint("Opens \(d.project.title)")
        .edgeRule(.bottom, MiraTheme.rule)
        .miraEntrance(delay: 0.04 * Double(min(i, 12)))
    }
}

// MARK: - Year

/// A year: Glance (twelve months, marked), Lists (the master lists), or Ahead (what's coming).
struct YearPage: View {
    let year: Int
    let today: LocalDay
    let style: CalendarView.YearStyle
    let layout: CalLayout
    let reader: CalendarReader
    let openMonth: (LocalDay) -> Void
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    /// Bumped when the year's events arrive from the background read (architect 4).
    @State private var loaded = 0

    var body: some View {
        let first = LocalDay(year: year, month: 1, day: 1)!
        let last = LocalDay(year: year, month: 12, day: 31)!
        switch style {
        case .glance:
            let _ = loaded
            let marks = yearMarks(first, last, events: reader.loadedEvents(from: first, through: last) ?? [])
            // This year opens at this month, not January (UI review 21).
            ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 14) {
                FlowRow(spacing: 14) {
                    legend("event") { Dot(MiraTheme.ink, size: MiraTheme.Metrics.Calendar.legendPip) }
                    legend(DeadlineWords.softWords.lowercased()) { Ring(MiraTheme.sub, dash: [2, 2], size: MiraTheme.Metrics.Calendar.legendRing) }
                    legend(DeadlineWords.hardWords.lowercased()) { Ring(MiraTheme.ink, lineWidth: 1.8, size: MiraTheme.Metrics.Calendar.legendRing) }
                    legend("multi-day") { Capsule().fill(multiFill).frame(width: MiraTheme.Metrics.Calendar.legendSpan.width, height: MiraTheme.Metrics.Calendar.legendSpan.height) }
                }
                .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                .accessibilityHidden(true)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: layout == .phone ? 2 : layout == .padP ? 3 : 4), spacing: 16) {
                    ForEach(1...12, id: \.self) { m in
                        YearMonth(month: LocalDay(year: year, month: m, day: 1)!, today: today, weekStart: session.weekStart,
                                  marks: marks, compact: layout == .phone, openMonth: openMonth, openDay: openDay)
                            .miraEntrance(delay: 0.03 * Double(m))
                            .id("year-month-\(m)")
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            .onAppear {
                guard year == today.year, today.month > 1 else { return }
                Task { @MainActor in proxy.scrollTo("year-month-\(today.month)", anchor: .top) }
            }
            }
            .task(id: year) {
                await reader.load(from: first, through: last)
                loaded += 1
            }
        case .ahead:
            AheadTimeline(today: today, layout: layout, reader: reader, openDay: openDay)
        }
    }

    private func legend(_ s: String, @ViewBuilder _ mark: () -> some View) -> some View {
        HStack(spacing: 6) { mark(); Text(s) }
    }

    /// Deadlines, Mira's own dated events and the calendars' events (architect 9), read once
    /// for the year. Repeating events stay off, as on the month grid.
    private func yearMarks(_ first: LocalDay, _ last: LocalDay, events: [CalendarEvent]) -> [LocalDay: Set<String>] {
        var m: [LocalDay: Set<String>] = [:]
        for d in session.queries.deadlines(in: first...last) { m[d.day, default: []].insert(d.kind == .hard ? "hard" : "soft") }
        for e in events where !e.repeats {
            if e.extraDays > 0 {
                for i in 0...e.extraDays { m[e.day.adding(days: i), default: []].insert("span") }
            } else {
                m[e.day, default: []].insert("ev")
            }
        }
        for (day, items) in session.queries.items(in: first...last) where items.contains(where: { $0.kind == .event && !$0.isOccurrence }) {
            m[day, default: []].insert("ev")
        }
        return m
    }
}

/// One month on the year glance (prototype `ym`): the current month is outlined in amber and today
/// is a filled amber disc.
struct YearMonth: View {
    let month: LocalDay
    let today: LocalDay
    let weekStart: Weekday
    let marks: [LocalDay: Set<String>]
    let compact: Bool
    let openMonth: (LocalDay) -> Void
    let openDay: (LocalDay) -> Void

    var body: some View {
        let lead = (month.weekday.rawValue - weekStart.rawValue + 7) % 7
        let n = LocalDay.daysIn(month: month.month, year: month.year)
        let cells: [LocalDay?] = Array(repeating: nil, count: lead) + (0..<n).map { month.adding(days: $0) }
        let cur = month.month == today.month && month.year == today.year
        VStack(alignment: .leading, spacing: 6) {
            Button { openMonth(month) } label: {
                Text(compact ? Labels.shortMonthName(month.month) : Labels.monthName(month.month))
                    .font(MiraTheme.Fonts.serifItalic(compact ? 17 : 20)).foregroundStyle(MiraTheme.ink)
                    .padding(.horizontal, 4).frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .miraHover(.wash, radius: 6)
            .accessibilityLabel("Open \(Labels.monthName(month.month))")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                if !compact {
                    ForEach(Weekday.ordered(from: weekStart), id: \.self) { w in
                        Text(w.initial).font(MiraTheme.Fonts.inter(9).weight(.semibold)).foregroundStyle(MiraTheme.faint).padding(.bottom, 3)
                            .accessibilityHidden(true)
                    }
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, d in
                    if let d { day(d) } else { Color.clear.frame(height: compact ? 19 : 24) }
                }
            }
        }
        .padding(12)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay { if cur { RoundedRectangle(cornerRadius: 18).strokeBorder(MiraTheme.accent.opacity(0.45), lineWidth: 1.5) } }
        .shadow(color: cur ? MiraTheme.accent.opacity(0.25) : MiraTheme.shadow.opacity(0.08), radius: 12, y: 8)
    }

    private func day(_ d: LocalDay) -> some View {
        let k = marks[d] ?? []
        let isT = d == today
        let span = k.contains("span")
        let a = span && (!(marks[d.adding(days: -1)] ?? []).contains("span") || d.weekday == weekStart)
        let b = span && (!(marks[d.adding(days: 1)] ?? []).contains("span") || d.adding(days: 1).weekday == weekStart)
        let h: CGFloat = compact ? 19 : 24
        return Button { openDay(d) } label: {
            Text("\(d.day)")
                .font(MiraTheme.Fonts.inter(compact ? 9.5 : 12).weight(isT ? .bold : .regular)).monospacedDigit()
                .foregroundStyle(isT ? .white : d < today ? MiraTheme.pencil : MiraTheme.ink)
                .frame(maxWidth: .infinity, minHeight: h, maxHeight: h)
                .background {
                    ZStack {
                        if span {
                            UnevenRoundedRectangle(topLeadingRadius: a ? 10 : 0, bottomLeadingRadius: a ? 10 : 0, bottomTrailingRadius: b ? 10 : 0, topTrailingRadius: b ? 10 : 0)
                                .fill(multiFill)
                        }
                        if isT { Circle().fill(MiraTheme.accent).frame(width: h - 2, height: h - 2).shadow(color: MiraTheme.accent.opacity(0.5), radius: 6) }
                        else if k.contains("hard") { Circle().strokeBorder(MiraTheme.ink, lineWidth: 1.8).frame(width: h - 3, height: h - 3) }
                        else if k.contains("soft") { Circle().strokeBorder(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.4, dash: [2, 2])).frame(width: h - 3, height: h - 3) }
                    }
                }
                .overlay(alignment: .bottom) {
                    if k.contains("ev") && !isT { Circle().fill(MiraTheme.ink).frame(width: compact ? 3 : 4, height: compact ? 3 : 4).offset(y: -1) }
                }
        }
        .buttonStyle(.plain)
        // What is marked, said aloud (UI 8): "December 17, today, deadline, must be done by then, event".
        .accessibilityLabel(label(d, k))
    }

    private func label(_ d: LocalDay, _ k: Set<String>) -> String {
        var parts: [String] = [Labels.monthName(d.month) + " \(d.day)"]
        if d == today { parts.append("today") }
        if k.contains("hard") { parts.append("deadline, " + DeadlineWords.spokenKind(hard: true)) }
        if k.contains("soft") { parts.append("deadline, " + DeadlineWords.spokenKind(hard: false)) }
        if k.contains("ev") { parts.append("event") }
        if k.contains("span") { parts.append("multi-day") }
        return parts.joined(separator: ", ")
    }
}

/// A short title in a narrow chip: two lines when each word fits the width, so a name isn't cut
/// to five letters; one line with "…" when a word is wider than the chip, so words never break
/// (UX review P11).
struct WholeWordsTitle: View {
    let title: String
    let size: CGFloat
    @State private var width: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var scaled: CGFloat = 12.5

    var body: some View {
        // Measured at the size it's drawn: three lines at the largest sizes (UI review 48).
        let drawn = scaled * size / 12.5
        // Every chip the same lines; a word longer than the chip ends in "…" on its own line rather
        // than holding the whole title to one (UI final recheck 5).
        Text(WordWidth.clipWords(title, in: width, serif: drawn)).font(MiraTheme.Fonts.serif(size)).foregroundStyle(MiraTheme.ink)
            .lineLimit(typeSize >= .xxLarge ? 3 : 2)
            .accessibilityLabel(title)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

/// Opens a project's page in Vision, from wherever its deadline shows (2.3).
@MainActor
func openProject(_ id: UUID, session: MiraSession, openPlace: (Place) -> Void) {
    session.opening = .project(id)
    openPlace(.vision)
}
