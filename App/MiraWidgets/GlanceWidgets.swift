import WidgetKit
import SwiftUI
import AppIntents
import MiraCore
import MiraDesign

// MARK: - 5 · Mira noticed

struct NoticedWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.noticed", provider: ReadProvider(
            sample: { SnapEntry(date: Sample.now, snap: Optional(Sample.noticed)) },
            read: { SnapEntry(date: Date(), snap: WidgetReader().noticedSnap()) })) { entry in
            NoticedContent(snap: entry.snap).widgetURL(W.link("today")).needsStore()
        }
        .configurationDisplayName("Mira noticed")
        .description("One thing Mira noticed in your days, when something stands out.")
        .supportedFamilies([.systemMedium, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

struct NoticedContent: View {
    let snap: NoticedSnap?
    var family: WidgetFamily?
    @Environment(\.widgetFamily) private var envFamily

    var body: some View {
        if (family ?? envFamily) == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 1) {
                Text("Mira noticed").font(W.lockHeader).widgetAccentable()
                Text(snap?.text ?? "Nothing stands out today.").lineLimit(2).privacySensitive()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                // The kind of noticing ("Habit streaks") under Mira's name.
                Kicker(snap.map { "Mira noticed · \($0.kind)" } ?? "Mira noticed")
                if let snap {
                    Fitting([1, 0]) { pill in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(snap.text).font(W.serif(16.5)).foregroundStyle(MiraTheme.ink).lineLimit(4).minimumScaleFactor(0.85)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            // A real link, not a pill that only looks like a button.
                            if pill == 1 { Link(destination: W.link("today")) { Pill("Open Today") } }
                        }
                    }
                } else {
                    Text("Nothing stands out today.").font(W.serif(16.5)).foregroundStyle(MiraTheme.ink)
                    Pencil("i'll say when something does", size: 16)
                    Spacer(minLength: 0)
                }
            }
            .widgetCard(MiraTheme.cardWarm)
        }
    }
}

// MARK: - 6 · Week

struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.week", provider: ReadProvider(
            sample: { SnapEntry(date: Sample.now, snap: Sample.week) },
            read: { SnapEntry(date: Date(), snap: WidgetReader().weekSnap()) })) { entry in
            WeekContent(snap: entry.snap).widgetURL(W.link("calendar")).needsStore()
        }
        .configurationDisplayName("Next seven days")
        .description("The week ahead, one line a day.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

struct WeekContent: View {
    let snap: WeekSnap
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Next seven days").font(W.italic(22)).foregroundStyle(MiraTheme.ink)
                Spacer()
                Kicker(Labels.shortMonthName(snap.today.month))
            }
            .padding(.bottom, 6)
            Fitting([1, 0]) { subs in
                VStack(spacing: 0) {
                    ForEach(snap.days) { d in dayRow(d, subs: subs == 1) }
                    Spacer(minLength: 0)
                }
            }
        }
        .widgetCard(MiraTheme.card)
    }

    private func dayRow(_ d: WeekSnap.Day, subs: Bool) -> some View {
                VStack(spacing: 0) {
                    Rectangle().fill(MiraTheme.line).frame(height: 1)
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(d.day.weekday.short.uppercased()).font(W.inter(10).weight(.semibold))
                                .foregroundStyle(d.day == snap.today ? MiraTheme.accent : MiraTheme.faint)
                            Text("\(d.day.day)").font(W.serif(16)).foregroundStyle(d.day == snap.today ? MiraTheme.accent : MiraTheme.ink)
                        }
                        .fixedSize()
                        .frame(minWidth: 52, alignment: .leading)
                        VStack(alignment: .leading, spacing: 1) {
                            if let first = d.first {
                                Text(first).font(W.serif(14)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                                if subs, let sub = d.sub { Text(sub).font(W.inter(11.5)).foregroundStyle(MiraTheme.faint).lineLimit(1) }
                            } else {
                                Text("nothing planned").font(W.hand(16)).foregroundStyle(MiraTheme.faint)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 5)
                }
    }
}

// MARK: - 7 · Month with moods

struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.month", provider: ReadProvider(
            sample: { SnapEntry(date: Sample.now, snap: Sample.month) },
            read: { SnapEntry(date: Date(), snap: WidgetReader().monthSnap()) })) { entry in
            MonthContent(snap: entry.snap).widgetURL(W.link("calendar")).needsStore()
        }
        .configurationDisplayName("Month with moods")
        .description("This month at a glance, with the mood you logged each day.")
        .supportedFamilies([.systemLarge, .systemExtraLarge])
        .contentMarginsDisabled()
    }
}

struct MonthContent: View {
    let snap: MonthSnap
    var family: WidgetFamily?
    @Environment(\.widgetFamily) private var envFamily

    var body: some View {
        let xl = (family ?? envFamily) == .systemExtraLarge
        HStack(alignment: .top, spacing: 18) {
            grid
            if xl {
                Rectangle().fill(MiraTheme.line).frame(width: 1)
                VStack(alignment: .leading, spacing: 8) {
                    Kicker("Coming up")
                    if snap.coming.isEmpty { Pencil("nothing dated yet", size: 16) }
                    ForEach(snap.coming) { c in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(c.title).font(W.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            if let s = c.sub { Text(s).font(W.inter(12)).foregroundStyle(MiraTheme.faint).timeLabel() }
                        }
                    }
                    Spacer(minLength: 0)
                    if let p = snap.pencil { Text(p).font(W.hand(17)).foregroundStyle(MiraTheme.accentInk).lineLimit(2) }
                }
                .frame(width: 220, alignment: .leading)
            }
        }
        .widgetCard(MiraTheme.card, pad: 18)
    }

    private var grid: some View {
        let lead = (snap.cells.first?.day.weekday.rawValue ?? 0) - snap.weekStart.rawValue
        let blanks = (lead + 7) % 7
        let slots: [MonthSnap.Cell?] = Array(repeating: nil, count: blanks) + snap.cells.map { Optional($0) }
        let rows = Int((Double(slots.count) / 7).rounded(.up))
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(Labels.monthName(snap.today.month)).font(W.italic(24)).foregroundStyle(MiraTheme.ink)
                Spacer()
                if snap.hasMoodTracker { Text("faces are your moods").font(W.inter(11.5)).foregroundStyle(MiraTheme.faint).lineLimit(1) }
            }
            HStack(spacing: 3) {
                ForEach(Weekday.ordered(from: snap.weekStart), id: \.self) { w in
                    Text(w.initial).font(W.inter(9.5).weight(.semibold)).foregroundStyle(MiraTheme.faint).frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 3) {
                ForEach(0..<rows, id: \.self) { r in
                    HStack(spacing: 3) {
                        ForEach(0..<7, id: \.self) { c in
                            let i = r * 7 + c
                            cell(i < slots.count ? slots[i] : nil)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cell(_ c: MonthSnap.Cell?) -> some View {
        ZStack {
            if let c {
                let isToday = c.day == snap.today
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isToday ? MiraTheme.accentSoft : c.day > snap.today ? MiraTheme.paper2 : .clear)
                if let id = c.mood, let m = Mood.named(id) {
                    GeometryReader { g in
                        WidgetMood(m, size: min(g.size.width, g.size.height) * 0.92)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    Text("\(c.day.day)").font(W.serif(14))
                        .foregroundStyle(isToday ? MiraTheme.accentInk : c.day > snap.today ? MiraTheme.ink : MiraTheme.faint)
                }
                if c.planned {
                    VStack { Spacer(); Circle().fill(MiraTheme.accent).frame(width: 4, height: 4).padding(.bottom, 3) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 8 · Project

struct ProjectWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Project"
    static let description = IntentDescription("Pick the project to show.")
    @Parameter(title: "Which project") var project: ProjectEntity?
    init() {}
}

struct ProjectEntry: TimelineEntry {
    let date: Date
    let snap: ProjectSnap?
}

struct ProjectProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ProjectEntry { ProjectEntry(date: Sample.now, snap: Sample.project) }
    func snapshot(for configuration: ProjectWidgetIntent, in context: Context) async -> ProjectEntry {
        if context.isPreview { return ProjectEntry(date: Sample.now, snap: Sample.project) }
        return await read(configuration)
    }
    func timeline(for configuration: ProjectWidgetIntent, in context: Context) async -> Timeline<ProjectEntry> {
        Timeline(entries: [await read(configuration)], policy: .after(W.refresh(every: 60)))
    }
    @MainActor private func read(_ c: ProjectWidgetIntent) -> ProjectEntry {
        ProjectEntry(date: Date(), snap: WidgetReader().projectSnap(id: c.project?.id))
    }
}

struct ProjectWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "mira.project", intent: ProjectWidgetIntent.self, provider: ProjectProvider()) { entry in
            ProjectContent(snap: entry.snap).widgetURL(W.link(entry.snap.map { "project/\($0.id)" } ?? "vision")).needsStore()
        }
        .configurationDisplayName("Project")
        .description("How far along a project is, and the next step.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct ProjectContent: View {
    let snap: ProjectSnap?
    var body: some View {
        Group {
            if let p = snap {
                VStack(alignment: .leading, spacing: 5) {
                    if let a = p.area { Kicker(a) } else { Kicker("Project") }
                    Text(p.title.emojiSpaced).font(W.italic(17)).foregroundStyle(MiraTheme.ink).lineLimit(3).minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                    // The app's one measure: "2 of 4 milestones" over its own bar (5.18).
                    if let words = p.words {
                        Bar(fraction: p.fraction)
                        Text(words).font(W.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                    }
                    if let n = p.next { Text("next: \(n)").font(W.serif(13.5)).foregroundStyle(MiraTheme.ink).lineLimit(2) }
                }
            } else {
                EmptyNote(kicker: "Project", line: "No projects yet.", hint: "tap to start one")
            }
        }
        .widgetCard(MiraTheme.card)
    }
}

// MARK: - 9 · Notebook page

struct NotebookWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.notebook", provider: ReadProvider(
            sample: { SnapEntry(date: Sample.now, snap: Sample.notebook) },
            read: { SnapEntry(date: Date(), snap: WidgetReader().notebookSnap()) })) { entry in
            NotebookContent(snap: entry.snap).widgetURL(W.link("notebook")).needsStore()
        }
        .configurationDisplayName("Notebook page")
        .description("Today's page, where you left it. Tap to keep writing.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct NotebookContent: View {
    let snap: NotebookSnap
    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(MiraTheme.margin).frame(width: 1.5).frame(maxHeight: .infinity).padding(.leading, 20)
            VStack(alignment: .leading, spacing: 1) {
                Kicker("\(snap.day.weekday.short), \(Labels.monthDay(snap.day)) · page")
                if snap.lines.isEmpty {
                    Text("A fresh page.").font(W.hand(22)).foregroundStyle(MiraTheme.ink)
                } else {
                    ForEach(Array(snap.lines.enumerated()), id: \.offset) { _, l in
                        Text(l).font(W.hand(21)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                Text(snap.lines.isEmpty ? "Tap to start writing" : "Tap to keep writing").font(W.inter(11.5)).foregroundStyle(MiraTheme.faint)
            }
            .padding(.leading, 30).padding(.trailing, 16).padding(.vertical, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(MiraTheme.cardWarm, for: .widget)
    }
}

// MARK: - 10 · Inbox

struct InboxWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "mira.inbox", provider: ReadProvider(
            sample: { SnapEntry(date: Sample.now, snap: Sample.inbox) },
            read: { SnapEntry(date: Date(), snap: WidgetReader().inboxSnap()) })) { entry in
            InboxContent(snap: entry.snap).widgetURL(W.link("inbox")).needsStore()
        }
        .configurationDisplayName("Inbox")
        .description("How much is waiting to be filed.")
        .supportedFamilies([.accessoryRectangular])
    }
}

struct InboxContent: View {
    let snap: InboxSnap
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(snap.count == 0 ? "Inbox" : "Inbox · \(snap.count) to file").font(W.lockHeader).widgetAccentable()
            if snap.count == 0 {
                Text("All filed")
            } else {
                Text(Self.from(snap)).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(.clear, for: .widget)
    }

    static func from(_ s: InboxSnap) -> String {
        var parts: [String] = []
        if s.fromPage > 0 { parts.append("\(s.fromPage) from your page") }
        if s.other > 0 { parts.append("\(s.other) added") }
        return parts.joined(separator: ", ")
    }
}
