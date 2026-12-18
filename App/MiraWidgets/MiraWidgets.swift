import WidgetKit
import SwiftUI
import AppIntents
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

// Home and Lock Screen widgets: Today's list, habits, and a countdown.
// Buttons run the same App Intents (and so the same commands) as the app.

@main
struct MiraWidgetBundle: WidgetBundle {
    init() { MiraFonts.register() }
    var body: some Widget {
        TodayWidget()
        HabitsWidget()
        CountdownWidget()
    }
}

// MARK: - Snapshot

struct DayEntry: TimelineEntry {
    struct Row: Identifiable {
        let id: String
        let title: String
        let time: String?
        let done: Bool
    }
    struct HabitRow: Identifiable {
        let id: String
        let title: String
        let done: Bool
    }
    let date: Date
    let open: Int
    let total: Int
    let rows: [Row]
    let habits: [HabitRow]
    let countdown: (title: String, days: Int)?

    static let placeholder = DayEntry(date: Date(), open: 3, total: 5,
                                      rows: [Row(id: "1", title: "design review", time: "2 PM", done: false),
                                             Row(id: "2", title: "call the vet", time: nil, done: false),
                                             Row(id: "3", title: "water the ferns", time: nil, done: true)],
                                      habits: [HabitRow(id: "h", title: "read", done: true), HabitRow(id: "w", title: "walk", done: false)],
                                      countdown: ("Lisbon", 12))
}

/// WidgetKit's completion handlers aren't marked Sendable, but WidgetKit allows calling them
/// from any thread, so they can be handed to the main actor that reads the store.
struct Handoff<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

struct DayProvider: TimelineProvider {
    func placeholder(in context: Context) -> DayEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) {
        let isPreview = context.isPreview
        let done = Handoff(completion)
        Task { @MainActor in done.value(isPreview ? .placeholder : Self.read()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
        let done = Handoff(completion)
        Task { @MainActor in
            let entry = Self.read()
            // Refresh at the next quarter hour and just after midnight.
            let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date()
            done.value(Timeline(entries: [entry], policy: .after(next)))
        }
    }

    @MainActor
    static func read() -> DayEntry {
        let commands = SharedStore.commands
        let q = Queries(commands.context)
        let today = commands.today()
        let items = q.items(on: today).filter { $0.kind != .note && $0.status != .letGo }
        let tasks = items.filter { $0.kind == .task }
        let rows = items.sorted { !$0.isDone && $1.isDone }.prefix(6).map {
            DayEntry.Row(id: $0.entry.id.uuidString, title: $0.title,
                         time: $0.startMinute.map { Labels.time(minute: $0) }, done: $0.isDone)
        }
        let habits = q.habits().filter { !$0.isPaused }.prefix(6).map {
            DayEntry.HabitRow(id: $0.id.uuidString, title: $0.title, done: ($0.valuesByDay[today] ?? 0) > 0)
        }
        let countdown = q.trackers().first { $0.kind == .countdown }.flatMap { t in
            t.targetDay.map { (t.name, max(0, today.days(until: $0))) }
        }
        return DayEntry(date: Date(), open: tasks.filter { !$0.isDone }.count, total: tasks.count,
                        rows: Array(rows), habits: Array(habits), countdown: countdown)
    }
}

// MARK: - Today

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.today", provider: DayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(MiraTheme.paper, for: .widget)
        }
        .configurationDisplayName("Today")
        .description("What's left today. Tap a circle to mark it done.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}

struct TodayWidgetView: View {
    let entry: DayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text("\(entry.open) left today").font(.headline)
                ForEach(entry.rows.filter { !$0.done }.prefix(2)) { Text($0.title).font(.caption).lineLimit(1) }
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Today").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                    Spacer()
                    if entry.total > 0 {
                        Text("\(entry.total - entry.open) of \(entry.total)").font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.sub)
                    }
                }
                if entry.rows.isEmpty {
                    Text("Nothing planned.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
                }
                ForEach(entry.rows.prefix(family == .systemSmall ? 3 : family == .systemMedium ? 4 : 6)) { row in
                    HStack(spacing: 8) {
                        Button(intent: MarkDoneIntent(item: ItemEntity(id: row.id, title: row.title))) {
                            Image(systemName: row.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(row.done ? MiraTheme.checkDone : MiraTheme.checkRing)
                        }
                        .buttonStyle(.plain)
                        Text(row.title)
                            .font(MiraTheme.Fonts.callout)
                            .foregroundStyle(row.done ? MiraTheme.sub : MiraTheme.ink)
                            .strikethrough(row.done)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        if let t = row.time, family != .systemSmall {
                            Text(t).font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.sub)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - Habits

struct HabitsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.habits", provider: DayProvider()) { entry in
            VStack(alignment: .leading, spacing: 8) {
                Text("Habits").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                ForEach(entry.habits) { h in
                    Button(intent: LogHabitIntent(habit: HabitEntity(id: h.id, title: h.title))) {
                        HStack(spacing: 8) {
                            Image(systemName: h.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(h.done ? MiraTheme.accent : MiraTheme.checkRing)
                            Text(h.title).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
            .containerBackground(MiraTheme.paper, for: .widget)
        }
        .configurationDisplayName("Habits")
        .description("Today's habits. Tap one to log it.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Countdown

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.countdown", provider: DayProvider()) { entry in
            VStack(alignment: .leading, spacing: 2) {
                if let c = entry.countdown {
                    Text("\(c.days)").font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.accentInk)
                    Text(c.days == 1 ? "day to \(c.title)" : "days to \(c.title)")
                        .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.ink)
                } else {
                    Text("Add a countdown in Mira.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                }
            }
            .containerBackground(MiraTheme.paper, for: .widget)
        }
        .configurationDisplayName("Countdown")
        .description("Days to something you're looking forward to.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryInline])
    }
}
