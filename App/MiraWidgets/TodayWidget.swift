import WidgetKit
import SwiftUI
import AppIntents
import MiraCore
import MiraDesign

// 1 · Today: what's next and what's left. Kind kept from the first lineup ("mira.today").

struct TodayEntry: TimelineEntry {
    let date: Date
    let snap: TodaySnap
    var minute: Int { date.minuteOfDay }
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { TodayEntry(date: Sample.now, snap: Sample.today) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let preview = context.isPreview
        let done = Handoff(completion)
        Task { @MainActor in
            done.value(preview ? TodayEntry(date: Sample.now, snap: Sample.today)
                               : TodayEntry(date: Date(), snap: WidgetReader().todaySnap(trackerLimit: 4)))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let done = Handoff(completion)
        Task { @MainActor in
            let snap = WidgetReader().todaySnap(trackerLimit: 4)
            done.value(Timeline(entries: Self.entries(snap, now: Date()), policy: .after(Self.refresh(after: Date()))))
        }
    }

    /// One entry now, and one at each start and end still to come today, so "Up next" moves on
    /// by itself.
    static func entries(_ snap: TodaySnap, now: Date) -> [TodayEntry] {
        let start = Calendar.current.startOfDay(for: now)
        let nowMinute = now.minuteOfDay
        // Every start and end, and every five minutes for the next two hours ("in 18 min").
        let fives = (1...24).map { (nowMinute / 5 + $0) * 5 }
        let marks = Set((snap.schedule.flatMap { [$0.start, $0.end].compactMap { $0 } } + fives).filter { $0 > nowMinute && $0 < 1440 })
        return [TodayEntry(date: now, snap: snap)] + marks.sorted().prefix(48).map {
            TodayEntry(date: start.addingTimeInterval(Double($0) * 60), snap: snap)
        }
    }

    /// Next quarter hour, and never past just after midnight.
    static func refresh(after now: Date) -> Date { W.refresh(every: 15, after: now) }
}

/// WidgetKit's completion handlers aren't marked Sendable, but WidgetKit allows calling them
/// from any thread, so they can be handed to the main actor that reads the store.
struct Handoff<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.today", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .widgetURL(W.link("today"))
                .needsStore()
        }
        .configurationDisplayName("Today")
        .description("What's next, and what's left today. Tap a circle to mark it done.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    var body: some View {
        TodayContent(entry: entry, family: family, standBy: family == .systemSmall && !showsBackground)
    }
}

/// Today's layouts, by family. Kept apart from the environment so the snapshot tests can draw each one.
struct TodayContent: View {
    let entry: TodayEntry
    let family: WidgetFamily
    var standBy = false

    private var snap: TodaySnap { entry.snap }
    private var next: TodaySnap.Row? { snap.upNext(at: entry.minute) }

    var body: some View {
        switch family {
        case .accessoryInline: inline
        case .accessoryRectangular: rectangular
        case .systemMedium: medium.widgetCard(MiraTheme.card)
        case .systemLarge: large.widgetCard(MiraTheme.cardWarm)
        case .systemExtraLarge: extraLarge.widgetCard(MiraTheme.cardWarm, pad: 18)
        default:
            if standBy { standByView.widgetCard(MiraTheme.card) } else { small.widgetCard(MiraTheme.card) }
        }
    }

    // MARK: Small

    private var tasksLeft: String? {
        let n = snap.openTasks.count
        return n == 0 ? nil : "\(n) \(n == 1 ? "task" : "tasks") left"
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 5) {
            Kicker(snap.day.shortWeekdayDay)
            if let next {
                Text(Labels.time(minute: next.start ?? 0, withPeriod: false)).font(W.serif(30)).foregroundStyle(MiraTheme.ink)
                    .timeLabel()
                Text(next.title).font(W.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(2).minimumScaleFactor(0.8)
                if let n = next.note { Pencil(n) }
            } else if let first = snap.openTasks.first {
                Text(first.title).font(W.serif(18)).foregroundStyle(MiraTheme.ink).lineLimit(3)
                Pencil(snap.schedule.isEmpty ? "nothing on the calendar" : "that's it for the calendar", size: 16)
            } else {
                Text("A clear day.").font(W.italic(20)).foregroundStyle(MiraTheme.ink)
                Pencil("tap to plan your day", size: 16)
            }
            Spacer(minLength: 0)
            if let tasksLeft { Text(tasksLeft).font(W.inter(12)).foregroundStyle(MiraTheme.faint).lineLimit(1) }
        }
    }

    private var standByView: some View {
        VStack(alignment: .leading, spacing: 4) {
            Kicker("Up next")
            if let next {
                Text(Labels.time(minute: next.start ?? 0, withPeriod: false)).font(W.serif(44)).foregroundStyle(MiraTheme.ink)
                    .timeLabel()
                Text(next.title).font(W.serif(19)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                if let after = snap.after(next), let s = after.start {
                    Pencil("then \(after.title) at\u{00A0}\(Labels.time(minute: s, withPeriod: false))", size: 18)
                }
            } else {
                Text("Nothing else today").font(W.serif(19)).foregroundStyle(MiraTheme.ink).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Medium

    private var medium: some View {
        HStack(alignment: .top, spacing: 14) {
            // 3: everything; 2: no "Up next" label; 1: the title on one line; 0: no pencil either.
            Fitting([3, 2, 1, 0]) { level in
                VStack(alignment: .leading, spacing: 3) {
                    Kicker(snap.day.weekday.fullName)
                    Text("\(snap.day.day)").font(W.italic(40)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    Spacer(minLength: 0)
                    if let next, let s = next.start {
                        if level == 3 { Text("Up next").font(W.inter(11.5)).foregroundStyle(MiraTheme.faint) }
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text(Labels.time(minute: s, withPeriod: false)).font(W.serif(15)).foregroundStyle(MiraTheme.ink).timeLabel()
                            Text(next.title).font(W.serif(15)).foregroundStyle(MiraTheme.ink)
                                .lineLimit(level <= 1 ? 1 : 2)
                        }
                        if s > entry.minute, level > 0 {
                            Pencil(Self.inMinutes(s - entry.minute), size: 16)
                        }
                    }
                }
            }
            .frame(width: 112, alignment: .leading)
            Rectangle().fill(MiraTheme.line).frame(width: 1)
            Fitting([3, 2, 1]) { n in
                VStack(alignment: .leading, spacing: 9) {
                    if snap.openTasks.isEmpty {
                        Text(snap.tasks.isEmpty ? "No tasks today." : "All done for today.").font(W.serif(15)).foregroundStyle(MiraTheme.ink)
                        Pencil(snap.tasks.isEmpty ? "enjoy the space" : "nicely done", size: 16)
                    } else {
                        ForEach(snap.openTasks.prefix(n)) { TaskLine(row: $0, size: 14.5) }
                    }
                    Spacer(minLength: 0)
                    if snap.openTasks.count > n {
                        Text("+ \(snap.openTasks.count - n) more in Today").font(W.inter(11.5)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// "in 18 min", "in 2 hr 5 min". The timeline has an entry every five minutes, so it stays near.
    static func inMinutes(_ m: Int) -> String {
        m < 60 ? "in \(m) min" : m % 60 == 0 ? "in \(m / 60) hr" : "in \(m / 60) hr \(m % 60) min"
    }

    // MARK: Large

    private var dateTitle: String { "\(snap.day.weekday.fullName), \(Labels.monthDay(snap.day))" }

    private var large: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(dateTitle).font(W.italic(24)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.8)
                if let sky = snap.sky {
                    Text(sky).font(W.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                }
            }
            Fitting([5, 4, 3, 2]) { n in
                VStack(spacing: 0) {
                    ScheduleList(snap: snap, minute: entry.minute, maxRows: n, size: 14.5)
                    Spacer(minLength: 0)
                }
            }
            if let task = snap.openTasks.first {
                Rectangle().fill(MiraTheme.line).frame(height: 1)
                HStack(spacing: 8) {
                    TaskLine(row: task, size: 14.5)
                    if snap.openTasks.count > 1 {
                        Text("\(snap.openTasks.count - 1) more \(snap.openTasks.count == 2 ? "task" : "tasks")")
                            .font(W.inter(11.5)).foregroundStyle(MiraTheme.faint).lineLimit(1).fixedSize()
                    }
                }
            }
        }
    }

    // MARK: Extra large

    private var extraLarge: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(dateTitle).font(W.italic(24)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.8)
                if let sky = snap.sky {
                    Text(sky).font(W.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                }
            }
                Fitting([6, 5, 4, 3]) { n in
                    VStack(spacing: 0) {
                        ScheduleList(snap: snap, minute: entry.minute, maxRows: n, size: 14)
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(width: 250, alignment: .leading)
            Rectangle().fill(MiraTheme.line).frame(width: 1)
            Fitting([4, 3, 2]) { n in
                VStack(alignment: .leading, spacing: 7) {
                    Kicker("Tasks")
                    if snap.openTasks.isEmpty {
                        Pencil(snap.tasks.isEmpty ? "enjoy the space" : "nicely done", size: 16)
                    }
                    ForEach(snap.openTasks.prefix(n)) { TaskLine(row: $0, size: 14) }
                    if !snap.habits.isEmpty {
                        Kicker("Habits").padding(.top, 6)
                        ForEach(snap.habits.prefix(n)) { HabitLine(row: $0, size: 14) }
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !snap.trackers.isEmpty {
                VStack(spacing: 8) {
                    ForEach(snap.trackers.prefix(4)) { TrackerStackTile(t: $0) }
                    Spacer(minLength: 0)
                }
                .frame(width: 140)
            }
        }
    }

    // MARK: Lock Screen

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let next, let s = next.start {
                Text("Up next · \(Labels.time(minute: s, withPeriod: false))").font(W.lockHeader).widgetAccentable().lineLimit(1)
                // Her events and notes are hidden on a locked phone when she asks for that.
                Text(next.title).lineLimit(1).privacySensitive()
                if let n = next.note { Text(n).font(W.hand(16)).lineLimit(1).privacySensitive() }
            } else if let t = snap.openTasks.first {
                Text("\(snap.openTasks.count) \(snap.openTasks.count == 1 ? "task" : "tasks") left").font(W.lockHeader).widgetAccentable()
                Text(t.title.emojiSpaced).lineLimit(2).privacySensitive()
            } else {
                Text("Today").font(W.lockHeader).widgetAccentable()
                Text("A clear day.").lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(.clear, for: .widget)
    }

    private var inline: some View {
        Group {
            if let lb = snap.leaveBy(at: entry.minute) {
                Text("\(lb.note) for \(lb.title)").privacySensitive()
            } else if let next, let s = next.start {
                Text("\(snap.day.shortWeekdayDay) · \(next.title) at \(Labels.time(minute: s, withPeriod: false).replacingOccurrences(of: ":00", with: ""))")
                    .privacySensitive()
            } else if snap.openTasks.isEmpty {
                // Nothing left: just the day, never "0 left".
                Text(snap.day.shortWeekdayDay)
            } else {
                Text("\(snap.day.shortWeekdayDay) · \(snap.openTasks.count) left")
            }
        }
        .containerBackground(.clear, for: .widget)
    }
}

// MARK: - Pieces

struct TaskLine: View {
    let row: TodaySnap.Row
    var size: CGFloat = 14.5
    var body: some View {
        Button(intent: MarkDoneIntent(item: ItemEntity(id: row.id, title: row.title))) {
            HStack(spacing: 9) {
                CheckMark(done: row.done, task: true)
                Text(row.title.emojiSpaced).font(W.serif(size))
                    .foregroundStyle(row.done ? MiraTheme.faint : MiraTheme.ink)
                    .strikethrough(row.done, color: MiraTheme.faint)
                    .lineLimit(1)
                if row.repeats { RepeatMark() }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Done: \(row.title)")
    }
}

struct HabitLine: View {
    let row: HabitsSnap.Row
    var size: CGFloat = 14.5
    /// The same tap as Today's habit card (`Commands.tap`): ticks or unticks, adds an amount
    /// habit's step; a habit read from Apple Health is shown, not a button.
    var body: some View {
        if row.takesTap {
            Button(intent: LogHabitIntent(habit: HabitEntity(id: row.id, title: row.title))) { line }
                .buttonStyle(.plain)
                .accessibilityLabel(row.done ? "\(row.title), done today" : "Log \(row.title)")
        } else {
            line.accessibilityElement(children: .combine)
        }
    }

    private var line: some View {
        HStack(spacing: 9) {
            CheckMark(done: row.done, task: true)
            Text(row.title.emojiSpaced).font(W.serif(size)).foregroundStyle(MiraTheme.ink).lineLimit(1)
            Spacer(minLength: 4)
            if let n = row.note { Pencil(n, size: 16) }
        }
        .contentShape(Rectangle())
    }
}

/// Schedule rows from the last one that finished, with the amber now-line before the next.
struct ScheduleList: View {
    let snap: TodaySnap
    let minute: Int
    let maxRows: Int
    let size: CGFloat

    var body: some View {
        let parts = snap.scheduleFromLastFinished(at: minute)
        VStack(alignment: .leading, spacing: 0) {
            if snap.schedule.isEmpty {
                Rectangle().fill(MiraTheme.line).frame(height: 1)
                Text("Nothing on the calendar today.").font(W.serif(size)).foregroundStyle(MiraTheme.sub).padding(.vertical, 8)
                Pencil("tap to plan your day", size: 15)
            } else {
                Rectangle().fill(MiraTheme.line).frame(height: 1)
                if let past = parts.past {
                    row(past, past: true)
                }
                NowLine().padding(.vertical, 2)
                ForEach(Array(parts.rest.prefix(maxRows - (parts.past == nil ? 0 : 1)).enumerated()), id: \.element.id) { i, r in
                    row(r, past: false, last: i == min(parts.rest.count, maxRows - (parts.past == nil ? 0 : 1)) - 1)
                }
            }
        }
    }

    private func row(_ r: TodaySnap.Row, past: Bool, last: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(Labels.time(minute: r.start ?? 0, withPeriod: false)).font(W.serif(size + 0.5))
                    .foregroundStyle(past ? MiraTheme.faint : MiraTheme.ink).timeLabel().frame(minWidth: 40, alignment: .leading)
                VStack(alignment: .leading, spacing: 0) {
                    Text(r.title.emojiSpaced).font(W.serif(size)).foregroundStyle(past ? MiraTheme.faint : MiraTheme.ink)
                        .strikethrough(past, color: MiraTheme.faint).lineLimit(1)
                    if !past, let n = r.note { Pencil(n, size: size + 0.5) }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            if !last { Rectangle().fill(MiraTheme.line).frame(height: 1) }
        }
    }
}

struct NowLine: View {
    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle().fill(MiraTheme.accent).frame(height: 2)
            Circle().fill(MiraTheme.accent).frame(width: 9, height: 9)
        }
        .frame(height: 9)
        .widgetAccentable()
        .accessibilityHidden(true)
    }
}
