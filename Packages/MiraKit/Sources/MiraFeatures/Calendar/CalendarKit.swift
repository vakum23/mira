import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - What a calendar day holds

/// One timed or untimed line on a calendar day, from Mira or a device calendar.
struct CalLine: Identifiable {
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
        var out: [CalLine] = []
        for t in things(on: day, events: events) {
            switch t {
            case .item(let i):
                let glyph: CalLine.Glyph = i.kind == .event ? .event : i.isOccurrence ? .loop : .task
                var sub = i.entry.project?.title
                if sub == nil, !i.entry.body.isEmpty { sub = i.entry.body.components(separatedBy: "\n").first }
                out.append(CalLine(id: i.id, title: i.title, sub: sub, start: i.startMinute, duration: i.durationMinutes ?? 30,
                                   glyph: glyph, done: i.isDone, isBand: (i.durationMinutes ?? 0) >= 240, repeats: i.isOccurrence, thing: t))
            case .event(let e):
                guard e.extraDays == 0 else { continue }
                out.append(CalLine(id: t.id, title: e.title, sub: e.calendarTitle, start: e.startMinute, duration: e.durationMinutes ?? 60,
                                   glyph: .event, isBand: (e.durationMinutes ?? 0) >= 240, thing: t))
            }
        }
        for r in queries.routineProgress(on: day) {
            guard let t = r.routine.timeMinute else { continue }
            out.append(CalLine(id: "routine-\(r.routine.id)-\(day.iso)", title: r.routine.title,
                               sub: r.total == 0 ? nil : "\(r.total) steps", start: t, duration: max(15, r.total * 10),
                               glyph: .routine, done: r.total > 0 && r.done == r.total, routine: r.routine))
        }
        return out.sorted { ($0.start ?? -1) < ($1.start ?? -1) }
    }

    func spans(from start: LocalDay, through end: LocalDay, events: [CalendarEvent]) -> [CalSpan] {
        events.filter { $0.extraDays > 0 }.map { e in
            CalSpan(id: e.id, title: e.title, from: e.day, to: e.day.adding(days: e.extraDays), event: e)
        }.filter { $0.to >= start && $0.from <= end }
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

/// A glyph for a calendar line: ● event, ☐ task, ↻ repeat, ≡ routine.
struct LineGlyph: View {
    let glyph: CalLine.Glyph
    var done = false
    var size: CGFloat = 11
    var body: some View {
        switch glyph {
        case .event: Circle().fill(MiraTheme.ink).frame(width: size * 0.55, height: size * 0.55).frame(width: size + 4)
        case .task: TaskSquare(done: done, size: size + 4)
        case .loop: LineIcon(.loop, size: size + 1).foregroundStyle(MiraTheme.ink)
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
            Circle().stroke(Color(miraHex: expected ? "#D3C9B9" : "#ECE5DA"),
                            style: StrokeStyle(lineWidth: 3 * s, dash: expected ? [3 * s, 4 * s] : []))
                .padding(4 * s)
            if progress > 0 && !done {
                Circle().trim(from: 0, to: min(1, progress))
                    .stroke(Color(miraHex: "#5A5148"), style: StrokeStyle(lineWidth: 3 * s, lineCap: .round))
                    .rotationEffect(.degrees(-90)).padding(4 * s)
            }
            if done {
                Circle().fill(Color(miraHex: "#3A332C")).padding(7 * s)
                TickShape().stroke(.white, style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round, lineJoin: .round))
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
            : (!off && !met && d <= today) ? MiraTheme.line
            : (!off && !met) ? Color(miraHex: "#DCD2C3") : nil
        return Text(d.weekday.initial)
            .font(MiraTheme.Fonts.inter(9.5).weight(.semibold))
            .foregroundStyle(met ? MiraTheme.paper : off ? Color(miraHex: "#D6CDBF") : MiraTheme.faint)
            .frame(width: small ? 14 : 18, height: small ? 18 : 22)
            .background(met ? MiraTheme.ink : .clear, in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(edge ?? .clear, lineWidth: d == marked ? 1.5 : 1))
    }
}

/// The Habits card on a calendar day (prototype `habitsDay` in rows): ring, italic title, how it's
/// going, the rhythm in small caps, and the week's pips.
struct CalHabitsCard: View {
    let day: LocalDay
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace

    var body: some View {
        let _ = session.revision
        let habits = session.queries.habits().filter { !$0.isPaused }
        let weekStart = session.weekStart
        let days = (0..<7).map { day.startOfWeek(weekStart).adding(days: $0) }
        Card {
            HStack(alignment: .firstTextBaseline) {
                Text("Habits").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                Spacer()
                Button("All") { openPlace(.vision) }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
            if habits.isEmpty {
                Text("No habits yet.").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub).padding(.vertical, 6)
            }
            VStack(spacing: 0) {
                ForEach(Array(habits.enumerated()), id: \.element.id) { i, h in
                    let st = session.queries.stats(for: h, today: min(day, today), weekStart: weekStart)
                    let future = day > today
                    let done = !future && (day == today ? st.isDoneToday : (h.valuesByDay[day] ?? 0) > 0)
                    let ring = Button {
                        guard day == today, h.source == .manual, !h.rhythm.isAmount else { return }
                        session.perform { $0.log(h, on: today) }
                    } label: {
                        CalRing(progress: future ? 0 : (day == today ? st.progress : (done ? 1 : 0)), done: done, expected: future)
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel("Log \(h.title)")
                    .sensoryFeedback(.success, trigger: done) { !$0 && $1 }
                    let words = VStack(alignment: .leading, spacing: 1) {
                        Text(h.title).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        Text(sub(h, st, done: done, future: future)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                        Text(h.rhythm.label(unit: h.unit).uppercased()).font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1)
                            .foregroundStyle(MiraTheme.faint).lineLimit(1)
                    }
                    let pips = WeekPips(values: st.week, days: days, marked: day, today: today, small: true)
                    Fits {
                        HStack(spacing: 12) { ring; words.fixedSize(); Spacer(minLength: 8); pips }
                    } narrow: {
                        HStack(alignment: .top, spacing: 12) {
                            ring
                            VStack(alignment: .leading, spacing: 6) { words; pips }
                            Spacer(minLength: 0)
                        }
                    }
                    .padding(.vertical, 9)
                    .overlay(alignment: .bottom) { if i < habits.count - 1 { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
                }
            }
            .padding(.top, 4)
        }
    }

    private func sub(_ h: Habit, _ st: HabitStats, done: Bool, future: Bool) -> String {
        if future { return "" }
        switch h.rhythm {
        case .amountPerDay(let goal):
            let v = day == today ? st.todayValue : (h.valuesByDay[day] ?? 0)
            return v >= goal ? "done" : day == today ? "\(Int(goal - v).formatted()) to go" : "\(Int(v).formatted()) of \(Int(goal).formatted())"
        case .timesPerWeek(let n):
            return "\(st.countThisWeek) of \(n) this week"
        default:
            if day == today { return st.streak > 1 ? "\(st.streak) days" : done ? "done today" : "not yet" }
            return done ? "done" : "skipped"
        }
    }
}

// MARK: - Header

/// The calendar header (prototype `head`): Day Week Month Year on the left, the view picker and the
/// calendars gear on the right; under them the neighbours either side of the title, a kicker over it.
struct CalHeader<Scale: Hashable, View2: Hashable>: View {
    @Binding var scale: Scale
    let scales: [(Scale, String)]
    @Binding var view: View2
    let views: [(View2, String)]
    let kicker: String
    let isNow: Bool
    let title: String
    let prev: String
    let next: String
    let phone: Bool
    let goPrev: () -> Void
    let goNext: () -> Void
    let goToday: () -> Void
    let jump: () -> Void
    let settings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: phone ? 8 : 14) {
            HStack(spacing: 16) {
                if phone {
                    MiraSegment(scales.map { MiraSegment.Option($0.0, $0.1) }, selection: $scale, small: true)
                } else {
                    SectionTabs(scales, selection: $scale)
                }
                Spacer(minLength: 8)
                if !phone {
                    MiraSegment(views.map { MiraSegment.Option($0.0, $0.1) }, selection: $view)
                        .fixedSize()
                }
                Button(action: settings) {
                    LineIcon(.gear, size: 17).foregroundStyle(MiraTheme.sub)
                        .frame(width: phone ? 32 : 36, height: phone ? 32 : 36)
                        .background(MiraTheme.paper2, in: Circle())
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("Calendars")
            }
            HStack(alignment: .bottom, spacing: 2) {
                navButton(prev, icon: .chevL, leading: true, action: goPrev).accessibilityLabel("Previous: \(prev)")
                Button(action: jump) {
                    VStack(alignment: phone ? .center : .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            if isNow { BreathDot(size: 6, color: MiraTheme.accent) }
                            Text(kicker.uppercased()).font(MiraTheme.Fonts.kicker).tracking(1.4)
                                .foregroundStyle(isNow ? MiraTheme.accent : MiraTheme.sub)
                        }
                        .opacity(kicker.isEmpty ? 0 : 1)
                        HStack(spacing: 8) {
                            Text(title).font(MiraTheme.Fonts.serifItalic(phone ? 25 : 38)).foregroundStyle(MiraTheme.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            LineIcon(.chev, size: phone ? 16 : 20).foregroundStyle(MiraTheme.faint)
                        }
                    }
                    .padding(.horizontal, phone ? 4 : 10).padding(.top, 2).padding(.bottom, 4)
                    .frame(maxWidth: phone ? .infinity : nil)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Jump to a date")
                navButton(next, icon: .chevR, leading: false, action: goNext).accessibilityLabel("Next: \(next)")
                if !isNow {
                    Button("Today", action: goToday).buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                        .padding(.leading, 6).padding(.bottom, 8)
                }
                if !phone { Spacer(minLength: 0) }
            }
            if phone {
                MiraSegment(views.map { MiraSegment.Option($0.0, $0.1) }, selection: $view, small: true)
            }
        }
        .padding(.bottom, phone ? 10 : 18)
    }

    private func navButton(_ label: String, icon: MiraIcon, leading: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if leading { LineIcon(icon, size: 16) }
                if !phone { Text(label).font(MiraTheme.Fonts.serifItalic(15)).lineLimit(1) }
                if !leading { LineIcon(icon, size: 16) }
            }
            .foregroundStyle(MiraTheme.sub)
            .padding(.horizontal, 8).frame(height: 34)
            .contentShape(Capsule())
        }
        .buttonStyle(PressScale())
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
            Text(title).font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
            if !meta.isEmpty { Text(meta).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub).lineLimit(1) }
            Spacer(minLength: 0)
            trailing
        }
        .padding(.bottom, 6)
    }
}

extension LocalDay {
    var weekdayName: String { Weekday.name(weekday) }
    var shortLabel: String { "\(String(Weekday.name(weekday).prefix(3))), \(Labels.shortMonthName(month)) \(day)" }
    var longLabel: String { "\(Weekday.name(weekday)), \(Labels.monthName(month)) \(day)" }
}

/// "today", "tomorrow", "in 4 days", "2 weeks ago", as the calendar kicker says it.
func relativeWords(_ day: LocalDay, today: LocalDay) -> String {
    let n = today.days(until: day)
    switch n {
    case 0: return "today"
    case 1: return "tomorrow"
    case -1: return "yesterday"
    case 2..<14: return "in \(n) days"
    case 14..<60: return "in \(Int((Double(n) / 7).rounded())) weeks"
    case 60...: return "in \(Int((Double(n) / 30.4).rounded())) months"
    case -13 ... -2: return "\(-n) days ago"
    default: return "\(Int((Double(-n) / 7).rounded())) weeks ago"
    }
}

/// The calendars gear: which device calendars show, and the week's first day.
struct CalendarsSheet: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        let hidden = session.queries.hiddenCalendarIDs()
        // Scrolls: iCloud often brings 8 to 12 calendars, and the week settings sit under them.
        ScrollView {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Calendars").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .dark, small: true)).keyboardShortcut(.defaultAction)
            }
            if let connections, connections.calendar.hasAccess {
                ForEach(connections.calendar.calendars()) { cal in
                    SwitchRow(title: cal.title, isOn: Binding(get: { !hidden.contains(cal.id) }, set: { on in
                        session.perform { $0.setHidden(!on, calendarID: cal.id, title: cal.title) }
                    }))
                }
            } else {
                Text("Show your calendar events beside your plans. Mira never copies them.")
                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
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
