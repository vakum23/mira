import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - Habits

/// Habits (prototype `vision.css` .hb-*): "1 of 6 today" with a small ring, Today | Week | Month,
/// New habit (trackers live on Today); a card per habit with a big ring, how it's going, the streak and a
/// log pill; then Routines with their steps to tick, Run it and Edit; then paused habits. On
/// iPhone, one row per habit under an All | Routines filter (prototype phone-mid-_vision_habits).
struct HabitsList: View {
    let open: (Habit) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// All | Routines, in the page header (build 10).
    @Binding var phoneFilter: PhoneFilter
    @State private var span: Span = .today
    @State private var routineEdit: RoutineTarget?
    @State private var running: Routine?

    enum Span: Hashable { case today, week, month }
    enum PhoneFilter: Hashable { case all, routines }
    struct RoutineTarget: Identifiable { let routine: Routine?; var id: String { routine?.id.uuidString ?? "new" } }

    var body: some View {
        let _ = session.revision
        let today = session.today
        let all = session.queries.habits()
        let live = all.filter { !$0.isPaused }
        let paused = all.filter(\.isPaused)
        let stats = Dictionary(uniqueKeysWithValues: all.map { ($0.id, session.queries.stats(for: $0, today: today, weekStart: session.weekStart)) })
        let due = session.queries.habitsDue(on: today)
        let doneToday = due.filter { stats[$0.id]?.isDoneToday == true }.count
        let compact = sizeClass == .compact
        let cols = compact ? 1 : 2
        VStack(alignment: .leading, spacing: 16) {
            // "3 of 8 done today" is the list's first line, not the header's (build 10); on iPad and
            // Mac the cards' Today | Week | Month goes beside it, or under it where it doesn't fit.
            if compact || phoneFilter == .routines {
                summary(doneToday, due.count)
            } else {
                Fits {
                    HStack(spacing: 14) { summary(doneToday, due.count); Spacer(minLength: 8); spanSwitch }
                } narrow: {
                    VStack(alignment: .leading, spacing: 10) { summary(doneToday, due.count); spanSwitch }
                }
            }
            if all.isEmpty && phoneFilter != .routines {
                Text("No habits yet.").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            }
            if compact {
                if phoneFilter == .all {
                    habitLists(live, today: today) { habits in
                        LazyVStack(spacing: 0) {
                            ForEach(habits) { h in
                                HabitRow(habit: h, stats: stats[h.id]!, open: { open(h) }, moves: HabitOrder.moves(h, in: habits, session))
                                    .edgeRule(.bottom, when: h.id != habits.last?.id)
                                    .modifier(HabitOrder(habit: h, list: habits))
                            }
                        }
                        .padding(.horizontal, 16)
                        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
                        .miraCardShadow()
                    }
                    // Routines show with the habits, not only under Routines (Dec 21).
                    routines(cols: 1, today: today, heading: true)
                    pausedTray(paused, stats: stats)
                    archivedFold
                } else {
                    routines(cols: 1, today: today, heading: false)
                }
            } else if phoneFilter == .routines {
                routines(cols: cols, today: today, heading: false)
            } else {
                habitLists(live, today: today) { habits in
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: cols), spacing: 14) {
                        ForEach(habits) { h in
                            HabitCard(habit: h, stats: stats[h.id]!, span: span, open: { open(h) }, moves: HabitOrder.moves(h, in: habits, session))
                                .modifier(HabitOrder(habit: h, list: habits))
                        }
                    }
                }
                routines(cols: cols, today: today, heading: true)
                pausedTray(paused, stats: stats)
                archivedFold
            }
        }
        .offersAdd(.vision(phoneFilter == .routines ? .routines : .habits)) { t in
            if t == .routine { routineEdit = RoutineTarget(routine: nil) }
        }
        .sheet(item: $routineEdit) { RoutineEditSheet(routine: $0.routine) }
        .sheet(item: $running) { RoutineSheet(routine: $0, day: today) }
        // A routine found in Search or Ask opens with its steps (build 13, spec 1.7).
        .onChange(of: session.opening, initial: true) { _, o in
            guard case .routine(let id)? = o else { return }
            session.opening = nil
            running = session.queries.routines().first { $0.id == id }
        }
    }

    /// A dozen habits or fewer as one list; more fold by routine, then "Due today", then "Other
    /// days". Only what's due starts open.
    @ViewBuilder
    private func habitLists<L: View>(_ live: [Habit], today: LocalDay, @ViewBuilder list: @escaping ([Habit]) -> L) -> some View {
        if let groups = session.queries.habitGroups(live, on: today) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(groups) { g in
                    // The count says what it counts: "2 of 5 done", "4 habits" (UI review 24).
                    FoldSection(g.title, id: "habits.\(g.id)", meta: foldCount(g, today: today), startsOpen: g.id == "due") {
                        if let routine = g.routine {
                            // A routine's habits are short rows, never a card each, with one button
                            // for all of them (UX review P20).
                            VStack(alignment: .leading, spacing: 10) {
                                routineRows(g.habits)
                                Button { session.perform { $0.logRoutine(routine, on: today) } } label: {
                                    HStack(spacing: 6) { LineIcon(.check, size: 12); Text("Log the whole routine") }
                                }
                                .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                            }
                            .padding(.bottom, 12)
                        } else {
                            list(g.habits).padding(.bottom, 12)
                        }
                    }
                }
            }
        } else if !live.isEmpty {
            list(live)
        }
    }

    private func routineRows(_ habits: [Habit]) -> some View {
        let today = session.today
        return VStack(spacing: 0) {
            ForEach(habits) { h in
                HabitRow(habit: h, stats: session.queries.stats(for: h, today: today, weekStart: session.weekStart), open: { open(h) })
                    .edgeRule(.bottom, when: h.id != habits.last?.id)
            }
        }
        .padding(.horizontal, 16)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
    }

    /// "2 of 5 done" for what's due, "4 habits" for the rest: beside the title, never wrapped
    /// into it (UI recheck R9).
    private func foldCount(_ g: HabitGroup, today: LocalDay) -> String {
        let n = g.habits.count
        guard g.routine != nil || g.id == "due" else { return "\(n) \(n == 1 ? "habit" : "habits")" }
        let done = g.habits.filter { session.queries.stats(for: $0, today: today, weekStart: session.weekStart).isDoneToday }.count
        return "\(done) of \(n) done"
    }

    /// "3 of 45 done today", one plain line (UI review 24). No ring beside it: a circle is a
    /// habit to tick, never a count (build 13, house rule 2).
    private func summary(_ done: Int, _ total: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(total == 0 ? "Nothing due today" : "\(done) of \(total) done today")
                .font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(done > 0 ? MiraTheme.ink : MiraTheme.sub)
        }
        // The list's whole first line: it wraps at large text rather than being cut.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done) of \(total) habits done today")
    }

    private var spanSwitch: some View {
        MiraSegment([.init(Span.today, "Today"), .init(Span.week, "Week"), .init(Span.month, "Month")], selection: $span).fixedSize()
    }

    private var archivedFold: some View {
        ArchivedFold(rows: session.queries.archivedHabits().map { h in
            .init(id: h.id, title: h.title, detail: h.rhythm.label(unit: h.unit)) { session.perform { $0.unarchive(h) } }
        })
    }

    /// Paused habits, out of the grid in a quiet paper-2 tray, each with Resume (prototype
    /// "Paused and archived"; archived ones are in the fold below).
    @ViewBuilder
    private func pausedTray(_ paused: [Habit], stats: [UUID: HabitStats]) -> some View {
        if !paused.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("PAUSED").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.5).foregroundStyle(MiraTheme.faint)
                    .padding(.bottom, 6)
                ForEach(paused) { h in
                    HStack(spacing: 10) {
                        Button { open(h) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                EmojiTitle(h.title).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.sub)
                                Text(h.rhythm.label(unit: h.unit)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Button("Resume") { session.perform { $0.setPaused(h, false) } }
                            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                            .accessibilityLabel("Resume \(h.title)")
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 18))
            .padding(.top, 8)
        }
    }

    @ViewBuilder
    private func routines(cols: Int, today: LocalDay, heading: Bool) -> some View {
        let all = session.queries.routineProgress(on: today, everyDay: true)
        // Today's first; the rest under "Other days", folded but never hidden (astrid: "as long as
        // my routines also show").
        let progress = all.filter { $0.routine.isDue(on: today) }
        let other = all.filter { !$0.routine.isDue(on: today) }
        let done = Set(session.queries.dayRecord(on: today)?.doneStepIDs ?? [])
        if heading {
            // No "New routine" link here: the page's + makes one (spec 3.11).
            Text("Routines").font(MiraTheme.Fonts.serifItalic(28)).foregroundStyle(MiraTheme.ink)
                .padding(.top, 18)
        }
        if all.isEmpty {
            Text("A routine is a few steps you do together, like a morning or a night.")
                .font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub)
        }
        routineGrid(progress, cols: cols, today: today, done: done)
        if !other.isEmpty {
            FoldSection("Other days", id: "habits.routines.other", count: other.count, startsOpen: progress.isEmpty) {
                routineGrid(other, cols: cols, today: today, done: done)
            }
        }
    }

    private func routineGrid(_ progress: [(routine: Routine, done: Int, total: Int)], cols: Int, today: LocalDay, done: Set<String>) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: cols), spacing: 14) {
            ForEach(progress, id: \.routine.id) { r in
                let list = progress.map(\.routine)
                RoutineCard(routine: r.routine, done: r.done, total: r.total, doneIDs: done, today: today,
                            run: { running = r.routine }, edit: { routineEdit = RoutineTarget(routine: r.routine) })
                    .reorderable("mira.routine:", id: r.routine.id.uuidString, moves: reorderMoves(r.routine, in: list) { r, l, t in
                        session.perform { $0.moveRoutine(r, in: l, before: t) }
                    }) { id in
                        guard let moved = list.first(where: { $0.id.uuidString == id }) else { return }
                        session.perform { $0.moveRoutine(moved, in: list, before: r.routine) }
                    }
            }
        }
    }
}

/// The streak mark: a small amber flame drawn as a line glyph, sized with the text beside it.
struct StreakMark: View {
    @ScaledMetric(relativeTo: .caption) private var size: CGFloat = 10
    var body: some View {
        StreakShape().fill(MiraTheme.Vision.streak)
            .frame(width: size * 0.8, height: size)
            .accessibilityHidden(true)
    }
}

struct StreakShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        p.move(to: CGPoint(x: r.minX + w * 0.5, y: r.minY))
        p.addCurve(to: CGPoint(x: r.minX + w, y: r.minY + h * 0.66),
                   control1: CGPoint(x: r.minX + w * 0.62, y: r.minY + h * 0.22),
                   control2: CGPoint(x: r.minX + w, y: r.minY + h * 0.38))
        p.addCurve(to: CGPoint(x: r.minX + w * 0.5, y: r.maxY),
                   control1: CGPoint(x: r.minX + w, y: r.minY + h * 0.88),
                   control2: CGPoint(x: r.minX + w * 0.78, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.minX, y: r.minY + h * 0.66),
                   control1: CGPoint(x: r.minX + w * 0.22, y: r.maxY),
                   control2: CGPoint(x: r.minX, y: r.minY + h * 0.88))
        p.addCurve(to: CGPoint(x: r.minX + w * 0.5, y: r.minY),
                   control1: CGPoint(x: r.minX, y: r.minY + h * 0.38),
                   control2: CGPoint(x: r.minX + w * 0.38, y: r.minY + h * 0.22))
        p.closeSubpath()
        return p
    }
}

/// How a habit reads, the same on its card, its row and its page: "10 of 20 pages" for an amount
/// she logs, "5,760 to go" for one Apple Health fills, "+10 pages" on its button.
enum HabitWords {
    static func amount(_ h: Habit, stats: HabitStats) -> String? {
        guard case .amountPerDay(let goal) = h.rhythm else { return nil }
        let v = stats.todayValue
        if v >= goal { return "done today" }
        if h.source == .health { return "\(Int(goal - v).formatted()) to go" }
        let unit = h.unit.map { " \($0)" } ?? ""
        return "\(Int(v).formatted()) of \(Int(goal).formatted())\(unit)"
    }

    /// The amount one tap logs, as its button reads: "+10 pages".
    static func step(_ h: Habit) -> String? {
        guard let step = h.rhythm.quickStep else { return nil }
        return "+\(Int(step).formatted()) \(h.unit ?? "")".trimmingCharacters(in: .whitespaces)
    }

    static func streak(_ stats: HabitStats) -> String {
        stats.streakUnit == .week ? (stats.streak == 1 ? "week met" : "weeks met") : (stats.streak == 1 ? "day" : "days")
    }

    /// - Parameter doneAt: when today's tick was made: a ticked check reads "done at 7:07 PM",
    ///   quiet meta under the name now the pill is gone (build 13).
    static func sub(_ h: Habit, stats: HabitStats, today: LocalDay, doneAt: Date? = nil) -> String {
        if h.isPaused { return "paused" }
        if case .onDays = h.rhythm, !h.rhythm.isScheduled(on: today) {
            let next = (1...7).map { today.adding(days: $0) }.first { h.rhythm.isScheduled(on: $0) }
            return next.map { "rest day · next \(String(Weekday.name($0.weekday).prefix(3)))" } ?? "rest day"
        }
        if let a = amount(h, stats: stats) { return a }
        if case .timesPerWeek(let n) = h.rhythm { return "\(stats.weekMet) of \(n) this week" }
        if stats.isDoneToday, let doneAt { return "done at \(DoneStamp.words(doneAt))" }
        return stats.isDoneToday ? "done today" : "not yet today"
    }
}

/// One habit as a row on iPhone: the habit's circle (tap logs it), then the italic title and how
/// it's going (tap opens the habit). No log pill: the circle is the one way to log, on every page
/// (build 13, astrid's "why can't I just click the circle"), so the title gets the row's width.
struct HabitRow: View {
    let habit: Habit
    let stats: HabitStats
    let open: () -> Void
    /// Move up / Move down, in the row's long-press menu beside "Log anyway".
    var moves = ReorderMoves()
    @Environment(MiraSession.self) private var session
    @ScaledMetric(relativeTo: .body) private var ring: CGFloat = 44

    var body: some View {
        let h = habit
        let today = session.today
        let sub = HabitWords.sub(h, stats: stats, today: today, doneAt: session.queries.doneAt(h, on: today))
        HStack(spacing: 12) {
            HabitCheck(habit: h, day: today, size: ring, look: .vision, open: open)
            Button(action: open) {
                VStack(alignment: .leading, spacing: 2) {
                    EmojiTitle(h.title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                    Text(sub).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub).lineLimit(2)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(h.title), \(sub)")
            .accessibilityHint("Opens the habit")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open() }
            .habitMenu(h, day: today) { ReorderMenuItems(moves) }
        }
        .padding(.vertical, 12)
    }
}

/// One habit as a card.
struct HabitCard: View {
    let habit: Habit
    let stats: HabitStats
    let span: HabitsList.Span
    let open: () -> Void
    var moves = ReorderMoves()
    @Environment(MiraSession.self) private var session
    @ScaledMetric(relativeTo: .body) private var ring: CGFloat = 72

    var body: some View {
        let today = session.today
        let h = habit
        let restDay: Bool = { if case .onDays = h.rhythm { return !h.rhythm.isScheduled(on: today) } else { return false } }()
        let done = stats.isDoneToday
        let sub = HabitWords.sub(h, stats: stats, today: today, doneAt: session.queries.doneAt(h, on: today))
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(h.rhythm.label(unit: h.unit).uppercased())
                    .font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                Spacer()
                if h.source == .health {
                    Text("Apple Health").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                        .padding(.horizontal, 8).padding(.vertical, 2).background(MiraTheme.chip, in: Capsule())
                }
            }
            HStack(spacing: 16) {
                // A goal reached fills the ring, an amount habit's too (review 05, UI 5). The ring
                // logs; the name opens the habit (build 13).
                HabitCheck(habit: h, day: today, size: ring, look: .vision, showsCount: true, open: open)
                Button(action: open) {
                    VStack(alignment: .leading, spacing: 3) {
                        EmojiTitle(h.title).font(MiraTheme.Fonts.serifItalic(23)).foregroundStyle(restDay ? MiraTheme.sub : MiraTheme.ink).lineLimit(2)
                        Text(sub).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub).lineLimit(2)
                        if stats.streak > 0 {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                StreakMark()
                                Text("\(stats.streak)").font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
                                Text(HabitWords.streak(stats)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // One label, as Today reads it (review 05, UI 12).
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(h.title), \(sub)\(stats.streak > 0 ? ", \(stats.streak) \(HabitWords.streak(stats))" : "")")
                .accessibilityHint("Opens the habit")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { open() }
                .habitMenu(h, day: today) { ReorderMenuItems(moves) }
            }
            footer(h, restDay: restDay, today: today)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [done ? MiraTheme.Vision.met : MiraTheme.card, MiraTheme.card], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(MiraTheme.line))
    }

    @ViewBuilder
    private func footer(_ h: Habit, restDay: Bool, today: LocalDay) -> some View {
        let days = (0..<7).map { today.startOfWeek(session.weekStart).adding(days: $0) }
        switch span {
        case .week:
            HabitWeekCircles(habit: h, days: days, marked: today)
        case .month:
            MonthHeat(habit: h, today: today)
        case .today:
            if restDay {
                // A rest day has no circle of its own: the week's circles instead, so an earlier
                // day can still be put right (spec 1.6).
                HabitWeekCircles(habit: h, days: days, marked: today)
            } else if case .amountPerDay = h.rhythm {
                ProgressLine(stats.progress, grows: true)
            }
        }
    }
}

/// A routine as a card: time, steps, a ring of how many are done, each step to tick, Run it and Edit.
struct RoutineCard: View {
    let routine: Routine
    let done: Int
    let total: Int
    let doneIDs: Set<String>
    let today: LocalDay
    let run: () -> Void
    let edit: () -> Void
    @Environment(MiraSession.self) private var session

    /// "ROUTINE · 7:00 AM · MON, WED".
    private var kicker: String {
        var parts = ["ROUTINE"]
        if let m = routine.timeMinute { parts.append(Labels.time(minute: m)) }
        if let days = routine.days { parts.append(days.label.uppercased()) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        let next = routine.steps.first { !doneIDs.contains($0.id.uuidString) }
        VStack(alignment: .leading, spacing: 12) {
            TitleRow {
                Text(kicker)
                    .font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
            } trailing: {
                Text("\(total) \(total == 1 ? "step" : "steps")").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                    .padding(.horizontal, 8).padding(.vertical, 2).background(MiraTheme.chip, in: Capsule())
            }
            // How far along is a bar with "2 of 4", not a ring: a circle is a habit to tick
            // (build 13, house rule 2). Each step below has its own box to tick.
            VStack(alignment: .leading, spacing: 6) {
                Text(routine.title).font(MiraTheme.Fonts.serifItalic(23)).foregroundStyle(MiraTheme.ink)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                Text(total == 0 ? "No steps yet" : done == total ? "all steps done" : next.map { "next: \($0.title)" } ?? "")
                    .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                if total > 0 {
                    HStack(spacing: 10) {
                        ProgressLine(Double(done) / Double(total))
                        Text("\(done) of \(total)").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                            .lineLimit(1).fixedSize()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(done) of \(total) steps done")
                }
            }
            VStack(spacing: 2) {
                ForEach(routine.steps) { step in
                    let isDone = doneIDs.contains(step.id.uuidString)
                    HStack(spacing: 10) {
                        // The same check as Today's routine steps (review 05, designer 2).
                        Check(isDone: isDone, size: 18, label: step.title) { session.performQuietly { $0.toggleStep(step, on: today) } }
                        Text(step.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(isDone ? MiraTheme.pencil : MiraTheme.ink)
                            .strikethrough(isDone, color: MiraTheme.sub)
                        Spacer()
                        // Only while the habit is live; the same tag as "4 steps" above.
                        if session.queries.habit(for: step) != nil {
                            Text("Habit").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                                .lineLimit(1).fixedSize()
                                .padding(.horizontal, 8).padding(.vertical, 2).background(MiraTheme.chip, in: Capsule())
                        }
                    }
                    .padding(.vertical, 4)
                    // Her order for the steps: drag, or Move up / Move down.
                    .reorderable("mira.step.\(routine.id.uuidString):", id: step.id.uuidString, moves: stepMoves(step)) { id in
                        let steps = routine.steps
                        guard let from = steps.firstIndex(where: { $0.id.uuidString == id }),
                              let to = steps.firstIndex(where: { $0.id == step.id }) else { return }
                        session.perform { $0.moveStep(of: routine, from: from, before: to) }
                    }
                }
            }
            FlowLayout(spacing: 14) {
                Button(total > 0 && done == total ? "Run again" : "Run it", action: run).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                Button("Edit", action: edit).buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [MiraTheme.Vision.routine, MiraTheme.card], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(MiraTheme.line))
    }

    private func stepMoves(_ step: RoutineStep) -> ReorderMoves {
        let steps = routine.steps
        guard let i = steps.firstIndex(where: { $0.id == step.id }) else { return ReorderMoves() }
        return ReorderMoves(
            up: i > 0 ? { session.perform { $0.moveStep(of: routine, from: i, before: i - 1) } } : nil,
            down: i < steps.count - 1 ? { session.perform { $0.moveStep(of: routine, from: i, before: i + 2 < steps.count ? i + 2 : nil) } } : nil)
    }
}

/// New routine or edit one: a name, a time (the shared time picker) and steps, one per line.
struct RoutineEditSheet: View {
    let routine: Routine?
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var minute: Int?
    @State private var steps: [String] = [""]
    @State private var failed = false
    @State private var confirmDelete = false

    var body: some View {
        // The title on top; Cancel and Save pinned in the footer while the steps scroll (build 14, 5.10).
        VStack(spacing: 0) {
        FormSheetTitle(routine == nil ? "New routine" : "Edit routine")
            .padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 8)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                FieldLabel("Name")
                PlainField(placeholder: "Morning, night, Sunday reset", text: $title, failed: failed, submit: save)
                if failed { Text("Give it a name.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
                FieldLabel("Time")
                MiraTimePicker(minute: $minute)
                FieldLabel("Steps")
                ForEach(steps.indices, id: \.self) { i in
                    HStack(spacing: 8) {
                        Text("\(i + 1)").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.faint).frame(minWidth: 18)
                        PlainField(placeholder: "a step", text: Binding(get: { i < steps.count ? steps[i] : "" }, set: { if i < steps.count { steps[i] = $0 } }), submit: { steps.append("") })
                        if steps.count > 1 {
                            Button { steps.remove(at: i) } label: { LineIcon(.close, size: 13).foregroundStyle(MiraTheme.faint) }
                                .buttonStyle(.plain).accessibilityLabel("Remove step \(i + 1)")
                        }
                    }
                }
                Button { steps.append("") } label: { HStack(spacing: 5) { LineIcon(.plus, size: 12); Text("Add a step") } }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                if routine != nil {
                    Button("Delete routine") { confirmDelete = true }.buttonStyle(MiraButtonStyle(kind: .danger))
                        .padding(.top, 6)
                }
            }
            .padding(24)
        }
        }
        .formButtonBar { FormFooter(save: save) }
        .background(MiraTheme.paper)
        .onAppear {
            if let routine {
                title = routine.title
                minute = routine.timeMinute
                steps = routine.steps.map(\.title) + [""]
            }
        }
        // The shared confirm sheet, as for a project or a habit (review 05, UI 13).
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(title: "Delete \(routine?.title ?? "this routine")?", message: DeleteWords.goesToTrash, confirmLabel: "Delete") {
                if let routine { session.perform { $0.delete(routine) } }
                dismiss()
            }
        }
    }

    private func save() {
        do {
            if let routine {
                try session.perform { try $0.update(routine, title: title, timeMinute: minute, steps: steps) }
            } else {
                try session.perform { try $0.addRoutine(title: title, timeMinute: minute, steps: steps).1 }
            }
            dismiss()
        } catch {
            failed = true
        }
    }
}

/// The last 28 days as a small heatmap: a square is filled only on a day the goal was met, rest
/// days and days before it started are left faint (the same days the habit page counts).
struct MonthHeat: View {
    let habit: Habit
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    var body: some View {
        let first = today.adding(days: -27)
        let met = session.queries.metDays(of: habit, in: first...today)
        let start = habit.startedOn ?? first
        let cell = MiraTheme.Metrics.heatCell
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: 2), count: 7), spacing: 2) {
            ForEach(0..<28, id: \.self) { i in
                let d = first.adding(days: i)
                let due = d >= start && habit.rhythm.isScheduled(on: d)
                RoundedRectangle(cornerRadius: 2)
                    .fill(met.contains(d) ? MiraTheme.accent : due ? MiraTheme.chip : MiraTheme.chip.opacity(0.4))
                    .frame(width: cell, height: cell)
            }
        }
        .frame(width: cell * 7 + 2 * 7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(met.count) days met in the last four weeks")
    }
}

/// One habit (prototype `.hd-*`): rhythm kicker, italic title, streak, Edit · Pause · Archive; then
/// Today with a big ring and Log it, This week with day pips, the month as a line, and History.
/// On iPhone the parts sit under Now | {Month} | History, and Pause and Archive go in a ⋯ menu.
struct HabitPage: View {
    let habit: Habit
    /// Back to Habits, once this one is archived or deleted.
    var gone: () -> Void = {}
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var editing = false
    @State private var confirmArchive = false
    @State private var confirmDelete = false
    @State private var width: CGFloat = 1100
    @State private var part: Part = .now

    enum Part: Hashable { case now, month, history }

    /// "3 times a week": counted by the week, not the day.
    private var weekly: Bool { if case .timesPerWeek = habit.rhythm { return true } else { return false } }

    var body: some View {
        let _ = session.revision
        let today = session.today
        let stats = session.queries.stats(for: habit, today: today, weekStart: session.weekStart)
        let months = session.queries.monthsMet(of: habit, today: today, weekStart: session.weekStart)
        let wide = width >= 760
        VStack(alignment: .leading, spacing: 18) {
            head(stats)
            if weekly {
                // A few times a week: the week is the real answer, so it leads and there's no
                // "not yet today" ring (UI review 27).
                weekCard(stats, today)
                if let m = months.first { monthCard(m, today) }
                historyCard(months)
            } else if wide {
                HStack(alignment: .top, spacing: 18) { todayCard(stats, today); weekCard(stats, today) }
                if let m = months.first { monthCard(m, today) }
                HStack(alignment: .top, spacing: 18) { historyCard(months); Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
            } else if sizeClass == .compact {
                MiraSegment([.init(Part.now, "Now"), .init(.month, Labels.monthName(today.month)), .init(.history, "History")], selection: $part).fixedSize()
                switch part {
                case .now: todayCard(stats, today); weekCard(stats, today)
                case .month: if let m = months.first { monthCard(m, today) }
                case .history: historyCard(months)
                }
            } else {
                todayCard(stats, today)
                weekCard(stats, today)
                if let m = months.first { monthCard(m, today) }
                historyCard(months)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(isPresented: $editing) { HabitEditSheet(habit: habit) }
        .sheet(isPresented: $confirmArchive) {
            ConfirmSheet(title: "Archive \(habit.title)?", message: "Its history stays. You can bring it back from Archived, at the end of Habits.", confirmLabel: "Archive", danger: false) {
                session.perform { $0.archive(habit) }
                gone()
            }
        }
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(title: "Delete \(habit.title)?", message: "\(DeleteWords.goesToTrash) Its history goes with it.", confirmLabel: "Delete") {
                session.perform { $0.delete(habit) }
                gone()
            }
        }
    }

    private func head(_ stats: HabitStats) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text((habit.isPaused ? "Paused" : habit.rhythm.label(unit: habit.unit)).uppercased())
                .font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint)
            Text(habit.title).font(MiraTheme.Fonts.serifItalic(44)).foregroundStyle(MiraTheme.ink)
            FlowRow(spacing: 14) {
                if stats.streak > 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        StreakMark()
                        Text("\(stats.streak)").font(MiraTheme.Fonts.serif(22)).foregroundStyle(MiraTheme.ink)
                        Text(HabitWords.streak(stats)).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                    }
                }
                // The same header actions, at the same height, as every page (UI review 38).
                Button { editing = true } label: { HStack(spacing: 5) { LineIcon(.pencil, size: 11); Text("Edit") } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost))
                if sizeClass != .compact {
                    Button(habit.isPaused ? "Resume" : "Pause") { session.perform { $0.setPaused(habit, !habit.isPaused) } }
                        .font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain)
                }
                MiraMenu {
                    if sizeClass == .compact {
                        Button(habit.isPaused ? "Resume" : "Pause") { session.perform { $0.setPaused(habit, !habit.isPaused) } }
                    }
                    Button("Archive…") { confirmArchive = true }
                    Button("Delete…", role: .destructive) { confirmDelete = true }
                } label: {
                    HeaderMore()
                }
                .accessibilityLabel("More for \(habit.title)")
            }
        }
    }

    private func kicker(_ t: String) -> some View {
        Text(t.uppercased()).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.5).foregroundStyle(MiraTheme.faint)
    }

    private func todayCard(_ stats: HabitStats, _ today: LocalDay) -> some View {
        let done = stats.isDoneToday
        return VStack(alignment: .leading, spacing: 12) {
            kicker("Today")
            HStack(spacing: 22) {
                // The big ring is the habit's circle: tap logs, long press sets an amount's total.
                HabitCheck(habit: habit, day: today, size: MiraTheme.Metrics.bigRing, look: .vision, showsCount: true)
                VStack(alignment: .leading, spacing: 10) {
                    Text(done ? "done today" : !habit.rhythm.isScheduled(on: today) ? "rest day" : HabitWords.amount(habit, stats: stats) ?? "not yet today")
                        .font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                    if let meta = todayMeta(stats, today) {
                        Text(meta).font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 4)
        }
        .padding(MiraTheme.Metrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [done ? MiraTheme.Vision.soon : MiraTheme.card, MiraTheme.card], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous))
        .miraCardShadow()
        .habitMenu(habit, day: today)
    }

    /// Under "done today": when it was ticked; on a rest day, the next day it's due; for an
    /// amount, what one tap adds. Nothing when there's nothing to say.
    private func todayMeta(_ stats: HabitStats, _ today: LocalDay) -> String? {
        if habit.source == .health { return "from Apple Health" }
        if case .rest(let next) = session.queries.mark(of: habit, on: today, today: today, weekStart: session.weekStart) {
            return next.map { "next \($0.weekday.short)" }
        }
        if stats.isDoneToday, !habit.rhythm.isAmount, let at = session.queries.doneAt(habit, on: today) { return "done at \(DoneStamp.words(at))" }
        if let step = HabitWords.step(habit) { return "\(step) a tap" }
        return nil
    }

    private func weekCard(_ stats: HabitStats, _ today: LocalDay) -> some View {
        let start = today.startOfWeek(session.weekStart)
        let days = (0..<7).map { start.adding(days: $0) }
        return Card {
            kicker("This week")
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(stats.weekMet)/\(stats.weekTarget)").font(MiraTheme.Fonts.serif(34)).foregroundStyle(MiraTheme.ink)
                Text(stats.weekLeft == 0 ? "nothing left this week" : "\(stats.weekLeft) left this week").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            // With no today card, today's circle lives here.
            if weekly {
                HStack(spacing: 10) {
                    HabitCheck(habit: habit, day: today, size: 36, look: .vision)
                    Text(stats.isDoneToday ? session.queries.doneAt(habit, on: today).map { "done at \(DoneStamp.words($0))" } ?? "done today" : "today")
                        .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                }
            }
            // Each day so far is a circle to tick or untick for that day (spec 1.6); days to
            // come and rest days are plain letters.
            HabitWeekCircles(habit: habit, days: days, marked: today)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
    }

    private func monthCard(_ m: HabitMonth, _ today: LocalDay) -> some View {
        let len = LocalDay.daysIn(month: m.first.month, year: m.first.year)
        return Card {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    kicker(Labels.monthName(m.first.month))
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(m.met)").font(MiraTheme.Fonts.serif(34)).foregroundStyle(MiraTheme.ink)
                        Text("of \(m.days) \(m.unit)\(m.days == 1 ? "" : "s")").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                    }
                }
                Spacer()
                if !m.isWeekly {
                    HStack(spacing: 14) {
                        HStack(spacing: 5) { Capsule().fill(MiraTheme.Vision.fill).frame(width: MiraTheme.Metrics.legendLine.width, height: MiraTheme.Metrics.legendLine.height); Text("met") }
                        HStack(spacing: 5) { Dot(MiraTheme.accent); Text("today") }
                    }
                    .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                }
            }
            if m.isWeekly {
                // A weekly habit: one block a week, filled when that week's goal was met (R2).
                HStack(spacing: 4) {
                    ForEach(m.weeks, id: \.self) { w in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(m.metWeeks.contains(w) ? MiraTheme.Vision.fill : MiraTheme.line)
                            .frame(height: MiraTheme.Metrics.weekBlock)
                    }
                }
                .padding(.top, 8)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(m.met) of \(m.days) weeks met in \(Labels.monthName(m.first.month))")
            } else {
            GeometryReader { g in
                let w = g.size.width
                let x: (Int) -> CGFloat = { CGFloat($0 - 1) / CGFloat(max(1, len - 1)) * w }
                ZStack(alignment: .topLeading) {
                    Rule().offset(y: 9)
                    ForEach(Array(m.metDays), id: \.self) { d in
                        Rectangle().fill(MiraTheme.Vision.fill).frame(width: w / CGFloat(len) + 1.5, height: 3.5).offset(x: x(d), y: 8)
                    }
                    Dot(MiraTheme.accent, size: MiraTheme.Metrics.largeDot)
                        .shadow(color: MiraTheme.accent.opacity(0.6), radius: 6)
                        .offset(x: x(today.day) - 5, y: 4.5)
                    ForEach([1, 8, 15, 22, len], id: \.self) { d in
                        Text("\(d)").font(MiraTheme.Fonts.inter(10).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                            .fixedSize().offset(x: d == len ? x(d) - 12 : x(d), y: 22)
                    }
                }
            }
            .frame(height: MiraTheme.Metrics.monthStrip)
            .padding(.top, 8)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(m.met) of \(m.days) days met in \(Labels.monthName(m.first.month))")
            }
        }
    }

    private func historyCard(_ months: [HabitMonth]) -> some View {
        Card {
            CalCardHead("History", meta: weekly ? "weeks met" : "days met")
            ForEach(Array(months.enumerated()), id: \.element.id) { i, m in
                HStack(spacing: 16) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(Labels.shortMonthName(m.first.month)).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                        if m.isCurrent { Text("so far").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk) }
                    }
                    .frame(minWidth: 100, alignment: .leading)
                    ProgressLine(m.days == 0 ? 0 : Double(m.met) / Double(m.days), grows: true)
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("\(m.met)").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
                        Text("/\(m.days)").font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.sub)
                    }
                    .frame(minWidth: 60, alignment: .trailing)
                }
                .padding(.vertical, 8)
                .edgeRule(.bottom, when: i < months.count - 1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(Labels.monthName(m.first.month)), \(m.met) of \(m.days) \(m.unit)s met")
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// New or edited habit: a name and a rhythm, through chips and the shared step chips.
struct HabitEditSheet: View {
    let habit: Habit?
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var mode: Mode = .daily
    @State private var days: Set<Weekday> = []
    @State private var perWeek = 3
    @State private var amountText = "10"
    @State private var amountFailed = false
    @State private var unit = ""
    @State private var failed = false
    @FocusState private var naming: Bool

    enum Mode: Hashable { case daily, onDays, perWeek, amount }

    var body: some View {
        // As tall as the form, with the cursor in Name, and Cancel and Save pinned in the footer
        // above the keyboard like every form (build 14, 5.9 and 5.10: it opened as a tall, nearly
        // empty page with the keyboard down and its buttons under the form).
        VStack(alignment: .leading, spacing: 14) {
            FormSheetTitle(habit == nil ? "New habit" : "Edit habit")
            FieldLabel("Name")
            PlainField(placeholder: "Read, walk, stretch", text: $title, failed: failed, submit: save)
                .focused($naming)
            if failed { Text("Give it a name.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
            FieldLabel("Rhythm")
            FlowLayout(spacing: 6) {
                ChipButton("Every day", isOn: mode == .daily) { mode = .daily }
                ChipButton("On days", isOn: mode == .onDays) { mode = .onDays }
                ChipButton("Times a week", isOn: mode == .perWeek) { mode = .perWeek }
                ChipButton("An amount", isOn: mode == .amount) { mode = .amount }
            }
            switch mode {
            case .daily:
                EmptyView()
            case .onDays:
                FlowLayout(spacing: 6) {
                    ForEach(Weekday.ordered(from: session.weekStart), id: \.self) { w in
                        ChipButton(w.short, isOn: days.contains(w)) {
                            if days.contains(w) { days.remove(w) } else { days.insert(w) }
                        }
                    }
                }
                // "On days" with none ticked would quietly save as every day (QA, Dec 19).
                if days.isEmpty {
                    Text("Pick at least one day").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                }
            case .perWeek:
                Stepper3(value: $perWeek, range: 1...7, label: { $0 == 1 ? "once a week" : "\($0) times a week" })
            case .amount:
                // Typed, not stepped: 10,000 steps took about 60 taps of a stepper (spec 3.12).
                HStack(spacing: 8) {
                    NumberField(placeholder: "10,000", text: $amountText, failed: amountFailed)
                        .onChange(of: amountText) { amountFailed = false }
                    Text("a day").font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub)
                }
                if amountFailed { Text("Type how much a day, more than 0.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
                // A unit is a word like "pages": autocorrect only gets in the way (5.9).
                PlainField(placeholder: "Unit, such as pages or steps", text: $unit)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
            }
        }
        .formButtonBar { FormFooter(canSave: !(mode == .onDays && days.isEmpty), onCard: true, save: save) }
        .miraSheet(.small)
        .onAppear {
            load()
            naming = true
        }
    }

    private var rhythm: HabitRhythm {
        switch mode {
        case .daily: return .daily
        case .onDays: return days.isEmpty ? .daily : .onDays(Weekday.allCases.filter { days.contains($0) })
        case .perWeek: return .timesPerWeek(perWeek)
        case .amount: return .amountPerDay(Self.amount(from: amountText) ?? 0)
        }
    }

    /// A typed goal as she'd write it: "10,000" and "10000" are ten thousand, "2,5" and "2.5" are
    /// two and a half. Nil for nothing or not a number.
    static func amount(from text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        // A comma before exactly three digits, with no point, groups thousands; otherwise it's a decimal comma.
        let grouped = !t.contains(".") && t.components(separatedBy: ",").dropFirst().allSatisfy { $0.count == 3 }
        let plain = grouped ? t.replacingOccurrences(of: ",", with: "") : t.replacingOccurrences(of: ",", with: ".")
        return Double(plain)
    }

    private func load() {
        guard let habit else { return }
        title = habit.title
        unit = habit.unit ?? ""
        switch habit.rhythm {
        case .daily: mode = .daily
        case .onDays(let d): mode = .onDays; days = Set(d)
        case .timesPerWeek(let n): mode = .perWeek; perWeek = n
        case .amountPerDay(let a): mode = .amount; amountText = HabitTapWords.number(a)
        }
    }

    private func save() {
        let u = unit.trimmingCharacters(in: .whitespaces)
        if mode == .amount, (Self.amount(from: amountText) ?? 0) <= 0 { amountFailed = true; return }
        do {
            if let habit {
                try session.perform { try $0.update(habit, title: title, rhythm: rhythm, unit: u.isEmpty ? nil : u) }
            } else {
                try session.perform { try $0.addHabit(title: title, rhythm: rhythm, unit: u.isEmpty ? nil : u).1 }
            }
            dismiss()
        } catch {
            failed = true
        }
    }
}

/// Minus, the value in words, plus. Mira's own stepper, since sheets use no system number controls.
struct Stepper3: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step: Int = 1
    let label: (Int) -> String

    var body: some View {
        HStack(spacing: 12) {
            round("minus") { value = max(range.lowerBound, value - step) }
            Text(label(value)).font(MiraTheme.Fonts.bodyStrong).foregroundStyle(MiraTheme.ink).frame(minWidth: 120)
            round("plus") { value = min(range.upperBound, value + step) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(value))
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: value = min(range.upperBound, value + step)
            case .decrement: value = max(range.lowerBound, value - step)
            @unknown default: break
            }
        }
    }

    private func round(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(MiraTheme.ink)
                .frame(width: MiraTheme.Metrics.iconTap, height: MiraTheme.Metrics.iconTap)
                .background(MiraTheme.chip, in: Circle())
        }
        .buttonStyle(PressScale())
    }
}

// MARK: - Anytime

/// Anytime: things with no day, folded by project, with a field to find one. Mira's order and By
/// project fold; Newest is one list by date. Check, plan onto a day, or delete, each with Undo.
/// The sort is the page header's switch (build 10); how many is the list card's heading.
struct AnytimeList: View {
    @Binding var sort: Sort
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var query = ""
    @State private var moving: Entry?
    @State private var editing: EditorTarget?
    @State private var width: CGFloat = 1100

    enum Sort: String, CaseIterable, Hashable { case yours = "My order", newest = "Newest", project = "By project" }

    var body: some View {
        let _ = session.revision
        let all = session.queries.anytime()
        let items = session.queries.matching(all, query)
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let wide = sizeClass != .compact && width >= 1000
        VStack(alignment: .leading, spacing: 16) {
            // Search only once there's enough to search: past 8 things (5.51).
            if CountRules.showsFind(all.count) { findField.frame(maxWidth: 420) }
            HStack(alignment: .top, spacing: 20) {
                Group {
                    if items.isEmpty {
                        Text(searching ? "Nothing matches “\(query.trimmingCharacters(in: .whitespaces))”." : "Nothing waiting.")
                            .font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        // One id per sort: a new order is a new list, never rows sliding past each other.
                        list(items, few: all.count <= 12, searching: searching).id(sort)
                    }
                }
                if wide { ThisWeekCard().frame(width: MiraTheme.Metrics.sideColumn) }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(item: $moving) { e in
            // "Pick a day" opens on the month (review V).
            MoveToSheet(title: e.title, today: session.today, current: nil, startMinute: e.startMinute,
                        durationMinutes: e.durationMinutes, weekStart: session.weekStart, opensCalendar: true) { target in
                session.perform { $0.move(e, to: target) }
            }
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        // Add from this list lands in this list: no day unless she says one (review 05, UI 7).
        .offersAdd(.vision(.anytime))
    }

    private var findField: some View { FindField("Find something", text: $query) }

    /// `few`: with a dozen things or fewer the folds start open; a full list starts closed.
    private func list(_ items: [Entry], few: Bool, searching: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CardHeader("To do", detail: "\(items.count)").padding(.top, 12)
            listRows(items, few: few, searching: searching)
        }
        .padding(.horizontal, sizeClass == .compact ? 16 : 20).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
    }

    @ViewBuilder
    private func listRows(_ items: [Entry], few: Bool, searching: Bool) -> some View {
        Group {
            if sort == .newest {
                rows(items.sorted { $0.createdAt > $1.createdAt }, showsProject: true)
            } else if sort == .yours {
                // Her order is one flat list; grouping by project is what By project is for (5.51).
                rows(items, showsProject: true)
            } else {
                // What she wrote "this week" about comes first, as the welcome grouped it (5.8).
                let week = session.queries.anytimeThisWeek(items, today: session.today, weekStart: session.weekStart)
                let inWeek = Set(week.map(\.id))
                let groups = session.queries.anytimeGroups(items.filter { !inWeek.contains($0.id) }, byName: sort == .project)
                VStack(alignment: .leading, spacing: 0) {
                    if !week.isEmpty {
                        FoldSection("This week", id: "anytime.thisweek", count: week.count, startsOpen: true, forceOpen: searching) {
                            rows(week, showsProject: true).padding(.bottom, 8)
                        }
                    }
                    ForEach(groups) { g in
                        FoldSection(g.title, id: "anytime.\(g.id)", count: g.entries.count, startsOpen: few, forceOpen: searching) {
                            rows(g.entries, showsProject: false).padding(.bottom, 8)
                        }
                        .edgeRule(.top, when: !week.isEmpty || g.id != groups.first?.id)
                    }
                }
            }
        }
    }

    /// Built as they scroll in, so hundreds open at once.
    private func rows(_ entries: [Entry], showsProject: Bool) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(entries) { e in
                row(e, showsProject: showsProject)
                    .edgeRule(.bottom, when: e.id != entries.last?.id)
                    // Her order: drag, or Move up / Move down. A sorted list turns to My order.
                    .reorderable(VisionDrag.entry, id: e.id.uuidString, moves: anytimeMoves(e, in: entries), menu: false, drags: false) { id in
                        guard let moved = entries.first(where: { $0.id.uuidString == id }) else { return }
                        sort = .yours
                        session.perform { $0.moveAnytime(moved, in: entries, before: e) }
                    }
            }
        }
    }

    private func row(_ e: Entry, showsProject: Bool) -> some View {
        let size = RowDensity.compact
        let project = showsProject ? e.project.flatMap { $0.deletedAt == nil ? $0.title.emojiSpaced : nil } : nil
        let hint = e.sourceLine?.marginNote.flatMap { $0.isEmpty ? nil : $0 }
        // The tick and the arrow sit level with the title's first line (5.51).
        let firstLine = size.title * 0.62
        return HStack(alignment: .top, spacing: size.gap) {
            // The same check as an Anytime task on Today (review 05, designer 2).
            Check(isDone: session.queries.isDone(e, on: session.today), size: size.box, label: e.title) {
                session.tick(e, on: e.isRepeating ? session.today : nil, leaves: true)
            }
                .alignmentGuide(.top) { $0[VerticalAlignment.center] - firstLine }
            Button { editing = EditorTarget(mode: .edit(e, day: nil)) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        EmojiTitle(e.title).font(MiraTheme.Fonts.serif(size.title)).foregroundStyle(MiraTheme.ink)
                            .multilineTextAlignment(.leading)
                        if e.isRepeating { RepeatMark() }
                    }
                    if let project { Text(project).font(MiraTheme.Fonts.inter(size.note)).foregroundStyle(MiraTheme.sub).multilineTextAlignment(.leading) }
                    if let hint { Text(hint).font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.accentInk) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // One labelled button on every device (build 14, 2.8), centred on the title's first line.
            PickADayButton(title: e.title) { moving = e }
                .alignmentGuide(.top) { $0[VerticalAlignment.center] - firstLine }
        }
        .padding(.vertical, size.vertical)
        // Swipe right ticks; left shows Today and Delete, as "Pick a day" is beside it (2.12, review W).
        .rowSwipe(tick: { session.tick(e, on: e.isRepeating ? session.today : nil, leaves: true) },
                  actions: TaskSwipe.anytime(today: { session.perform { $0.move(e, to: .day(session.today)) } },
                                             delete: { session.perform { $0.delete(e) } }))
        // Drag onto a day in This week to plan it there (vision.js:987, :1025-1029).
        .draggable(VisionDrag.payload(e))
        .contextMenu {
            // The one row menu (build 13, 2.13), "Today" first; Delete goes to Trash (1.5).
            TaskRowMenuItems(today: { session.perform { $0.move(e, to: .day(session.today)) } },
                             edit: { editing = EditorTarget(mode: .edit(e, day: nil), direct: true) },
                             moveTo: { moving = e },
                             tomorrow: { session.perform { $0.move(e, to: .day(QuickMove.tomorrow.target(today: session.today))) } },
                             moves: anytimeMoves(e, in: visibleList(for: e))) { session.perform { $0.delete(e) } }
        }
    }

    /// Move up / Move down among the rows it's shown with.
    private func anytimeMoves(_ e: Entry, in list: [Entry]) -> ReorderMoves {
        func step(_ n: Int) -> (() -> Void)? {
            let t = Commands.neighbour(list, of: e, by: n)
            guard t.ok else { return nil }
            return { sort = .yours; session.perform { $0.moveAnytime(e, in: list, before: t.before) } }
        }
        return ReorderMoves(up: step(-1), down: step(1))
    }

    /// The rows `e` is shown among, for its menu: its project's group, or every Anytime thing.
    private func visibleList(for e: Entry) -> [Entry] {
        let all = session.queries.anytime()
        guard sort != .newest else { return all.sorted { $0.createdAt > $1.createdAt } }
        return session.queries.anytimeGroups(all, byName: sort == .project).first { g in g.entries.contains { $0.id == e.id } }?.entries ?? all
    }
}

/// "This week": the next seven days with their first two timed things (prototype Anytime side card).
struct ThisWeekCard: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.openPlace) private var openPlace

    private func openLine(_ l: CalLine, on d: LocalDay) {
        if case .item(let item)? = l.thing {
            session.opening = .entry(item.entry.id)
        } else {
            session.opening = .day(d)
            openPlace(.calendar)
        }
    }

    var body: some View {
        let today = session.today
        let reader = CalendarReader(queries: session.queries, source: connections?.calendar)
        let events = reader.events(from: today, through: today.adding(days: 6))
        Card(warm: true) {
            Text("This week").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink).padding(.bottom, 4)
            ForEach(0..<7, id: \.self) { i in
                let d = today.adding(days: i)
                let lines = reader.lines(on: d, events: events).filter { $0.start != nil && !$0.isBand && $0.glyph != .routine }.prefix(2)
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(i == 0 ? "TODAY" : String(Weekday.name(d.weekday).prefix(3)).uppercased())
                            .font(MiraTheme.Fonts.inter(10).weight(.bold)).tracking(1).foregroundStyle(i == 0 ? MiraTheme.accentInk : MiraTheme.sub)
                        Text("\(d.day)").font(MiraTheme.Fonts.serif(20)).foregroundStyle(MiraTheme.ink)
                    }
                    .frame(minWidth: 46, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(lines)) { l in
                            // A line opens its own thing (2.3): a task or Mira event over the page,
                            // a calendar's event on its day in Calendar.
                            Button { openLine(l, on: d) } label: {
                                Text("\(Labels.time(minute: l.start ?? 0, withPeriod: false)) \(l.title)").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub).quietWords()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                    .hitArea(minHeight: HitSize.chip)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 4)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8).padding(.vertical, 7)
                .modifier(PlanOnDayDrop(day: d))
                .background(i == 0 ? LinearGradient(colors: [MiraTheme.accent2.opacity(0.16), .clear], startPoint: .leading, endPoint: .trailing) : LinearGradient(colors: [.clear], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 10))
                .edgeRule(.bottom, when: i < 6)
            }
        }
    }
}

/// A day in This week as a drop target: an Anytime thing dropped on it is planned for that day.
private struct PlanOnDayDrop: ViewModifier {
    let day: LocalDay
    @Environment(MiraSession.self) private var session
    @State private var over = false

    func body(content: Content) -> some View {
        content.visionDrop($over, radius: 10) { items in
            guard let id = VisionDrag.id(VisionDrag.entry, in: items), let e = session.queries.entry(id: id) else { return false }
            session.perform { $0.move(e, to: .day(day)) }
            return true
        }
    }
}

/// A habit in her order: drag it, or Move up / Move down, among the habits shown with it.
struct HabitOrder: ViewModifier {
    let habit: Habit
    let list: [Habit]
    @Environment(MiraSession.self) private var session

    static func moves(_ habit: Habit, in list: [Habit], _ session: MiraSession) -> ReorderMoves {
        reorderMoves(habit, in: list) { h, l, t in session.perform { $0.moveHabit(h, in: l, before: t) } }
    }

    func body(content: Content) -> some View {
        // The moves go in the row's own long-press menu (beside "Log anyway"), on the name only,
        // so a long press on an amount habit's circle opens its total (build 13).
        content.reorderable("mira.habit:", id: habit.id.uuidString, moves: Self.moves(habit, in: list, session), menu: false) { id in
            guard let moved = list.first(where: { $0.id.uuidString == id }) else { return }
            session.perform { $0.moveHabit(moved, in: list, before: habit) }
        }
    }
}
