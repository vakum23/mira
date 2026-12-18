import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - Day

/// One day: Agenda (a list) or Blocks (the schedule), with that day's habits.
struct DayPage: View {
    let day: LocalDay
    let today: LocalDay
    let style: CalendarView.DayStyle
    let reader: CalendarReader
    let open: (CalendarThing) -> Void
    let add: () -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let events = reader.events(from: day, through: day)
        let things = reader.things(on: day, events: events)
        let allDay = things.filter { $0.startMinute == nil }
        let timed = things.filter { $0.startMinute != nil }

        Card(warm: true) {
            CardHeader(day == today ? "Today" : Labels.day(day, today: today), detail: count(things)) {
                Button(action: add) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(MiraTheme.ink)
                        .frame(width: 30, height: 30)
                        .background(MiraTheme.chip, in: Circle())
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("Add to this day")
            }
            if things.isEmpty {
                Text("Nothing planned.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            ForEach(allDay) { row($0) }
            switch style {
            case .agenda:
                ForEach(timed) { row($0) }
            case .blocks:
                if !timed.isEmpty {
                    ScheduleView(blocks: timed.compactMap(block), now: day == today ? session.minuteNow() : nil,
                                 onToggle: { b in
                                     if case .item(let i)? = timed.first(where: { $0.id == b.id }) { toggle(i) }
                                 },
                                 onOpen: { b in
                                     if let t = timed.first(where: { $0.id == b.id }) { open(t) }
                                 })
                }
            }
        }
        DayHabitsRow(day: day)
    }

    private func row(_ t: CalendarThing) -> some View {
        ThingRow(thing: t, toggle: toggle, open: open)
    }

    private func toggle(_ item: DayItem) {
        session.perform { $0.toggleDone(item.entry, on: item.day) }
    }

    private func block(_ t: CalendarThing) -> ScheduleBlock? {
        switch t {
        case .item(let i): return ScheduleBlock(i)
        case .event(let e):
            guard let start = e.startMinute else { return nil }
            let d = e.durationMinutes ?? 60
            return ScheduleBlock(id: t.id, title: e.title, detail: e.calendarTitle, startMinute: start,
                                 durationMinutes: d, kind: .event, isBand: d >= 240)
        }
    }

    private func count(_ things: [CalendarThing]) -> String? {
        let tasks = things.compactMap { t -> DayItem? in if case .item(let i) = t, i.kind == .task { return i } else { return nil } }
        guard !tasks.isEmpty else { return nil }
        return "\(tasks.filter(\.isDone).count) of \(tasks.count) done"
    }
}

/// The day's habits, done or not, as small rings. Tapping logs the habit for that day.
struct DayHabitsRow: View {
    let day: LocalDay
    @Environment(MiraSession.self) private var session

    var body: some View {
        let habits = session.queries.habits().filter { !$0.isPaused }
        if !habits.isEmpty {
            Card {
                CardHeader("Habits")
                FlowLayout(spacing: 14, rowSpacing: 12) {
                    ForEach(habits) { h in
                        let done = (h.valuesByDay[day] ?? 0) > 0
                        Button {
                            session.perform { $0.log(h, on: day) }
                        } label: {
                            HStack(spacing: 6) {
                                HabitRing(progress: done ? 1 : 0, lineWidth: 3) {
                                    if done { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(MiraTheme.accent) }
                                }
                                .frame(width: 22, height: 22)
                                Text(h.title).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.ink)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(h.source == .health)
                        .accessibilityValue(done ? "Done" : "Not done")
                    }
                }
            }
        }
    }
}

// MARK: - Week

/// A week: Spread (a card per day) or List (one list, day by day).
struct WeekPage: View {
    let start: LocalDay
    let today: LocalDay
    let style: CalendarView.WeekStyle
    let reader: CalendarReader
    let open: (CalendarThing) -> Void
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let events = reader.events(from: start, through: start.adding(days: 6))
        let days = (0..<7).map { start.adding(days: $0) }

        switch style {
        case .spread:
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top),
                                     count: sizeClass == .compact ? 1 : 2), spacing: 14) {
                ForEach(days, id: \.self) { d in
                    Card(warm: d == today) {
                        dayTitle(d)
                        let things = reader.things(on: d, events: events)
                        if things.isEmpty {
                            Text("Free").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
                        }
                        ForEach(things) { ThingRow(thing: $0, toggle: toggle, open: open) }
                    }
                }
            }
        case .list:
            Card {
                ForEach(days, id: \.self) { d in
                    let things = reader.things(on: d, events: events)
                    dayTitle(d)
                    if things.isEmpty {
                        Text("Free").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
                    }
                    ForEach(things) { ThingRow(thing: $0, toggle: toggle, open: open) }
                    if d != days.last { Divider().overlay(MiraTheme.line) }
                }
            }
        }
        WeekTray(open: open)
    }

    private func dayTitle(_ d: LocalDay) -> some View {
        Button { openDay(d) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Weekday.name(d.weekday)).font(MiraTheme.Fonts.bodyStrong).foregroundStyle(MiraTheme.ink)
                Text("\(Labels.shortMonthName(d.month)) \(d.day)").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                if d == today { Chip("Today", kind: .due) }
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggle(_ item: DayItem) {
        session.perform { $0.toggleDone(item.entry, on: item.day) }
    }
}

/// Anytime and Inbox, folded under the week, ready to plan.
struct WeekTray: View {
    let open: (CalendarThing) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    @State private var isOpen = false
    @State private var moving: Entry?

    var body: some View {
        let anytime = session.queries.anytime()
        let inbox = session.queries.inbox()
        Card {
            Button {
                withAnimation(MiraTheme.Motion.spring) { isOpen.toggle() }
            } label: {
                HStack {
                    Text("Anytime \(anytime.count) · Inbox \(inbox.count)")
                        .font(MiraTheme.Fonts.calloutStrong)
                        .foregroundStyle(MiraTheme.ink)
                    Spacer()
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(MiraTheme.sub)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isOpen {
                FieldLabel("Anytime")
                FlowLayout(spacing: 6) {
                    ForEach(anytime.prefix(9)) { e in
                        ChipButton(e.title) { moving = e }
                    }
                }
                if !inbox.isEmpty {
                    FieldLabel("Inbox")
                    FlowLayout(spacing: 6) {
                        ForEach(inbox.prefix(8)) { e in
                            ChipButton(e.title) { moving = e }
                        }
                    }
                    Button("Sort the Inbox") { openPlace(.inbox) }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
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
}

// MARK: - Month

/// A month: Grid (days with dots; on iPhone the chosen day's items show below) or Due
/// (project deadlines, soonest first).
struct MonthPage: View {
    let month: LocalDay
    let selected: LocalDay
    let today: LocalDay
    let style: CalendarView.MonthStyle
    let reader: CalendarReader
    let open: (CalendarThing) -> Void
    let select: (LocalDay) -> Void
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let last = month.adding(days: LocalDay.daysIn(month: month.month, year: month.year) - 1)
        switch style {
        case .grid:
            let events = reader.events(from: month, through: last)
            Card {
                weekdayHeader
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, d in
                        if let d {
                            cell(d, things: reader.things(on: d, events: events))
                        } else {
                            Color.clear.frame(height: cellHeight)
                        }
                    }
                }
            }
            if sizeClass == .compact {
                let things = reader.things(on: selected, events: events)
                Card {
                    CardHeader(Labels.day(selected, today: today)) {
                        Button("Open day") { openDay(selected) }
                            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    }
                    if things.isEmpty {
                        Text("Nothing planned.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
                    }
                    ForEach(things) { t in
                        ThingRow(thing: t, toggle: { i in session.perform { $0.toggleDone(i.entry, on: i.day) } }, open: open)
                    }
                }
            }
        case .due:
            DueList(range: today...today.adding(days: 365), today: today)
        }
    }

    private var cellHeight: CGFloat { sizeClass == .compact ? 44 : 92 }

    private var cells: [LocalDay?] {
        let lead = (month.weekday.rawValue - session.weekStart.rawValue + 7) % 7
        let n = LocalDay.daysIn(month: month.month, year: month.year)
        return Array(repeating: nil, count: lead) + (0..<n).map { month.adding(days: $0) }
    }

    private var weekdayHeader: some View {
        HStack(spacing: 4) {
            ForEach(Weekday.ordered(from: session.weekStart), id: \.self) { w in
                Text(w.initial).font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.sub).frame(maxWidth: .infinity)
            }
        }
    }

    private func cell(_ d: LocalDay, things: [CalendarThing]) -> some View {
        Button {
            if sizeClass == .compact { select(d) } else { openDay(d) }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(d.day)")
                    .font(d == today ? MiraTheme.Fonts.calloutStrong : MiraTheme.Fonts.callout)
                    .foregroundStyle(d == today ? MiraTheme.onDark : MiraTheme.ink)
                    .frame(width: 24, height: 24)
                    .background { if d == today { Circle().fill(MiraTheme.dark) } }
                if sizeClass == .compact {
                    HStack(spacing: 2) {
                        ForEach(things.prefix(3)) { _ in Circle().fill(MiraTheme.accent).frame(width: 4, height: 4) }
                    }
                } else {
                    ForEach(things.prefix(3)) { t in
                        Text(t.title).font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    }
                    if things.count > 3 {
                        Text("+\(things.count - 3)").font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.sub)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: cellHeight, maxHeight: cellHeight, alignment: .topLeading)
            .padding(4)
            .background(d == selected && sizeClass == .compact ? MiraTheme.accentSoft : MiraTheme.paper2.opacity(0.5),
                        in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Labels.day(d, today: today)), \(things.count) items")
    }
}

/// Project deadlines and milestones, soonest first, soft or hard labelled.
struct DueList: View {
    let range: ClosedRange<LocalDay>
    let today: LocalDay
    @Environment(MiraSession.self) private var session

    var body: some View {
        let due = session.queries.deadlines(in: range)
        Card {
            CardHeader("Due")
            if due.isEmpty {
                Text("No deadlines ahead.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            ForEach(due) { d in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d.title).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                        if d.milestone != nil {
                            Text(d.project.title).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                        }
                    }
                    Spacer()
                    Chip(d.kind == .hard ? "Hard" : "Soft", kind: d.kind == .hard ? .due : .neutral)
                    Text(Labels.day(d.day, today: today)).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                }
                .frame(minHeight: 34)
            }
        }
    }
}

// MARK: - Year

/// A year: Glance (twelve small months, deadlines marked) or Lists (the master lists).
struct YearPage: View {
    let year: Int
    let today: LocalDay
    let style: CalendarView.YearStyle
    let reader: CalendarReader
    let openMonth: (LocalDay) -> Void
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        switch style {
        case .glance:
            let first = LocalDay(year: year, month: 1, day: 1)!
            let last = LocalDay(year: year, month: 12, day: 31)!
            let due = Set(session.queries.deadlines(in: first...last).map(\.day))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top),
                                     count: sizeClass == .compact ? 2 : 4), spacing: 14) {
                ForEach(1...12, id: \.self) { m in
                    MiniMonth(month: LocalDay(year: year, month: m, day: 1)!, today: today, weekStart: session.weekStart,
                              due: due, openMonth: openMonth, openDay: openDay)
                }
            }
        case .lists:
            MasterListsView()
        }
    }
}

/// A small month for Year › Glance. Deadline days carry a dot.
struct MiniMonth: View {
    let month: LocalDay
    let today: LocalDay
    let weekStart: Weekday
    let due: Set<LocalDay>
    let openMonth: (LocalDay) -> Void
    let openDay: (LocalDay) -> Void

    var body: some View {
        let lead = (month.weekday.rawValue - weekStart.rawValue + 7) % 7
        let n = LocalDay.daysIn(month: month.month, year: month.year)
        let cells: [LocalDay?] = Array(repeating: nil, count: lead) + (0..<n).map { month.adding(days: $0) }
        Card {
            Button { openMonth(month) } label: {
                Text(Labels.monthName(month.month))
                    .font(MiraTheme.Fonts.bodyStrong)
                    .foregroundStyle(month.month == today.month && month.year == today.year ? MiraTheme.accentInk : MiraTheme.ink)
            }
            .buttonStyle(.plain)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 1), count: 7), spacing: 2) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, d in
                    if let d {
                        Button { openDay(d) } label: {
                            Text("\(d.day)")
                                .font(MiraTheme.Fonts.label)
                                .foregroundStyle(d == today ? MiraTheme.onDark : (d < today ? MiraTheme.faint : MiraTheme.ink))
                                .frame(maxWidth: .infinity, minHeight: 18)
                                .background {
                                    if d == today { Circle().fill(MiraTheme.dark) }
                                    else if due.contains(d) { Circle().stroke(MiraTheme.accent, lineWidth: 1.5) }
                                }
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear.frame(height: 18)
                    }
                }
            }
        }
    }
}
