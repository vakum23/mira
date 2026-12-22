import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - What a calendar day holds

/// One timed or untimed line on a calendar day, from Mira or a device calendar.
struct CalLine: Identifiable, DayRow {
    enum Glyph { case event, task, loop, routine }
    let id: String
    let title: String
    var sub: String?
    let start: Int?
    let duration: Int
    let glyph: Glyph
    var done = false
    /// A long block such as "work from home, 9 to 5": drawn as a band, not a block.
    var isBand = false
    /// A repeating item: the month grid leaves these out, as the prototype does.
    var repeats = false
    var thing: CalendarThing?
    var routine: Routine?
    var end: Int { (start ?? 0) + duration }
    var rowKind: DayRowKind {
        switch glyph { case .event: .event; case .task: .task; case .loop: .loop; case .routine: .routine }
    }
}

/// A multi-day event, drawn as a bar across days.
struct CalSpan: Identifiable {
    let id: String
    let title: String
    let from: LocalDay
    let to: LocalDay
    let event: CalendarEvent
}

@MainActor
extension CalendarReader {
    /// Everything on a day, timed lines in order. Multi-day events are left to `spans`.
    func lines(on day: LocalDay, events: [CalendarEvent]) -> [CalLine] {
        // The one day timeline (calendar review, architect 1): Today and every Calendar view
        // agree on what a day holds, the band cut-off, default lengths and linked events.
        Self.calLines(queries.timeline(on: day, events: events), day: day)
    }

    /// Every day of a range at once: one fetch for the range, not one per cell (architect 4).
    func lines(from start: LocalDay, through end: LocalDay, events: [CalendarEvent]) -> [LocalDay: [CalLine]] {
        guard start <= end else { return [:] }
        return queries.timelines(in: start...end, events: events).reduce(into: [:]) { $0[$1.key] = Self.calLines($1.value, day: $1.key) }
    }

    static func calLines(_ timeline: DayTimeline, day: LocalDay) -> [CalLine] {
        timeline.lines.map { l in
            let glyph: CalLine.Glyph = switch l.kind { case .event: .event; case .task: .task; case .loop: .loop; case .routine: .routine }
            let thing: CalendarThing? = l.item.map(CalendarThing.item) ?? l.event.map(CalendarThing.event)
                ?? l.routine.map { CalendarThing.routine($0, day) }
            return CalLine(id: thing?.id ?? l.id, title: l.title, sub: l.sub,
                           start: l.start, duration: l.duration, glyph: glyph, done: l.done, isBand: l.isBand,
                           repeats: l.repeats, thing: thing, routine: l.routine)
        }
    }

    /// Bars across days: events that run over several days, and all-day events, which are a
    /// one-day bar (architect 3: an all-day event was counted but never drawn).
    func spans(from start: LocalDay, through end: LocalDay, events: [CalendarEvent]) -> [CalSpan] {
        events.filter { $0.extraDays > 0 || $0.isAllDay }.map { e in
            CalSpan(id: e.id, title: e.title, from: e.day, to: e.day.adding(days: e.extraDays), event: e)
        }.filter { $0.to >= start && $0.from <= end }
    }

    /// A long range's events once they have been read off the main thread (a year, Ahead);
    /// nil until then. A source that can't read in the background answers at once.
    func loadedEvents(from start: LocalDay, through end: LocalDay) -> [CalendarEvent]? {
        guard let source else { return [] }
        if let v = source as? VisibleCalendarSource { return v.loaded(from: start, through: end) }
        return source.events(from: start, through: end)
    }

    func load(from start: LocalDay, through end: LocalDay) async {
        await (source as? VisibleCalendarSource)?.load(from: start, through: end)
    }
}

// MARK: - Shared pieces

/// The small square a task gets on the calendar (prototype `boxIc`), ticked when done.
struct TaskSquare: View {
    let done: Bool
    var size: CGFloat = 15
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.19).stroke(MiraTheme.ink, lineWidth: 1.4).padding(size * 0.1)
            TickShape().trim(from: 0, to: done ? 1 : 0)
                .stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                .padding(size * 0.27)
                .animation(.easeOut(duration: 0.3), value: done)
        }
        .frame(width: size, height: size)
    }
}

/// A glyph for a calendar line: ● event, ☐ task (a repeating one too: its ↻ is a badge by the
/// title, never in place of the box), ≡ routine.
struct LineGlyph: View {
    let glyph: CalLine.Glyph
    var done = false
    var size: CGFloat = 11
    var body: some View {
        switch glyph {
        case .event: Circle().fill(MiraTheme.ink).frame(width: size * 0.55, height: size * 0.55).frame(width: size + 4)
        case .task: TaskSquare(done: done, size: size + 4)
        case .loop: TaskSquare(done: done, size: size + 4)
        case .routine: KindGlyph(.routine, size: size - 1).foregroundStyle(MiraTheme.ink).frame(width: size + 4)
        }
    }
}

/// A 38-unit habit ring as the calendar draws it (`ring`): track, fill, an ink disc with a tick when met.
struct CalRing: View {
    let progress: Double
    let done: Bool
    var expected = false
    var size: CGFloat = 44
    var body: some View {
        let s = size / 38
        ZStack {
            Circle().stroke(expected ? MiraTheme.checkRing : MiraTheme.Today.habitTrack,
                            style: StrokeStyle(lineWidth: 3 * s, dash: expected ? [3 * s, 4 * s] : []))
                .padding(4 * s)
            if progress > 0 && !done {
                Circle().trim(from: 0, to: min(1, progress))
                    .stroke(MiraTheme.Today.habitFill, style: StrokeStyle(lineWidth: 3 * s, lineCap: .round))
                    .rotationEffect(.degrees(-90)).padding(4 * s)
            }
            if done {
                Circle().fill(MiraTheme.Today.habitDisc).padding(7 * s)
                TickShape().stroke(MiraTheme.Today.habitTick, style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round, lineJoin: .round))
                    .padding(13 * s)
            }
        }
        .frame(width: size, height: size)
        .animation(MiraTheme.Motion.pop, value: done)
    }
}

/// Week pips: M T W T F S S, filled ink where the habit was met, ringed amber on the day shown.
struct WeekPips: View {
    let values: [Double?]
    let days: [LocalDay]
    let marked: LocalDay
    let today: LocalDay
    var small = false
    // Seven pips built right here in body, with no ForEach: inside a ViewThatFits, iPadOS sizes
    // the options on its background renderer, which ran ForEach's main-actor row closure off the
    // main thread and stopped Mira (Dec 18, turning the iPad on a calendar day).
    var body: some View {
        HStack(spacing: small ? 3 : 4) {
            if days.count > 0 { pip(0) }
            if days.count > 1 { pip(1) }
            if days.count > 2 { pip(2) }
            if days.count > 3 { pip(3) }
            if days.count > 4 { pip(4) }
            if days.count > 5 { pip(5) }
            if days.count > 6 { pip(6) }
        }
    }

    private func pip(_ i: Int) -> some View {
        let d = days[i]
        let v = i < values.count ? values[i] : nil
        let met = (v ?? 0) > 0
        let off = v == nil
        let edge: Color? = d == marked ? MiraTheme.accent
            : (!off && !met && d <= today) ? MiraTheme.faint.opacity(0.55)
            : (!off && !met) ? MiraTheme.faint.opacity(0.35) : nil
        return Text(d.weekday.initial)
            .font(MiraTheme.Fonts.inter(9.5).weight(.semibold))
            .foregroundStyle(met ? MiraTheme.paper : off ? MiraTheme.pencil2 : MiraTheme.sub)
            .frame(width: small ? 14 : 18, height: small ? 18 : 22)
            .background(met ? MiraTheme.ink : .clear, in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(edge ?? .clear, lineWidth: d == marked ? 1.5 : 1))
    }
}

/// The Habits card on a calendar day (prototype `habitsDay` in rows): ring, italic title, how it's
/// going, the rhythm in small caps, and the week's pips. The habits are those due that day, and
/// "done" means met by its goal (architect 5, `Queries.habitsMet`), as Today and Close out count.
struct CalHabitsCard: View {
    let day: LocalDay
    let today: LocalDay
    /// How many show until "+N more"; nil on the iPhone's Habits view, which is all habits.
    var limit: Int? = 6
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    @State private var all = false

    var body: some View {
        let _ = session.revision
        let q = session.queries
        let habits = day > today ? q.habitsDue(on: day) : q.habitsMet(on: day).due
        let shown = all ? habits : limit.map { Array(habits.prefix($0)) } ?? habits
        let weekStart = session.weekStart
        let days = (0..<7).map { day.startOfWeek(weekStart).adding(days: $0) }
        Card {
            HStack(alignment: .firstTextBaseline) {
                Text("Habits").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                Spacer()
                Button("All") { session.opening = .habits; openPlace(.vision) }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
            if habits.isEmpty {
                Text(q.habits().isEmpty ? "No habits yet." : "Nothing due this day.").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub).padding(.vertical, 6)
            }
            VStack(spacing: 0) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { i, h in
                    row(h, last: i == shown.count - 1, days: days)
                }
            }
            .padding(.top, 4)
            if shown.count < habits.count {
                MoreButton(count: habits.count - shown.count, size: 12, spoken: "\(habits.count - shown.count) more habits") { all = true }
            }
        }
    }

    private func row(_ h: Habit, last: Bool, days: [LocalDay]) -> some View {
        let q = session.queries
        let st = q.stats(for: h, today: min(day, today), weekStart: session.weekStart)
        let future = day > today
        let done = !future && q.isMet(h, on: day)
        let value = h.valuesByDay[day] ?? 0
        let progress: Double = future ? 0 : done ? 1 : day == today ? st.progress : h.rhythm.isAmount ? min(1, value / max(1, h.rhythm.dailyGoal)) : 0
        // The ring is a button only when a tap logs something: today, a habit she ticks, not an
        // amount (prototype calendar.js:252). Otherwise it is a plain ring (UI 2).
        let logs = day == today && h.source == .manual && !h.rhythm.isAmount
        let ring = CalRing(progress: progress, done: done, expected: future)
        // The habit's name opens the habit.
        let title = Button { session.opening = .habit(h.id); openPlace(.vision) } label: {
            EmojiTitle(h.title).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink).lineLimit(1)
        }
        .buttonStyle(.plain)
        .miraHover(.wash, radius: 6)
        // One meta line in Week's words: "Every day · not yet", "Once a week · none yet this
        // week" (UI review 3; final recheck: Day said "0 of 1 this week" where Week said that).
        let meta = Text([HabitPeriod.rhythm(h.rhythm, unit: h.unit), sub(h, st, done: done, future: future)]
                            .filter { !$0.isEmpty }.joined(separator: " · "))
            .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(1)
        let ringView = Group {
            if logs {
                Button { session.perform { $0.log(h, on: today) } } label: { ring }
                    .buttonStyle(PressScale())
                    .accessibilityLabel(done ? "Log \(h.title) again" : "Log \(h.title)")
                    .sensoryFeedback(.success, trigger: done) { !$0 && $1 }
            } else {
                ring.accessibilityElement().accessibilityLabel("\(h.title), \(future ? "not yet" : done ? "done" : "not done")")
            }
        }
        let pips = WeekPips(values: st.week, days: days, marked: day, today: today, small: true)
        // One layout for every row: the week's letters straight under the name, then its line,
        // never beside one row and under the next (UI final recheck 3; astrid's dark-mode Day).
        return HStack(alignment: .top, spacing: 12) {
            ringView
            VStack(alignment: .leading, spacing: 3) { title; pips; meta }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
    }

    private func sub(_ h: Habit, _ st: HabitStats, done: Bool, future: Bool) -> String {
        if future { return "" }
        switch h.rhythm {
        case .amountPerDay(let goal):
            let v = day == today ? st.todayValue : (h.valuesByDay[day] ?? 0)
            return v >= goal ? "done" : day == today ? "\(Int(goal - v).formatted()) to go" : "\(Int(v).formatted()) of \(Int(goal).formatted())"
        case .timesPerWeek:
            return HabitPeriod.week(h.rhythm, metDays: 0, dueDays: 0, times: st.countThisWeek)
        default:
            if day == today { return st.streak > 1 ? "\(st.streak) days" : done ? "done today" : "not yet" }
            return done ? "done" : "skipped"
        }
    }
}

// MARK: - Header

/// The calendar header (prototype `head`). iPad and Mac: Day Week Month Year on the left, the
/// view picker and the calendars gear on the right; under them the neighbours either side of the
/// title, a kicker over it. iPhone (designer 3, `cph-r1`): ‹, the title with an amber dot when it
/// is now and ⌄, ›, then "Today" and a view pill that opens the View sheet; under that the
/// scale words with the highlighter, the same section tabs as iPad.
struct CalHeader: View {
    @Binding var scale: CalendarView.Period
    let scales: [(CalendarView.Period, String)]
    let views: [(id: String, label: String)]
    let view: String
    let pickView: (String) -> Void
    let kicker: String
    let isNow: Bool
    let title: String
    let prev: String
    let next: String
    let phone: Bool
    let goPrev: () -> Void
    let goNext: () -> Void
    let goToday: () -> Void
    /// Where New event starts: the day on screen.
    let day: LocalDay
    let jump: () -> Void
    let settings: () -> Void
    let openViews: () -> Void

    var body: some View {
        if phone { phoneHead } else { wideHead }
    }

    private var viewLabel: String { views.first { $0.id == view }?.label ?? view }

    private var phoneHead: some View {
        VStack(alignment: .leading, spacing: 10) {
            // One row where it fits; at the largest sizes the view switch goes under the title,
            // which keeps "Dec 21–27" whole instead of "Dec 21…" (UI recheck R5).
            Fits {
                HStack(spacing: 0) { periodTitle; Spacer(minLength: 4); periodControls }
            } narrow: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 0) { periodTitle; Spacer(minLength: 0) }
                    HStack(spacing: 0) { Spacer(minLength: 0); periodControls }
                }
            }
            HStack(spacing: 8) {
                SectionTabs(scales, selection: $scale, size: 19)
                Spacer(minLength: 0)
                NewEventButton(day: day)
            }
        }
        .padding(.bottom, 14)
    }

    private var periodTitle: some View {
        HStack(spacing: 0) {
            arrow(.chevL, action: goPrev).accessibilityLabel("Previous: \(prev)")
            Button(action: jump) {
                HStack(spacing: 6) {
                    if isNow { BreathDot(size: 6, color: MiraTheme.accent) }
                    Text(title).font(MiraTheme.Fonts.serifItalic(23)).foregroundStyle(MiraTheme.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    LineIcon(.chev, size: 15).foregroundStyle(MiraTheme.faint)
                }
                .padding(.horizontal, 2).frame(minHeight: 36).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(kicker.isEmpty ? title : "\(title), \(kicker)")
            .accessibilityHint("Jump to a date")
            arrow(.chevR, action: goNext).accessibilityLabel("Next: \(next)")
        }
    }

    private var periodControls: some View {
        HStack(spacing: 0) {
            if !isNow {
                Button("Today", action: goToday).buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    .padding(.trailing, 6).fixedSize()
            }
            Button(action: openViews) {
                HStack(spacing: 4) {
                    Text(viewLabel).font(MiraTheme.Fonts.inter(13).weight(.semibold)).lineLimit(1)
                    LineIcon(.chev, size: 12)
                }
                .foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 12).frame(minHeight: 32)
                .background(MiraTheme.paper2, in: Capsule())
                .fixedSize()
            }
            .buttonStyle(PressScale())
            .accessibilityLabel("View: \(viewLabel)")
        }
    }

    private func arrow(_ icon: MiraIcon, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LineIcon(icon, size: 17).foregroundStyle(MiraTheme.sub).frame(width: 34, height: 36).contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
    }

    private var wideHead: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                SectionTabs(scales, selection: $scale)
                Spacer(minLength: 8)
                MiraSegment(views.map { MiraSegment.Option($0.id, $0.label) }, selection: Binding(get: { view }, set: pickView))
                    .fixedSize()
                Button(action: settings) {
                    LineIcon(.gear, size: 17).foregroundStyle(MiraTheme.sub)
                        .frame(width: 36, height: 36)
                        .background(MiraTheme.paper2, in: Circle())
                }
                .buttonStyle(PressScale())
                .miraHover(.lift, radius: 18)
                .accessibilityLabel("Calendars")
            }
            HStack(alignment: .bottom, spacing: 2) {
                navButton(prev, icon: .chevL, leading: true, action: goPrev).accessibilityLabel("Previous: \(prev)")
                Button(action: jump) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            if isNow { BreathDot(size: 6, color: MiraTheme.accent) }
                            Text(kicker.uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.4)
                                .foregroundStyle(isNow ? MiraTheme.accent : MiraTheme.sub)
                        }
                        .opacity(kicker.isEmpty ? 0 : 1)
                        HStack(spacing: 8) {
                            Text(title).font(MiraTheme.Fonts.serifItalic(38)).foregroundStyle(MiraTheme.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            LineIcon(.chev, size: 20).foregroundStyle(MiraTheme.faint)
                        }
                    }
                    .padding(.horizontal, 10).padding(.top, 2).padding(.bottom, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .miraHover(.wash, radius: 10)
                .accessibilityHint("Jump to a date")
                navButton(next, icon: .chevR, leading: false, action: goNext).accessibilityLabel("Next: \(next)")
                if !isNow {
                    Button("Today", action: goToday).buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                        .fixedSize()
                        .padding(.leading, 6).padding(.bottom, 8)
                }
                Spacer(minLength: 0)
                NewEventButton(day: day).padding(.bottom, 8)
            }
        }
        .padding(.bottom, 18)
    }

    private func navButton(_ label: String, icon: MiraIcon, leading: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if leading { LineIcon(icon, size: 16) }
                Text(label).font(MiraTheme.Fonts.serifItalic(15)).lineLimit(1).fixedSize()
                if !leading { LineIcon(icon, size: 16) }
            }
            .foregroundStyle(MiraTheme.sub)
            .padding(.horizontal, 8).frame(height: 34)
            .contentShape(Capsule())
        }
        .buttonStyle(PressScale())
        .miraHover(.wash, radius: 17)
        .padding(.bottom, 6)
    }
}

/// Plain card section header used across the calendar: italic serif title, a meta line, a trailing button.
struct CalCardHead<Trailing: View>: View {
    let title: String
    var meta: String = ""
    @ViewBuilder var trailing: Trailing
    init(_ title: String, meta: String = "", @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.meta = meta
        self.trailing = trailing()
    }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if meta.isEmpty {
                name
                Spacer(minLength: 0)
            } else {
                // The count goes under the title when there's no room beside it, never "15 to…".
                Fits {
                    HStack(alignment: .firstTextBaseline, spacing: 10) { name; count.lineLimit(1) }
                } narrow: {
                    VStack(alignment: .leading, spacing: 1) { name; count.lineLimit(2).fixedSize(horizontal: false, vertical: true) }
                }
            }
            trailing
        }
        .padding(.bottom, 6)
    }
    private var name: some View { Text(title).font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink) }
    private var count: some View { Text(meta).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub) }
}

extension LocalDay {
    var weekdayName: String { Weekday.name(weekday) }
    var shortLabel: String { "\(String(Weekday.name(weekday).prefix(3))), \(Labels.shortMonthName(month)) \(day)" }
    var longLabel: String { "\(Weekday.name(weekday)), \(Labels.monthName(month)) \(day)" }
}

/// "today", "tomorrow", "in 4 days", "2 weeks ago": the shared words (`RelativeDay`).
func relativeWords(_ day: LocalDay, today: LocalDay) -> String { RelativeDay.words(day, today: today) }

/// The calendars gear: which device calendars show, and the week's first day.
struct CalendarsSheet: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        // Scrolls: iCloud often brings 8 to 12 calendars, and the week settings sit under them.
        ScrollView {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Calendars").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .dark, small: true)).keyboardShortcut(.defaultAction)
            }
            // The same list as Settings and the welcome: colour dots, grouped by account (UI 15).
            if let connections, connections.calendar.hasAccess {
                if connections.calendar.calendars().isEmpty {
                    Text("No calendars on this device.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                } else {
                    CalendarSwitchList()
                }
            } else {
                Text("Show your calendar events beside your plans. Mira never copies them.")
                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                    .fixedSize(horizontal: false, vertical: true)
                ConnectCalendarButton()
            }
            // The same three days as Settings › Planner, so a Saturday week shows as picked here.
            ChoiceRow(title: "Weeks start on", options: [(Weekday.monday, "Monday"), (Weekday.sunday, "Sunday"), (Weekday.saturday, "Saturday")],
                      selection: Binding(get: { session.pref(\.weekStart).wrappedValue },
                                         set: { w in
                                             session.pref(\.weekStart).wrappedValue = w
                                             session.toasts.show(message: "Weeks start on \(w.fullName)")
                                         }))
            VStack(alignment: .leading, spacing: 8) {
                Text("Weekly reset day").font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                ResetDayPicker()
            }
        }
        .padding(24)
        }
        .background(MiraTheme.paper)
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Anytime and Inbox on iPhone

/// iPhone's "Anytime 12 · Inbox 6 ›" under the week header (designer 11, `phone-mid-_calendar_week`).
struct TrayPill: View {
    let open: () -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        let _ = session.revision
        let a = session.queries.anytime().count, i = session.queries.inbox().count
        Button(action: open) {
            HStack(spacing: 5) {
                Text("Anytime \(a) · Inbox \(i)").font(MiraTheme.Fonts.serifItalic(15))
                LineIcon(.chevR, size: 12)
            }
            .foregroundStyle(MiraTheme.ink)
            .padding(.horizontal, 14).frame(minHeight: 32)
            .background(MiraTheme.card, in: Capsule())
            .overlay(Capsule().strokeBorder(MiraTheme.line))
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("Anytime \(a), Inbox \(i)")
    }
}

/// The tray's lines on iPhone, in a sheet: tap one to move it to a day.
struct TraySheet: View {
    var week: [LocalDay] = []
    @Environment(MiraSession.self) private var session
    var body: some View {
        let _ = session.revision
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SheetHeader("Anytime and Inbox") { Text("Tap one to give it a day.") }
                WeekTrayRows(anytime: session.queries.anytime(), inbox: session.queries.inbox(), week: week, first: 20)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .miraSheet(.small)
    }
}
