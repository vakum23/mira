import WidgetKit
import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

// Mira on the watch face (prototype "Mira on your wrist"): Now and next, Habit rings,
// Tasks left, and Capture. Each opens Mira; they read the same store as the Watch app.

@main
struct MiraComplications: WidgetBundle {
    init() { MiraFonts.register() }
    var body: some Widget {
        NowNextComplication()
        HabitRingsComplication()
        TasksLeftComplication()
        CaptureComplication()
    }
}

struct WristEntry: TimelineEntry {
    let date: Date
    var nowTitle: String?
    var nowLeft: Int?
    var nextTitle: String?
    var nextTime: String?
    var tasksOpen = 0
    var tasksTotal = 0
    var habitsDone = 0
    var habitsTotal = 0

    static let sample = WristEntry(date: Date(), nowTitle: "design review", nowLeft: 40, nextTitle: "sprint planning",
                                   nextTime: "4:00 PM", tasksOpen: 5, tasksTotal: 6, habitsDone: 1, habitsTotal: 6)
}

/// WidgetKit's completion handlers aren't marked Sendable, but may be called from any thread.
struct Handoff<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

struct WristProvider: TimelineProvider {
    func placeholder(in context: Context) -> WristEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (WristEntry) -> Void) {
        let preview = context.isPreview
        let done = Handoff(completion)
        Task { @MainActor in done.value(preview ? .sample : Self.read(at: Date())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WristEntry>) -> Void) {
        let done = Handoff(completion)
        Task { @MainActor in
            // One entry every 15 minutes for the next two hours, so "left" and "next" stay true.
            let now = Date()
            let entries = (0..<8).map { i in Self.read(at: now.addingTimeInterval(Double(i) * 900)) }
            done.value(Timeline(entries: entries, policy: .after(now.addingTimeInterval(2 * 3600))))
        }
    }

    @MainActor
    static func read(at date: Date) -> WristEntry {
        let commands = SharedStore.commands
        let q = Queries(commands.context)
        let today = commands.today()
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let items = q.items(on: today)
        let timed = items.filter { $0.startMinute != nil && !$0.isDone && $0.status == .open }.sorted { $0.startMinute! < $1.startMinute! }
        let now = timed.first { $0.startMinute! <= minute && $0.startMinute! + ($0.durationMinutes ?? 60) > minute }
        let next = timed.first { $0.startMinute! > minute }
        let habits = q.habitsDue(on: today)
        let weekStart = Preferences.load(SharedStore.setting("MiraAppGroup").flatMap { UserDefaults(suiteName: $0) } ?? .standard).weekStart
        var e = WristEntry(date: date)
        if let now { e.nowTitle = now.title; e.nowLeft = now.startMinute! + (now.durationMinutes ?? 60) - minute }
        if let next { e.nextTitle = next.title; e.nextTime = Labels.time(minute: next.startMinute!) }
        // The same task count as Today (one query).
        let count = q.taskCount(on: today, scope: .all)
        e.tasksOpen = count.total - count.done
        e.tasksTotal = count.total
        e.habitsTotal = habits.count
        e.habitsDone = habits.filter { q.stats(for: $0, today: today, weekStart: weekStart).isDoneToday }.count
        return e
    }
}

private let amber = Color(red: 0xE9 / 255, green: 0xA8 / 255, blue: 0x4A / 255)

struct NowNextComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.wrist.now", provider: WristProvider()) { e in
            VStack(alignment: .leading, spacing: 1) {
                if let t = e.nowTitle {
                    Text("NOW").font(.system(size: 11, weight: .bold)).foregroundStyle(amber).widgetAccentable()
                    Text(t).font(.custom("Fraunces", size: 16).italic()).lineLimit(1)
                    if let left = e.nowLeft { Text("\(Labels.duration(minutes: left)) left").font(.custom("Caveat", size: 15)).foregroundStyle(amber) }
                } else if let n = e.nextTitle {
                    Text("NEXT · \(e.nextTime ?? "")").font(.system(size: 11, weight: .bold)).foregroundStyle(amber).widgetAccentable()
                    Text(n).font(.custom("Fraunces", size: 16).italic()).lineLimit(2)
                } else {
                    Text("MIRA").font(.system(size: 11, weight: .bold)).foregroundStyle(amber).widgetAccentable()
                    Text("Nothing else today").font(.custom("Fraunces", size: 15).italic())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Now and next")
        .description("What is on now and what comes next.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

struct HabitRingsComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.wrist.habits", provider: WristProvider()) { e in
            Gauge(value: Double(e.habitsDone), in: 0...Double(max(e.habitsTotal, 1))) {
                Text("Habits")
            } currentValueLabel: {
                Text("\(e.habitsDone)/\(e.habitsTotal)").font(.system(size: 13, weight: .semibold))
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(amber)
            .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Habit rings")
        .description("How many of today's habits are done.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner])
    }
}

struct TasksLeftComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.wrist.tasks", provider: WristProvider()) { e in
            TasksLeftView(e: e).containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Tasks left")
        .description("How many tasks are left today.")
        .supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryCorner])
    }
}

struct TasksLeftView: View {
    let e: WristEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        switch family {
        case .accessoryInline:
            Text(e.tasksOpen == 1 ? "1 task left" : "\(e.tasksOpen) tasks left")
        default:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: -2) {
                    Text("\(e.tasksOpen)").font(.custom("Fraunces", size: 22).weight(.medium))
                    Text("left").font(.system(size: 10)).foregroundStyle(amber).widgetAccentable()
                }
            }
        }
    }
}

struct CaptureComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.wrist.capture", provider: WristProvider()) { _ in
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "mic.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(amber).widgetAccentable()
            }
            .widgetURL(URL(string: "mira://capture"))
            .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Capture")
        .description("Open Mira to add something by voice.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner])
    }
}
