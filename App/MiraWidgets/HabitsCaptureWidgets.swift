import WidgetKit
import SwiftUI
import AppIntents
import MiraCore
import MiraDesign

/// A provider for widgets with no settings: read the store now, again in half an hour, and
/// just after midnight.
struct ReadProvider<E: TimelineEntry>: TimelineProvider {
    let sample: @Sendable () -> E
    let read: @MainActor @Sendable () -> E

    func placeholder(in context: Context) -> E { sample() }

    func getSnapshot(in context: Context, completion: @escaping (E) -> Void) {
        let preview = context.isPreview
        let done = Handoff(completion)
        let sample = sample, read = read
        Task { @MainActor in done.value(preview ? sample() : read()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<E>) -> Void) {
        let done = Handoff(completion)
        let read = read
        Task { @MainActor in
            done.value(Timeline(entries: [read()], policy: .after(W.refresh(every: 30))))
        }
    }
}

struct SnapEntry<S: Sendable>: TimelineEntry {
    let date: Date
    let snap: S
}

// MARK: - 3 · Habits (kind kept: "mira.habits")

struct HabitsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.habits", provider: ReadProvider(
            sample: { SnapEntry(date: Sample.now, snap: Sample.habits) },
            read: { SnapEntry(date: Date(), snap: WidgetReader().habitsSnap()) })) { entry in
            HabitsContent(snap: entry.snap).widgetURL(W.link("today")).needsStore()
        }
        .configurationDisplayName("Habits")
        .description("Today's habits. Tap one to log it.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

struct HabitsContent: View {
    let snap: HabitsSnap
    var family: WidgetFamily?
    @Environment(\.widgetFamily) private var envFamily
    private var f: WidgetFamily { family ?? envFamily }

    var body: some View {
        switch f {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                if snap.rows.isEmpty { LineIcon(.check, size: 20) } else {
                    Gauge(value: Double(snap.done), in: 0...Double(max(snap.rows.count, 1))) {
                        Text("Habits")
                    } currentValueLabel: {
                        Text("\(snap.done)/\(snap.rows.count)")
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .widgetAccentable()
                }
            }
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(snap.rows.isEmpty ? "Habits" : "Habits · \(snap.done) of \(snap.rows.count)").font(W.lockHeader).widgetAccentable()
                if snap.rows.isEmpty {
                    Text("None due today")
                } else {
                    Text(snap.rows.prefix(3).map { ($0.done ? "✓ " : "○ ") + $0.title }.joined(separator: "  ")).lineLimit(2).privacySensitive()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
        case .systemMedium:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Kicker("Habits")
                    Spacer()
                    if !snap.rows.isEmpty { Text("\(snap.done) of \(snap.rows.count) today").font(W.inter(11.5)).foregroundStyle(MiraTheme.faint) }
                }
                if snap.rows.isEmpty { emptyLines }
                Fitting([4, 3, 2, 1]) { n in
                    VStack(spacing: 8) {
                        ForEach(snap.rows.prefix(n)) { HabitLine(row: $0) }
                        Spacer(minLength: 0)
                    }
                }
            }
            .widgetCard(MiraTheme.card)
        default:
            VStack(alignment: .leading, spacing: 8) {
                Kicker(snap.rows.isEmpty ? "Habits" : "Habits · \(snap.done) of \(snap.rows.count)")
                if snap.rows.isEmpty { emptyLines }
                ForEach(snap.rows.prefix(3)) { r in
                    let line = HStack(spacing: 8) {
                        CheckMark(done: r.done)
                        Text(r.title.emojiSpaced).font(W.serif(14.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                    if r.takesTap {
                        Button(intent: LogHabitIntent(habit: HabitEntity(id: r.id, title: r.title))) { line }.buttonStyle(.plain)
                    } else {
                        line
                    }
                }
                Spacer(minLength: 0)
            }
            .widgetCard(MiraTheme.card)
        }
    }

    /// Opens Vision's habits, where one is started.
    private var emptyLines: some View {
        Link(destination: W.link("habits")) {
            VStack(alignment: .leading, spacing: 4) {
                Text("No habits due today.").font(W.serif(15)).foregroundStyle(MiraTheme.ink)
                Pencil("tap to start one", size: 16)
            }
        }
    }
}

// MARK: - 4 · Quick capture

enum CaptureMode: String, CaseIterable {
    case write, speak, snap, scan
    var word: String {
        switch self {
        case .write: "Write"
        case .speak: "Speak"
        case .snap: "Snap"
        case .scan: "Scan page"
        }
    }
    var icon: MiraIcon {
        switch self {
        case .write: .pencil
        case .speak: .mic
        case .snap: .camera
        case .scan: .notebook
        }
    }
}

struct QuickCaptureWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.capture", provider: ReadProvider(
            sample: { SnapEntry(date: Sample.now, snap: 0) },
            read: { SnapEntry(date: Date(), snap: 0) })) { _ in
            QuickCaptureContent()
        }
        .configurationDisplayName("Jot it down")
        .description("Write, speak, snap or scan a page. It lands in your Inbox.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

struct QuickCaptureContent: View {
    var family: WidgetFamily?
    @Environment(\.widgetFamily) private var envFamily

    var body: some View {
        if (family ?? envFamily) == .accessoryCircular {
            ZStack {
                AccessoryWidgetBackground()
                LineIcon(.pencil, size: 26, weight: 2)
            }
            .widgetURL(W.link("capture/write"))
            .accessibilityLabel("Jot it down")
            .containerBackground(.clear, for: .widget)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Kicker("Jot it down").padding(.horizontal, 4).padding(.top, 2)
                Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                    GridRow { button(.write); button(.speak) }
                    GridRow { button(.snap); button(.scan) }
                }
            }
            .widgetCard(MiraTheme.card, pad: 12)
        }
    }

    private func button(_ m: CaptureMode) -> some View {
        Link(destination: W.link("capture/\(m.rawValue)")) {
            VStack(spacing: 4) {
                LineIcon(m.icon, size: 20, weight: 1.8)
                Text(m.word).font(W.inter(12).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(MiraTheme.accentInk)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

/// "Jot it down" in Control Center (and so on the Action button and Lock Screen controls).
struct JotItDownControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "mira.capture.control") {
            ControlWidgetButton(action: JotItDownIntent()) {
                Label("Jot it down", systemImage: "pencil.line")
            }
        }
        .displayName("Jot it down")
        .description("Write something down. It lands in your Inbox.")
    }
}
