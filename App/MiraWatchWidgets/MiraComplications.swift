import WidgetKit
import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

// Mira on the watch face (prototype "Mira on your wrist"): Now and next, Habit rings,
// Tasks left, and Capture. Each opens its card in Mira. They read the same store as the Watch
// app, without iCloud and never migrating it (SharedStore); the app reloads them after a change.

@main
struct MiraComplications: WidgetBundle {
    init() {
        MiraFonts.register()
        Preferences.load().applyPalette()
    }
    var body: some Widget {
        NowNextComplication()
        HabitRingsComplication()
        TasksLeftComplication()
        CaptureComplication()
    }
}

struct WristEntry: TimelineEntry {
    let date: Date
    /// False when there is no store to read yet: the face says "Open Mira".
    var ready = true
    var nowTitle: String?
    /// When what's on now ends, so "left" counts down by itself.
    var nowEnds: Date?
    var nowLeft: Int?
    var nextTitle: String?
    var nextTime: String?
    var tasksOpen = 0
    var tasksTotal = 0
    var habitsDone = 0
    var habitsTotal = 0

    static let sample = WristEntry(date: Date(), nowTitle: "design review", nowEnds: Date().addingTimeInterval(40 * 60), nowLeft: 40,
                                   nextTitle: "sprint planning", nextTime: "4:00 PM", tasksOpen: 5, tasksTotal: 6,
                                   habitsDone: 1, habitsTotal: 6)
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
            // An entry every 15 minutes for two hours, each read for its own moment and its own
            // day, and never past midnight, so tomorrow never shows today's tasks.
            let now = Date()
            let midnight = Calendar.current.startOfDay(for: now).addingTimeInterval(86_400)
            let dates = (0..<8).map { now.addingTimeInterval(Double($0) * 900) }.filter { $0 < midnight } + [midnight.addingTimeInterval(60)]
            let entries = dates.map { Self.read(at: $0) }
            let end = min(now.addingTimeInterval(2 * 3600), midnight.addingTimeInterval(60))
            done.value(Timeline(entries: entries, policy: .after(end)))
        }
    }

    @MainActor
    static func read(at date: Date) -> WristEntry {
        guard SharedStore.isReady else { return WristEntry(date: date, ready: false) }
        let q = Queries(SharedStore.container.mainContext)
        let day = LocalDay(date)
        let minute = WatchWords.minute(of: date)
        let d = WatchDay.read(q, day: day, minute: minute, weekStart: Preferences.load().weekStart)
        var e = WristEntry(date: date)
        if let now = d.now {
            e.nowTitle = now.title
            e.nowLeft = d.nowLeft
            e.nowEnds = day.date(minute: now.start + now.length)
        }
        if let next = d.next { e.nextTitle = next.title; e.nextTime = Labels.time(minute: next.start) }
        // The same task count as Today (one query).
        let count = q.taskCount(on: day, scope: .all)
        e.tasksOpen = count.total - count.done
        e.tasksTotal = count.total
        e.habitsTotal = d.habits.count
        e.habitsDone = d.habitsDone
        return e
    }
}

private enum Face {
    static let kicker = MiraTheme.Fonts.inter(11).weight(.bold)
    static func title(_ size: CGFloat) -> Font { MiraTheme.Fonts.serifItalic(size) }
    static func hand(_ size: CGFloat) -> Font { MiraTheme.Fonts.hand(size) }
    static func number(_ size: CGFloat) -> Font { MiraTheme.Fonts.serif(size).weight(.medium) }
}

/// "Open Mira" when the store isn't there to read yet.
struct NotReadyFace: View {
    @Environment(\.widgetFamily) private var family
    var body: some View {
        switch family {
        case .accessoryInline: Text("Open Mira to set up")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("MIRA").font(Face.kicker).foregroundStyle(MiraTheme.accent).widgetAccentable()
                Text("Open Mira once to finish setting up.").font(MiraTheme.Fonts.inter(13)).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            ZStack { AccessoryWidgetBackground(); Orb(size: 20, breathes: false) }
                .widgetLabel("Open Mira")
        }
    }
}

struct NowNextComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.wrist.now", provider: WristProvider()) { e in
            Group { if e.ready { NowNextView(e: e) } else { NotReadyFace() } }
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Now and next")
        .description("What is on now and what comes next.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

struct NowNextView: View {
    let e: WristEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            // One line: "Now · design review · 40 min left", or "4:00 PM sprint planning".
            if let t = e.nowTitle {
                if let ends = e.nowEnds { Text("Now · \(t) · \(ends, style: .timer) left") } else { Text("Now · \(t)") }
            } else if let n = e.nextTitle {
                Text("\(e.nextTime ?? "") \(n)")
            } else {
                Text(WatchNextWords.nothingElseShort)
            }
        default:
            VStack(alignment: .leading, spacing: 1) {
                if let t = e.nowTitle {
                    Text("NOW").font(Face.kicker).foregroundStyle(MiraTheme.accent).widgetAccentable()
                    Text(t).font(Face.title(16)).lineLimit(1).privacySensitive()
                    if let ends = e.nowEnds {
                        // Counts down by itself, a minute at a time (A7).
                        Text("\(ends, style: .relative) left").font(Face.hand(15)).foregroundStyle(MiraTheme.accent)
                            .lineLimit(1)
                    }
                } else if let n = e.nextTitle {
                    Text("NEXT").font(Face.kicker).foregroundStyle(MiraTheme.accent).widgetAccentable()
                    // The time before the title, as on the prototype's face: "4:00 PM sprint planning".
                    (Text(e.nextTime ?? "").font(Face.number(15)) + Text(" ") + Text(n).font(Face.title(16)))
                        .lineLimit(2).privacySensitive()
                } else {
                    Text("MIRA").font(Face.kicker).foregroundStyle(MiraTheme.accent).widgetAccentable()
                    // Calendar events don't reach the Watch: it says what it knows (3.18).
                    Text(WatchNextWords.nothingElse).font(Face.title(15)).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct HabitRingsComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.wrist.habits", provider: WristProvider()) { e in
            Group { if e.ready { HabitRingsView(e: e) } else { NotReadyFace() } }
                .widgetURL(URL(string: "mira://habits"))
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Habit rings")
        .description("How many of today's habits are done.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner])
    }
}

struct HabitRingsView: View {
    let e: WristEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let range = 0...Double(max(e.habitsTotal, 1))
        switch family {
        case .accessoryCorner:
            // A small centre and a gauge along the curve.
            Text("\(e.habitsDone)").font(Face.number(18))
                .widgetLabel {
                    Gauge(value: Double(e.habitsDone), in: range) { Text("Habits") }
                        .tint(MiraTheme.accent)
                }
        default:
            Gauge(value: Double(e.habitsDone), in: range) {
                Text("Habits")
            } currentValueLabel: {
                Text("\(e.habitsDone)/\(e.habitsTotal)").font(MiraTheme.Fonts.inter(13).weight(.semibold))
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(MiraTheme.accent)
        }
    }
}

struct TasksLeftComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.wrist.tasks", provider: WristProvider()) { e in
            Group { if e.ready { TasksLeftView(e: e) } else { NotReadyFace() } }
                .widgetURL(URL(string: "mira://tasks"))
                .containerBackground(.clear, for: .widget)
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
            Text(e.tasksOpen == 0 ? "All done" : e.tasksOpen == 1 ? "1 task left" : "\(e.tasksOpen) tasks left")
        case .accessoryCorner:
            Text("\(e.tasksOpen)").font(Face.number(18))
                .widgetLabel(e.tasksOpen == 0 ? "All done" : "left")
        default:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: -2) {
                    Text("\(e.tasksOpen)").font(Face.number(22))
                    Text("left").font(MiraTheme.Fonts.inter(10)).foregroundStyle(MiraTheme.accent).widgetAccentable()
                }
            }
        }
    }
}

struct CaptureComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.wrist.capture", provider: WristProvider()) { _ in
            CaptureFace()
                .widgetURL(URL(string: "mira://capture"))
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Capture")
        .description("Opens Mira at Capture, to add something by voice.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner])
    }
}

struct CaptureFace: View {
    @Environment(\.widgetFamily) private var family
    var body: some View {
        let mic = Image(systemName: "mic.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(MiraTheme.accent).widgetAccentable()
        if family == .accessoryCorner {
            mic.widgetLabel("Add")
        } else {
            ZStack { AccessoryWidgetBackground(); mic }
        }
    }
}
