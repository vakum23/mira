import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

// MARK: - Ritual card

/// Start the day in the morning, close out the night in the evening.
struct RitualCard: View {
    let today: LocalDay
    let minute: Int
    @Environment(MiraSession.self) private var session
    @State private var intention = ""
    @State private var note = ""

    var body: some View {
        let _ = session.revision
        let record = session.queries.dayRecord(on: today)
        let prefs = session.preferences
        let phase: DayPhase = minute >= prefs.closeFrom ? .evening : DayPhase(minute: min(minute, prefs.closeFrom - 1)) == .evening ? .midday : DayPhase(minute: minute)

        Group {
            if let closed = record?.closedAt {
                Card(warm: true) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Day closed").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                            if let note = record?.closeNote, !note.isEmpty {
                                Text(note).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
                            }
                            Text(closed.formatted(date: .omitted, time: .shortened)).font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.faint)
                        }
                        Spacer()
                        Button("Reopen") { session.perform { $0.reopenDay(today) } }
                            .buttonStyle(MiraButtonStyle(kind: .ghost))
                    }
                }
            } else if phase == .evening && prefs.closeRitual {
                Card(warm: true) {
                    CardHeader("Close out the night")
                    let open = session.queries.items(on: today).filter { $0.kind == .task && !$0.isDone }
                    Text(open.isEmpty ? "Everything's done." : "\(open.count) open \(open.count == 1 ? "task moves" : "tasks move") to tomorrow.")
                        .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
                    TextField("One line about today", text: $note)
                        .font(MiraTheme.Fonts.body)
                        .textFieldStyle(.plain)
                        .padding(10)
                        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                    HStack {
                        Spacer()
                        Button("Close the day") {
                            session.perform { $0.closeDay(today, note: note) }
                            note = ""
                        }
                        .buttonStyle(MiraButtonStyle(kind: .dark))
                    }
                }
            } else if phase != .evening && prefs.startRitual && record?.startedAt == nil && record?.dismissedStart != true {
                Card(warm: true) {
                    CardHeader("Start the day") {
                        Button {
                            session.perform { $0.dismissStart(today) }
                        } label: {
                            Image(systemName: "xmark").foregroundStyle(MiraTheme.faint)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Hide for today")
                    }
                    TextField("What matters most today?", text: $intention)
                        .font(MiraTheme.Fonts.body)
                        .textFieldStyle(.plain)
                        .padding(10)
                        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                        .onSubmit(start)
                    HStack {
                        Spacer()
                        Button("Start", action: start).buttonStyle(MiraButtonStyle(kind: .dark))
                    }
                }
            } else if let intention = record?.intention, !intention.isEmpty {
                HStack(spacing: 8) {
                    Text("today").font(MiraTheme.Fonts.section).foregroundStyle(MiraTheme.sub)
                    Text(intention).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                }
            }
        }
        .miraEntrance(delay: 0.03)
    }

    private func start() {
        session.perform { $0.startDay(today, intention: intention) }
        intention = ""
    }
}

// MARK: - Schedule card

struct ScheduleCard: View {
    let today: LocalDay
    let minute: Int
    let open: (DayItem) -> Void
    @Environment(MiraSession.self) private var session
    @State private var routineOpen: Routine?

    var body: some View {
        let _ = session.revision
        let items = session.queries.items(on: today)
        var blocks = items.compactMap(ScheduleBlock.init)
        let routines = session.queries.routineProgress(on: today)
        for r in routines {
            if let t = r.routine.timeMinute {
                blocks.append(ScheduleBlock(id: "routine-\(r.routine.id)", title: r.routine.title,
                                            detail: "\(r.done) of \(r.total) steps", startMinute: t, durationMinutes: 30,
                                            isDone: r.total > 0 && r.done == r.total, kind: .event))
            }
        }
        let count = session.queries.taskCount(on: today)

        return Card(warm: true) {
            CardHeader("Schedule", detail: count.total == 0 ? nil : "\(count.done) of \(count.total) done")
            if blocks.isEmpty {
                Text("Nothing planned.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            } else {
                ScheduleView(blocks: blocks, now: minute,
                             onToggle: { b in
                                 if let item = items.first(where: { $0.id == b.id }) {
                                     session.perform { $0.toggleDone(item.entry, on: item.day) }
                                 }
                             },
                             onOpen: { b in
                                 if let item = items.first(where: { $0.id == b.id }) { open(item) }
                                 else if let r = routines.first(where: { "routine-\($0.routine.id)" == b.id }) { routineOpen = r.routine }
                             })
            }
        }
        .sheet(item: $routineOpen) { r in
            RoutineSheet(routine: r, day: today)
        }
        .miraEntrance(delay: 0.05)
    }
}

/// A routine's steps, checked off for today.
struct RoutineSheet: View {
    let routine: Routine
    let day: LocalDay
    @Environment(MiraSession.self) private var session

    var body: some View {
        let _ = session.revision
        let done = Set(session.queries.dayRecord(on: day)?.doneStepIDs ?? [])
        VStack(alignment: .leading, spacing: 12) {
            Text(routine.title).font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            ForEach(routine.steps) { step in
                HStack(spacing: 12) {
                    Check(isDone: done.contains(step.id.uuidString)) {
                        session.perform { $0.toggleStep(step, on: day) }
                    }
                    Text(step.title).font(MiraTheme.Fonts.body)
                        .foregroundStyle(done.contains(step.id.uuidString) ? MiraTheme.pencil : MiraTheme.ink)
                }
            }
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.paper)
        .presentationDetents([.medium])
    }
}

// MARK: - Tasks card

struct TasksCard: View {
    let today: LocalDay
    let open: (DayItem) -> Void
    let move: (DayItem) -> Void
    @Environment(MiraSession.self) private var session
    @State private var anytimeOpen = false

    var body: some View {
        let _ = session.revision
        let tasks = session.queries.items(on: today).filter { $0.kind == .task && $0.startMinute == nil }
        let anytime = session.queries.anytime()

        Card {
            CardHeader("To do", detail: tasks.isEmpty ? nil : "\(tasks.filter(\.isDone).count) of \(tasks.count)")
            if tasks.isEmpty {
                Text("Nothing on today's list.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            FewThenMore(tasks, limit: 6) { item in
                TaskRow(item: item,
                        toggle: { session.perform { $0.toggleDone(item.entry, on: item.day) } },
                        open: { open(item) },
                        move: { move(item) },
                        tomorrow: { session.perform { $0.move(item.entry, to: .day(today.adding(days: 1)), scope: item.isOccurrence ? .thisDayOnly : .everyTime, from: item.day) } },
                        letGo: { session.perform { $0.letGo(item.entry, on: item.day) } })
            }
            if !anytime.isEmpty {
                Button {
                    withAnimation(MiraTheme.Motion.spring) { anytimeOpen.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Text("Anytime").font(MiraTheme.Fonts.section).foregroundStyle(MiraTheme.sub)
                        Text("\(anytime.count)").font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.faint)
                        Image(systemName: "chevron.down")
                            .font(.caption)
                            .foregroundStyle(MiraTheme.faint)
                            .rotationEffect(.degrees(anytimeOpen ? 180 : 0))
                    }
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
                if anytimeOpen {
                    FewThenMore(anytime, limit: 5) { entry in
                        HStack(spacing: 12) {
                            Check(isDone: entry.isDone, size: 18, label: entry.title) { session.perform { $0.toggleDone(entry) } }
                            Text(entry.title).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                            Spacer()
                            Button("Today") { session.perform { $0.move(entry, to: .day(today)) } }
                                .font(MiraTheme.Fonts.caption)
                                .foregroundStyle(MiraTheme.accent)
                                .buttonStyle(.plain)
                        }
                        .padding(.vertical, 6)
                    }
                    .transition(.opacity)
                }
            }
        }
        .miraEntrance(delay: 0.08)
    }
}

// MARK: - Habits card

struct HabitsCard: View {
    let today: LocalDay
    @Environment(MiraSession.self) private var session

    var body: some View {
        let _ = session.revision
        let habits = session.queries.habits().filter { !$0.isPaused }
        Card {
            CardHeader("Habits")
            if habits.isEmpty {
                Text("No habits yet.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 12)], spacing: 14) {
                ForEach(habits, id: \.id) { h in
                    let stats = session.queries.stats(for: h, today: today, weekStart: session.weekStart)
                    Button {
                        if h.source == .manual && !h.rhythm.isAmount { session.perform { $0.log(h, on: today) } }
                    } label: {
                        VStack(spacing: 6) {
                            HabitRing(progress: stats.progress) {
                                if stats.isDoneToday {
                                    Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(MiraTheme.accent)
                                } else {
                                    Text("\(stats.streak)").font(MiraTheme.Fonts.numberSmall).foregroundStyle(MiraTheme.ink)
                                }
                            }
                            .frame(width: 52, height: 52)
                            Text(h.title).font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.sub)
                                .lineLimit(2).multilineTextAlignment(.center)
                            Text(h.rhythm.label(unit: h.unit)).font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.faint).fixedSize(horizontal: false, vertical: true)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel("\(h.title), \(stats.isDoneToday ? "done today" : "not done today"), \(stats.streak) \(stats.streakUnit.rawValue) streak")
                }
            }
        }
        .miraEntrance(delay: 0.1)
    }
}
