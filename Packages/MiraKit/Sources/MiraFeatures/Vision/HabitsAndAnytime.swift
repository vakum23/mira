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
    @State private var span: Span = .today
    @State private var phoneFilter: PhoneFilter = .all
    @State private var adding = false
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
            if compact {
                // The count on its own line where it doesn't fit whole beside the switch and the +
                // (final recheck F2: "0 of 45 do…").
                Fits {
                    HStack(spacing: 8) {
                        summary(doneToday, due.count)
                        Spacer(minLength: 0)
                        phoneTools
                    }
                } narrow: {
                    VStack(alignment: .leading, spacing: 8) {
                        summary(doneToday, due.count)
                        HStack(spacing: 8) { Spacer(minLength: 0); phoneTools }
                    }
                }
            } else {
                Fits {
                    HStack(spacing: 14) { summary(doneToday, due.count); spanSwitch; Spacer(minLength: 8); buttons }
                } narrow: {
                    VStack(alignment: .leading, spacing: 10) { HStack(spacing: 14) { summary(doneToday, due.count); spanSwitch }; buttons }
                }
            }
            if all.isEmpty && !(compact && phoneFilter == .routines) {
                Text("No habits yet.").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            }
            if compact {
                if phoneFilter == .all {
                    habitLists(live, today: today) { habits in
                        LazyVStack(spacing: 0) {
                            ForEach(habits) { h in
                                HabitRow(habit: h, stats: stats[h.id]!, open: { open(h) })
                                    .overlay(alignment: .bottom) { if h.id != habits.last?.id { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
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
            } else {
                habitLists(live, today: today) { habits in
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: cols), spacing: 14) {
                        ForEach(habits) { h in
                            HabitCard(habit: h, stats: stats[h.id]!, span: span, open: { open(h) })
                                .modifier(HabitOrder(habit: h, list: habits))
                        }
                    }
                }
                routines(cols: cols, today: today, heading: true)
                pausedTray(paused, stats: stats)
                archivedFold
            }
        }
        .sheet(isPresented: $adding) { HabitEditSheet(habit: nil) }
        .sheet(item: $routineEdit) { RoutineEditSheet(routine: $0.routine) }
        .sheet(item: $running) { RoutineSheet(routine: $0, day: today) }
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
                    .overlay(alignment: .bottom) { if h.id != habits.last?.id { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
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

    /// "3 of 45 done today", one plain line; the ring only once something is done (UI review 24).
    private var phoneTools: some View {
        HStack(spacing: 8) {
            MiraSegment([.init(PhoneFilter.all, "All"), .init(.routines, "Routines")], selection: $phoneFilter, small: true).fixedSize()
            Button { if phoneFilter == .routines { routineEdit = RoutineTarget(routine: nil) } else { adding = true } } label: {
                LineIcon(.plus, size: 16).foregroundStyle(MiraTheme.onDark)
                    .frame(width: 40, height: 40).background(MiraTheme.dark, in: Circle())
            }
            .buttonStyle(PressScale())
            .accessibilityLabel(phoneFilter == .routines ? "New routine" : "New habit")
        }
    }

    private func summary(_ done: Int, _ total: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            if done > 0 { VisionRing(fraction: total == 0 ? 0 : Double(done) / Double(total), lineWidth: 3, size: 22) }
            Text(total == 0 ? "Nothing due today" : "\(done) of \(total) done today")
                .font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(done > 0 ? MiraTheme.ink : MiraTheme.sub)
        }
        // One line; on the narrowest iPhone at large text it is drawn a little smaller.
        .lineLimit(1).minimumScaleFactor(0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done) of \(total) habits done today")
    }

    private var spanSwitch: some View {
        MiraSegment([.init(Span.today, "Today"), .init(Span.week, "Week"), .init(Span.month, "Month")], selection: $span).fixedSize()
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            Button { adding = true } label: { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("New habit") } }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        .fixedSize()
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
            HStack(alignment: .firstTextBaseline) {
                Text("Routines").font(MiraTheme.Fonts.serifItalic(28)).foregroundStyle(MiraTheme.ink)
                Spacer()
                Button { routineEdit = RoutineTarget(routine: nil) } label: { HStack(spacing: 5) { LineIcon(.plus, size: 13); Text("New routine") } }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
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

/// A ring in Vision's colours: the track and fill flip for dark mode (vision.css dark theme), and
/// it grows from empty the first time it shows.
struct VisionRing: View {
    let fraction: Double
    var lineWidth: CGFloat = 3.5
    var size: CGFloat = 72
    /// False in a list: a ring that fills as its row scrolls in looks late.
    var grows = true
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ZStack {
            Circle().stroke(MiraTheme.Vision.track, lineWidth: lineWidth)
            Circle().trim(from: 0, to: shown || !grows || reduceMotion ? min(1, fraction) : 0)
                .stroke(MiraTheme.Vision.fill, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: fraction)
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.3).delay(0.15)) { shown = true } }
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

    static func sub(_ h: Habit, stats: HabitStats, today: LocalDay) -> String {
        if h.isPaused { return "paused" }
        if case .onDays = h.rhythm, !h.rhythm.isScheduled(on: today) {
            let next = (1...7).map { today.adding(days: $0) }.first { h.rhythm.isScheduled(on: $0) }
            return next.map { "rest day · next \(String(Weekday.name($0.weekday).prefix(3)))" } ?? "rest day"
        }
        if let a = amount(h, stats: stats) { return a }
        if case .timesPerWeek(let n) = h.rhythm { return "\(stats.weekMet) of \(n) this week" }
        return stats.isDoneToday ? "done today" : "not yet today"
    }

    /// The week as "met" flags for the pips: 1 when the day's goal was reached, 0 when it was due
    /// and not, nil on a rest day. One meaning of met everywhere (review 05, UI 6).
    static func metWeek(_ h: Habit, stats: HabitStats) -> [Double?] {
        let goal = h.rhythm.dailyGoal
        if case .timesPerWeek = h.rhythm { return stats.week.map { $0.map { $0 > 0 ? 1 : 0 } } }
        return stats.week.map { $0.map { $0 >= goal ? 1 : 0 } }
    }
}

/// One habit as a row on iPhone: ring, italic title, how it's going, and the log pill on the right.
struct HabitRow: View {
    let habit: Habit
    let stats: HabitStats
    let open: () -> Void
    @Environment(MiraSession.self) private var session
    @ScaledMetric(relativeTo: .body) private var ring: CGFloat = 44

    var body: some View {
        let h = habit
        let today = session.today
        let done = stats.isDoneToday
        HStack(spacing: 12) {
            Button(action: open) {
                HStack(spacing: 12) {
                    ZStack {
                        VisionRing(fraction: done ? 1 : stats.progress, lineWidth: 3, size: ring, grows: false)
                        if done && !h.rhythm.isAmount {
                            TickShape().stroke(MiraTheme.Vision.fill, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)).padding(ring * 0.3)
                        }
                    }
                    .frame(width: ring, height: ring)
                    VStack(alignment: .leading, spacing: 2) {
                        EmojiTitle(h.title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                        Text(HabitWords.sub(h, stats: stats, today: today)).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(h.title), \(HabitWords.sub(h, stats: stats, today: today))")
            .accessibilityAddTraits(done ? [.isButton, .isSelected] : .isButton)
            HabitLogPill(habit: h, stats: stats)
        }
        .padding(.vertical, 12)
        .sensoryFeedback(.success, trigger: done) { !$0 && $1 }
    }
}

/// The log pill, the same on a card, a row and the habit page: "Log it", "Log one", "+10 pages",
/// "from Apple Health", or, once a check is done, "done at 7:04" and "Undo today".
struct HabitLogPill: View {
    let habit: Habit
    let stats: HabitStats
    var showsDoneTime = true
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let h = habit
        let today = session.today
        let restDay: Bool = { if case .onDays = h.rhythm { return !h.rhythm.isScheduled(on: today) } else { return false } }()
        if h.isPaused || restDay {
            EmptyView()
        } else if h.source == .health {
            Text("from Apple Health").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 10).padding(.vertical, 5).background(MiraTheme.chip, in: Capsule())
        } else if stats.isDoneToday && !h.rhythm.isAmount {
            // The time and Undo side by side, or one over the other at large text; neither wraps.
            let row = sizeClass == .compact ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 2)) : AnyLayout(HStackLayout(spacing: 10))
            row {
                if showsDoneTime, let at = (h.logs ?? []).filter({ $0.dayISO == today.iso && $0.deletedAt == nil }).map(\.createdAt).max() {
                    Text("done at \(at.formatted(date: .omitted, time: .shortened))").font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                }
                Button { session.clearHabit(h, on: today) } label: { Text("Undo today").hitArea() }
                    .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub).buttonStyle(.plain)
                    .accessibilityLabel("Undo \(h.title) today")
            }
            .lineLimit(1).fixedSize()
        } else if let step = h.rhythm.quickStep, let words = HabitWords.step(h) {
            pill(words, icon: false) { session.logHabit(h, on: today, amount: step) }
                .accessibilityLabel("Log \(words) for \(h.title)")
        } else {
            let label: String = { if case .timesPerWeek = h.rhythm { return "Log one" }; return "Log it" }()
            pill(label, icon: true) { session.logHabit(h, on: today) }
                .accessibilityLabel("\(label): \(h.title)")
        }
    }

    private func pill(_ label: String, icon: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 6) { if icon { LineIcon(.check, size: 11) }; Text(label) }
                .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 11).padding(.vertical, 6).background(MiraTheme.chip, in: Capsule())
                .hitArea()
        }
        .buttonStyle(PressScale())
    }
}

/// One habit as a card.
struct HabitCard: View {
    let habit: Habit
    let stats: HabitStats
    let span: HabitsList.Span
    let open: () -> Void
    @Environment(MiraSession.self) private var session
    @ScaledMetric(relativeTo: .body) private var ring: CGFloat = 72

    var body: some View {
        let today = session.today
        let h = habit
        let restDay: Bool = { if case .onDays = h.rhythm { return !h.rhythm.isScheduled(on: today) } else { return false } }()
        let done = stats.isDoneToday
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
            Button(action: open) {
                HStack(spacing: 16) {
                    ZStack {
                        // A goal reached fills the ring, an amount habit's too (review 05, UI 5).
                        VisionRing(fraction: done ? 1 : stats.progress, lineWidth: 3.5, size: ring, grows: false)
                        if done && !h.rhythm.isAmount {
                            TickShape().stroke(MiraTheme.Vision.fill, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)).padding(ring * 0.3)
                        } else if let c = center(h) {
                            Text(c).font(MiraTheme.Fonts.serif(20)).foregroundStyle(MiraTheme.ink)
                                .lineLimit(1).minimumScaleFactor(0.5).padding(8)
                        }
                    }
                    .frame(width: ring, height: ring)
                    .opacity(restDay ? 0.5 : 1)
                    .animation(MiraTheme.Motion.pop, value: done)
                    VStack(alignment: .leading, spacing: 3) {
                        EmojiTitle(h.title).font(MiraTheme.Fonts.serifItalic(23)).foregroundStyle(restDay ? MiraTheme.sub : MiraTheme.ink).lineLimit(2)
                        Text(HabitWords.sub(h, stats: stats, today: today)).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub).lineLimit(2)
                        if stats.streak > 0 {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                StreakMark()
                                Text("\(stats.streak)").font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
                                Text(HabitWords.streak(stats)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // One label, as Today reads it, and done announced (review 05, UI 12).
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(h.title), \(HabitWords.sub(h, stats: stats, today: today))\(stats.streak > 0 ? ", \(stats.streak) \(HabitWords.streak(stats))" : "")")
            .accessibilityAddTraits(done ? [.isButton, .isSelected] : .isButton)
            footer(h, restDay: restDay, today: today)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [done ? MiraTheme.Vision.met : MiraTheme.card, MiraTheme.card], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(MiraTheme.line))
        .sensoryFeedback(.success, trigger: done) { !$0 && $1 }
    }

    private func center(_ h: Habit) -> String? {
        switch h.rhythm {
        case .amountPerDay:
            let v = stats.todayValue
            return v >= 1000 ? String(format: "%.1fk", v / 1000) : v > 0 ? "\(Int(v))" : nil
        case .timesPerWeek(let n):
            return "\(stats.weekMet)/\(n)"
        default:
            return nil
        }
    }

    @ViewBuilder
    private func footer(_ h: Habit, restDay: Bool, today: LocalDay) -> some View {
        let days = (0..<7).map { today.startOfWeek(session.weekStart).adding(days: $0) }
        let met = HabitWords.metWeek(h, stats: stats)
        switch span {
        case .week:
            WeekPips(values: met, days: days, marked: today, today: today)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(stats.weekMet) of \(stats.weekTarget) this week")
        case .month:
            MonthHeat(habit: h, today: today)
        case .today:
            if restDay {
                HStack(spacing: 0) {
                    ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                        let v = i < met.count ? met[i] : nil
                        let hit = (v ?? 0) > 0
                        Text(d.weekday.initial).font(MiraTheme.Fonts.inter(11).weight(.semibold))
                            .foregroundStyle(hit ? MiraTheme.paper : v == nil ? MiraTheme.faint.opacity(0.6) : MiraTheme.ink)
                            .frame(minWidth: 24, minHeight: 24)
                            .background(hit ? MiraTheme.ink : .clear, in: Circle())
                            .overlay(alignment: .bottom) { if d == today { Rectangle().fill(MiraTheme.accent).frame(width: 26, height: 1.5).offset(y: 5) } }
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel("\(Weekday.name(d.weekday)), \(v == nil ? "rest day" : hit ? "done" : "not done")")
                    }
                }
            } else if case .amountPerDay = h.rhythm {
                HStack(spacing: 14) {
                    HabitLogPill(habit: h, stats: stats)
                    GrowBar(fraction: stats.progress)
                }
            } else {
                HStack { HabitLogPill(habit: h, stats: stats); Spacer(minLength: 0) }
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
    @ScaledMetric(relativeTo: .body) private var ring: CGFloat = 72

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
            HStack {
                Text(kicker)
                    .font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                Spacer()
                Text("\(total) \(total == 1 ? "step" : "steps")").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                    .padding(.horizontal, 8).padding(.vertical, 2).background(MiraTheme.chip, in: Capsule())
            }
            HStack(spacing: 16) {
                ZStack {
                    VisionRing(fraction: total == 0 ? 0 : Double(done) / Double(total), lineWidth: 3.5, size: ring)
                    Text("\(done)/\(total)").font(MiraTheme.Fonts.serif(20)).foregroundStyle(MiraTheme.ink)
                        .lineLimit(1).minimumScaleFactor(0.5).padding(8)
                }
                .frame(width: ring, height: ring)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(done) of \(total) steps done")
                VStack(alignment: .leading, spacing: 3) {
                    Text(routine.title).font(MiraTheme.Fonts.serifItalic(23)).foregroundStyle(MiraTheme.ink)
                        .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    Text(total == 0 ? "No steps yet" : done == total ? "all steps done" : next.map { "next: \($0.title)" } ?? "")
                        .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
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
            HStack(spacing: 14) {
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
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(routine == nil ? "New routine" : "Edit routine").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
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
                HStack {
                    Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                    if routine != nil {
                        Button("Delete") { confirmDelete = true }.buttonStyle(MiraButtonStyle(kind: .danger))
                    }
                    Spacer()
                    Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
                }
                .padding(.top, 6)
            }
            .padding(24)
        }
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
            ConfirmSheet(title: "Delete \(routine?.title ?? "this routine")?", message: "It goes to Trash until you empty it.", confirmLabel: "Delete") {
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
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(8), spacing: 2), count: 7), spacing: 2) {
            ForEach(0..<28, id: \.self) { i in
                let d = first.adding(days: i)
                let due = d >= start && habit.rhythm.isScheduled(on: d)
                RoundedRectangle(cornerRadius: 2)
                    .fill(met.contains(d) ? MiraTheme.accent : due ? MiraTheme.chip : MiraTheme.chip.opacity(0.4))
                    .frame(width: 8, height: 8)
            }
        }
        .frame(width: 70)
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
            ConfirmSheet(title: "Delete \(habit.title)?", message: "It goes to Trash with its history, until you empty it.", confirmLabel: "Delete") {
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
                Menu {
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
                ZStack {
                    VisionRing(fraction: done ? 1 : stats.progress, lineWidth: 5, size: 124)
                    if done && !habit.rhythm.isAmount {
                        TickShape().stroke(MiraTheme.Vision.fill, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)).padding(40)
                    } else if habit.rhythm.isAmount && stats.todayValue > 0 {
                        Text(stats.todayValue >= 1000 ? String(format: "%.1fk", stats.todayValue / 1000) : "\(Int(stats.todayValue))")
                            .font(MiraTheme.Fonts.serif(30)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.5).padding(14)
                    }
                }
                .frame(width: 124, height: 124)
                .animation(MiraTheme.Motion.pop, value: done)
                VStack(alignment: .leading, spacing: 10) {
                    Text(done ? "done today" : !habit.rhythm.isScheduled(on: today) ? "rest day" : HabitWords.amount(habit, stats: stats) ?? "not yet today")
                        .font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                    // The same pill as the card: "+10 pages" with its Undo, a quiet "Log it" (UI 3 and 4).
                    HabitLogPill(habit: habit, stats: stats, showsDoneTime: false)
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
        .sensoryFeedback(.success, trigger: done) { !$0 && $1 }
    }

    private func weekCard(_ stats: HabitStats, _ today: LocalDay) -> some View {
        let start = today.startOfWeek(session.weekStart)
        let days = (0..<7).map { start.adding(days: $0) }
        let met = HabitWords.metWeek(habit, stats: stats)
        return Card {
            kicker("This week")
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(stats.weekMet)/\(stats.weekTarget)").font(MiraTheme.Fonts.serif(34)).foregroundStyle(MiraTheme.ink)
                Text(stats.weekLeft == 0 ? "nothing left this week" : "\(stats.weekLeft) left this week").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            // With no today card, logging lives here.
            if weekly { HabitLogPill(habit: habit, stats: stats, showsDoneTime: false) }
            HStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                    let v = i < met.count ? met[i] : nil
                    let hit = (v ?? 0) > 0
                    Text(d.weekday.initial).font(MiraTheme.Fonts.inter(11.5).weight(.semibold))
                        .foregroundStyle(hit ? MiraTheme.paper : d > today || v == nil ? MiraTheme.faint.opacity(0.6) : MiraTheme.ink)
                        .frame(minWidth: 24, minHeight: 24)
                        .background(hit ? MiraTheme.ink : .clear, in: Circle())
                        .overlay(alignment: .bottom) { if d == today { Rectangle().fill(MiraTheme.accent).frame(width: 40, height: 1.5).offset(y: 6) } }
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("\(Weekday.name(d.weekday)), \(v == nil ? "rest day" : hit ? "done" : d > today ? "to come" : "not done")")
                }
            }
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
                        HStack(spacing: 5) { Capsule().fill(MiraTheme.Vision.fill).frame(width: 14, height: 3); Text("met") }
                        HStack(spacing: 5) { Circle().fill(MiraTheme.accent).frame(width: 7, height: 7); Text("today") }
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
                            .frame(height: 18)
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
                    Rectangle().fill(MiraTheme.line).frame(height: 1).offset(y: 9)
                    ForEach(Array(m.metDays), id: \.self) { d in
                        Rectangle().fill(MiraTheme.Vision.fill).frame(width: w / CGFloat(len) + 1.5, height: 3.5).offset(x: x(d), y: 8)
                    }
                    Circle().fill(MiraTheme.accent).frame(width: 10, height: 10)
                        .shadow(color: MiraTheme.accent.opacity(0.6), radius: 6)
                        .offset(x: x(today.day) - 5, y: 4.5)
                    ForEach([1, 8, 15, 22, len], id: \.self) { d in
                        Text("\(d)").font(MiraTheme.Fonts.inter(10).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                            .fixedSize().offset(x: d == len ? x(d) - 12 : x(d), y: 22)
                    }
                }
            }
            .frame(height: 40)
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
                    GrowBar(fraction: m.days == 0 ? 0 : Double(m.met) / Double(m.days))
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("\(m.met)").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
                        Text("/\(m.days)").font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.sub)
                    }
                    .frame(minWidth: 60, alignment: .trailing)
                }
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { if i < months.count - 1 { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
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
    @State private var amount = 10.0
    @State private var unit = ""
    @State private var failed = false

    enum Mode: Hashable { case daily, onDays, perWeek, amount }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(habit == nil ? "New habit" : "Edit habit").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                FieldLabel("Name")
                PlainField(placeholder: "Read, walk, stretch", text: $title, failed: failed, submit: save)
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
                case .perWeek:
                    Stepper3(value: $perWeek, range: 1...7, label: { $0 == 1 ? "once a week" : "\($0) times a week" })
                case .amount:
                    Stepper3(value: Binding(get: { Int(amount) }, set: { amount = Double($0) }), range: 1...100_000,
                             step: amount >= 1000 ? 500 : amount >= 100 ? 50 : amount >= 20 ? 5 : 1, label: { "\($0) a day" })
                    PlainField(placeholder: "Unit, such as pages or steps", text: $unit)
                }
                HStack {
                    Button("Cancel") { dismiss() }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                        .keyboardShortcut(.cancelAction)
                    Spacer()
                    // "On days" with none ticked would quietly save as every day (QA, Dec 19).
                    if mode == .onDays && days.isEmpty {
                        Text("Pick at least one day").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                    }
                    Button("Save", action: save)
                        .buttonStyle(MiraButtonStyle(kind: .dark))
                        .keyboardShortcut(.defaultAction)
                        .disabled(mode == .onDays && days.isEmpty)
                }
            }
            .padding(24)
        }
        .background(MiraTheme.paper)
        .onAppear(perform: load)
    }

    private var rhythm: HabitRhythm {
        switch mode {
        case .daily: return .daily
        case .onDays: return days.isEmpty ? .daily : .onDays(Weekday.allCases.filter { days.contains($0) })
        case .perWeek: return .timesPerWeek(perWeek)
        case .amount: return .amountPerDay(amount)
        }
    }

    private func load() {
        guard let habit else { return }
        title = habit.title
        unit = habit.unit ?? ""
        switch habit.rhythm {
        case .daily: mode = .daily
        case .onDays(let d): mode = .onDays; days = Set(d)
        case .timesPerWeek(let n): mode = .perWeek; perWeek = n
        case .amountPerDay(let a): mode = .amount; amount = a
        }
    }

    private func save() {
        let u = unit.trimmingCharacters(in: .whitespaces)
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
                .frame(width: 32, height: 32)
                .background(MiraTheme.chip, in: Circle())
        }
        .buttonStyle(PressScale())
    }
}

// MARK: - Anytime

/// Anytime: things with no day, folded by project, with a field to find one. Mira's order and By
/// project fold; Newest is one list by date. Check, plan onto a day, or let go, each with Undo.
struct AnytimeList: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var sort: Sort = .yours
    @State private var query = ""
    @State private var moving: Entry?
    @State private var editing: EditorTarget?
    @State private var adding = false
    @State private var width: CGFloat = 1100

    enum Sort: String, CaseIterable, Hashable { case yours = "My order", newest = "Newest", project = "By project" }

    private func count(_ n: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text("\(n)").font(MiraTheme.Fonts.serif(26)).foregroundStyle(MiraTheme.ink)
            Text("to do").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
        }
        .lineLimit(1).fixedSize()
    }

    private var sorter: some View {
        MiraSegment([Sort.yours, .newest, .project].map { MiraSegment.Option($0, $0.rawValue) }, selection: $sort,
                    small: sizeClass == .compact).fixedSize()
    }

    /// Add from this list lands in this list: no day unless she says one (review 05, UI 7).
    private var addButton: some View {
        Button { adding = true } label: { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("Add") } }
            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
    }

    var body: some View {
        let _ = session.revision
        let all = session.queries.anytime()
        let items = session.queries.matching(all, query)
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let wide = sizeClass != .compact && width >= 1000
        VStack(alignment: .leading, spacing: 16) {
            // On an iPhone the count and Add take the first row, the sort the second.
            Fits {
                HStack(spacing: 14) { Spacer(minLength: 0); count(items.count); sorter; addButton }
            } narrow: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack { count(items.count); Spacer(minLength: 8); addButton }
                    ScrollView(.horizontal, showsIndicators: false) { sorter }.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                }
            }
            // Outside Fits, which draws its options twice.
            if !all.isEmpty { findField.frame(maxWidth: 420) }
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
                if wide { ThisWeekCard().frame(width: 370) }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(item: $moving) { e in
            MoveToSheet(title: e.title, today: session.today, current: nil, startMinute: e.startMinute,
                        durationMinutes: e.durationMinutes) { target in
                session.perform { $0.move(e, to: target) }
            }
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(isPresented: $adding) { AddAnythingSheet(anytime: true) }
    }

    private var findField: some View {
        HStack(spacing: 8) {
            LineIcon(.search, size: 14).foregroundStyle(MiraTheme.sub)
            TextField("Find something", text: $query)
                .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: {
                    LineIcon(.close, size: 11).foregroundStyle(MiraTheme.faint).frame(width: 32, height: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12).frame(minHeight: 40)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
        .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).stroke(MiraTheme.line))
    }

    /// `few`: with a dozen things or fewer the folds start open; a full list starts closed.
    private func list(_ items: [Entry], few: Bool, searching: Bool) -> some View {
        Group {
            if sort == .newest {
                rows(items.sorted { $0.createdAt > $1.createdAt }, showsProject: true)
            } else {
                let groups = session.queries.anytimeGroups(items, byName: sort == .project)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(groups) { g in
                        FoldSection(g.title, id: "anytime.\(g.id)", count: g.entries.count, startsOpen: few, forceOpen: searching) {
                            rows(g.entries, showsProject: false).padding(.bottom, 8)
                        }
                        .overlay(alignment: .top) { if g.id != groups.first?.id { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
                    }
                }
            }
        }
        .padding(.horizontal, sizeClass == .compact ? 16 : 20).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
    }

    /// Built as they scroll in, so hundreds open at once.
    private func rows(_ entries: [Entry], showsProject: Bool) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(entries) { e in
                row(e, showsProject: showsProject)
                    .overlay(alignment: .bottom) { if e.id != entries.last?.id { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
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
        return HStack(alignment: .top, spacing: size.gap) {
            // The same check as an Anytime task on Today (review 05, designer 2).
            Check(isDone: session.queries.isDone(e, on: session.today), size: size.box, label: e.title) {
                session.tick(e, on: e.isRepeating ? session.today : nil, leaves: true)
            }
                .padding(.top, 3)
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
            // The Mac: a soft "Plan it" pill; touch devices: a chevron (prototype vision.js:989).
            if Device.isMac {
                Button("Plan it") { moving = e }
                    .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                    .accessibilityLabel("Plan \(e.title)")
            } else {
                Button { moving = e } label: {
                    LineIcon(.chevR, size: 14).foregroundStyle(MiraTheme.faint)
                        .frame(width: 36, height: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Plan \(e.title)")
            }
        }
        .padding(.vertical, size.vertical)
        // Drag onto a day in This week to plan it there (vision.js:987, :1025-1029).
        .draggable(VisionDrag.payload(e))
        .contextMenu {
            Button("Today") { session.perform { $0.move(e, to: .day(session.today)) } }
            Button("Plan…") { moving = e }
            Button("Let go", role: .destructive) { session.perform { $0.letGo(e) } }
            ReorderMenuItems(anytimeMoves(e, in: visibleList(for: e)))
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
                            Text("\(Labels.time(minute: l.start ?? 0, withPeriod: false)) \(l.title)").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                        }
                    }
                    .padding(.top, 4)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8).padding(.vertical, 7)
                .modifier(PlanOnDayDrop(day: d))
                .background(i == 0 ? LinearGradient(colors: [MiraTheme.accent2.opacity(0.16), .clear], startPoint: .leading, endPoint: .trailing) : LinearGradient(colors: [.clear], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 10))
                .overlay(alignment: .bottom) { if i < 6 { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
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
    func body(content: Content) -> some View {
        content.reorderable("mira.habit:", id: habit.id.uuidString,
                            moves: reorderMoves(habit, in: list) { h, l, t in session.perform { $0.moveHabit(h, in: l, before: t) } }) { id in
            guard let moved = list.first(where: { $0.id.uuidString == id }) else { return }
            session.perform { $0.moveHabit(moved, in: list, before: habit) }
        }
    }
}
