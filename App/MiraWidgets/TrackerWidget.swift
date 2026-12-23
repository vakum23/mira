import WidgetKit
import SwiftUI
import AppIntents
import MiraCore
import MiraDesign

// 2 · Tracker: one widget for every tracker, picked in "Edit widget" from a dropdown of hers.
// It keeps the first lineup's "mira.countdown" kind, so a countdown already on a Home or Lock
// Screen stays: with nothing picked, a small or Lock Screen one shows her countdown first.

struct TrackerWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Trackers"
    static let description = IntentDescription("Pick the trackers to show.")

    @Parameter(title: "Which tracker",
               size: [.systemSmall: 1, .systemMedium: 4, .systemLarge: 4, .systemExtraLarge: 8,
                      .accessoryCircular: 1, .accessoryRectangular: 1, .accessoryInline: 1])
    var trackers: [TrackerEntity]?

    init() {}
}

struct TrackerEntry: TimelineEntry {
    let date: Date
    let trackers: [TrackerSnap]
    /// One pencil line about the week ("calm 4 days running"), or nil.
    let pencil: String?
    /// The reader's today (`commands.today()`), the one source of "today".
    let today: LocalDay
    var weekStart: Weekday = .monday
}

struct TrackerProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TrackerEntry { Sample.trackerEntry(context.family) }

    func snapshot(for configuration: TrackerWidgetIntent, in context: Context) async -> TrackerEntry {
        if context.isPreview { return Sample.trackerEntry(context.family) }
        return await read(configuration, family: context.family)
    }

    func timeline(for configuration: TrackerWidgetIntent, in context: Context) async -> Timeline<TrackerEntry> {
        let entry = await read(configuration, family: context.family)
        return Timeline(entries: [entry], policy: .after(W.refresh(every: 30)))
    }

    @MainActor
    private func read(_ configuration: TrackerWidgetIntent, family: WidgetFamily) -> TrackerEntry {
        let reader = WidgetReader()
        let limit = family == .systemExtraLarge ? 8 : family == .systemMedium || family == .systemLarge ? 4 : 1
        var ids = configuration.trackers?.map(\.id) ?? []
        if ids.isEmpty, limit == 1, let countdown = reader.q.trackers().first(where: { $0.kind == .countdown || $0.config.number == .until }) {
            ids = [countdown.id.uuidString]
        }
        let trackers = reader.trackers(ids, limit: limit)
        return TrackerEntry(date: Date(), trackers: trackers,
                            pencil: family == .systemLarge || family == .systemExtraLarge ? reader.trackerPencil(trackers) : nil,
                            today: reader.today, weekStart: reader.weekStart)
    }
}

struct TrackerWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "mira.countdown", intent: TrackerWidgetIntent.self, provider: TrackerProvider()) { entry in
            TrackerWidgetView(entry: entry)
                // One tracker opens that tracker; several open Today, where they all are.
                .widgetURL(W.link(entry.trackers.count == 1 ? "tracker/\(entry.trackers[0].id)" : "today"))
                .needsStore()
        }
        .configurationDisplayName("Tracker")
        .description("Your mood, a countdown, water, a book. Log it from here.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct TrackerWidgetView: View {
    let entry: TrackerEntry
    @Environment(\.widgetFamily) private var family
    var body: some View { TrackerContent(entry: entry, family: family) }
}

struct TrackerContent: View {
    let entry: TrackerEntry
    let family: WidgetFamily

    var body: some View {
        if entry.trackers.isEmpty {
            empty
        } else {
            switch family {
            case .accessoryCircular: TrackerCircular(t: entry.trackers[0]).containerBackground(.clear, for: .widget)
            case .accessoryRectangular: TrackerRectangular(t: entry.trackers[0]).containerBackground(.clear, for: .widget)
            case .accessoryInline: Text(TrackerWords.inline(entry.trackers[0])).privacySensitive().containerBackground(.clear, for: .widget)
            case .systemMedium:
                if entry.trackers.count == 1, case .thing(let th) = entry.trackers[0].look {
                    ThingMedium(t: entry.trackers[0], thing: th).widgetCard(MiraTheme.card)
                } else {
                    TrackerTiles(trackers: entry.trackers).widgetCard(MiraTheme.card, pad: 12)
                }
            case .systemLarge:
                TrackerWeek(trackers: Array(entry.trackers.prefix(4)), pencil: entry.pencil, columns: 1, today: entry.today, weekStart: entry.weekStart)
                    .widgetCard(MiraTheme.card)
            case .systemExtraLarge:
                TrackerWeek(trackers: entry.trackers, pencil: entry.pencil, columns: 2, today: entry.today, weekStart: entry.weekStart)
                    .widgetCard(MiraTheme.card, pad: 18)
            default:
                TrackerSmall(t: entry.trackers[0]).widgetCard(TrackerSmall.background(entry.trackers[0]))
            }
        }
    }

    @ViewBuilder
    private var empty: some View {
        switch family {
        case .accessoryCircular:
            ZStack { AccessoryWidgetBackground(); LineIcon(.plus, size: 22) }.containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            VStack(alignment: .leading) { Text("Trackers").font(W.lockHeader).widgetAccentable(); Text("Nothing to track yet.") }
                .frame(maxWidth: .infinity, alignment: .leading).containerBackground(.clear, for: .widget)
        case .accessoryInline:
            Text("Nothing to track yet").containerBackground(.clear, for: .widget)
        default:
            EmptyNote(kicker: "Trackers", line: "Nothing to track yet.", hint: "tap to add your first")
                .widgetCard(MiraTheme.card)
        }
    }
}

// MARK: - Words

enum TrackerWords {
    static func value(_ t: TrackerSnap) -> String {
        if t.value == 0, case .health = t.look { return "" }
        return t.value >= 1000 ? t.value.formatted(.number.precision(.fractionLength(0))) : Labels.number(t.value)
    }

    static func ofGoal(_ t: TrackerSnap) -> String? {
        guard let g = t.goal, g > 0 else { return t.unit }
        let goal = g >= 10_000 ? g.formatted(.number.precision(.fractionLength(0))) : Labels.number(g)
        return "of \(goal)\(t.unit.map { " " + $0 } ?? "")"
    }

    static func inline(_ t: TrackerSnap) -> String {
        switch t.look {
        case .countdown(let big, let line, let title):
            return big == "Today" ? "\(title) is today" : "\(big) \(line.replacingOccurrences(of: "until", with: "to")) \(title)"
        case .mood(let mood, _):
            return "\(t.name) · \(Mood.named(mood)?.label.lowercased() ?? "not logged yet")"
        case .thing(let th): return "\(th.title) · \(th.line)"
        case .words(let w): return w
        case .check: return "\(t.name) · \(t.value > 0 ? "done today" : "not yet")"
        default:
            let v = value(t)
            return v.isEmpty ? t.name : "\(t.name) · \(v)\(t.goal.map { " of \(Labels.number($0))" } ?? "")"
        }
    }

    static func fraction(_ t: TrackerSnap) -> Double {
        if case .thing(let th) = t.look { return th.total.map { th.reached / max($0, 1) } ?? 0 }
        guard let g = t.goal, g > 0 else { return t.value > 0 ? 1 : 0 }
        return t.value / g
    }
}

// MARK: - Small

struct TrackerSmall: View {
    let t: TrackerSnap

    static func background(_ t: TrackerSnap) -> Color {
        if case .countdown = t.look { return MiraTheme.accentSoft }
        return MiraTheme.card
    }

    var body: some View {
        switch t.look {
        case .mood(let mood, let at):
            if let m = Mood.named(mood) {
                VStack(spacing: 2) {
                    Kicker(t.name).frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: 0)
                    WidgetMood(m, size: 74)
                    Text(m.label).font(W.italic(20)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    if let at { Text("logged \(at.formatted(date: .omitted, time: .shortened).lowercased())").font(W.inter(11)).foregroundStyle(MiraTheme.faint).timeLabel() }
                }
            } else {
                MoodPicker(t: t)
            }
        case .countdown(let big, let line, let title):
            VStack(alignment: .leading, spacing: 1) {
                Kicker("Countdown")
                Spacer(minLength: 0)
                Text(big).font(W.serif(big.count > 3 ? 44 : 64)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.5)
                if !line.isEmpty, big != "Today" { Text(line).font(W.inter(12.5)).foregroundStyle(MiraTheme.sub).lineLimit(1) }
                Text(title).font(W.italic(17)).foregroundStyle(MiraTheme.ink).lineLimit(2).minimumScaleFactor(0.75)
            }
        case .health(let source):
            VStack(spacing: 4) {
                Kicker(t.name).frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    Ring(fraction: TrackerWords.fraction(t), color: W.tint(t.tint), width: 9)
                    Text(TrackerWords.value(t)).font(W.serif(20)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 14)
                }
                .frame(width: 84, height: 84)
                Spacer(minLength: 0)
                Text([TrackerWords.ofGoal(t), source].compactMap { $0 }.joined(separator: " · "))
                    .font(W.inter(11)).foregroundStyle(MiraTheme.faint).lineLimit(1).minimumScaleFactor(0.8)
            }
        case .thing(let th):
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .top, spacing: 8) {
                    Cover(title: th.title, data: th.cover, width: 30, height: 44)
                    Kicker(th.kindLabel)
                }
                Text(th.title).font(W.italic(15)).foregroundStyle(MiraTheme.ink).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if !th.line.isEmpty { ThingLine(thing: th).font(W.inter(11.5)).foregroundStyle(MiraTheme.sub) }
                if th.total != nil { Bar(fraction: TrackerWords.fraction(t)) }
                ThingButtons(t: t, thing: th, compact: true)
            }
        case .number:
            VStack(alignment: .leading, spacing: 6) {
                Kicker(t.name, color: t.tint == .water ? MiraTheme.Tracker.water : MiraTheme.accent)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(TrackerWords.value(t)).font(W.serif(44)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.5)
                    if let of = TrackerWords.ofGoal(t) { Text(of).font(W.inter(13)).foregroundStyle(MiraTheme.sub).lineLimit(1).minimumScaleFactor(0.8) }
                }
                if let g = t.goal, g > 0, g <= 12, g == g.rounded() {
                    Segments(filled: Int(t.value), total: Int(g), color: W.tint(t.tint))
                } else if t.goal != nil {
                    Bar(fraction: TrackerWords.fraction(t), color: W.tint(t.tint))
                }
                Spacer(minLength: 0)
                if t.showsButton {
                    Button(intent: IncrementTrackerIntent(trackerID: t.id, by: t.step)) { Pill(t.stepLabel) }.buttonStyle(.plain)
                }
            }
        case .check:
            VStack(alignment: .leading, spacing: 6) {
                Kicker(t.name)
                Spacer(minLength: 0)
                CheckBox(t: t, size: 44)
                Spacer(minLength: 0)
                if t.value > 0 {
                    Pencil("done today", size: 17)
                } else if t.showsButton {
                    Button(intent: LogTrackerIntent(trackerID: t.id, value: 1)) { Pill(t.stepLabel) }.buttonStyle(.plain)
                }
            }
        case .words(let w):
            VStack(alignment: .leading, spacing: 6) {
                Kicker(t.name)
                Spacer(minLength: 0)
                Text(w).font(W.italic(20)).foregroundStyle(MiraTheme.ink).lineLimit(4).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
        }
    }
}

/// "How are you?": eight faces to tap, when today's mood isn't logged yet.
/// A yes-or-no tracker's circle (build 13): an open circle you can tap logs the yes, like the
/// button under it; a done one, or one with nothing to log by hand, is just shown.
struct CheckBox: View {
    let t: TrackerSnap
    let size: CGFloat
    var body: some View {
        if t.value <= 0, t.showsButton {
            Button(intent: LogTrackerIntent(trackerID: t.id, value: 1)) { CheckMark(done: false, size: size) }
                .buttonStyle(.plain)
                .accessibilityLabel("Mark \(t.name) done")
        } else {
            CheckMark(done: t.value > 0, size: size)
        }
    }
}

struct MoodPicker: View {
    let t: TrackerSnap
    static let faces = ["joyful", "loved", "content", "calm", "tired", "anxious", "sad", "angry"]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Kicker("How are you?")
            Spacer(minLength: 0)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 4), spacing: 4) {
                ForEach(Self.faces, id: \.self) { id in
                    if let m = Mood.named(id) {
                        Button(intent: LogTrackerIntent(trackerID: t.id, value: m.score, label: m.id)) {
                            WidgetMood(m, size: 32).frame(minWidth: 34, minHeight: 36)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Log \(m.label)")
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, -4)
    }
}

struct Segments: View {
    let filled: Int
    let total: Int
    var color: Color
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(total, 1), id: \.self) { i in
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(i < filled ? color : MiraTheme.line)
                    .frame(height: 16)
                    .widgetAccentable(i < filled)
            }
        }
    }
}

/// "+10 pages" and "Finished", or the one-tap log for a film or a game.
struct ThingButtons: View {
    let t: TrackerSnap
    let thing: ThingSnap
    var compact = false
    var body: some View {
        HStack(spacing: 6) {
            if thing.finished {
                Pencil("finished", size: 16)
            } else if thing.asksToFinish {
                Link(destination: W.link("tracker/\(t.id)/finish")) { Pill("Finished?") }
            } else if thing.isYes {
                if thing.loggedToday { Pencil("done today", size: 16) } else {
                    Button(intent: IncrementTrackerIntent(trackerID: t.id, by: 1)) { Pill(t.stepLabel) }.buttonStyle(.plain)
                }
            } else {
                Button(intent: IncrementTrackerIntent(trackerID: t.id, by: t.step)) { Pill(t.stepLabel) }.buttonStyle(.plain)
                if !compact {
                    // "Mark as finished?" is asked in the app, never by a widget tap alone.
                    Link(destination: W.link("tracker/\(t.id)/finish")) { Pill("Finished", quiet: true) }
                }
            }
        }
    }
}

/// How far along a thing is: the whole line where it fits, else without the time left.
struct ThingLine: View {
    let thing: ThingSnap
    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(thing.line).lineLimit(1)
            Text(thing.tileLine).lineLimit(1)
        }
    }
}

// MARK: - Medium

struct ThingMedium: View {
    let t: TrackerSnap
    let thing: ThingSnap
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Cover(title: thing.title, data: thing.cover, width: 84, height: 126)
                .shadow(color: .black.opacity(0.18), radius: 6, y: 4)
            VStack(alignment: .leading, spacing: 4) {
                Kicker(thing.kindLabel)
                Text(thing.title).font(W.italic(19)).foregroundStyle(MiraTheme.ink).lineLimit(2).minimumScaleFactor(0.8)
                if !thing.line.isEmpty { ThingLine(thing: thing).font(W.inter(12)).foregroundStyle(MiraTheme.sub) }
                if thing.total != nil { Bar(fraction: TrackerWords.fraction(t)) }
                if let last = thing.lastLine { Pencil(last, size: 16) }
                Spacer(minLength: 0)
                ThingButtons(t: t, thing: thing)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Up to four lively tiles, each tinted by its tracker's colour.
struct TrackerTiles: View {
    let trackers: [TrackerSnap]
    var body: some View {
        HStack(spacing: 8) {
            ForEach(trackers.prefix(4)) { TrackerTile(t: $0) }
        }
    }
}

struct TrackerTile: View {
    let t: TrackerSnap
    var body: some View {
        Group {
            if case .thing(let th) = t.look {
                ZStack(alignment: .bottomLeading) {
                    Color.clear
                        .overlay { Cover(title: th.title, data: th.cover, width: 120, height: 180) }
                        .clipped()
                    LinearGradient(colors: [.black.opacity(0), .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(th.kindLabel.uppercased()).font(W.inter(9.5).weight(.semibold)).tracking(0.8).opacity(0.9)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                        Text(th.title).font(W.italic(14)).lineLimit(2).minimumScaleFactor(0.75)
                        if !th.tileLine.isEmpty { Text(th.tileLine).font(W.inter(11)).opacity(0.9).lineLimit(1).minimumScaleFactor(0.8) }
                        if th.total != nil {
                            GeometryReader { g in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(.white.opacity(0.3))
                                    Capsule().fill(.white).frame(width: g.size.width * min(1, TrackerWords.fraction(t)))
                                }
                            }
                            .frame(height: 4)
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(9)
                }
            } else {
                VStack(spacing: 2) {
                    Text(t.name.uppercased()).font(W.inter(9.5).weight(.semibold)).tracking(0.8)
                        .foregroundStyle(W.tint(t.tint)).lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: 0)
                    visual
                    Spacer(minLength: 0)
                    caption
                }
                .padding(9)
                .softFill(t.tint)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var visual: some View {
        switch t.look {
        case .mood(let mood, _):
            if let m = Mood.named(mood) { WidgetMood(m, size: 52) } else {
                Circle().strokeBorder(MiraTheme.faint, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])).frame(width: 40, height: 40)
            }
        case .countdown(let big, _, _):
            Text(big).font(W.serif(30)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.5)
        case .health:
            Ring(fraction: TrackerWords.fraction(t), color: W.tint(t.tint), track: W.tint(t.tint).opacity(0.22), width: 10).frame(width: 50, height: 50)
        case .number:
            if t.tint == .water || (t.goal ?? 0) > 0 {
                Glass(fraction: TrackerWords.fraction(t), color: W.tint(t.tint)).frame(width: 30, height: 44)
            } else {
                Text(TrackerWords.value(t)).font(W.serif(28)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.5)
            }
        case .check:
            CheckBox(t: t, size: 36)
        case .words(let w):
            Text(w).font(W.italic(13)).foregroundStyle(MiraTheme.ink).lineLimit(3).minimumScaleFactor(0.7)
        case .thing:
            EmptyView()
        }
    }

    @ViewBuilder
    private var caption: some View {
        switch t.look {
        case .mood(let mood, _):
            Text(Mood.named(mood)?.label ?? "How are you?").font(W.italic(mood == nil ? 12 : 15)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.7)
        case .countdown(let big, let line, let title):
            Text(big == "Today" ? title : line.isEmpty ? title : line).font(W.inter(11)).foregroundStyle(MiraTheme.sub).lineLimit(1).minimumScaleFactor(0.7)
        case .words:
            EmptyView()
        case .check:
            Text(t.value > 0 ? "done" : "not yet").font(W.inter(11)).foregroundStyle(MiraTheme.sub)
        default:
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(t.value >= 1000 ? TrackerCircular.short(t.value) : TrackerWords.value(t)).font(W.serif(15)).foregroundStyle(MiraTheme.ink)
                if let g = t.goal, g > 0, t.value < 1000 {
                    Text(" of \(g >= 10_000 ? "\(Int(g / 1000))k" : Labels.number(g))").font(W.inter(11)).foregroundStyle(MiraTheme.faint)
                }
            }
            .lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

// MARK: - Large and extra large: this week

struct TrackerWeek: View {
    let trackers: [TrackerSnap]
    let pencil: String?
    let columns: Int
    let today: LocalDay
    let weekStart: Weekday
    private var start: LocalDay { today.startOfWeek(weekStart) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("This week").font(W.italic(22)).foregroundStyle(MiraTheme.ink)
                Spacer()
                Text("\(start.shortWeekdayDay) to \(start.adding(days: 6).shortWeekdayDay)").font(W.inter(11.5)).foregroundStyle(MiraTheme.faint).lineLimit(1)
            }
            .padding(.bottom, 8)
            HStack(alignment: .top, spacing: 18) {
                ForEach(0..<columns, id: \.self) { c in
                    let slice = Array(trackers.enumerated().filter { $0.offset % columns == c }.map(\.element))
                    VStack(spacing: 0) {
                        WeekHeader(start: start, today: today)
                        Fitting(Array((1...max(slice.count, 1)).reversed())) { n in
                            VStack(spacing: 0) {
                                ForEach(slice.prefix(n)) { WeekRow(t: $0, todayIndex: start.days(until: today)) }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            footer
        }
    }

    @ViewBuilder
    private var footer: some View {
        let first = trackers.first { if case .number = $0.look { return $0.showsButton } else { return false } }
        if pencil != nil || first != nil {
            Rectangle().fill(MiraTheme.line).frame(height: 1)
            HStack {
                if let pencil { Pencil(pencil, size: 16) }
                Spacer(minLength: 8)
                if let first {
                    Button(intent: IncrementTrackerIntent(trackerID: first.id, by: first.step)) { Pill(first.stepLabel) }.buttonStyle(.plain)
                }
            }
            .padding(.top, 8)
        }
    }

}

private struct WeekHeader: View {
    let start: LocalDay
    let today: LocalDay
    var body: some View {
        HStack(spacing: 6) {
            Color.clear.frame(width: 96, height: 1)
            ForEach(0..<7, id: \.self) { i in
                let d = start.adding(days: i)
                Text(d.weekday.initial).font(W.inter(9.5).weight(.semibold))
                    .foregroundStyle(d == today ? MiraTheme.accent : MiraTheme.faint)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 2)
    }
}

private struct WeekRow: View {
    let t: TrackerSnap
    let todayIndex: Int
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(MiraTheme.line).frame(height: 1)
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(t.name.uppercased()).font(W.inter(9.5).weight(.semibold)).tracking(0.8).foregroundStyle(W.tint(t.tint)).lineLimit(1)
                    today.lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(width: 96, alignment: .leading)
                strip
            }
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private var today: some View {
        switch t.look {
        case .mood(let mood, _):
            Text(Mood.named(mood)?.label ?? "not yet").font(W.italic(16)).foregroundStyle(mood == nil ? MiraTheme.faint : MiraTheme.ink)
        case .countdown(let big, let line, _):
            Text("\(big) ").font(W.serif(16)).foregroundStyle(MiraTheme.ink) + Text(line.replacingOccurrences(of: " until", with: "")).font(W.inter(11)).foregroundStyle(MiraTheme.faint)
        case .thing(let th):
            Text(th.line.isEmpty ? th.title : th.tileLine).font(W.serif(14)).foregroundStyle(MiraTheme.ink)
        case .words(let w):
            Text(w).font(W.italic(14)).foregroundStyle(MiraTheme.ink)
        default:
            Text(TrackerWords.value(t).isEmpty ? "—" : TrackerWords.value(t)).font(W.serif(16)).foregroundStyle(MiraTheme.ink)
                + Text(t.unit.map { " " + $0 } ?? "").font(W.inter(11)).foregroundStyle(MiraTheme.faint)
        }
    }

    @ViewBuilder
    private var strip: some View {
        switch t.look {
        case .mood:
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    Group {
                        if let id = t.weekMoods[safe: i] ?? nil, let m = Mood.named(id) {
                            WidgetMood(m, size: 26)
                        } else if i > todayIndex {
                            Circle().strokeBorder(MiraTheme.faint, style: StrokeStyle(lineWidth: 1.3, dash: [3, 2.5])).frame(width: 20, height: 20)
                        } else {
                            Circle().fill(MiraTheme.paper2).frame(width: 8, height: 8)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 30)
                }
            }
        case .countdown, .words:
            Spacer(minLength: 0).frame(maxWidth: .infinity, minHeight: 30)
        default:
            let maxV = max(t.goal ?? 0, t.week.compactMap { $0 }.max() ?? 0, 1)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    let v = (t.week[safe: i] ?? nil) ?? 0
                    let future = i > todayIndex
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(future ? MiraTheme.paper2 : W.tint(t.tint).opacity(i == todayIndex ? 1 : 0.5))
                        .frame(height: future ? 4 : max(4, 34 * min(1, v / maxV)))
                        .frame(maxWidth: .infinity)
                        .widgetAccentable(i == todayIndex)
                }
            }
            .frame(height: 34, alignment: .bottom)
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: - Lock Screen

struct TrackerCircular: View {
    let t: TrackerSnap
    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            switch t.look {
            case .countdown(let big, _, _):
                VStack(spacing: -2) {
                    Text(big).font(W.lockNumber(big.count > 3 ? 15 : 24)).minimumScaleFactor(0.6).widgetAccentable()
                    if big != "Today" { Text(big == "1" ? "day" : "days").font(W.inter(10).weight(.medium)) }
                }
            case .mood(let mood, _):
                if let m = Mood.named(mood) { MoodStroke(m, size: 44).widgetAccentable().privacySensitive() } else {
                    VStack(spacing: 0) { LineIcon(.plus, size: 16); Text("mood").font(W.inter(10).weight(.medium)) }
                }
            case .words(let w):
                Text(w).font(W.lockNumber(11)).multilineTextAlignment(.center).minimumScaleFactor(0.6).padding(6).privacySensitive()
            default:
                Gauge(value: min(1, TrackerWords.fraction(t))) {
                    Text(t.name)
                } currentValueLabel: {
                    Text(Self.short(t.value)).minimumScaleFactor(0.6)
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .widgetAccentable()
            }
        }
    }

    static func short(_ v: Double) -> String {
        v >= 1000 ? String(format: "%.1fk", v / 1000).replacingOccurrences(of: ".0k", with: "k") : Labels.number(v)
    }
}

struct TrackerRectangular: View {
    let t: TrackerSnap

    /// "Reading" over a book's title, else the tracker's name.
    static func header(_ t: TrackerSnap) -> String {
        if case .thing(let th) = t.look { return th.kindLabel }
        return t.name
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(Self.header(t)).font(W.lockHeader).lineLimit(1).widgetAccentable()
            switch t.look {
            case .thing(let th):
                Text(th.title).lineLimit(1)
                if !th.line.isEmpty { ThingLine(thing: th).opacity(0.9) }
            case .countdown(let big, let line, let title):
                Text(big == "Today" ? "Today" : "\(big) \(line)").lineLimit(1)
                Text(title).lineLimit(1).opacity(0.9)
            case .mood(let mood, let at):
                Text(Mood.named(mood)?.label ?? "How are you?").lineLimit(1).privacySensitive()
                if let at { Text("logged \(at.formatted(date: .omitted, time: .shortened).lowercased())").lineLimit(1).opacity(0.9) }
            case .words(let w):
                Text(w).lineLimit(2).privacySensitive()
            case .check:
                Text(t.value > 0 ? "Done today" : "Not yet today").lineLimit(1)
            default:
                Text([TrackerWords.value(t), TrackerWords.ofGoal(t)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")).lineLimit(1)
                if case .health(let s) = t.look { Text(s).lineLimit(1).opacity(0.9) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A tracker tile in Today's extra large stack.
struct TrackerStackTile: View {
    let t: TrackerSnap
    var body: some View {
        Group {
            switch t.look {
            case .mood(let mood, _):
                HStack(spacing: 8) {
                    if let m = Mood.named(mood) { WidgetMood(m, size: 36) }
                    Text(Mood.named(mood)?.label ?? "How are you?").font(W.italic(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    Spacer(minLength: 0)
                }
            case .thing(let th):
                VStack(alignment: .leading, spacing: 2) {
                    Text(th.title).font(W.italic(14)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    if !th.line.isEmpty { ThingLine(thing: th).font(W.inter(11)).foregroundStyle(MiraTheme.sub) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .countdown(let big, let line, let title):
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(big) ").font(W.serif(17)).foregroundStyle(MiraTheme.ink) + Text(line).font(W.inter(11)).foregroundStyle(MiraTheme.sub)
                    Text(title).font(W.italic(13)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            default:
                VStack(alignment: .leading, spacing: 4) {
                    Text([t.name, TrackerWords.value(t).isEmpty ? nil : TrackerWords.value(t)].compactMap { $0 }.joined(separator: " · ").uppercased())
                        .font(W.inter(9.5).weight(.semibold)).tracking(0.8).foregroundStyle(W.tint(t.tint)).lineLimit(1).minimumScaleFactor(0.8)
                    if t.goal != nil { Bar(fraction: TrackerWords.fraction(t), color: W.tint(t.tint)) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .softFill(t.tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
