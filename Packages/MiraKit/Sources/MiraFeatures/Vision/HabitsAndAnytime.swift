import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

// MARK: - Habits

/// Habits (prototype `vision.css` .hb-*): "1 of 6 today" with a small ring, Today | Week | Month,
/// Add a tracker and New habit; a card per habit with a big ring, how it's going, the streak and a
/// log pill; then Routines with their steps to tick, Run it and Edit.
struct HabitsList: View {
    let open: (Habit) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var span: Span = .today
    @State private var adding = false
    @State private var trackers = false
    @State private var routineEdit: RoutineTarget?
    @State private var running: Routine?

    enum Span: Hashable { case today, week, month }
    struct RoutineTarget: Identifiable { let routine: Routine?; var id: String { routine?.id.uuidString ?? "new" } }

    var body: some View {
        let _ = session.revision
        let today = session.today
        let habits = session.queries.habits()
        let live = habits.filter { !$0.isPaused }
        let stats = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, session.queries.stats(for: $0, today: today, weekStart: session.weekStart)) })
        let due = live.filter { $0.rhythm.isScheduled(on: today) || { if case .timesPerWeek = $0.rhythm { return true } else { return false } }($0) }
        let doneToday = due.filter { stats[$0.id]?.isDoneToday == true }.count
        let cols = sizeClass == .compact ? 1 : 2
        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { summary(doneToday, due.count); spanSwitch; Spacer(minLength: 8); buttons }
                VStack(alignment: .leading, spacing: 10) { HStack(spacing: 14) { summary(doneToday, due.count); spanSwitch }; buttons }
            }
            if habits.isEmpty {
                Text("No habits yet.").font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.pencil)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: cols), spacing: 14) {
                ForEach(habits) { h in
                    HabitCard(habit: h, stats: stats[h.id]!, span: span, open: { open(h) })
                }
            }
            routines(cols: cols, today: today)
        }
        .sheet(isPresented: $adding) { HabitEditSheet(habit: nil) }
        .sheet(isPresented: $trackers) { TrackerLibrarySheet() }
        .sheet(item: $routineEdit) { RoutineEditSheet(routine: $0.routine) }
        .sheet(item: $running) { RoutineSheet(routine: $0, day: today) }
    }

    private func summary(_ done: Int, _ total: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            CalRing(progress: total == 0 ? 0 : Double(done) / Double(total), done: false, size: 34)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
            Text("\(done)").font(MiraTheme.Fonts.serif(26)).foregroundStyle(MiraTheme.ink)
            Text("of \(total) today").font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub)
        }
        .fixedSize()
    }

    private var spanSwitch: some View {
        MiraSegment([.init(Span.today, "Today"), .init(Span.week, "Week"), .init(Span.month, "Month")], selection: $span).fixedSize()
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            Button { trackers = true } label: { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("Add a tracker") } }
                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            Button { adding = true } label: { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("New habit") } }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        .fixedSize()
    }

    @ViewBuilder
    private func routines(cols: Int, today: LocalDay) -> some View {
        let progress = session.queries.routineProgress(on: today)
        let done = Set(session.queries.dayRecord(on: today)?.doneStepIDs ?? [])
        HStack(alignment: .firstTextBaseline) {
            Text("Routines").font(MiraTheme.Fonts.serifItalic(28)).foregroundStyle(MiraTheme.ink)
            Spacer()
            Button { routineEdit = RoutineTarget(routine: nil) } label: { HStack(spacing: 5) { LineIcon(.plus, size: 13); Text("New routine") } }
                .buttonStyle(MiraButtonStyle(kind: .link, small: true))
        }
        .padding(.top, 18)
        if progress.isEmpty {
            Text("A routine is a few steps you do together, like a morning or a night.")
                .font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub)
        }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: cols), spacing: 14) {
            ForEach(progress, id: \.routine.id) { r in
                RoutineCard(routine: r.routine, done: r.done, total: r.total, doneIDs: done, today: today,
                            run: { running = r.routine }, edit: { routineEdit = RoutineTarget(routine: r.routine) })
            }
        }
    }
}

/// One habit as a card.
struct HabitCard: View {
    let habit: Habit
    let stats: HabitStats
    let span: HabitsList.Span
    let open: () -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let today = session.today
        let h = habit
        let restDay: Bool = { if case .onDays = h.rhythm { return !h.rhythm.isScheduled(on: today) } else { return false } }()
        let done = stats.isDoneToday
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(h.isPaused ? "PAUSED" : h.rhythm.label(unit: h.unit).uppercased())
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
                        Circle().stroke(Color(miraHex: "#ECE5DA"), lineWidth: 3.5)
                        if !done && stats.progress > 0 {
                            Circle().trim(from: 0, to: min(1, stats.progress))
                                .stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90))
                        }
                        if done && !h.rhythm.isAmount {
                            Circle().stroke(MiraTheme.ink, lineWidth: 3.5)
                            TickShape().stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)).padding(22)
                        } else if let c = center(h) {
                            Text(c).font(MiraTheme.Fonts.serif(20)).foregroundStyle(MiraTheme.ink)
                        }
                    }
                    .frame(width: 72, height: 72)
                    .opacity(restDay ? 0.5 : 1)
                    .animation(MiraTheme.Motion.pop, value: done)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(h.title).font(MiraTheme.Fonts.serifItalic(23)).foregroundStyle(restDay || h.isPaused ? MiraTheme.sub : MiraTheme.ink).lineLimit(1)
                        Text(sub(h, restDay: restDay, today: today)).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                        if stats.streak > 0 {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Image(systemName: "flame.fill").font(.system(size: 9)).foregroundStyle(MiraTheme.accent)
                                Text("\(stats.streak)").font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
                                Text(stats.streakUnit == .week ? "weeks met" : "days").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            footer(h, restDay: restDay, today: today)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(done ? LinearGradient(colors: [Color(miraHex: "#FBF7F0"), MiraTheme.card], startPoint: .topLeading, endPoint: .bottomTrailing)
                         : LinearGradient(colors: [MiraTheme.card], startPoint: .top, endPoint: .bottom),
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
            return "\(stats.countThisWeek)/\(n)"
        default:
            return nil
        }
    }

    private func sub(_ h: Habit, restDay: Bool, today: LocalDay) -> String {
        if h.isPaused { return "paused" }
        if restDay {
            let next = (1...7).map { today.adding(days: $0) }.first { h.rhythm.isScheduled(on: $0) }
            return next.map { "rest day · next \(String(Weekday.name($0.weekday).prefix(3)))" } ?? "rest day"
        }
        switch h.rhythm {
        case .amountPerDay(let goal):
            let v = stats.todayValue
            return v >= goal ? "done today" : "\(Int(goal - v).formatted()) to go"
        case .timesPerWeek: return "this week"
        default: return stats.isDoneToday ? "done today" : "not yet today"
        }
    }

    @ViewBuilder
    private func footer(_ h: Habit, restDay: Bool, today: LocalDay) -> some View {
        let days = (0..<7).map { today.startOfWeek(session.weekStart).adding(days: $0) }
        switch span {
        case .week:
            WeekPips(values: stats.week, days: days, marked: today, today: today)
        case .month:
            MonthHeat(habit: h, today: today)
        case .today:
            if h.isPaused {
                EmptyView()
            } else if restDay {
                HStack(spacing: 0) {
                    ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                        let v = i < stats.week.count ? stats.week[i] : nil
                        Text(d.weekday.initial).font(MiraTheme.Fonts.inter(11).weight(.semibold))
                            .foregroundStyle((v ?? 0) > 0 ? MiraTheme.paper : v == nil ? MiraTheme.faint.opacity(0.6) : MiraTheme.ink)
                            .frame(width: 24, height: 24)
                            .background((v ?? 0) > 0 ? MiraTheme.ink : .clear, in: Circle())
                            .overlay(alignment: .bottom) { if d == today { Rectangle().fill(MiraTheme.accent).frame(width: 26, height: 1.5).offset(y: 5) } }
                            .frame(maxWidth: .infinity)
                    }
                }
            } else if stats.isDoneToday && !h.rhythm.isAmount, case .timesPerWeek = h.rhythm {
                logPill("Log one", h, today: today)
            } else if stats.isDoneToday && !h.rhythm.isAmount {
                HStack {
                    if let at = (h.logs ?? []).filter({ $0.dayISO == today.iso && $0.deletedAt == nil }).map(\.createdAt).max() {
                        Text("done at \(at.formatted(date: .omitted, time: .shortened))").font(MiraTheme.Fonts.hand(17)).foregroundStyle(MiraTheme.pencil)
                    }
                    Spacer()
                    Button("Undo") { session.perform { $0.clearLog(h, on: today) } }
                        .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub).buttonStyle(.plain)
                }
            } else {
                switch h.rhythm {
                case .amountPerDay(let goal):
                    HStack(spacing: 14) {
                        if h.source == .health {
                            Text("from Apple Health").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                                .padding(.horizontal, 10).padding(.vertical, 5).background(MiraTheme.chip, in: Capsule())
                        } else {
                            let step = max(1, (goal / 2).rounded())
                            Button {
                                session.perform { $0.log(h, on: today, value: stats.todayValue + step) }
                            } label: {
                                Text("+\(Int(step).formatted()) \(h.unit ?? "")".trimmingCharacters(in: .whitespaces))
                                    .font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                                    .padding(.horizontal, 10).padding(.vertical, 5).background(MiraTheme.chip, in: Capsule())
                            }
                            .buttonStyle(PressScale())
                        }
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(MiraTheme.line)
                                Capsule().fill(MiraTheme.ink).frame(width: g.size.width * min(1, stats.progress))
                            }
                        }
                        .frame(height: 3)
                    }
                case .timesPerWeek:
                    logPill("Log one", h, today: today)
                default:
                    logPill("Log it", h, today: today)
                }
            }
        }
    }

    private func logPill(_ label: String, _ h: Habit, today: LocalDay) -> some View {
        Button { session.perform { $0.log(h, on: today) } } label: {
            HStack(spacing: 6) { LineIcon(.check, size: 11); Text(label) }
                .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 10).padding(.vertical, 5).background(MiraTheme.chip, in: Capsule())
        }
        .buttonStyle(PressScale())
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

    var body: some View {
        let next = routine.steps.first { !doneIDs.contains($0.id.uuidString) }
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("ROUTINE" + (routine.timeMinute.map { " · " + Labels.time(minute: $0) } ?? ""))
                    .font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                Spacer()
                Text("\(total) steps").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                    .padding(.horizontal, 8).padding(.vertical, 2).background(MiraTheme.chip, in: Capsule())
            }
            HStack(spacing: 16) {
                ZStack {
                    Circle().stroke(Color(miraHex: "#ECE5DA"), lineWidth: 3.5)
                    Circle().trim(from: 0, to: total == 0 ? 0 : Double(done) / Double(total))
                        .stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text("\(done)/\(total)").font(MiraTheme.Fonts.serif(20)).foregroundStyle(MiraTheme.ink)
                }
                .frame(width: 72, height: 72)
                .animation(.easeOut(duration: 0.6), value: done)
                VStack(alignment: .leading, spacing: 3) {
                    Text(routine.title).font(MiraTheme.Fonts.serifItalic(23)).foregroundStyle(MiraTheme.ink)
                    Text(total > 0 && done == total ? "all steps done" : next.map { "next: \($0.title)" } ?? "")
                        .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                }
            }
            VStack(spacing: 2) {
                ForEach(routine.steps) { step in
                    let isDone = doneIDs.contains(step.id.uuidString)
                    Button { session.perform { $0.toggleStep(step, on: today) } } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle().strokeBorder(isDone ? MiraTheme.ink : MiraTheme.faint, lineWidth: 1.4)
                                if isDone {
                                    Circle().fill(MiraTheme.ink)
                                    TickShape().stroke(.white, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)).padding(5)
                                }
                            }
                            .frame(width: 18, height: 18)
                            Text(step.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(isDone ? MiraTheme.pencil : MiraTheme.ink)
                                .strikethrough(isDone, color: MiraTheme.sub)
                            Spacer()
                            if step.habitID != nil { Text("habit").font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.faint) }
                        }
                        .padding(.vertical, 4).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: isDone)
                }
            }
            HStack(spacing: 14) {
                Button(total > 0 && done == total ? "Run again" : "Run it", action: run).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                Button("Edit", action: edit).buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Color(miraHex: "#FFFAF0"), MiraTheme.card], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(MiraTheme.line))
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
                        Text("\(i + 1)").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.faint).frame(width: 18)
                        PlainField(placeholder: "a step", text: Binding(get: { steps[i] }, set: { steps[i] = $0 }), submit: { steps.append("") })
                        if steps.count > 1 {
                            Button { steps.remove(at: i) } label: { LineIcon(.close, size: 13).foregroundStyle(MiraTheme.faint) }
                                .buttonStyle(.plain).accessibilityLabel("Remove step")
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
        .confirmationDialog("Delete this routine?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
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

/// Seven dots for the week: filled when done, ringed when not, faint for days ahead.
struct WeekDots: View {
    let values: [Double?]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(values.enumerated()), id: \.offset) { _, v in
                Circle()
                    .fill(v.map { $0 > 0 } == true ? MiraTheme.accent : Color.clear)
                    .overlay { Circle().stroke(v == nil ? MiraTheme.line : MiraTheme.checkRing, lineWidth: 1) }
                    .frame(width: 10, height: 10)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The last 28 days as a small heatmap.
struct MonthHeat: View {
    let habit: Habit
    let today: LocalDay
    var body: some View {
        let values = habit.valuesByDay
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(8), spacing: 2), count: 7), spacing: 2) {
            ForEach(0..<28, id: \.self) { i in
                let d = today.adding(days: i - 27)
                RoundedRectangle(cornerRadius: 2)
                    .fill((values[d] ?? 0) > 0 ? MiraTheme.accent : MiraTheme.chip)
                    .frame(width: 8, height: 8)
            }
        }
        .frame(width: 70)
        .accessibilityHidden(true)
    }
}

/// One habit (prototype `.hd-*`): rhythm kicker, italic title, streak, Edit · Pause · Archive; then
/// Today with a big ring and Log it, This week with day pips, the month as a line, and History.
struct HabitPage: View {
    let habit: Habit
    @Environment(MiraSession.self) private var session
    @State private var editing = false
    @State private var confirmArchive = false
    @State private var width: CGFloat = 1100

    var body: some View {
        let _ = session.revision
        let today = session.today
        let stats = session.queries.stats(for: habit, today: today, weekStart: session.weekStart)
        let months = session.queries.monthsMet(of: habit, today: today)
        let wide = width >= 760
        VStack(alignment: .leading, spacing: 18) {
            head(stats)
            if wide {
                HStack(alignment: .top, spacing: 18) { todayCard(stats, today); weekCard(stats, today) }
            } else {
                todayCard(stats, today)
                weekCard(stats, today)
            }
            if let m = months.first { monthCard(m, today) }
            if wide {
                HStack(alignment: .top, spacing: 18) { historyCard(months); Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
            } else {
                historyCard(months)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(isPresented: $editing) { HabitEditSheet(habit: habit) }
        .sheet(isPresented: $confirmArchive) {
            ConfirmSheet(title: "Archive \(habit.title)?", message: "Its history stays.", confirmLabel: "Archive") {
                session.perform { $0.archive(habit) }
            }
        }
    }

    private func head(_ stats: HabitStats) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text((habit.isPaused ? "Paused" : habit.rhythm.label(unit: habit.unit)).uppercased())
                .font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint)
            Text(habit.title).font(MiraTheme.Fonts.serifItalic(44)).foregroundStyle(MiraTheme.ink)
            HStack(spacing: 14) {
                if stats.streak > 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Image(systemName: "flame.fill").font(.system(size: 11)).foregroundStyle(MiraTheme.accent)
                        Text("\(stats.streak)").font(MiraTheme.Fonts.serif(22)).foregroundStyle(MiraTheme.ink)
                        Text(stats.streakUnit == .week ? "weeks met" : "days").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                    }
                }
                Button { editing = true } label: {
                    HStack(spacing: 5) { LineIcon(.pencil, size: 11); Text("Edit") }
                        .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                        .padding(.horizontal, 11).frame(height: 26)
                        .overlay(Capsule().strokeBorder(MiraTheme.line))
                }
                .buttonStyle(PressScale())
                Button(habit.isPaused ? "Resume" : "Pause") { session.perform { $0.setPaused(habit, !habit.isPaused) } }
                    .font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain)
                Button("Archive") { confirmArchive = true }
                    .font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.danger).buttonStyle(.plain)
            }
        }
    }

    private func kicker(_ t: String) -> some View {
        Text(t.uppercased()).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.5).foregroundStyle(MiraTheme.faint)
    }

    private func todayCard(_ stats: HabitStats, _ today: LocalDay) -> some View {
        let done = stats.isDoneToday
        return Card {
            kicker("Today")
            HStack(spacing: 22) {
                ZStack {
                    Circle().stroke(Color(miraHex: "#ECE5DA"), lineWidth: 5)
                    Circle().trim(from: 0, to: done ? 1 : min(1, stats.progress))
                        .stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                    if done && !habit.rhythm.isAmount {
                        TickShape().stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)).padding(40)
                    } else if habit.rhythm.isAmount && stats.todayValue > 0 {
                        Text(stats.todayValue >= 1000 ? String(format: "%.1fk", stats.todayValue / 1000) : "\(Int(stats.todayValue))")
                            .font(MiraTheme.Fonts.serif(30)).foregroundStyle(MiraTheme.ink)
                    }
                }
                .frame(width: 124, height: 124)
                .animation(MiraTheme.Motion.pop, value: done)
                VStack(alignment: .leading, spacing: 10) {
                    Text(done ? "done today" : habit.rhythm.isScheduled(on: today) ? "not yet today" : "rest day")
                        .font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                    if habit.source == .health {
                        Text("from Apple Health").font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                            .padding(.horizontal, 10).padding(.vertical, 5).background(MiraTheme.chip, in: Capsule())
                    } else if done && !habit.rhythm.isAmount {
                        Button("Undo today") { session.performQuietly { $0.clearLog(habit, on: today) } }
                            .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub).buttonStyle(.plain)
                    } else if !habit.isPaused {
                        Button {
                            session.performQuietly { s in
                                habit.rhythm.isAmount
                                    ? s.log(habit, on: today, value: stats.todayValue + max(1, (habit.rhythm.dailyGoal / 2).rounded()))
                                    : s.log(habit, on: today)
                            }
                        } label: {
                            HStack(spacing: 6) { LineIcon(.check, size: 11); Text(habit.rhythm.isAmount ? "Log some" : "Log it") }
                                .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                                .padding(.horizontal, 11).padding(.vertical, 6).background(MiraTheme.chip, in: Capsule())
                        }
                        .buttonStyle(PressScale())
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 4)
        }
        .sensoryFeedback(.success, trigger: done) { !$0 && $1 }
        .frame(maxWidth: .infinity)
    }

    private func weekCard(_ stats: HabitStats, _ today: LocalDay) -> some View {
        let start = today.startOfWeek(session.weekStart)
        let days = (0..<7).map { start.adding(days: $0) }
        let due = stats.week.compactMap { $0 }.count
        let target: Int = { if case .timesPerWeek(let n) = habit.rhythm { return n }; return due }()
        let met = stats.week.filter { ($0 ?? 0) >= habit.rhythm.dailyGoal }.count
        let left = max(0, days.filter { $0 > today && habit.rhythm.isScheduled(on: $0) }.count + (stats.isDoneToday || !habit.rhythm.isScheduled(on: today) ? 0 : 1))
        return Card {
            kicker("This week")
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(met)/\(target)").font(MiraTheme.Fonts.serif(34)).foregroundStyle(MiraTheme.ink)
                Text(left == 0 ? "nothing left this week" : "\(left) left this week").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            HStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                    let v = i < stats.week.count ? stats.week[i] : nil
                    let hit = (v ?? 0) >= habit.rhythm.dailyGoal
                    Text(d.weekday.initial).font(MiraTheme.Fonts.inter(11.5).weight(.semibold))
                        .foregroundStyle(hit ? MiraTheme.paper : d > today || v == nil ? MiraTheme.faint.opacity(0.6) : MiraTheme.ink)
                        .frame(width: 24, height: 24)
                        .background(hit ? MiraTheme.ink : .clear, in: Circle())
                        .overlay(alignment: .bottom) { if d == today { Rectangle().fill(MiraTheme.accent).frame(width: 40, height: 1.5).offset(y: 6) } }
                        .frame(maxWidth: .infinity)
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
                        Text("of \(m.days) days").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                    }
                }
                Spacer()
                HStack(spacing: 14) {
                    HStack(spacing: 5) { Capsule().fill(MiraTheme.ink).frame(width: 14, height: 3); Text("met") }
                    HStack(spacing: 5) { Circle().fill(MiraTheme.accent).frame(width: 7, height: 7); Text("today") }
                }
                .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
            }
            GeometryReader { g in
                let w = g.size.width
                let x: (Int) -> CGFloat = { CGFloat($0 - 1) / CGFloat(max(1, len - 1)) * w }
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(MiraTheme.line).frame(height: 1).offset(y: 9)
                    ForEach(Array(m.metDays), id: \.self) { d in
                        Rectangle().fill(MiraTheme.ink).frame(width: w / CGFloat(len) + 1.5, height: 3.5).offset(x: x(d), y: 8)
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
        }
    }

    private func historyCard(_ months: [HabitMonth]) -> some View {
        Card {
            CalCardHead("History", meta: "days met")
            ForEach(Array(months.enumerated()), id: \.element.id) { i, m in
                HStack(spacing: 16) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(Labels.shortMonthName(m.first.month)).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                        if m.isCurrent { Text("so far").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk) }
                    }
                    .frame(width: 100, alignment: .leading)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(MiraTheme.line)
                            Capsule().fill(MiraTheme.ink).frame(width: g.size.width * (m.days == 0 ? 0 : CGFloat(m.met) / CGFloat(m.days)))
                        }
                    }
                    .frame(height: 3)
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("\(m.met)").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
                        Text("/\(m.days)").font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.sub)
                    }
                    .frame(width: 60, alignment: .trailing)
                }
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { if i < months.count - 1 { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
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
                    HStack(spacing: 6) {
                        ForEach(Weekday.ordered(from: session.weekStart), id: \.self) { w in
                            ChipButton(w.short, isOn: days.contains(w)) {
                                if days.contains(w) { days.remove(w) } else { days.insert(w) }
                            }
                        }
                    }
                case .perWeek:
                    Stepper3(value: $perWeek, range: 1...7, label: { "\($0) times a week" })
                case .amount:
                    Stepper3(value: Binding(get: { Int(amount) }, set: { amount = Double($0) }), range: 1...100_000,
                             step: amount >= 1000 ? 500 : 1, label: { "\($0) a day" })
                    PlainField(placeholder: "Unit, such as pages or steps", text: $unit)
                }
                HStack {
                    Button("Cancel") { dismiss() }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                        .keyboardShortcut(.cancelAction)
                    Spacer()
                    Button("Save", action: save)
                        .buttonStyle(MiraButtonStyle(kind: .dark))
                        .keyboardShortcut(.defaultAction)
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

/// Anytime: things with no day. Sort by newest, oldest or project; check, plan onto a day,
/// or let go, each with Undo.
struct AnytimeList: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.openAdd) private var openAdd
    @State private var sort: Sort = .yours
    @State private var moving: Entry?
    @State private var editing: EditorTarget?
    @State private var width: CGFloat = 1100

    enum Sort: String, CaseIterable, Hashable { case yours = "Mira’s order", newest = "Newest", project = "By project", oldest = "Oldest" }

    var body: some View {
        let _ = session.revision
        let items = sorted(session.queries.anytime())
        let wide = sizeClass != .compact && width >= 1000
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(items.count)").font(MiraTheme.Fonts.serif(26)).foregroundStyle(MiraTheme.ink)
                    Text("to do").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                }
                MiraSegment([Sort.yours, .newest, .project].map { MiraSegment.Option($0, $0.rawValue) }, selection: $sort,
                            small: sizeClass == .compact).fixedSize()
                Button { openAdd() } label: { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("Add") } }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
            HStack(alignment: .top, spacing: 20) {
                list(items)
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
    }

    @ViewBuilder
    private func list(_ items: [Entry]) -> some View {
        if items.isEmpty {
            Text("Nothing waiting.").font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.pencil)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, e in
                    HStack(alignment: .top, spacing: 14) {
                        Button { session.perform { $0.toggleDone(e) } } label: {
                            Circle().strokeBorder(MiraTheme.faint, lineWidth: 1.4).frame(width: 18, height: 18)
                                .overlay { if e.isDone { Circle().fill(MiraTheme.ink); TickShape().stroke(.white, lineWidth: 1.8).padding(5) } }
                        }
                        .buttonStyle(PressScale()).padding(.top, 3)
                        .accessibilityLabel("Mark \(e.title) done")
                        Button { editing = EditorTarget(mode: .edit(e, day: nil)) } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(e.title).font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.ink)
                                HStack(spacing: 8) {
                                    if let p = e.project { Text(p.title).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub) }
                                    if let hint = e.sourceLine?.marginNote, !hint.isEmpty {
                                        Text(hint).font(MiraTheme.Fonts.hand(16)).foregroundStyle(MiraTheme.accentInk)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Button("Plan") { moving = e }
                            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .bottom) { if i < items.count - 1 { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
                    .contextMenu {
                        Button("Today") { session.perform { $0.move(e, to: .day(session.today)) } }
                        Button("Plan…") { moving = e }
                        Button("Let go", role: .destructive) { session.perform { $0.letGo(e) } }
                    }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.10), radius: 16, y: 10)
        }
    }

    private func sorted(_ items: [Entry]) -> [Entry] {
        switch sort {
        case .yours: return items
        case .newest: return items.sorted { $0.createdAt > $1.createdAt }
        case .oldest: return items.sorted { $0.createdAt < $1.createdAt }
        case .project: return items.sorted { ($0.project?.title ?? "~") < ($1.project?.title ?? "~") }
        }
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
                    .frame(width: 46, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(lines)) { l in
                            Text("\(Labels.time(minute: l.start ?? 0, withPeriod: false)) \(l.title)").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                        }
                    }
                    .padding(.top, 4)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8).padding(.vertical, 7)
                .background(i == 0 ? LinearGradient(colors: [MiraTheme.accent2.opacity(0.16), .clear], startPoint: .leading, endPoint: .trailing) : LinearGradient(colors: [.clear], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 10))
                .overlay(alignment: .bottom) { if i < 6 { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
            }
        }
    }
}
