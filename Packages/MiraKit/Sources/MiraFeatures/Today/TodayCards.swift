import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - Ritual

/// The ritual slot (prototype `U.ritual`): Start the day in the morning, a slim intention line once
/// the day has started, Close out in the evening, and Day closed after.
struct RitualCard: View {
    let today: LocalDay
    let minute: Int
    /// Opens a task in its editor: Close out's names open the task (build 14, 5.57).
    var open: (DayItem) -> Void = { _ in }
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?

    var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        let record = session.queries.dayRecord(on: today)
        let prefs = session.preferences
        // Past her close-out time and no event still running or to come (one query, tested).
        let closeDue = session.queries.closeOutDue(on: today, minute: minute, closeFrom: prefs.closeAt,
                                                   calendar: calendarEvents(connections, today))
        Group {
            if record?.closedAt != nil {
                ClosedCard(today: today, record: record)
            } else if prefs.startCardDue(minute: minute) && record?.startedAt == nil && record?.dismissedStart != true {
                StartCard(today: today, minute: minute)
            } else if prefs.closeRitual && closeDue {
                CloseCard(today: today, open: open)
            } else if minute < max(17 * 60, prefs.closeRitual ? prefs.closeAt : 0) && record?.startedAt != nil {
                IntentLine(record: record)
            }
        }
        .miraEntrance(delay: 0.03)
    }
}

/// "Started 8:12" and the intention in hand, on a soft amber strip.
struct IntentLine: View {
    let record: DayRecord?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                LineIcon(.sun, size: 15).foregroundStyle(MiraTheme.Today.sun)
                if let started = record?.startedAt {
                    Text("Started \(Labels.time(minute: Calendar.current.component(.hour, from: started) * 60 + Calendar.current.component(.minute, from: started), withPeriod: false))").font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                }
            }
            // Nothing for an empty field: no "no intention today".
            if let intention = record?.intention, !intention.isEmpty {
                Text("“\(intention)”")
                    .font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(MiraTheme.accentInk).lineSpacing(-2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 13, leading: 18, bottom: 12, trailing: 18))
        .background(LinearGradient(colors: [MiraTheme.Today.warmA, MiraTheme.Today.warmB], startPoint: .leading, endPoint: .trailing),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(MiraTheme.Today.warmRing))
        .accessibilityElement(children: .combine)
    }
}

extension Notification.Name {
    /// Posted when a Start your day or Close out nudge opens the app.
    public static let miraFocusRitual = Notification.Name("mira.focusRitual")
}

/// A one-line field written in hand above a pencil rule, with the dark button beside it.
private struct HandForm: View {
    let placeholder: String
    let button: String
    let action: (String) -> Void
    @Environment(TodayState.self) private var ui
    @FocusState private var focused: Bool
    private var text: Binding<String> { ui.line(button) }

    var body: some View {
        HStack(spacing: 8) {
            // Her line wraps as it grows (build 14 review, 5.99); Return still sends it.
            TextField("", text: ReturnKey.binding(text, onReturn: send), prompt: Text(placeholder).foregroundStyle(MiraTheme.Today.handPlaceholder),
                      axis: .vertical)
                .font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                .textFieldStyle(.plain)
                .focused($focused)
                .submitLabel(.return)
                .frame(minHeight: 40)
                .overlay(alignment: .bottom) { Rectangle().fill(focused ? MiraTheme.accent : MiraTheme.line).frame(height: 1.5) }
                .onSubmit(send)
            Button(button, action: send).buttonStyle(MiraButtonStyle(kind: .dark))
        }
        // Tapping the "Good morning" or "Close out the day" notification lands here, ready to write.
        .onReceive(NotificationCenter.default.publisher(for: .miraFocusRitual)) { _ in focused = true }
    }

    private func send() {
        action(text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines))
        text.wrappedValue = ""
        focused = false
    }
}

private struct RitualShell<Content: View>: View {
    let colors: [Color]
    let ring: Color
    let glow: Color
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(MiraTheme.Metrics.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(stops: [.init(color: colors[0], location: 0), .init(color: colors[1], location: 0.6)],
                                       startPoint: UnitPoint(x: 0.4, y: 0), endPoint: UnitPoint(x: 0.6, y: 1)),
                        in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous).strokeBorder(ring))
            .clipShape(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous))
            .shadow(color: glow, radius: 18, y: 16)
    }
}

/// The connected calendar's timed events on `day`, as the Schedule shows them.
@MainActor func calendarEvents(_ connections: Connections?, _ day: LocalDay) -> [CalendarEvent] {
    // Events that start on the day; the day timeline sorts timed from all-day.
    (connections?.calendar.events(from: day, through: day) ?? []).filter { $0.day == day }
}

/// Start the day: how you slept, the day's size, the top three, then one line for today.
private struct StartCard: View {
    let today: LocalDay
    let minute: Int
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var sleep: Double?
    @State private var breathe = false

    var body: some View {
        let _ = connections?.revision
        let items = session.queries.items(on: today)
        // The one count Today's headers share: the Schedule's events and the to-do list.
        let counts = session.queries.daySummary(on: today, calendar: calendarEvents(connections, today))
        let events = counts.events
        let tasks = items.filter { $0.kind == .task }
        let top = tasks.filter { !$0.isDone }.prefix(3)
        let sleepGoal = session.queries.trackers().first { $0.kind == .sleep }?.goal ?? 8
        let phone = !Device.isPad && !Device.isMac
        RitualShell(colors: [MiraTheme.Today.ritualStart, MiraTheme.card], ring: MiraTheme.Today.warmRing,
                    glow: Color(red: 209 / 255, green: 138 / 255, blue: 38 / 255).opacity(0.25)) {
            HStack(alignment: .top, spacing: 10) {
                RitualTitle("Start the day", "\(Weekday.name(today.weekday)) · \(Labels.time(minute: minute, withPeriod: false))")
                Button { session.perform { $0.dismissStart(today) } } label: {
                    LineIcon(.close, size: 15).foregroundStyle(MiraTheme.faint).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(-8)
                .accessibilityLabel("Hide for today")
            }
            HStack(spacing: 10) {
                if let sleep {
                    cell("Slept", Labels.duration(minutes: Int(sleep)), SleepReading(minutes: sleep, goalHours: sleepGoal).line)
                }
                cell("The day", "\(events) \(events == 1 ? "event" : "events")", counts.tasksLine ?? "no tasks")
            }
            .padding(.top, 10).padding(.bottom, 12)
            if !phone && !top.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Kicker("Top three")
                    ForEach(Array(top), id: \.id) { t in
                        HStack(spacing: 9) {
                            KindGlyph(.task)
                            EmojiTitle(t.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink).ownWords()
                        }
                    }
                }
                .padding(.bottom, 10)
            }
            // Still open from earlier days (build 13: this knew only what Close out had moved).
            let earlier = session.queries.earlierOpen(before: today)
            if !phone && !earlier.isEmpty {
                HStack(spacing: 8) {
                    Chip("\(earlier.count) from earlier", kind: .neutral, icon: .undo)
                    Text(FullDay.names(earlier.map(\.title))).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub).lineLimit(2)
                }
                .padding(.bottom, 10)
            }
            HandForm(placeholder: "one line for today…", button: "Start") { line in
                session.perform { $0.startDay(today, intention: line) }
            }
        }
        .overlay(alignment: .topTrailing) {
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 214 / 255, blue: 130 / 255).opacity(0.6), .clear], center: .center, startRadius: 0, endRadius: 55))
                .frame(width: 110, height: 110).offset(x: 24, y: -24)
                .scaleEffect(breathe ? 1.06 : 1)
                .allowsHitTesting(false)
        }
        .onAppear { if !MiraTheme.Motion.still { withAnimation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true)) { breathe = true } } }
        .task(id: connections?.revision ?? 0) {
            if let h = connections?.health, h.isAvailable { sleep = await h.value(.sleepMinutes, on: today) }
        }
    }

    private func cell(_ k: String, _ n: String, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Kicker(k)
            Text(n).font(MiraTheme.Fonts.serif(22)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.8)
            Text(s).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
        .background(MiraTheme.Today.ritualCell, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(MiraTheme.Today.ritualCellLine))
    }
}

/// Close out's rules a test can read.
enum CloseCardRules {
    /// Still open from earlier shows this many rows before "N more".
    static let earlierShown = 3

    /// A day with no tasks and no habits: Close out shows no count and nothing to move.
    static func isEmptyDay(tasks: Int, habits: Int) -> Bool { tasks == 0 && habits == 0 }
}

/// Close out: what got done, what moves to tomorrow (or is deleted), a line about today.
private struct CloseCard: View {
    let today: LocalDay
    let open: (DayItem) -> Void
    /// "N more" opened under Still open from earlier.
    @State private var allEarlier = false
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.openPlace) private var openPlace

    var body: some View {
        let items = session.queries.items(on: today).filter { $0.kind == .task }
        let done = items.filter(\.isDone)
        let open = items.filter { !$0.isDone }
        let count = session.queries.taskCount(on: today, scope: .all)
        // The one count of habits met (architect 5), as the Calendar's day says it.
        let (metHabits, habits) = session.queries.habitsMet(on: today)
        let habitsDone = metHabits.count
        // A plain warm card, as the prototype's final .ritual-close.
        RitualShell(colors: [MiraTheme.cardWarm, MiraTheme.cardWarm], ring: .clear, glow: .clear) {
            // An empty day isn't told off (build 14, 5.58): no "0 of 0 done", no "Moves to tomorrow".
            let emptyDay = CloseCardRules.isEmptyDay(tasks: count.total, habits: habits.count)
            RitualTitle("Close out", emptyDay ? "" : "\(count.done) of \(count.total) done\(habits.isEmpty ? "" : " · \(habitsDone) of \(habits.count) habits")")
            if done.count > 8 {
                FoldSection("Done today", id: "today.close.done", count: done.count) { doneChips(done).padding(.bottom, 8) }
            } else if !done.isEmpty {
                doneChips(done).padding(.top, 8).padding(.bottom, 12)
            }
            if !emptyDay {
                VStack(alignment: .leading, spacing: 6) {
                    Kicker("Moves to tomorrow")
                    if open.isEmpty {
                        Text("Nothing left open.").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                    }
                    // Everything still open moves when the day closes, so a long list can stay folded.
                    let list = FullDay.split(open, limit: 5)
                    ForEach(list.first, id: \.id, content: openRow)
                    if !list.rest.isEmpty {
                        FoldSection("More to move", id: "today.close.open", count: list.rest.count) {
                            VStack(alignment: .leading, spacing: 6) { ForEach(list.rest, id: \.id, content: openRow) }
                        }
                    }
                }
                .padding(.top, done.isEmpty ? 10 : 0)
                .padding(.bottom, 12)
            }
            // Close out offers what's still open from earlier days too (build 13), as the same
            // rows as today's, three and then "N more" (build 14, 5.57).
            let earlier = session.queries.earlierOpen(before: today)
            if !earlier.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Kicker("Still open from earlier · \(earlier.count)")
                    let shown = allEarlier ? earlier : Array(earlier.prefix(CloseCardRules.earlierShown))
                    ForEach(shown, id: \.id, content: openRow)
                    if !allEarlier && earlier.count > CloseCardRules.earlierShown {
                        Button("\(earlier.count - CloseCardRules.earlierShown) more") { withAnimation(MiraTheme.Motion.ease) { allEarlier = true } }
                            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    }
                    HStack(spacing: 14) {
                        Button("Move to tomorrow") { session.perform { $0.moveAll(earlier, to: .day(today.adding(days: 1))) } }
                        Button("To Anytime") { session.perform { $0.moveAll(earlier, to: .anytime) } }
                    }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
                .padding(.bottom, 12)
            }
            VStack(alignment: .leading, spacing: 4) {
                let unread = session.queries.pages().filter { $0.dayISO == today.iso && $0.hasUnparsedChanges }.count
                if unread > 0 {
                    HStack(spacing: 6) {
                        LineIcon(.pencil, size: 13).foregroundStyle(MiraTheme.sub)
                        Text(unread == 1 ? "1 new page" : "\(unread) new pages").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                        Button("File it") { openPlace(.notebook) }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    }
                }
                let tomorrow = Text(session.queries.tomorrowLine(after: today, calendar: calendarEvents(connections, today.adding(days: 1))))
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                let plan = Button("Plan tomorrow") { session.opening = .day(today.adding(days: 1)); openPlace(.calendar) }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    LineIcon(.chevR, size: 13).foregroundStyle(MiraTheme.sub).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
                    Fits {
                        HStack(spacing: 6) { tomorrow.lineLimit(1); plan }
                    } narrow: {
                        VStack(alignment: .leading, spacing: 4) { tomorrow.fixedSize(horizontal: false, vertical: true); plan }
                    }
                }
            }
            .padding(.bottom, 12)
            HandForm(placeholder: "one line about today…", button: "Close the day") { line in
                session.perform { $0.closeDay(today, note: line) }
            }
        }
        .miraCardShadow()
        .sensoryFeedback(.success, trigger: session.queries.dayRecord(on: today)?.closedAt)
    }

    /// What got done, each name a button that unticks it (build 14, 5.57).
    private func doneChips(_ done: [DayItem]) -> some View {
        FlowRow(spacing: 6) {
            ForEach(done, id: \.id) { t in
                Button { session.tick(t.entry, on: t.day) } label: {
                    HStack(spacing: 5) {
                        LineIcon(.check, size: 12).foregroundStyle(MiraTheme.accent)
                        EmojiTitle(t.title).ownWords()
                    }
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(MiraTheme.Today.ritualCell, in: Capsule())
                    .overlay(Capsule().strokeBorder(MiraTheme.line))
                    .hitArea(minHeight: HitSize.chip)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(t.title), done")
                .accessibilityHint("Unticks it")
            }
        }
    }

    /// One open task: the square box ticks it, the name opens it (build 14, 5.57), and its
    /// answers beside it, or under it where the title needs the room.
    private func openRow(_ t: DayItem) -> some View {
        let density = RowDensity.comfortable
        let title = Button { open(t) } label: {
            EmojiTitle(t.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
                .multilineTextAlignment(.leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens it")
        let box = Check(isDone: t.isDone, size: density.box, label: t.title) { session.tick(t.entry, on: t.day) }
        let answers = HStack(spacing: 8) {
            Button("Tomorrow") {
                session.perform { $0.move(t.entry, to: .day(today.adding(days: 1)), scope: t.isOccurrence ? .thisDayOnly : .everyTime, from: t.day) }
            }
            .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            Button(Commands.deleteWord(repeating: t.isOccurrence, onADay: true)) { session.perform { $0.delete(t.entry, on: t.day) } }
                .buttonStyle(MiraButtonStyle(kind: .link, small: true))
        }
        .fixedSize()
        return HStack(alignment: .top, spacing: density.gap) {
            box.onFirstLine(density)
            Fits {
                HStack(spacing: 8) { title.lineLimit(1); Spacer(minLength: 8); answers }
            } narrow: {
                VStack(alignment: .leading, spacing: 4) { title.lineLimit(2); answers }
            }
        }
        .padding(.vertical, 2)
    }
}

/// A ritual card's title with its line beside it, or under it where there's no room.
private struct RitualTitle: View {
    let title: String
    let line: String
    init(_ title: String, _ line: String) { self.title = title; self.line = line }
    var body: some View {
        let name = Text(title).font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
        let meta = Text(line).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
        if line.isEmpty {
            name
        } else {
            Fits {
                HStack(alignment: .firstTextBaseline, spacing: 10) { name.lineLimit(1); meta.lineLimit(1) }
            } narrow: {
                VStack(alignment: .leading, spacing: 2) { name; meta }
            }
        }
    }
}

/// Day closed: the note, and Reopen.
private struct ClosedCard: View {
    let today: LocalDay
    let record: DayRecord?
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace

    var body: some View {
        Card(warm: true) {
            HStack(spacing: 10) {
                // A plain tick, not a box: nothing here looks tappable that isn't (build 13 release gate).
                LineIcon(.check, size: 18, weight: 2.4).foregroundStyle(MiraTheme.accentInk).accessibilityHidden(true)
                Text("Day closed").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
            }
            let note = record?.closeNote ?? ""
            Text(note.isEmpty ? "Sleep well." : "“\(note)”").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                .padding(.vertical, 4)
            let moved = session.queries.movedOn(from: today)
            if !moved.isEmpty {
                PencilNote("\(moved.count) moved to \(today.adding(days: 1).weekday.short): \(FullDay.names(moved.map(\.title)))", size: 18)
            }
            FlowLayout(spacing: 8) {
                Button("Plan tomorrow →") { session.opening = .day(today.adding(days: 1)); openPlace(.calendar) }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                Button("Reopen") { session.performQuietly { $0.reopenDay(today) } }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
    }
}

// MARK: - Schedule

/// Mira's margin notes from a day's page: beside the entry they're about, or at `untimedAt`
/// (the now line on Today) when the entry has no time. Today's Schedule and Calendar's Day ›
/// Blocks both read this (calendar review, designer 1).
@MainActor func scheduleMarginNotes(_ queries: Queries, on day: LocalDay, untimedAt minute: Int) -> [(minute: Int, text: String)] {
    queries.pages().filter { $0.dayISO == day.iso }.flatMap(\.shownLines).sorted { $0.order < $1.order }.compactMap { l in
        guard let note = l.marginNote, let e = l.entry, e.dayISO == day.iso, !e.isDone else { return nil }
        return (e.startMinute ?? minute, note)
    }.sorted { $0.minute < $1.minute }
}

/// The day's schedule card: the Stationery page with calendar events, timed tasks, routines and
/// repeating sessions, Mira's margin notes, when you're asleep, and sunset.
struct ScheduleCard: View {
    let today: LocalDay
    let minute: Int
    let sky: SkyReading?
    var hourHeight: CGFloat = 46
    var marginWidth: CGFloat = 138
    var foldBefore: Int? = nil
    var compact = false
    var gutter: CGFloat = 58
    let open: (DayItem) -> Void
    var move: (DayItem) -> Void = { _ in }
    /// A menu's "Edit": straight to the editor, not the card (build 13, 2.9).
    var edit: ((DayItem) -> Void)? = nil
    /// The empty schedule's "2 things to do": the iPhone's To do tab. Nil where the list is beside it.
    var showToDo: (() -> Void)? = nil
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(TodayState.self) private var ui
    @Environment(\.openPlace) private var openPlace

    var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        let items = session.queries.items(on: today)
        let routines = session.queries.routineProgress(on: today)
        let events = calendarEvents(connections, today)
        let timeline = session.queries.timeline(on: today, events: events)
        let entries = entries(timeline)
        let strip = StripItem.items(timeline, deadlines: session.queries.deadlines(in: today...today), day: today)
        let prefs = session.preferences
        let asleep = prefs.awake.asleepSpans
        let notes = scheduleMarginNotes(session.queries, on: today, untimedAt: minute)
        let headline = session.queries.daySummary(on: today, calendar: events).scheduleLine

        Card {
            HStack(alignment: .top, spacing: 10) {
                let title = Text("Schedule").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink).lineLimit(1).fixedSize()
                // "1 event · 1 at a set time": what the hours hold, in the day's words (UX recheck P1). Under the
                // title when they don't fit beside it: the title once broke letter by letter (R1).
                let count = Text(headline).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
                Fits {
                    HStack(alignment: .firstTextBaseline, spacing: 10) { title; count.lineLimit(1).fixedSize() }
                } narrow: {
                    VStack(alignment: .leading, spacing: 2) { title; count.fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 0)
                // No + here: a new event is the page's + (build 10).
            }
            // Past AX3 "Schedule" no longer fits a 320-point row (measured: SmallPhoneFitTests).
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            // Swipe the header sideways for the day before or after, in Calendar (2.12).
            .pageSwipe { step in session.opening = .day(today.adding(days: step)); openPlace(.calendar) }
            if !strip.isEmpty {
                ScheduleStripView(items: strip) { s in
                    switch s.target {
                    case .event(let ev): ui.event = ev
                    case .item(let item): open(item)
                    case .project(let id): session.opening = .project(id); openPlace(.vision)
                    }
                }
            }
            // "Nothing planned" only when the hours, the long bands, the strip and the list are all
            // empty; with things to do it says so and leads to them (build 14, 5.7).
            if entries.isEmpty && strip.isEmpty {
                let toDo = session.queries.openToDo(on: today, today: session.today)
                if toDo > 0 {
                    VStack(alignment: .leading, spacing: 2) {
                        PencilNote(DayCountWords.nothingTimed, size: 19)
                        if let showToDo {
                            Button(DayCountWords.thingsToDo(toDo), action: showToDo)
                                .buttonStyle(MiraButtonStyle(kind: .link))
                        } else {
                            Text(DayCountWords.thingsToDo(toDo)).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                        }
                    }
                    .padding(.top, 8)
                } else {
                    NothingPlanned(day: today, today: today).padding(.top, 8)
                }
            } else if !entries.isEmpty {
                StationerySchedule(entries: entries, now: minute, day: today, hourHeight: hourHeight, gutter: gutter, marginWidth: marginWidth,
                                   compact: compact, foldBefore: foldBefore, startsNearNow: true, sunset: sky?.sunset, asleep: asleep, notes: notes,
                                   toggle: { e in
                                       if let item = items.first(where: { $0.id == e.id }) {
                                           // One rule for ticks: quiet, the check is the feedback.
                                           session.tick(item.entry, on: item.day)
                                       }
                                   },
                                   open: { e in
                                       if let item = items.first(where: { $0.id == e.id }) { open(item) }
                                       else if let r = routines.first(where: { "routine-\($0.routine.id)" == e.id }) { ui.routine = r.routine }
                                       // A calendar event opens its details (read only; it lives in Calendar).
                                       else if let ev = events.first(where: { "cal-\($0.id)" == e.id }) { ui.event = ev }
                                   },
                                   menu: { e, action in
                                       guard let item = items.first(where: { $0.id == e.id }) else { return }
                                       switch action {
                                       case .edit: (edit ?? open)(item)
                                       case .move: move(item)
                                       case .tomorrow:
                                           session.perform { $0.move(item.entry, to: .day(today.adding(days: 1)), scope: item.isOccurrence ? .thisDayOnly : .everyTime, from: item.day) }
                                       case .delete: session.perform { $0.delete(item.entry, on: item.day) }
                                       }
                                   })
            }
        }
        .miraEntrance(delay: 0.05)
    }

    /// The day timeline's timed lines (one rule with Calendar: bands, default lengths, linked
    /// events), as the schedule draws them.
    /// Events of four hours or more come too, drawn as quiet bands at their real length
    /// (build 13: they were left out, as if the day were empty).
    /// Whether the schedule card has nothing to draw on `day`: no hours, no long bands, no strip.
    @MainActor static func isEmpty(_ queries: Queries, events: [CalendarEvent], on day: LocalDay) -> Bool {
        let timeline = queries.timeline(on: day, events: events)
        let hours = (timeline.blocks + timeline.bands).contains { $0.start != nil }
        let strip = StripItem.items(timeline, deadlines: queries.deadlines(in: day...day), day: day)
        return !hours && strip.isEmpty
    }

    private func entries(_ timeline: DayTimeline) -> [SchedEntry] {
        (timeline.blocks + timeline.bands).compactMap { l in
            guard let start = l.start else { return nil }
            let glyph: SchedEntry.Glyph = switch l.kind { case .event: .event; case .task: .task; case .loop: .loop; case .routine: .routine }
            return SchedEntry(id: l.id, title: l.title, sub: l.sub, start: start, duration: l.duration, glyph: glyph, done: l.done, band: l.isBand)
        }
    }
}

/// A routine's steps, checked off for today.
struct RoutineSheet: View {
    let routine: Routine
    let day: LocalDay
    @Environment(MiraSession.self) private var session
    @State private var editing = false

    var body: some View {
        let _ = session.revision
        let done = Set(session.queries.dayRecord(on: day)?.doneStepIDs ?? [])
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(routine.title) {
                Text("\(routine.steps.filter { done.contains($0.id.uuidString) }.count) of \(routine.steps.count) steps")
            }
            VStack(spacing: 0) {
                ForEach(routine.steps) { step in
                    let isDone = done.contains(step.id.uuidString)
                    HStack(spacing: 12) {
                        Check(isDone: isDone, label: step.title) { session.performQuietly { $0.toggleStep(step, on: day) } }
                        Text(step.title).font(MiraTheme.Fonts.serif(16))
                            .foregroundStyle(isDone ? MiraTheme.pencil : MiraTheme.ink)
                            .strikethrough(isDone, color: MiraTheme.ink.opacity(0.55))
                        Spacer()
                    }
                    .padding(.vertical, 9)
                    .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                }
            }
            .padding(.top, 12)
            // As Vision's routine card: change its steps from here too.
            HStack {
                Spacer()
                Button { editing = true } label: { Text("Edit").hitArea() }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
            .padding(.top, 8)
        }
        .miraSheet(.small)
        .sheet(isPresented: $editing) { RoutineEditSheet(routine: routine) }
    }
}

// MARK: - Tasks

/// "To do · 3 of 7 done · + Add" (build 14, 5.59: not "Today" on a page called Today): the day's tasks, then the Anytime fold.
struct TasksCard: View {
    let today: LocalDay
    let open: (DayItem) -> Void
    let move: (DayItem) -> Void
    /// Opens an Anytime task in the editor (prototype components.js:367).
    var edit: (Entry) -> Void = { _ in }
    /// A row menu's "Edit": straight to the editor, not the card (build 13, 2.9).
    var editItem: ((DayItem) -> Void)? = nil
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    @Environment(TodayState.self) private var ui
    private var anytimeOpen: Bool { ui.anytimeOpen }
    /// The rows in sight, so a ticked one stays where it is.
    @State private var holding: [String] = []
    /// "Show 9 more" opened on From earlier.
    @State private var allEarlier = false
    /// An Anytime task whose "Pick a day" is open (2.8).
    @State private var picking: Entry?

    private func rows(_ items: [DayItem], today: LocalDay, carried: [UUID: LocalDay], order: [Entry]) -> some View {
        let shown = items.map(\.entry)
        let reorderMove = { (c: MiraDomain.Commands, e: Entry, _: [Entry], before: Entry?) in c.moveDayTask(e, in: order, before: before) }
        return VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                // Her order (Dec 21): drag a task onto another, or Move up / down in its menu.
                let moves = listMoves(session, shown, item.entry, within: order, reorderMove)
                TodayTaskRow(item: item, today: today, last: i == items.count - 1,
                             toggle: { toggleTask(item) },
                             open: { open(item) },
                             edit: editItem.map { e in { e(item) } },
                             move: { move(item) },
                             tomorrow: { session.perform { $0.move(item.entry, to: .day(today.adding(days: 1)), scope: item.isOccurrence ? .thisDayOnly : .everyTime, from: item.day) } },
                             delete: { session.perform { $0.delete(item.entry, on: item.day) } },
                             moves: moves, carried: carried[item.entry.id])
                .reorderable("mira.daytask:", id: item.entry.id.uuidString, moves: moves, menu: false) { id in
                    listDrop(session, order, id: id, idOf: { $0.id }, before: item.entry, reorderMove)
                }
            }
        }
    }

    var body: some View {
        let _ = session.revision
        // Every task for the day, timed ones first with their time (build 13: the header counted
        // them all and the list showed only the untimed ones). They're on the Schedule too.
        let tasks = session.queries.items(on: today).filter { $0.kind == .task }
        let carried = session.queries.carriedFrom(tasks.map(\.entry))
        let count = session.queries.taskCount(on: today, scope: .all)
        let earlier = session.queries.earlierOpen(before: today)
        let doneCount = count.done
        let cleared = count.total > 0 && doneCount == count.total
        let anytime = session.queries.anytime()

        Card {
            TitleRow {
                Text("To do").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
            } meta: {
                if !tasks.isEmpty || !earlier.isEmpty {
                    // "36 to do", as the Schedule and Plan my day count (UX recheck P1), and what's
                    // still open from earlier days, said apart.
                    Text(DayCountWords.withEarlier(DayCountWords.list(total: count.total, done: doneCount), earlier: earlier.count))
                        .font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub).contentTransition(.numericText())
                }
            }
            .padding(.bottom, 6)
            if cleared {
                HStack(spacing: 8) {
                    LineIcon(.check, size: 15)
                    Text("Today’s list, cleared.")
                }
                .font(MiraTheme.Fonts.serifItalic(16)).foregroundStyle(MiraTheme.accentInk)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 12))
                .pop(on: cleared)
                .padding(.bottom, 4)
            }
            if !earlier.isEmpty { earlierGroup(earlier) }
            if tasks.isEmpty {
                Text("Nothing on today’s list.").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub).padding(.vertical, 6)
            }
            // A long day keeps its first open tasks in sight; tasks that start alike gather under
            // their phrase, the other open ones and the ticked ones fold (UX review P2).
            // Alike tasks gather first, all of them, so none of a group is left outside its fold
            // (UX recheck P2: two check-ins still sat above "Check in 28").
            let longDay = tasks.count > 10
            let groups = longDay ? SimilarTasks.groups(tasks.filter { !$0.isDone }.map { (id: $0.id, title: $0.title) }) : []
            let grouped = Set(groups.flatMap(\.ids))
            let single = tasks.filter { !grouped.contains($0.id) }
            let inSight = FullDay.inSight(single.map(\.id), done: Set(single.filter(\.isDone).map(\.id)), holding: holding, limit: 8)
            let shown = single.filter { inSight.contains($0.id) }
            let rest = single.filter { !inSight.contains($0.id) }
            let restOpen = tasks.filter { !$0.isDone && !inSight.contains($0.id) }
            let loose = rest.filter { !$0.isDone }
            let ticked = rest.filter(\.isDone)
            let order = Self.uniqueEntries(tasks)
            rows(shown, today: today, carried: carried, order: order)
                .onChange(of: inSight, initial: true) { _, ids in holding = ids }
            ForEach(groups, id: \.name) { g in
                FoldSection(g.name, id: "today.tasks.group.\(g.name.lowercased())", count: g.ids.count) {
                    rows(restOpen.filter { g.ids.contains($0.id) }, today: today, carried: carried, order: order)
                }
            }
            if !loose.isEmpty {
                FoldSection(shown.isEmpty ? "To do" : "More to do", id: "today.tasks.more", count: loose.count) {
                    rows(loose, today: today, carried: carried, order: order)
                }
            }
            if !ticked.isEmpty {
                FoldSection("Done", id: "today.tasks.done", count: ticked.count) {
                    rows(ticked, today: today, carried: carried, order: order)
                }
            }
            if !anytime.isEmpty { anytimeFold(anytime) }
        }
        .overlay { Confetti(trigger: cleared ? 1 : 0) }
        .sensoryFeedback(.success, trigger: cleared) { _, new in new }
        .sheet(item: $picking) { e in
            MoveToSheet(title: e.title, today: session.today, current: nil, startMinute: e.startMinute,
                        durationMinutes: e.durationMinutes, opensCalendar: true) { target in
                session.perform { $0.move(e, to: target) }
            }
        }
        .miraEntrance(delay: 0.08)
    }

    /// "From earlier": open tasks from earlier days at the top of the list, each with the day it
    /// was for. Three in sight, then "Show N more"; "Move all" to today or Anytime, one Undo.
    @ViewBuilder
    private func earlierGroup(_ earlier: [DayItem]) -> some View {
        let shown = allEarlier ? earlier : Array(earlier.prefix(EarlierFold.inSight))
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("From earlier").font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink)
                Text("\(earlier.count)").font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.faint)
                Spacer(minLength: 8)
                MiraMenu {
                    Button("To today") { session.perform { $0.moveAll(earlier, to: .day(today)) } }
                    Button("To Anytime") { session.perform { $0.moveAll(earlier, to: .anytime) } }
                } label: {
                    Text("Move all").font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                        .hitArea()
                }
                .fixedSize()
                .accessibilityIdentifier("today.earlier.moveAll")
            }
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, item in
                TodayTaskRow(item: item, today: today, last: i == shown.count - 1,
                             toggle: { toggleTask(item) },
                             open: { open(item) },
                             move: { move(item) },
                             tomorrow: { session.perform { $0.move(item.entry, to: .day(today.adding(days: 1)), scope: item.isOccurrence ? .thisDayOnly : .everyTime, from: item.day) } },
                             delete: { session.perform { $0.delete(item.entry, on: item.isOccurrence ? item.day : nil) } },
                             earlierDay: EarlierFold.dayLabel(item.day, today: today))
            }
            if earlier.count > shown.count {
                Button("Show \(earlier.count - shown.count) more") { withAnimation(MiraTheme.Motion.ease) { allEarlier = true } }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true)).padding(.top, 4)
            }
        }
        .padding(.bottom, 8)
        .accessibilityIdentifier("today.earlier")
    }

    /// The day's tasks once each, in the day's order: what a move is placed among.
    static func uniqueEntries(_ items: [DayItem]) -> [Entry] {
        var seen = Set<UUID>()
        return items.map(\.entry).filter { seen.insert($0.id).inserted }
    }

    /// One rule for ticks, on every device: quiet, the check is the feedback (call-outs 2 and 10).
    private func toggleTask(_ item: DayItem) {
        session.tick(item.entry, on: item.day)
    }

    @ViewBuilder
    private func anytimeFold(_ anytime: [Entry]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(MiraTheme.Motion.spring) { ui.anytimeOpen.toggle() }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Anytime · \(anytime.filter { !$0.isDone }.count)").font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                    Spacer()
                    LineIcon(.chev, size: 15).foregroundStyle(MiraTheme.faint).rotationEffect(.degrees(anytimeOpen ? 180 : 0))
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(anytimeOpen ? .isSelected : [])
            if anytimeOpen {
                ForEach(anytime.prefix(6), id: \.id) { entry in
                    HStack(spacing: 12) {
                        let done = session.queries.isDone(entry, on: today)
                        MiraTaskRow(entry.title, done: done, density: .comfortable, open: { edit(entry) }) {
                            // A ticked Anytime task leaves the fold, so it gets its Undo (as in Vision).
                            Check(isDone: done, size: RowDensity.comfortable.box, label: entry.title) {
                                session.tick(entry, on: entry.isRepeating ? today : nil, leaves: true)
                            }
                                .onFirstLine(.comfortable)
                        } beside: {
                            if entry.isRepeating { RepeatMark() }
                        }
                        if !entry.isDone {
                            // The same button as Anytime's own rows (2.8); "Today" is first in the menu.
                            PickADayButton(title: entry.title) { picking = entry }
                        }
                    }
                    .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                    .rowSwipe(tick: { session.tick(entry, on: entry.isRepeating ? today : nil, leaves: true) },
                              actions: entry.isDone ? [] : TaskSwipe.anytime(today: { session.perform { $0.move(entry, to: .day(today)) } },
                                                                           delete: { session.perform { $0.delete(entry) } }))
                    .contextMenu {
                        if !entry.isDone {
                            TaskRowMenuItems(today: { session.perform { $0.move(entry, to: .day(today)) } },
                                             edit: { edit(entry) },
                                             moveTo: { picking = entry },
                                             tomorrow: { session.perform { $0.move(entry, to: .day(today.adding(days: 1))) } }) {
                                session.perform { $0.delete(entry) }
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .offset(y: -4)))
                }
                if anytime.count > 6 {
                    Button("+\(anytime.count - 6) more") { session.opening = .anytime; openPlace(.vision) }
                        .buttonStyle(MiraButtonStyle(kind: .link, small: true)).padding(.top, 6)
                }
            }
        }
        .padding(.top, 6)
        .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
        .padding(.top, 4)
    }
}

/// A task row (prototype `U.taskRow`): the ink check, the title in serif, a state chip, the
/// project, Mira's pencil note, and "done at" once checked.
struct TodayTaskRow: View {
    let item: DayItem
    let today: LocalDay
    var last = false
    let toggle: () -> Void
    let open: () -> Void
    /// The menu's "Edit": straight to the editor (build 13, 2.9); without it, the card.
    var edit: (() -> Void)? = nil
    let move: () -> Void
    let tomorrow: () -> Void
    /// Delete (to Trash), or "Skip this time" on one day of a repeating task (build 13, 1.5).
    let delete: () -> Void
    /// Move up / Move down in her order, in the long-press menu.
    var moves = ReorderMoves()
    /// The day it was carried from, read once for the whole list (a fetch per row made ticks slow).
    var carried: LocalDay? = nil
    /// Under From earlier: the day it was for ("Sat", "Dec 12").
    var earlierDay: String? = nil
    @Environment(MiraSession.self) private var session

    /// "from yesterday" only on a task that was really carried here (Close out, "Tomorrow",
    /// Move), never guessed from when it was written (Dec 19).
    private var chip: (String, ChipKind)? {
        if let earlierDay { return (earlierDay, .neutral) }
        guard !item.isDone, !item.isOccurrence, let from = carried else { return nil }
        if from == today.adding(days: -1) { return ("from yesterday", .neutral) }
        return ("from \(Weekday.name(from.weekday))", .neutral)
    }

    private var deleteWord: String { Commands.deleteWord(repeating: item.isOccurrence, onADay: true) }

    var body: some View {
        let note = item.entry.sourceLine?.marginNote
        let density = RowDensity.comfortable
        MiraTaskRow(item.title, done: item.isDone, density: density,
                    actions: [MiraRowAction("Tomorrow", tomorrow), MiraRowAction("Move to", move), MiraRowAction(deleteWord, delete)], open: open) {
            Check(isDone: item.isDone, size: density.box, label: item.title, action: toggle).onFirstLine(density)
        } beside: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // A task with a time says it, as on the Schedule.
                if let m = item.startMinute, earlierDay == nil {
                    Text(Labels.time(minute: m)).font(MiraTheme.Fonts.inter(12).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(MiraTheme.sub).fixedSize()
                }
                if item.isOccurrence { RepeatMark() }
                if let chip { Chip(chip.0, kind: chip.1, icon: .undo).fixedSize() }
            }
        } under: {
            // The project stays once ticked, so a done row still says where it belongs (UX review P3).
            if let project = item.entry.project {
                EmojiTitle(project.title).font(MiraTheme.Fonts.inter(density.note)).foregroundStyle(MiraTheme.faint).quietWords()
            }
            if !item.isDone, session.preferences.showMarks, let note { PencilNote(note, size: 17) }
            if item.isDone {
                // A repeat's own day has its time, and it says when it comes round again.
                let at = item.isOccurrence ? item.occurrence?.doneAt : item.entry.doneAt
                HStack(spacing: 10) {
                    DoneStamp(at)
                    if item.isOccurrence, let start = item.entry.day,
                       let back = ComesBack.label(RecurrenceEngine.next(item.entry.repeatRule, start: start, after: item.day, weekStart: session.weekStart), after: item.day) {
                        Text(back).font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                    }
                }
            }
        }
        .miraHover(.wash, radius: 8)
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
        .contextMenu {
            // One order for every row menu (build 13, 2.13).
            TaskRowMenuItems(edit: edit ?? open, moveTo: move, tomorrow: item.isDone ? nil : tomorrow,
                             moves: moves, deleteWord: deleteWord, delete: delete)
        }
        // Swipe right ticks, left shows Move and Delete (2.12; touch screens only).
        .rowSwipe(tick: toggle, actions: TaskSwipe.actions(move: move, deleteWord: deleteWord, delete: delete))
        .animation(MiraTheme.Motion.ease, value: item.isDone)
    }
}

// MARK: - Habits

/// "Habits · 2 of 5 today · All": rings that fill as you log. With many due, the next few to do
/// are in sight and the rest fold under them.
struct HabitsCard: View {
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    /// A light tap felt when the row (not the circle, which has its own) logs.
    @State private var rowTaps = 0
    /// The rows in sight, so a ticked one stays where it is.
    @State private var holding: [UUID] = []
    /// An amount habit whose day's total is being set ("5 of 10" tapped, build 14 5.4).
    @State private var totalFor: Habit?
    @State private var addingHabit = false

    /// What a tap on a habit's row (away from its circle and name) does.
    enum RowTap: Equatable { case log, open, setTotal }

    /// A check logs, as Today always has; an amount opens its day's total, since only the circle
    /// adds (build 14, 5.4: tapping "5 of 10" added 5 more); one Apple Health fills opens.
    static func rowTap(_ h: Habit) -> RowTap {
        guard h.source == .manual else { return .open }
        return h.rhythm.isAmount ? .setTotal : .log
    }

    private struct Due: Identifiable {
        let habit: Habit
        let stats: HabitStats
        var id: UUID { habit.id }
    }

    var body: some View {
        let _ = session.revision
        let due = session.queries.habitsDue(on: today).map { Due(habit: $0, stats: session.queries.stats(for: $0, today: today, weekStart: session.weekStart)) }
        let inSight = FullDay.inSight(due.map(\.id), done: Set(due.filter(\.stats.isDoneToday).map(\.id)), holding: holding)
        let first = due.filter { inSight.contains($0.id) }
        let rest = due.filter { !inSight.contains($0.id) }
        Card {
            TitleRow {
                Text("Habits").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
            } meta: {
                if !due.isEmpty {
                    Text("\(due.filter(\.stats.isDoneToday).count) of \(due.count) today").font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
                }
            } trailing: {
                AllLink("habits") { session.opening = .habits; openPlace(.vision) }
            }
            if due.isEmpty {
                let none = session.queries.habits().isEmpty
                Text(none ? "No habits yet." : "Nothing due today.").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub).padding(.vertical, 6)
                // Not a dead end: the first habit is one tap away, as Trackers' add tile is (5.12).
                if none {
                    Button { addingHabit = true } label: { Text(HabitsCard.addWords).hitArea() }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                }
            }
            VStack(spacing: 0) { ForEach(first) { row($0.habit, $0.stats) } }
                .padding(.top, 6)
            if !rest.isEmpty {
                FoldSection("More habits", id: "today.habits.more", count: rest.count) {
                    VStack(spacing: 0) { ForEach(rest) { row($0.habit, $0.stats) } }
                }
            }
        }
        .onChange(of: inSight, initial: true) { _, ids in holding = ids }
        .sheet(item: $totalFor) { DayTotalSheet(habit: $0, day: today) }
        .sheet(isPresented: $addingHabit) { HabitEditSheet(habit: nil) }
        .sensoryFeedback(.impact(weight: .light), trigger: rowTaps)
        .miraEntrance(delay: 0.1)
    }

    /// One habit: the circle logs it and the name opens it, as on every page (build 13, spec
    /// 1.10); Today is the one page where the rest of the row logs too, so a quick tap anywhere
    /// beside the name still ticks it. The same toast with Undo as everywhere.
    private func row(_ h: Habit, _ st: HabitStats) -> some View {
        // Back from the habit's page comes here, to Today (build 14, 5.6).
        let openIt = { session.openedFrom = Place.today.rawValue; session.opening = .habit(h.id); openPlace(.vision) }
        let title = EmojiTitle(h.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
        let words = Text(sub(h, st)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).quietWords()
        // An amount's "5 of 10" opens the day's total (1.9); it never adds (5.4).
        let note = Group {
            if Self.rowTap(h) == .setTotal {
                Button { totalFor = h } label: { words.hitArea(minWidth: 0) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Set \(h.title)’s total for today")
            } else {
                words
            }
        }
        let name = Button(action: openIt) { title.multilineTextAlignment(.leading).hitArea(minWidth: 0) }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the habit")
        return HStack(spacing: 10) {
            HabitCheck(habit: h, day: today, size: 32, look: .today, open: openIt)
            // The name is never cut short by its count: the count goes under it instead.
            Fits {
                HStack(alignment: .firstTextBaseline, spacing: 10) { name.lineLimit(1); Spacer(minLength: 0); note }
            } narrow: {
                VStack(alignment: .leading, spacing: 1) { name.lineLimit(2); note }
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 6)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .onTapGesture {
            switch Self.rowTap(h) {
            case .open: openIt()
            case .setTotal: totalFor = h
            case .log:
                rowTaps += 1
                session.tapHabit(h, on: today)
            }
        }
        .habitMenu(h, day: today)
    }

    /// The empty card's way to the first habit (5.12).
    static let addWords = "Add a habit"

    private func sub(_ h: Habit, _ st: HabitStats) -> String {
        switch h.rhythm {
        case .amountPerDay(let goal):
            let unit = h.unit.map { " \($0)" } ?? ""
            let left = goal - st.todayValue
            // "10 of 20 pages", or "5,760 to go" for big goals such as steps.
            return goal >= 1000 && left > 0 ? "\(Int(left).formatted())\(unit) to go" : "\(Int(st.todayValue).formatted()) of \(Int(goal).formatted())\(unit)"
        case .timesPerWeek(let n):
            return "\(st.countThisWeek) of \(n) this week"
        default:
            if st.streak > 1 { return "\(st.streak) \(st.streakUnit == .week ? "weeks" : "days")" }
            return h.rhythm.label(unit: h.unit)
        }
    }
}

// MARK: - From your page

/// "From your page": the first few lines of today's page, in hand with a highlighter, on ruled paper.
struct FromYourPage: View {
    let today: LocalDay
    var max = 4
    /// Takes the height it's given (the rest of its column), showing as many lines as fit
    /// on paper that runs to the bottom, instead of leaving a gap under it.
    var fills = false
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace

    /// The least a filling card is: its header and three lines.
    static let least: CGFloat = 44 + 3 * 30 + 14

    /// The page it reads: today's, else the newest.
    static func page(_ queries: Queries, today: LocalDay) -> Page? {
        queries.pages().filter { $0.dayISO == today.iso }.last ?? queries.pages().first
    }

    /// Whether the card shows at all (it has lines to show), so Today's Move up / Move down skip
    /// it when it isn't there.
    static func shows(_ queries: Queries, today: LocalDay) -> Bool {
        !lines(page(queries, today: today), max: 1).isEmpty
    }

    var body: some View {
        let _ = session.revision
        let lines = Self.lines(Self.page(session.queries, today: today), max: max)
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                TitleRow {
                    Kicker("From your page")
                } trailing: {
                    Button("Open your page →") { openPlace(.notebook) }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
                .frame(height: 24)
                .padding(.bottom, 4)
                WholeRows {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                    HStack(alignment: .bottom, spacing: 6) {
                        Text(l.text).font(MiraTheme.Fonts.hand(21)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk).ownWords()
                            .minimumScaleFactor(0.8).truncationMode(.tail)
                            .background(alignment: .bottom) {
                                GeometryReader { g in
                                    Rectangle().fill(MiraTheme.Today.highlight.opacity(0.55))
                                        .frame(height: g.size.height * 0.33).offset(y: g.size.height * 0.55)
                                }
                            }
                        if l.done {
                            LineIcon(.check, size: 12).foregroundStyle(MiraTheme.accent)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 28, maxHeight: 28, alignment: .bottomLeading)
                    .padding(.bottom, 2)
                }
                }
            }
            .padding(EdgeInsets(top: 16, leading: 34, bottom: 14, trailing: 20))
            // Filling, it asks for only its least height, so the cards beside it set the column's
            // height; then it takes the rest.
            .frame(maxWidth: .infinity, minHeight: fills ? Self.least : nil, idealHeight: fills ? Self.least : nil,
                   maxHeight: fills ? .infinity : nil, alignment: .topLeading)
            .clipped()
            .background {
                ZStack(alignment: .topLeading) {
                    MiraTheme.cardWarm
                    // Ruled lines all the way down, 30 pt apart, starting under the header.
                    Canvas { ctx, size in
                        var y: CGFloat = 44 + 27
                        while y < size.height {
                            ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(MiraTheme.Today.pageRule))
                            y += 30
                        }
                    }
                    Rectangle().fill(MiraTheme.margin).frame(width: 1.5).padding(.leading, 22)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous))
            .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.08), radius: 10, y: 6)
            .miraEntrance(delay: 0.12)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("From your page")
        }
    }
}

/// Rows top to bottom, showing only those that fit whole in the height given (no half line).
struct WholeRows: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let all = subviews.reduce(0) { $0 + $1.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return CGSize(width: width, height: min(all, proposal.height ?? all))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for v in subviews {
            let h = v.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
            if y + h > bounds.maxY + 0.5 {
                v.place(at: CGPoint(x: -10_000, y: -10_000), proposal: .zero)
                continue
            }
            v.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: h))
            y += h
        }
    }
}

extension FromYourPage {
    /// The page's first lines as she wrote them: parsed lines when there are some, else the
    /// handwriting's text, without the heading.
    static func lines(_ page: Page?, max: Int) -> [(text: String, done: Bool)] {
        guard let page else { return [] }
        let parsed = page.shownLines.sorted { $0.order < $1.order }.filter { !$0.text.isEmpty }
        if !parsed.isEmpty { return parsed.prefix(max).map { ($0.text, $0.entry?.isDone == true) } }
        return (page.typedText ?? "").components(separatedBy: "\n")
            .filter { !$0.hasPrefix("#") }
            .map { $0.replacingOccurrences(of: "✎ ", with: "").trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .prefix(max).map { ($0, false) }
    }
}

// MARK: - Trackers card

/// "Trackers · Edit": the living widgets.
struct TrackersCard: View {
    let today: LocalDay
    let columns: Int

    var body: some View {
        Card {
            TrackersHeader()
            TrackersGrid(today: today, columns: columns)
        }
        .miraEntrance(delay: 0.14)
    }
}

/// "Trackers · Edit", over the tiles on every device. With no trackers there's nothing to edit,
/// so only the add tile shows (build 14, 5.12).
struct TrackersHeader: View {
    @Environment(TodayState.self) private var ui
    @Environment(MiraSession.self) private var session
    var body: some View {
        let _ = session.revision
        TitleRow {
            Text("Trackers").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
        } trailing: {
            if Self.showsEdit(trackers: session.queries.trackers().filter { $0.placement == .today }.count) {
                Button { ui.library = true } label: { Text("Edit").hitArea() }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
    }

    static func showsEdit(trackers: Int) -> Bool { trackers > 0 }
}

// MARK: - Flow row

/// Lays children left to right and wraps, for the done chips.
struct FlowRow: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for s in subviews {
            // A chip is never wider than the row: a long one ends in "…" instead of being cut.
            let size = Self.fit(s, w)
            if x > 0 && x + size.width > w { y += row + spacing; x = 0; row = 0 }
            x += size.width + spacing
            widest = Swift.max(widest, x - spacing)
            row = Swift.max(row, size.height)
        }
        return CGSize(width: Swift.min(w, widest), height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for s in subviews {
            let size = Self.fit(s, bounds.width)
            if x > bounds.minX && x + size.width > bounds.maxX { y += row + spacing; x = bounds.minX; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = Swift.max(row, size.height)
        }
    }
    private static func fit(_ s: LayoutSubview, _ width: CGFloat) -> CGSize {
        let ideal = s.sizeThatFits(.unspecified)
        guard width.isFinite, ideal.width > width else { return ideal }
        return s.sizeThatFits(ProposedViewSize(width: width, height: ideal.height))
    }
}
