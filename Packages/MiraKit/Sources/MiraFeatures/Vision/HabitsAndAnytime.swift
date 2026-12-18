import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

// MARK: - Habits

struct HabitsList: View {
    let open: (Habit) -> Void
    @Environment(MiraSession.self) private var session
    @State private var span: Span = .today
    @State private var adding = false

    enum Span: Hashable { case today, week, month }

    var body: some View {
        let today = session.today
        let habits = session.queries.habits()
        HStack(spacing: 6) {
            ChipButton("Today", isOn: span == .today) { span = .today }
            ChipButton("Week", isOn: span == .week) { span = .week }
            ChipButton("Month", isOn: span == .month) { span = .month }
            Spacer()
            Button("New habit") { adding = true }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        if habits.isEmpty {
            Text("No habits yet.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
        }
        Card {
            ForEach(habits) { h in
                let stats = session.queries.stats(for: h, today: today, weekStart: session.weekStart)
                HStack(spacing: 12) {
                    Button {
                        if h.source == .health { open(h) } else { session.perform { $0.log(h, on: today) } }
                    } label: {
                        HabitRing(progress: stats.progress) {
                            if stats.isDoneToday {
                                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(MiraTheme.accent)
                            }
                        }
                        .frame(width: 34, height: 34)
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel(h.title)
                    .accessibilityValue(stats.isDoneToday ? "Done today" : "Not done today")

                    Button { open(h) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(h.title).font(MiraTheme.Fonts.bodyStrong).foregroundStyle(h.isPaused ? MiraTheme.sub : MiraTheme.ink)
                                Text(h.isPaused ? "Paused" : h.rhythm.label(unit: h.unit))
                                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                            }
                            Spacer()
                            switch span {
                            case .today:
                                if stats.streak > 0 {
                                    Text("\(stats.streak) \(stats.streakUnit == .day ? "days" : "weeks")")
                                        .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                                }
                            case .week:
                                WeekDots(values: stats.week)
                            case .month:
                                MonthHeat(habit: h, today: today)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .frame(minHeight: 48)
            }
        }
        .sheet(isPresented: $adding) { HabitEditSheet(habit: nil) }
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

struct HabitPage: View {
    let habit: Habit
    @Environment(MiraSession.self) private var session
    @State private var editing = false
    @State private var confirmArchive = false

    var body: some View {
        let today = session.today
        let stats = session.queries.stats(for: habit, today: today, weekStart: session.weekStart)
        let values = habit.valuesByDay
        let monthDone = values.filter { $0.key.month == today.month && $0.key.year == today.year && $0.value > 0 }.count

        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(habit.title).font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
                Spacer()
                Menu {
                    Button("Edit") { editing = true }
                    Button(habit.isPaused ? "Resume" : "Pause") {
                        session.perform { $0.setPaused(habit, !habit.isPaused) }
                    }
                    Button("Archive", role: .destructive) { confirmArchive = true }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.system(size: 20)).foregroundStyle(MiraTheme.sub)
                }
                .accessibilityLabel("Habit actions")
            }
            Text(habit.rhythm.label(unit: habit.unit)).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
        }
        .miraEntrance()

        Card(warm: true) {
            HStack(spacing: 24) {
                stat(stats.isDoneToday ? "Done" : "Not yet", "Today")
                stat("\(stats.countThisWeek)", "This week")
                stat("\(monthDone)", "This month")
                stat("\(stats.streak)", stats.streakUnit == .day ? "Day streak" : "Week streak")
            }
            if habit.source == .health {
                Text("Logged from Health.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
            } else {
                HStack {
                    Button(stats.isDoneToday && !habit.rhythm.isAmount ? "Not done" : "Log today") {
                        session.perform { $0.log(habit, on: today) }
                    }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                }
            }
        }

        Card {
            CardHeader("Last four weeks")
            WeekDots(values: stats.week)
            MonthHeat(habit: habit, today: today)
        }
        .sheet(isPresented: $editing) { HabitEditSheet(habit: habit) }
        .sheet(isPresented: $confirmArchive) {
            ConfirmSheet(title: "Archive \(habit.title)?", message: "Its history stays.", confirmLabel: "Archive") {
                session.perform { $0.archive(habit) }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(MiraTheme.Fonts.numberSmall).foregroundStyle(MiraTheme.ink)
            Text(label).font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.sub)
        }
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
    @State private var sort: Sort = .yours
    @State private var moving: Entry?
    @State private var editing: EditorTarget?

    enum Sort: String, CaseIterable, Hashable { case yours = "Your order", newest = "Newest", oldest = "Oldest", project = "Project" }

    var body: some View {
        let items = sorted(session.queries.anytime())
        HStack(spacing: 6) {
            ForEach(Sort.allCases, id: \.self) { s in ChipButton(s.rawValue, isOn: sort == s) { sort = s } }
        }
        if items.isEmpty {
            Text("Nothing waiting.").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
        } else {
            Card {
                ForEach(items) { e in
                    HStack(spacing: 10) {
                        Check(isDone: e.isDone, size: 20, label: e.title) { session.perform { $0.toggleDone(e) } }
                        Button { editing = EditorTarget(mode: .edit(e, day: nil)) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.title).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                                if let p = e.project {
                                    Text(p.title).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Button("Plan") { moving = e }
                            .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                    }
                    .frame(minHeight: 40)
                    .contextMenu {
                        Button("Today") { session.perform { $0.move(e, to: .day(session.today)) } }
                        Button("Let go", role: .destructive) { session.perform { $0.letGo(e) } }
                    }
                }
            }
        }
        EmptyView()
            .sheet(item: $moving) { e in
                MoveToSheet(title: e.title, today: session.today, current: nil, startMinute: e.startMinute,
                            durationMinutes: e.durationMinutes) { target in
                    session.perform { $0.move(e, to: target) }
                }
            }
            .sheet(item: $editing) { EditorSheet(target: $0) }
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
