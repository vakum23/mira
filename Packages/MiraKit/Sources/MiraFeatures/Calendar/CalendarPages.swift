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
    let add: () -> Void
    let openDay: (LocalDay) -> Void
    let showJournal: () -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let events = reader.events(from: day, through: day)
        let lines = reader.lines(on: day, events: events)
        let spans = reader.spans(from: day, through: day, events: events)
        let main = DayMainCard(day: day, today: today, style: style, layout: layout, lines: lines, spans: spans, open: open, add: add)
        switch layout {
        case .phone:
            VStack(spacing: 14) {
                switch style {
                case .todo: sideFirst(lines)
                case .habits: CalHabitsCard(day: day, today: today)
                default:
                    main
                    // Today has no Habits view on iPhone, so its habits sit under the day.
                    if day == today { CalHabitsCard(day: day, today: today) }
                }
            }
        case .padP, .padL:
            HStack(alignment: .top, spacing: layout == .padP ? 16 : 18) {
                main.frame(maxWidth: layout == .padL ? 500 : .infinity)
                VStack(spacing: 16) { side(lines) }
                    .frame(width: layout == .padP ? 300 : nil)
                    .frame(maxWidth: .infinity)
            }
        case .mac:
            HStack(alignment: .top, spacing: 22) {
                main.frame(maxWidth: 540)
                VStack(spacing: 16) {
                    if day == today { CalHabitsCard(day: day, today: today) } else { sideFirst(lines) }
                }
                .frame(maxWidth: .infinity)
                VStack(spacing: 16) {
                    if day == today { TodayLinks(today: today, openDay: openDay) } else { CalHabitsCard(day: day, today: today) }
                    WrittenCard(day: day, showJournal: showJournal)
                }
                .frame(maxWidth: 380)
            }
        }
    }

    @ViewBuilder
    private func side(_ lines: [CalLine]) -> some View {
        if day == today { TodayLinks(today: today, openDay: openDay) }
        sideFirst(lines)
        CalHabitsCard(day: day, today: today)
        WrittenCard(day: day, showJournal: showJournal)
        if day > today { FreeTimeCard(day: day, lines: lines) }
    }

    @ViewBuilder
    private func sideFirst(_ lines: [CalLine]) -> some View {
        if day < today { PlannedDoneCard(day: day, lines: lines) }
        else if day > today { DueOnDayCard(day: day, lines: lines, open: open) }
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
    let open: (CalendarThing) -> Void
    let add: () -> Void
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var sky: SkyReading?

    var body: some View {
        if style == .journal {
            JournalPage(day: day)
        } else {
            // The same count as Today's header: timed events, not bands or all-day bars (architect 1).
            let nE = lines.filter { $0.glyph == .event && $0.start != nil && !$0.isBand }.count
            let nT = lines.filter { $0.glyph == .task }.count
            Card {
                CalCardHead(style == .blocks ? "Schedule" : "Agenda",
                            meta: [nE > 0 ? "\(nE) event\(nE == 1 ? "" : "s")" : nil, nT > 0 ? "\(nT) task\(nT == 1 ? "" : "s")" : nil]
                                .compactMap { $0 }.joined(separator: " · ")) {
                    Button(action: add) { LineIcon(.plus, size: 15).foregroundStyle(MiraTheme.accent).frame(width: 28, height: 28) }
                        .buttonStyle(PressScale()).accessibilityLabel("Add to this day")
                }
                DayStrip(day: day, spans: spans)
                if style == .blocks { blocks } else { agenda }
            }
            // Sunset in the margin, as on Today (designer 1).
            .task(id: day) { if style == .blocks && day == today { sky = await connections?.sky?.reading() } }
        }
    }

    private var nowMinute: Int? { day == today ? session.minuteNow() : nil }

    private var band: (title: String, from: Int, to: Int)? {
        if let b = lines.first(where: { $0.isBand }), let s = b.start { return (b.title, s, s + b.duration) }
        return nil
    }

    /// The empty day, in the same words as Today's Schedule on today (designer 1).
    private var empty: some View {
        PencilNote(day == today ? "Nothing planned. Write it on your page and I’ll put it here." : "Nothing planned.", size: 19)
            .padding(.vertical, 6)
    }

    // MARK: Agenda

    @ViewBuilder
    private var agenda: some View {
        let timed = lines.filter { $0.start != nil && !$0.isBand }
        let untimed = lines.filter { $0.start == nil && $0.glyph != .event }
        VStack(alignment: .leading, spacing: 0) {
            if let band {
                HStack(spacing: 6) {
                    KindGlyph(.event, size: 9)
                    Text("\(band.title.emojiSpaced) · \(hourLabel(band.from, period: false))–\(hourLabel(band.to, period: false))")
                }
                .font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(workInk)
                .padding(.top, 6).padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { DashedRule().stroke(workInk.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(height: 1) }
                .padding(.bottom, 4)
            }
            if !untimed.isEmpty {
                Text("ANY TIME").font(MiraTheme.Fonts.kicker).tracking(1.4).foregroundStyle(MiraTheme.faint).padding(.top, 8)
                ForEach(untimed) { l in
                    AgendaRow(line: l, now: nil, timeLabel: nil, toggle: { toggle(l) }, open: { tap(l) })
                }
            }
            if timed.isEmpty && untimed.isEmpty { empty }
            let now = nowMinute
            let nowIndex = now.map { n in timed.firstIndex { ($0.start ?? 0) > n } ?? timed.count }
            ForEach(Array(timed.enumerated()), id: \.element.id) { i, l in
                if i == nowIndex, let now { NowRow(minute: now) }
                AgendaRow(line: l, now: now ?? (day < today ? 24 * 60 : -1), timeLabel: l.start,
                          toggle: { toggle(l) }, open: { tap(l) })
                    .miraEntrance(delay: 0.05 * Double(i))
            }
            if let now, nowIndex == timed.count { NowRow(minute: now) }
        }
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
        // An empty day keeps its hours, so she can hold one to add an event.
        if entries.isEmpty { empty }
        Group {
            // Things before 7 fold into "Earlier", as on Today (UI 10).
            StationerySchedule(entries: entries, now: nowMinute, day: day, to: lastHour, hourHeight: hourHeight,
                               gutter: layout == .phone ? 44 : 58, marginWidth: margin,
                               compact: layout == .phone, foldBefore: 7, sunset: sky?.sunset, asleep: asleep, notes: notes,
                               toggle: { e in if let l = lines.first(where: { $0.id == e.id }) { toggle(l) } },
                               open: { e in if let l = lines.first(where: { $0.id == e.id }) { tap(l) } })
        }
    }

    private func toggle(_ l: CalLine) {
        guard case .item(let i)? = l.thing else { return }
        session.tick(i.entry, on: i.day)
    }

    /// An item opens its card, an event its details, a routine its steps (UI 2).
    private func tap(_ l: CalLine) {
        if let t = l.thing { open(t) }
    }
}

struct DashedRule: Shape {
    func path(in rect: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: 0, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) } }
}

/// One agenda row: time and end time, a glyph (a box to tick for a task), the title with its
/// italic note, and "done" or "40 min left" in pencil.
struct AgendaRow: View {
    let line: CalLine
    /// The minute now on this page: past rows soften. nil for untimed rows.
    let now: Int?
    let timeLabel: Int?
    @ScaledMetric(relativeTo: .footnote) private var timeWidth: CGFloat = 66
    let toggle: () -> Void
    let open: () -> Void

    var body: some View {
        let start = line.start ?? 0
        let isNow = now.map { start <= $0 && line.end > $0 } ?? false
        let past = now.map { line.end <= $0 } ?? false
        HStack(spacing: 12) {
            if line.start != nil {
                VStack(alignment: .leading, spacing: 0) {
                    Text(clockLabel(start)).font(MiraTheme.Fonts.inter(12).weight(.semibold))
                        .lineLimit(1).fixedSize()
                    if line.duration >= 45 {
                        Text("–" + clockLabel(line.end)).font(MiraTheme.Fonts.inter(10.5).weight(.medium)).foregroundStyle(MiraTheme.faint)
                            .lineLimit(1).fixedSize()
                    }
                }
                .foregroundStyle(past ? MiraTheme.faint : MiraTheme.sub).monospacedDigit()
                // Never "10:0 / 0": the column grows with the text (Dec 19).
                // One width for every row, so the titles line up.
                .frame(minWidth: timeWidth, alignment: .leading)
            }
            Group {
                if line.glyph == .task || line.glyph == .loop {
                    Button(action: toggle) { LineGlyph(glyph: line.glyph, done: line.done, size: 11) }
                        .buttonStyle(PressScale())
                        // Today's words (UI 8): the title, not "Mark done" over and over.
                        .accessibilityLabel(line.done ? "Mark \(line.title) not done" : "Mark \(line.title) done")
                        .sensoryFeedback(.success, trigger: line.done) { !$0 && $1 }
                } else {
                    LineGlyph(glyph: line.glyph, size: 11).accessibilityHidden(true)
                }
            }
            .frame(width: 20)
            Button(action: open) {
                // Beside the title where both fit whole; otherwise the calendar's name goes on its
                // own line under it, never cut to "in my welln…" (astrid's iPhone, Dec 20).
                Group {
                    if line.start != nil, let s = line.sub, !s.isEmpty {
                        Fits {
                            HStack(alignment: .firstTextBaseline, spacing: 8) { title(isNow).lineLimit(1).fixedSize(); note(s).lineLimit(1).fixedSize() }
                        } narrow: {
                            VStack(alignment: .leading, spacing: 1) { title(isNow); note(s) }
                        }
                    } else {
                        title(isNow)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if line.done {
                Text("done").font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            } else if isNow, let now {
                Text("\(line.end - now) min left").font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                    .padding(.horizontal, 8).padding(.vertical, 1)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(MiraTheme.accent.opacity(0.4)))
                    .fixedSize()
            }
        }
        .padding(.vertical, 10).padding(.horizontal, 2)
        .miraHover(.wash, radius: 6)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
    }

    /// The now row's title goes weight 500, with no wash behind it (designer 8).
    private func title(_ isNow: Bool) -> some View {
        Text(line.title.emojiSpaced).font(MiraTheme.Fonts.serif(16).weight(isNow ? .medium : .regular))
            .foregroundStyle(line.done ? MiraTheme.pencil : MiraTheme.ink)
            .strikethrough(line.done, color: MiraTheme.sub)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func note(_ s: String) -> some View {
        Text(s).font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(MiraTheme.faint)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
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
            Rectangle().fill(MiraTheme.accent).frame(height: 1.6)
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
    @Environment(MiraSession.self) private var session
    var body: some View {
        let due = session.queries.deadlines(in: day...day)
        if !spans.isEmpty || !due.isEmpty {
            FlowRow(spacing: 6) {
                ForEach(spans) { s in SpanChip(span: s, day: day) }
                ForEach(due) { d in
                    HStack(spacing: 6) {
                        Text(d.milestone != nil ? "\(d.project.title): \(d.title)" : d.title).font(MiraTheme.Fonts.serif(13.5)).lineLimit(1)
                        Text(d.kind == .hard && d.milestone == nil ? "due · hard" : "due").font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.accentInk).fixedSize()
                    }
                    // Grows with large text instead of clipping (UI 9).
                    .foregroundStyle(MiraTheme.ink).padding(.horizontal, 10).frame(minHeight: 24)
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(MiraTheme.line))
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
    var body: some View {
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
                Text("nothing written").font(MiraTheme.Fonts.hand(23)).wholeLetters().foregroundStyle(MiraTheme.pencil).frame(height: 34)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                HStack(spacing: 6) {
                    Text(l.text).font(MiraTheme.Fonts.hand(23)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk).lineLimit(1)
                    if l.done { LineIcon(.check, size: 12).foregroundStyle(MiraTheme.sub) }
                }
                .frame(minHeight: 34, alignment: .bottom)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.Today.pageRule).frame(height: 1) }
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

/// Open Today and Plan tomorrow (prototype `cal-links`).
struct TodayLinks: View {
    let today: LocalDay
    let openDay: (LocalDay) -> Void
    @Environment(\.openPlace) private var openPlace
    var body: some View {
        Card {
            VStack(spacing: 0) {
                row("Open Today", meta: "tasks, rituals, trackers") { openPlace(.today) }
                Rectangle().fill(MiraTheme.line).frame(height: 1)
                row("Plan tomorrow", meta: today.adding(days: 1).shortLabel) { openDay(today.adding(days: 1)) }
            }
        }
    }
    private func row(_ title: String, meta: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title).font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                Text(meta).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub).lineLimit(1)
                Spacer()
                LineIcon(.chevR, size: 14).foregroundStyle(MiraTheme.faint)
            }
            .padding(.vertical, 12).contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
        .miraHover(.wash, radius: 8)
    }
}

/// What she wrote that day (prototype `writtenCard`): "Written · {heading}", three lines, and
/// "Journal →" or "+N more" to this day's Journal view (designer 14).
struct WrittenCard: View {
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
                CalCardHead("Written", meta: heading) {
                    Button("Journal →", action: showJournal)
                        .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
                ForEach(Array(lines.prefix(3).enumerated()), id: \.offset) { _, l in
                    Text(l.text).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1).padding(.vertical, 3)
                }
                if lines.count > 3 {
                    MoreButton(count: lines.count - 3, action: showJournal)
                }
            }
        }
    }
}

/// "+N more", amber, the same everywhere in Calendar (designer 15).
struct MoreButton: View {
    let count: Int
    var size: CGFloat = 11.5
    let action: () -> Void
    var body: some View {
        Button("+\(count) more", action: action)
            .font(MiraTheme.Fonts.inter(size).weight(.semibold)).foregroundStyle(MiraTheme.accent)
            .buttonStyle(.plain)
    }
}

/// A past day: what was planned next to what was done (prototype `plannedDone`).
struct PlannedDoneCard: View {
    let day: LocalDay
    let lines: [CalLine]
    @Environment(MiraSession.self) private var session
    var body: some View {
        let tasks = lines.filter { $0.glyph == .task }
        let done = tasks.filter(\.done)
        // Habits due that day, met by goal: the count Close out gave (architect 5).
        let habits = session.queries.habitsMet(on: day)
        Card {
            CalCardHead("Planned and done", meta: "\(done.count) of \(tasks.count) done" + (habits.due.isEmpty ? "" : " · \(habits.met.count) of \(habits.due.count) habits"))
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(MiraTheme.line)
                    Capsule().fill(MiraTheme.ink).frame(width: g.size.width * (tasks.isEmpty ? 0 : Double(done.count) / Double(tasks.count)))
                }
            }
            .frame(height: 5).padding(.bottom, 8)
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("PLANNED").font(MiraTheme.Fonts.kicker).tracking(1.4).foregroundStyle(MiraTheme.faint).padding(.bottom, 4)
                    if tasks.isEmpty { Text("nothing was planned").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
                    ForEach(tasks) { t in
                        HStack(spacing: 8) {
                            KindGlyph(.task, size: 10)
                            Text(t.title.emojiSpaced).font(MiraTheme.Fonts.serif(14.5)).lineLimit(1)
                            Spacer(minLength: 0)
                            if let s = t.start { Text(hourLabel(s)).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.faint) }
                        }
                        .foregroundStyle(MiraTheme.ink).padding(.vertical, 5)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 0) {
                    Text("DONE").font(MiraTheme.Fonts.kicker).tracking(1.4).foregroundStyle(MiraTheme.faint).padding(.bottom, 4)
                    if done.isEmpty { Text("nothing checked off").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub) }
                    ForEach(done) { t in
                        HStack(spacing: 8) {
                            LineIcon(.check, size: 12).foregroundStyle(MiraTheme.ink)
                            Text(t.title.emojiSpaced).font(MiraTheme.Fonts.serif(14.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        }
                        .padding(.vertical, 5)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// A day ahead: its tasks, deadlines on it, and a line to add one (prototype `futureTasks`).
struct DueOnDayCard: View {
    let day: LocalDay
    let lines: [CalLine]
    let open: (CalendarThing) -> Void
    @Environment(MiraSession.self) private var session
    @State private var text = ""
    @FocusState private var focused: Bool
    var body: some View {
        let tasks = lines.filter { $0.glyph == .task }
        Card {
            CalCardHead("Due", meta: tasks.isEmpty ? "" : "\(tasks.count) task\(tasks.count == 1 ? "" : "s")")
            ForEach(tasks) { t in
                HStack(spacing: 12) {
                    Button {
                        if case .item(let i)? = t.thing { session.tick(i.entry, on: i.day) }
                    } label: { TaskSquare(done: t.done, size: 18) }
                    .buttonStyle(PressScale())
                    .accessibilityLabel(t.done ? "Mark \(t.title) not done" : "Mark \(t.title) done")
                    Button { if let th = t.thing { open(th) } } label: {
                        Text(t.title.emojiSpaced).font(MiraTheme.Fonts.serif(16)).foregroundStyle(t.done ? MiraTheme.pencil : MiraTheme.ink)
                            .strikethrough(t.done).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 7)
                .miraHover(.wash, radius: 6)
                .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
            }
            HStack(spacing: 8) {
                LineIcon(.plus, size: 14).foregroundStyle(MiraTheme.faint)
                TextField("add to \(day.weekdayName)…", text: $text)
                    .font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onSubmit(addTask)
                    .submitLabel(.done)
            }
            .padding(.top, 8)
        }
    }
    private func addTask() {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        var draft = EntryDraft(day: day)
        draft.title = t
        draft.kind = .task
        if let (_, u) = try? session.commands.add(draft) {
            session.show(Undo("\(t) · \(Labels.dayInSentence(day, today: session.today))", revert: u.revert))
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
                HStack(spacing: 8) {
                    Text(e.title.emojiSpaced).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    Spacer(minLength: 4)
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
                .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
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
    @Environment(MiraSession.self) private var session
    /// The phone's picked day in the strip; nil follows today (or the week's first day).
    @State private var picked: LocalDay?

    var body: some View {
        let days = (0..<7).map { start.adding(days: $0) }
        let events = reader.events(from: start, through: start.adding(days: 6))
        let byDay = reader.lines(from: start, through: start.adding(days: 6), events: events)
        let selected = picked.flatMap { days.contains($0) ? $0 : nil } ?? (days.contains(today) ? today : start)
        let phone = layout == .phone
        VStack(alignment: .leading, spacing: 18) {
            if days.contains(today) && !(phone && (style == .habits || style == .projects)) { WeeklyResetCard(today: today) }
            if trayInline && style != .spread { WeekTray(open: open, inline: true) }
            switch style {
            case .blocks where phone:
                // Seven days don't fit a phone's hours: a strip to pick from, then three days of hours.
                let first = min(max(0, start.days(until: selected)), 4)
                let three = Array(days[first..<(first + 3)])
                PhoneWeekStrip(days: days, today: today, shown: three, byDay: byDay, events: events) { d in
                    withAnimation(MiraTheme.Motion.ease) { picked = d }
                }
                WeekGrid(days: three, today: today, layout: layout, byDay: byDay, events: events, open: open, openDay: openDay)
            case .blocks: WeekGrid(days: days, today: today, layout: layout, byDay: byDay, events: events, open: open, openDay: openDay)
            case .list: WeekList(days: days, today: today, layout: layout, reader: reader, byDay: byDay, events: events, open: open, openDay: openDay)
            case .spread: WeekSpread(days: days, today: today, openDay: openDay)
            case .habits: WeekHabitsCard(days: days, today: today, layout: layout)
            case .projects: FocusCard(title: "Focus this week", showsEmpty: true)
            }
            if !phone {
                WeekHabitsCard(days: days, today: today, layout: layout)
                FocusCard(title: "Focus this week")
            }
            if floatingTray { Color.clear.frame(height: 60) }
        }
    }
}

/// The phone's seven-day strip (prototype `wk-strip`): seven small cards, the weekday's letter,
/// the date and a dot for each thing that day, up to four. The days shown below are ink with
/// paper text, lifted; when one of them is today it is amber with white text (designer 7) —
/// the same "ink means picked, amber means today" as the month.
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
                            .foregroundStyle(lit ? .white : on ? MiraTheme.paper : d == today ? MiraTheme.accentInk : MiraTheme.faint)
                        Text("\(d.day)").font(MiraTheme.Fonts.serif(18))
                            .foregroundStyle(lit ? .white : on ? MiraTheme.paper : d < today ? MiraTheme.faint : d == today ? MiraTheme.accent : MiraTheme.ink)
                        HStack(spacing: 2) {
                            ForEach(0..<min(4, n), id: \.self) { _ in
                                Circle().fill(lit ? .white : on ? MiraTheme.paper : MiraTheme.sub).frame(width: 4, height: 4)
                            }
                        }
                        .frame(height: 4)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 7)
                    .background(lit ? MiraTheme.accent : on ? MiraTheme.ink : MiraTheme.card, in: RoundedRectangle(cornerRadius: 12))
                    .calShadow(on ? 0.2 : 0.1, radius: on ? 8 : 6, y: on ? 5 : 3)
                    .offset(y: on ? -2 : 0)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(d.weekday.fullName) \(d.day), \(n) \(n == 1 ? "thing" : "things")")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.top, 2)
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
    @State private var target: LocalDay?

    private var hpx: CGFloat { layout == .padP || layout == .phone ? 44 : 52 }
    private var gutter: CGFloat { layout == .phone ? 40 : 52 }
    private var drags: Bool { layout != .phone }

    var body: some View {
        let now = session.minuteNow()
        // Seven days, or the phone's three: nothing below assumes a whole week.
        let last = days.count - 1
        let spans = CalendarReader.spanBars(events, from: days[0], through: days[last])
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
                                    .frame(width: 40, height: 40)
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
                            Button { openDay(max(s.from, days[0])) } label: {
                                HStack(spacing: 4) {
                                    Text(s.title.emojiSpaced).font(MiraTheme.Fonts.serif(13.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                                    if s.to > days[last] && layout != .phone {
                                        Spacer(minLength: 4)
                                        Text("continues to \(Labels.shortMonthName(s.to.month)) \(s.to.day) →").font(MiraTheme.Fonts.serifItalic(12)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                                    }
                                }
                                .padding(.horizontal, 10).frame(width: CGFloat(b - a + 1) * w - 6, height: 24, alignment: .leading)
                                .background(multiFill, in: RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(s.title), \(s.to > s.from ? "\(Labels.monthDay(s.from)) to \(Labels.monthDay(s.to))" : "all day")")
                            .offset(x: CGFloat(a) * w + 3, y: 5 + CGFloat(i) * 27)
                        }
                    }
                    .frame(height: max(34, CGFloat(spans.count) * 27 + 10))
                }
                .overlay(alignment: .top) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
                // no time
                HStack(alignment: .top, spacing: 0) {
                    rowLabel("NO TIME")
                    ForEach(days, id: \.self) { d in
                        untimed(d, lines: byDay[d] ?? [])
                    }
                }
                .overlay(alignment: .top) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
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
                            Rectangle().fill(MiraTheme.rule).frame(height: 1).frame(height: hpx, alignment: .top)
                        }
                    }
                }
            }
        }
        // A fixed hour grid: past this size its words can't fit, so it stops growing here, as
        // Today's schedule does (UI 9).
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func rowLabel(_ s: String) -> some View {
        Text(s).font(MiraTheme.Fonts.inter(9).weight(.semibold)).tracking(1.1).foregroundStyle(MiraTheme.faint)
            .frame(width: gutter - 4, alignment: .trailing).padding(.top, 8).padding(.trailing, 4)
            .accessibilityHidden(true)
    }

    private func untimed(_ d: LocalDay, lines: [CalLine]) -> some View {
        let tasks = lines.filter { $0.start == nil && $0.glyph == .task }
        let open = tasks.filter { !$0.done }
        let done = tasks.count - open.count
        let due = session.queries.deadlines(in: d...d)
        return VStack(alignment: .leading, spacing: 3) {
            ForEach(due) { x in
                HStack(spacing: 5) {
                    Circle().strokeBorder(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.4, dash: x.kind == .hard ? [] : [2, 2]))
                        .background(Circle().fill(x.kind == .hard ? MiraTheme.ink : .clear)).frame(width: 8, height: 8)
                    Text(x.title.emojiSpaced).font(MiraTheme.Fonts.serif(12.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                }
                .padding(.horizontal, 3)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(x.title), due\(x.kind == .hard ? ", hard" : "")")
            }
            ForEach(open.prefix(3)) { t in
                Button { if let th = t.thing { self.open(th) } } label: {
                    Text(t.title.emojiSpaced).font(MiraTheme.Fonts.serif(12.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        .padding(.horizontal, 7).padding(.vertical, 3).frame(maxWidth: .infinity, alignment: .leading)
                        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(MiraTheme.line))
                }
                .buttonStyle(.plain)
                .miraHover(.lift, radius: 6)
                .modifier(CalDraggable(line: t, on: drags))
            }
            if open.count > 3 {
                MoreButton(count: open.count - 3, size: 11) { openDay(d) }
            }
            if done > 0 {
                Button { openDay(d) } label: {
                    HStack(spacing: 3) { LineIcon(.check, size: 11); Text("\(done) done") }
                        .font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 3).padding(.vertical, 5)
        .frame(maxWidth: .infinity, minHeight: 42, alignment: .topLeading)
        .overlay(alignment: .leading) { Rectangle().fill(MiraTheme.rule).frame(width: 1) }
        .modifier(CalDrop(on: drags, lit: target == d) { items, _ in
            session.plan(items, on: d, minute: nil)
        } over: { target = $0 ? d : (target == d ? nil : target) })
    }

    private func column(_ d: LocalDay, lines: [CalLine], now: Int, h0: Int, h1: Int, bandLabel: Bool) -> some View {
        // Routines show with their ≡ glyph, as in Day (designer 10).
        let timed = lines.filter { $0.start != nil && !$0.isBand }
        let laned = lanes(timed)
        let band: (Int, Int, String)? = lines.first(where: { $0.isBand }).map { ($0.start ?? 0, $0.end, $0.title) }
        let isT = d == today
        let y = { (m: Int) in CGFloat(m - h0 * 60) / 60 * hpx }
        return GeometryReader { g in
            ZStack(alignment: .topLeading) {
                if let band {
                    // A thin tan rule down the column, the label on the first day only, so the
                    // grid stays paper-white like the Day view (designer 9).
                    Rectangle().fill(workInk.opacity(0.5)).frame(width: 1.2, height: max(0, y(band.1) - y(band.0)))
                        .overlay(alignment: .topLeading) {
                            if bandLabel && layout != .phone {
                                Text(band.2.uppercased()).font(MiraTheme.Fonts.inter(8).weight(.semibold)).tracking(1.3).foregroundStyle(workInk)
                                    .lineLimit(1).fixedSize().padding(.leading, 5).padding(.top, 3)
                            }
                        }
                        .offset(x: 1, y: y(band.0))
                        .accessibilityHidden(true)
                }
                EventSlots(day: d, hours: h0..<h1, hourHeight: hpx)
                ForEach(laned, id: \.line.id) { x in
                    let l = x.line
                    // Start to end, as on Today and Day › Blocks: a short item is a slim line (designer 10).
                    let ht = max(16, CGFloat(l.duration) / 60 * hpx - 2)
                    let fin = d < today || (isT && l.end <= now) || l.done
                    let isNow = isT && (l.start ?? 0) <= now && l.end > now
                    let fill = isNow ? Double(now - (l.start ?? 0)) / Double(max(1, l.duration)) : fin ? 1 : 0
                    let w = g.size.width / CGFloat(x.n)
                    Button { if let t = l.thing { open(t) } } label: {
                        WeekBlock(line: l, height: ht, fill: fill, isNow: isNow, fin: fin, showTime: (g.size.width >= 130 && ht >= 36) || ht >= 50)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(l.title), \(hourLabel(l.start ?? 0)) to \(hourLabel(l.end % (24 * 60)))\(l.done ? ", done" : "")")
                    .miraHover(.lift, radius: 7)
                    .modifier(CalDraggable(line: l, on: drags))
                    .frame(width: w - 6, height: ht)
                    .offset(x: CGFloat(x.lane) * w + 3, y: y(l.start ?? 0))
                }
                if isT && now >= h0 * 60 && now < h1 * 60 {
                    Rectangle().fill(MiraTheme.accent).frame(height: 1.8)
                        .overlay(alignment: .leading) { BreathDot(size: 8, color: MiraTheme.accent).offset(x: -4) }
                        .offset(y: y(now))
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(height: CGFloat(h1 - h0) * hpx)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .leading) { Rectangle().fill(MiraTheme.rule).frame(width: 1) }
        .modifier(CalDrop(on: drags, lit: target == d) { items, at in
            // To the quarter hour where it was let go.
            let m = h0 * 60 + Int((at.y / hpx * 60 / 15).rounded(.down)) * 15
            return session.plan(items, on: d, minute: max(0, min(24 * 60 - 15, m)))
        } over: { target = $0 ? d : (target == d ? nil : target) })
    }

    private func lanes(_ items: [CalLine]) -> [(line: CalLine, lane: Int, n: Int)] {
        let sorted = items.sorted { ($0.start ?? 0) < ($1.start ?? 0) }
        var ends: [Int] = []
        var laned: [(CalLine, Int)] = []
        for x in sorted {
            var l = ends.firstIndex { $0 <= (x.start ?? 0) } ?? -1
            if l < 0 { l = ends.count; ends.append(0) }
            ends[l] = x.end
            laned.append((x, l))
        }
        return laned.map { x, lane in
            let n = laned.filter { ($0.0.start ?? 0) < x.end && $0.0.end > (x.start ?? 0) }.map { $0.1 + 1 }.max() ?? lane + 1
            return (x, lane, max(n, lane + 1))
        }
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

/// A block on the week grid: a bracket that fills as the block passes, the title with its glyph,
/// and the times when there's room. Under half an hour it is a slim line, still tappable.
struct WeekBlock: View {
    let line: CalLine
    let height: CGFloat
    let fill: Double
    let isNow: Bool
    let fin: Bool
    let showTime: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                // One glyph per kind everywhere: the Day's LineGlyph (designer 10).
                if line.glyph != .event { LineGlyph(glyph: line.glyph, done: line.done, size: 8) }
                Text(line.title.emojiSpaced).font(MiraTheme.Fonts.serif(height < 22 ? 11.5 : 13)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    .strikethrough(line.done, color: MiraTheme.sub)
            }
            if showTime, let s = line.start {
                let start = hourLabel(s, period: false)
                // The whole time, else just the start, else none: never "9:3…".
                ViewThatFits(in: .horizontal) {
                    Text(start + (line.duration >= 60 ? "–" + hourLabel(line.end, period: false) : ""))
                    Text(start)
                    Color.clear.frame(width: 1, height: 1)
                }
                .font(MiraTheme.Fonts.inter(10.5).weight(.medium)).foregroundStyle(MiraTheme.faint).lineLimit(1)
            }
        }
        .padding(.leading, 10).padding(.trailing, 5).padding(.vertical, height < 30 ? 0 : 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: height < 30 ? .leading : .topLeading)
        .background(isNow ? MiraTheme.Today.warmB : MiraTheme.card, in: RoundedRectangle(cornerRadius: height < 22 ? 5 : 7))
        .overlay(alignment: .leading) {
            GeometryReader { g in
                ZStack(alignment: .top) {
                    Rectangle().fill(MiraTheme.Today.bracket).frame(width: 1.2)
                    Rectangle().fill(isNow ? MiraTheme.accent : MiraTheme.ink).frame(width: 1.6, height: g.size.height * fill)
                        .animation(.easeOut(duration: 1), value: fill)
                }
            }
            .frame(width: 2).padding(.vertical, height < 22 ? 2 : 4).padding(.leading, 4)
        }
        .overlay(RoundedRectangle(cornerRadius: height < 22 ? 5 : 7).strokeBorder(isNow ? MiraTheme.accent.opacity(0.6) : MiraTheme.line, lineWidth: isNow ? 1.5 : 1))
        .calShadow(0.18, radius: 6, y: 6)
        .contentShape(Rectangle())
    }
}

/// The day card Week › List and the phone's month share (prototype `dayList`, `phone-mid-_calendar_*`):
/// "THU 17 · today · ✎ wrote", grey bars for multi-day events, the rows, moved lines, "+N more".
struct CalDayCard: View {
    let day: LocalDay
    let today: LocalDay
    let lines: [CalLine]
    let spans: [CalSpan]
    let max: Int
    let open: (CalendarThing) -> Void
    let openDay: (LocalDay) -> Void
    /// Shows a + that adds to this day (the phone's month, where one day is picked).
    var add: (() -> Void)?
    @Environment(MiraSession.self) private var session

    var body: some View {
        let d = day
        let rows = lines.filter { !$0.isBand && $0.glyph != .routine }
        let page = session.queries.page(on: d)
        // Moved on from this day ("↺ call the bank · moved to Anytime"), as the prototype shows (designer 5).
        let moved = movedLines()
        VStack(alignment: .leading, spacing: 0) {
            Button { openDay(d) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(String(d.weekdayName.prefix(3)).uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.4).foregroundStyle(MiraTheme.sub)
                    Text("\(d.day)").font(MiraTheme.Fonts.serif(26)).foregroundStyle(d < today ? MiraTheme.pencil : MiraTheme.ink)
                    if d == today { Chip("today", kind: .due) }
                    Spacer()
                    if page != nil {
                        HStack(spacing: 3) { LineIcon(.pencil, size: 11); Text("wrote") }.font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.faint)
                    }
                }
                .padding(.bottom, 8).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(d.weekday.fullName) \(d.day)\(d == today ? ", today" : "")")
            .padding(.trailing, add == nil ? 0 : 38)
            .overlay(alignment: .trailing) {
                if let add {
                    Button(action: add) {
                        LineIcon(.plus, size: 15).foregroundStyle(MiraTheme.accent).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(PressScale()).accessibilityLabel("Add to this day")
                    .padding(.trailing, -8).padding(.vertical, -8).offset(y: -4)
                }
            }
            .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.margin).frame(height: 1.5) }
            .padding(.bottom, 4)
            if !spans.isEmpty {
                FlowRow(spacing: 6) { ForEach(spans) { SpanChip(span: $0, day: d) } }.padding(.vertical, 4)
            }
            if rows.isEmpty && spans.isEmpty && moved.isEmpty {
                Text("open").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil).padding(.vertical, 6)
            }
            ForEach(rows.prefix(max)) { l in
                HStack(spacing: 8) {
                    if l.glyph == .task {
                        Button {
                            if case .item(let i)? = l.thing { session.tick(i.entry, on: i.day) }
                        } label: { TaskSquare(done: l.done, size: 16) }
                        .buttonStyle(PressScale())
                        .accessibilityLabel(l.done ? "Mark \(l.title) not done" : "Mark \(l.title) done")
                    } else if let s = l.start {
                        Text(hourLabel(s, period: false)).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                            .lineLimit(1).fixedSize().frame(minWidth: 34, alignment: .leading)
                    }
                    Button { if let t = l.thing { open(t) } } label: {
                        Text(l.title.emojiSpaced).font(MiraTheme.Fonts.serif(14.5)).foregroundStyle(l.done ? MiraTheme.pencil : MiraTheme.ink)
                            .strikethrough(l.done, color: MiraTheme.sub).lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .frame(minHeight: 30)
                .miraHover(.wash, radius: 6)
                .overlay(alignment: .bottom) { DashedRule().stroke(MiraTheme.ruleDot, style: StrokeStyle(lineWidth: 1, dash: [1, 2])).frame(height: 1) }
            }
            ForEach(moved, id: \.self) { m in
                Text("↺ \(m)").font(MiraTheme.Fonts.serifItalic(13.5)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                    .frame(minHeight: 26, alignment: .leading)
            }
            if rows.count > max {
                MoreButton(count: rows.count - max) { openDay(d) }.padding(.top, 6)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(d < today ? MiraTheme.cardWarm : MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .overlay {
            if d == today { RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius).strokeBorder(MiraTheme.accent.opacity(0.45), lineWidth: 1.5) }
        }
        .calShadow(0.10, radius: 14, y: 8)
    }

    /// Tasks Close out moved on from this day to the next ("↺ call the bank · moved to Fri").
    private func movedLines() -> [String] {
        guard day <= today else { return [] }
        let next = day.adding(days: 1).weekday.short
        return session.queries.movedOn(from: day).prefix(3).map { "\($0.title) · moved to \(next)" }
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

    var body: some View {
        let cols = layout == .phone ? 1 : layout == .padP ? 2 : 4
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: cols), spacing: 14) {
            ForEach(days, id: \.self) { d in
                // Multi-day events show as grey bars on every day they cover (designer 5).
                CalDayCard(day: d, today: today, lines: byDay[d] ?? [], spans: reader.spans(from: d, through: d, events: events),
                           max: layout == .phone ? 4 : 7, open: open, openDay: openDay)
            }
        }
    }
}

/// Two notebook pages for the week, in her hand (prototype `weekSpread`).
struct WeekSpread: View {
    let days: [LocalDay]
    let today: LocalDay
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        HStack(spacing: 0) {
            page(Array(days.prefix(3)))
            LinearGradient(colors: [MiraTheme.ink.opacity(0.08), .clear, .clear, MiraTheme.ink.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
                .frame(width: 18)
            page(Array(days.suffix(4)))
        }
        .frame(minHeight: 520, alignment: .top)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 20))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .calShadow(0.2, radius: 24, y: 18)
    }

    private func page(_ ds: [LocalDay]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(ds, id: \.self) { d in
                let p = session.queries.page(on: d)
                let lines = FromYourPage.lines(p, max: 5)
                VStack(alignment: .leading, spacing: 0) {
                    Button { openDay(d) } label: {
                        Text("\(String(d.weekdayName.prefix(3)).lowercased()) \(d.day)")
                            .font(MiraTheme.Fonts.hand(26)).wholeLetters().foregroundStyle(d == today ? MiraTheme.accentInk : MiraTheme.Today.pageInk)
                            .overlay(alignment: .bottom) { Rectangle().fill(d == today ? MiraTheme.accent : MiraTheme.pencil2).frame(height: 2) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open \(d.weekday.fullName) \(d.day)")
                    if lines.isEmpty { Color.clear.frame(height: 34) }
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                        HStack(spacing: 4) {
                            Text(l.text).font(MiraTheme.Fonts.hand(23)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk).lineLimit(1)
                            if l.done { LineIcon(.check, size: 12).foregroundStyle(MiraTheme.sub) }
                        }
                        .frame(height: 34)
                    }
                }
                .padding(.bottom, 8)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 30).padding(.trailing, 26).padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(alignment: .top) {
            VStack(spacing: 0) { ForEach(0..<18, id: \.self) { _ in Rectangle().fill(MiraTheme.Today.pageRule).frame(height: 1).frame(height: 34, alignment: .bottom) } }
                .padding(.top, 18)
        }
    }
}

/// Habits this week: a widget per habit with ring, how it's going and the week's pips.
struct WeekHabitsCard: View {
    let days: [LocalDay]
    let today: LocalDay
    let layout: CalLayout
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    var body: some View {
        let habits = session.queries.habits().filter { !$0.isPaused }
        if !habits.isEmpty {
            Card {
                CalCardHead("Habits this week") {
                    Button("All") { session.opening = .habits; openPlace(.vision) }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(habits) { h in widget(h) }
                }
            }
        }
    }
    private func widget(_ h: Habit) -> some View {
        let q = session.queries
        let st = q.stats(for: h, today: min(today, days[6]), weekStart: session.weekStart)
        let upTo = days.filter { $0 <= today }
        let due = upTo.filter { h.rhythm.isScheduled(on: $0) }
        let met = due.filter { q.isMet(h, on: $0) }.count
        let pct: Double = {
            if case .timesPerWeek(let n) = h.rhythm { return min(1, Double(st.countThisWeek) / Double(max(1, n))) }
            return due.isEmpty ? 0 : Double(met) / Double(due.count)
        }()
        return Button { session.opening = .habit(h.id); openPlace(.vision) } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text(h.rhythm.label(unit: h.unit).uppercased()).font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1).foregroundStyle(MiraTheme.faint)
                HStack(spacing: 12) {
                    CalRing(progress: pct, done: pct >= 1)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(h.title.emojiSpaced).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        Text(h.rhythm.isAmount ? "\(met) of \(due.count) days met" : "\(met) of \(due.count) this week").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                    }
                }
                WeekPips(values: st.week, days: days, marked: today, today: today)
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(pct >= 1 ? LinearGradient(colors: [MiraTheme.Today.warmB, MiraTheme.card], startPoint: .top, endPoint: .bottom) : LinearGradient(colors: [MiraTheme.card], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(MiraTheme.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
                    Button("Projects") { openPlace(.vision) }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
                ForEach(Array(projects)) { p in
                    let prog = session.queries.progress(of: p)
                    Button { session.opening = .project(p.id); openPlace(.vision) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(p.title.emojiSpaced).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                                Spacer()
                                Text("\(Int((prog.fraction * 100).rounded()))%").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                            }
                            GeometryReader { g in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(MiraTheme.line)
                                    Capsule().fill(MiraTheme.ink).frame(width: g.size.width * prog.fraction)
                                }
                            }
                            .frame(height: 4)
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
                    Text("Anytime \(anytime.count) · Inbox \(inbox.count)").font(MiraTheme.Fonts.serifItalic(17))
                    Spacer()
                    LineIcon(.chev, size: 15).rotationEffect(.degrees(isOpen ? 0 : 180)).foregroundStyle(MiraTheme.sub)
                }
                .foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 18).padding(.vertical, 12)
                .overlay(alignment: .top) { if !inline { Capsule().fill(MiraTheme.line).frame(width: 34, height: 4).padding(.top, 5) } }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Anytime \(anytime.count), Inbox \(inbox.count)")
            .accessibilityHint(isOpen ? "Hides them" : "Shows them, to move to a day")
            .sensoryFeedback(.selection, trigger: isOpen)
            if isOpen {
                WeekTrayRows(anytime: Array(anytime.prefix(9)), inbox: Array(inbox.prefix(8)))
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
    @Environment(MiraSession.self) private var session
    @Environment(\.miraLayout) private var layout
    @State private var moving: Entry?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            row("Anytime", anytime)
            if !inbox.isEmpty { row("Inbox", inbox) }
        }
        .sheet(item: $moving) { e in
            MoveToSheet(title: e.title, today: session.today, current: e.day,
                        startMinute: e.startMinute, durationMinutes: e.durationMinutes) { target in
                session.perform { c in
                    e.state == .inbox ? Undo.combined("Moved", [c.move(e, to: target), c.file(e)]) : c.move(e, to: target)
                }
            }
        }
    }

    private func row(_ label: String, _ entries: [Entry]) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(label.uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.4).foregroundStyle(MiraTheme.faint).frame(width: 70, alignment: .leading).padding(.top, 6)
            if entries.isEmpty {
                Text("Nothing here.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub).padding(.top, 5)
            }
            FlowRow(spacing: 6) {
                ForEach(entries) { e in
                    let chip = Button { moving = e } label: {
                        HStack(spacing: 6) {
                            Text(e.title.emojiSpaced).font(MiraTheme.Fonts.serif(13.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            Text("Move to").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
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
    /// Adds to a day: the + on the selected day's card (iPhone).
    var add: (LocalDay) -> Void = { _ in }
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
                               max: 5, open: open, openDay: openDay, add: { add(selected) })
                }
            case .due:
                DueList(range: month...month.adding(days: LocalDay.daysIn(month: month.month, year: month.year) - 1 + 90), today: today, openDay: openDay)
            case .spread:
                MonthSpread(month: month, today: today, openDay: openDay)
            case .habits:
                MonthHabitsCard(month: month, today: today)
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
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { c in
                            let d = cells[r * 7 + c]
                            cell(d, col: c, spans: spans.filter { $0.from <= d && $0.to >= d }, due: due[d] ?? [])
                        }
                    }
                }
            }
        }
        // Fixed cells: past this size their words can't fit (UI 9).
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    @ViewBuilder
    private func cell(_ d: LocalDay, col: Int, spans: [CalSpan], due: [Deadline]) -> some View {
        let out = d.month != month.month
        let lines = byDay[d] ?? []
        // Repeating things stay off the grid, Mira's and the calendar's alike (architect 9).
        let evs = lines.filter { $0.glyph == .event && !$0.isBand && $0.start != nil && !$0.repeats }
        let tasks = lines.filter { $0.glyph == .task }
        let done = tasks.filter(\.done).count
        let isT = d == today
        let on = compact && d == selected
        Button { compact ? select(d) : openDay(d) } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("\(d.day)").font(MiraTheme.Fonts.serif(compact ? 15 : 20))
                        .fontWeight(isT ? .medium : .regular)
                        .foregroundStyle(on ? (isT ? .white : MiraTheme.paper) : out ? MiraTheme.faint.opacity(0.6) : isT ? MiraTheme.accent : d < today ? MiraTheme.pencil : MiraTheme.ink)
                        // The picked day is an ink disc; amber with white when it is today (designer 6).
                        .frame(minWidth: compact ? 26 : nil, minHeight: compact ? 26 : nil)
                        .background { if on { Circle().fill(isT ? MiraTheme.accent : MiraTheme.ink) } }
                    Spacer(minLength: 0)
                    if isT && !compact {
                        Text("TODAY").font(MiraTheme.Fonts.inter(9).weight(.bold)).tracking(1.2).foregroundStyle(MiraTheme.accent)
                    }
                }
                .padding(.horizontal, compact ? 0 : 8)
                .frame(maxWidth: .infinity, alignment: compact ? .center : .leading)
                if compact {
                    // Spans as labelled bands under the number (`.mc-band`), then dots.
                    ForEach(spans.prefix(1)) { s in
                        let a = s.from == d || col == 0, b = s.to == d || col == 6
                        Text(a ? s.title : " ").font(MiraTheme.Fonts.serif(9.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            .padding(.horizontal, 3).frame(maxWidth: .infinity, minHeight: 12, alignment: .leading)
                            .background(multiFill, in: UnevenRoundedRectangle(topLeadingRadius: a ? 4 : 0, bottomLeadingRadius: a ? 4 : 0,
                                                                            bottomTrailingRadius: b ? 4 : 0, topTrailingRadius: b ? 4 : 0))
                    }
                    HStack(spacing: 2) {
                        ForEach(0..<min(4, evs.count + tasks.count + due.count), id: \.self) { _ in
                            Circle().fill(MiraTheme.ink).frame(width: 4, height: 4)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 5)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(spans) { s in
                            let a = s.from == d || col == 0, b = s.to == d || col == 6
                            Text(a ? s.title : " ").font(MiraTheme.Fonts.serif(12.5)).foregroundStyle(MiraTheme.ink).lineLimit(1).fixedSize()
                                .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
                                .background(multiFill, in: UnevenRoundedRectangle(topLeadingRadius: a ? 6 : 0, bottomLeadingRadius: a ? 6 : 0,
                                                                                bottomTrailingRadius: b ? 6 : 0, topTrailingRadius: b ? 6 : 0))
                                .padding(.leading, a ? 4 : 0).padding(.trailing, b ? 4 : 0)
                        }
                        let shown = max(0, 3 - spans.count - min(1, due.count))
                        ForEach(due.prefix(1)) { x in
                            HStack(spacing: 5) {
                                Circle().strokeBorder(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.4, dash: x.kind == .hard ? [] : [2, 2]))
                                    .background(Circle().fill(x.kind == .hard ? MiraTheme.ink : .clear)).frame(width: 8, height: 8)
                                Text(x.title.emojiSpaced).font(MiraTheme.Fonts.serif(12.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                        }
                        ForEach(evs.prefix(shown)) { e in
                            HStack(spacing: 4) {
                                Circle().fill(MiraTheme.ink).frame(width: 4, height: 4)
                                Text(e.title.emojiSpaced).font(MiraTheme.Fonts.serif(12.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                        }
                        if evs.count > shown {
                            Text("+\(evs.count - shown) more").font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.accent).padding(.horizontal, 8)
                        }
                    }
                    .opacity(out ? 0.45 : 1)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 6).padding(.bottom, compact ? 2 : 22)
            .frame(maxWidth: .infinity, minHeight: compact ? 50 : 112, alignment: .topLeading)
            .overlay(alignment: .bottomLeading) {
                if !compact && !out && !tasks.isEmpty {
                    Group {
                        if d < today && done > 0 {
                            Text("\(done) done").font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                        } else {
                            Text("\(tasks.count) task\(tasks.count == 1 ? "" : "s")").font(MiraTheme.Fonts.inter(10).weight(.semibold)).foregroundStyle(MiraTheme.faint)
                        }
                    }
                    .padding(.leading, 8).padding(.bottom, 4)
                }
            }
            // No wash behind today: the amber number marks it (designer 8).
            .overlay(alignment: .top) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
            .overlay(alignment: .leading) { if col > 0 { Rectangle().fill(MiraTheme.rule).frame(width: 1) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .miraHover(.wash, radius: 4)
        // Said the way the cell draws it (UI 8).
        .accessibilityLabel(cellLabel(d, events: evs.count, tasks: tasks.count, due: due, spans: spans))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func cellLabel(_ d: LocalDay, events: Int, tasks: Int, due: [Deadline], spans: [CalSpan]) -> String {
        var parts = [d.longLabel + (d == today ? ", today" : "")]
        if events > 0 { parts.append("\(events) event\(events == 1 ? "" : "s")") }
        if tasks > 0 { parts.append("\(tasks) task\(tasks == 1 ? "" : "s")") }
        parts += due.map { "\($0.title) due" }
        parts += spans.map(\.title)
        return parts.joined(separator: ", ")
    }
}

/// The pages written this month, as small notebook thumbnails (prototype `monthSpread`).
struct MonthSpread: View {
    let month: LocalDay
    let today: LocalDay
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        let last = month.adding(days: LocalDay.daysIn(month: month.month, year: month.year) - 1)
        let pages = session.queries.pages().filter { p in LocalDay(iso: p.dayISO).map { $0 >= month && $0 <= last } ?? false }
            .sorted { $0.dayISO < $1.dayISO }
        Card(warm: true) {
            Text(Labels.monthName(month.month).lowercased()).font(MiraTheme.Fonts.hand(40)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.accent).frame(height: 2) }
            if pages.isEmpty {
                Text("Nothing written this month.").font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(MiraTheme.pencil).padding(.vertical, 8)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 14)], spacing: 14) {
                ForEach(pages) { p in
                    let d = LocalDay(iso: p.dayISO) ?? today
                    Button { openDay(d) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(String(d.weekdayName.prefix(3)).lowercased()) \(d.day)").font(MiraTheme.Fonts.hand(21)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk)
                            ForEach(Array(FromYourPage.lines(p, max: 4).enumerated()), id: \.offset) { _, l in
                                Text(l.text).font(MiraTheme.Fonts.hand(15)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk.opacity(0.8)).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Text("\(p.shownLines.count) lines").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.faint)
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
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    var body: some View {
        let q = session.queries
        let habits = q.habits().filter { !$0.isPaused }
        let n = LocalDay.daysIn(month: month.month, year: month.year)
        let days = (0..<n).map { month.adding(days: $0) }
        if !habits.isEmpty {
            Card {
                CalCardHead("Habits in \(Labels.monthName(month.month))") {
                    Button("All") { session.opening = .habits; openPlace(.vision) }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(habits) { h in
                        // Met by goal, on the days it was due (architect 5).
                        let due = days.filter { $0 <= today && h.rhythm.isScheduled(on: $0) }
                        let met = due.filter { q.isMet(h, on: $0) }.count
                        let pct = due.isEmpty ? 0 : Double(met) / Double(due.count)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(h.rhythm.label(unit: h.unit).uppercased()).font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1).foregroundStyle(MiraTheme.faint)
                            HStack(spacing: 12) {
                                CalRing(progress: pct, done: pct >= 1)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(h.title.emojiSpaced).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                                    Text("\(met) of \(due.count) days").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                                }
                            }
                            HStack(spacing: 2) {
                                ForEach(days, id: \.self) { d in
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(q.isMet(h, on: d) ? MiraTheme.ink : d > today ? Color.clear : MiraTheme.line)
                                        .overlay { if d == today { RoundedRectangle(cornerRadius: 2).strokeBorder(MiraTheme.accent, lineWidth: 1.2) } else if d > today { RoundedRectangle(cornerRadius: 2).strokeBorder(MiraTheme.line) } }
                                        .frame(height: 18)
                                }
                            }
                            .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 12)
                        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(MiraTheme.line))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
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
        let due = session.queries.deadlines(in: max(month, today)...last).count
        Card {
            CalCardHead("This month")
            HStack(spacing: 0) {
                stat("\(done)", "done")
                stat("\(items.count - done)", "open")
                stat("\(pages)", pages == 1 ? "page" : "pages")
                stat("\(due)", "due")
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

    var body: some View {
        let due = session.queries.deadlines(in: range)
        Card {
            CalCardHead("Due", meta: due.isEmpty ? "" : "\(due.count) ahead")
            if due.isEmpty {
                Text("No deadlines ahead.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            ForEach(Array(due.enumerated()), id: \.element.id) { i, d in
                Button { openDay(d.day) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(String(Weekday.name(d.day.weekday).prefix(3)).uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.2).foregroundStyle(MiraTheme.faint)
                            Text("\(Labels.shortMonthName(d.day.month)) \(d.day.day)").font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.ink)
                        }
                        .frame(minWidth: 74, alignment: .leading)
                        Circle().strokeBorder(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.4, dash: d.kind == .hard ? [] : [2, 2]))
                            .background(Circle().fill(d.kind == .hard ? MiraTheme.ink : .clear)).frame(width: 10, height: 10)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(d.title.emojiSpaced).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                            if d.milestone != nil {
                                Text(d.project.title).font(MiraTheme.Fonts.serifItalic(13)).foregroundStyle(MiraTheme.sub)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(d.kind == .hard ? "hard" : "soft").font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(d.kind == .hard ? MiraTheme.accentInk : MiraTheme.pencil)
                            Text(relativeWords(d.day, today: today)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                        }
                        .fixedSize()
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .miraHover(.wash, radius: 6)
                .accessibilityLabel("\(d.title), \(d.kind == .hard ? "hard" : "soft") deadline, \(Labels.day(d.day, today: today))")
                .accessibilityHint("Opens the day")
                .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
                .miraEntrance(delay: 0.04 * Double(i))
            }
        }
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
            VStack(alignment: .leading, spacing: 14) {
                FlowRow(spacing: 14) {
                    legend("event") { Circle().fill(MiraTheme.ink).frame(width: 5, height: 5) }
                    legend("soft target") { Circle().strokeBorder(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.4, dash: [2, 2])).frame(width: 14, height: 14) }
                    legend("hard deadline") { Circle().strokeBorder(MiraTheme.ink, lineWidth: 1.8).frame(width: 14, height: 14) }
                    legend("multi-day") { Capsule().fill(multiFill).frame(width: 22, height: 12) }
                }
                .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                .accessibilityHidden(true)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: layout == .phone ? 2 : layout == .padP ? 3 : 4), spacing: 16) {
                    ForEach(1...12, id: \.self) { m in
                        YearMonth(month: LocalDay(year: year, month: m, day: 1)!, today: today, weekStart: session.weekStart,
                                  marks: marks, compact: layout == .phone, openMonth: openMonth, openDay: openDay)
                            .miraEntrance(delay: 0.03 * Double(m))
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            .task(id: year) {
                await reader.load(from: first, through: last)
                loaded += 1
            }
        case .lists:
            MasterListsView()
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
        // What is marked, said aloud (UI 8): "December 17, today, hard deadline, event".
        .accessibilityLabel(label(d, k))
    }

    private func label(_ d: LocalDay, _ k: Set<String>) -> String {
        var parts: [String] = [Labels.monthName(d.month) + " \(d.day)"]
        if d == today { parts.append("today") }
        if k.contains("hard") { parts.append("hard deadline") }
        if k.contains("soft") { parts.append("soft target") }
        if k.contains("ev") { parts.append("event") }
        if k.contains("span") { parts.append("multi-day") }
        return parts.joined(separator: ", ")
    }
}
