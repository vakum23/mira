import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
import MiraPreviewData

/// Phase 1's gate: every shared component, working against the real model and commands.
///
/// This is a workbench, not a Mira page. It goes away once Today is built in phase 2.
public struct FoundationGallery: View {
    @Environment(MiraSession.self) private var session
    @State private var section: Section = .today
    @State private var editing: EditTarget?
    @State private var moving: DayItem?
    @State private var refresh = 0

    enum Section: Hashable { case today, pickers, pieces }

    struct EditTarget: Identifiable {
        let id = UUID()
        let mode: ItemEditor.Mode
    }

    public init() {}

    public var body: some View {
        let queries = session.queries
        let today = session.today
        let items = queries.items(on: today)

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageHeader(Labels.day(today, today: today) == "Today" ? weekdayName(today) : Labels.day(today, today: today),
                           subtitle: "\(Labels.monthName(today.month)) \(today.day) · foundation workbench",
                           sections: [(Section.today, "Today"), (.pickers, "Pickers"), (.pieces, "Pieces")],
                           selection: $section) {
                    Button {
                        editing = EditTarget(mode: .new(EntryDraft(day: today)))
                    } label: {
                        Image(systemName: "plus").font(.title3)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(MiraTheme.ink)
                    .accessibilityLabel("Add")
                }

                switch section {
                case .today: todaySection(items: items, queries: queries, today: today)
                case .pickers: PickerBench(today: today)
                case .pieces: PiecesBench()
                }
            }
            .padding(20)
            .id(refresh)
        }
        .background(MiraTheme.paper)
        .sheet(item: $editing, onDismiss: { refresh += 1 }) { target in
            ItemEditor(target.mode, projects: queries.projects(status: .active),
                       areas: (try? session.commands.context.fetch(FetchDescriptor<Area>())) ?? [],
                       people: (try? session.commands.context.fetch(FetchDescriptor<Person>())) ?? [])
        }
        .sheet(item: Binding(get: { moving.map(MovingItem.init) }, set: { moving = $0?.item }),
               onDismiss: { refresh += 1 }) { m in
            MoveToSheet(title: m.item.title, today: today, current: m.item.entry.day,
                        startMinute: m.item.startMinute, durationMinutes: m.item.durationMinutes) { target in
                let scope: RepeatScope = m.item.isOccurrence ? .thisDayOnly : .everyTime
                session.perform { $0.move(m.item.entry, to: target, scope: scope, from: m.item.day) }
            }
        }
        .toastHost(session.toasts)
        .onChange(of: session.toasts.current?.id) { refresh += 1 }
    }

    struct MovingItem: Identifiable {
        let item: DayItem
        var id: String { item.id }
    }

    private func weekdayName(_ d: LocalDay) -> String {
        ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][d.weekday.rawValue]
    }

    @ViewBuilder
    private func todaySection(items: [DayItem], queries: Queries, today: LocalDay) -> some View {
        let blocks = items.compactMap(ScheduleBlock.init)
        let tasks = items.filter { $0.kind == .task && $0.startMinute == nil }
        let count = queries.taskCount(on: today)

        Card(warm: true) {
            CardHeader("Schedule", detail: "\(count.done) of \(count.total) done")
            ScheduleView(blocks: blocks, now: 14 * 60 + 20,
                         notes: [(minute: 14 * 60 + 30, text: "deck is in Library"), (minute: 18 * 60 + 15, text: "leave by 6:05")],
                         onToggle: { b in
                             if let item = items.first(where: { $0.id == b.id }) {
                                 session.perform { $0.toggleDone(item.entry, on: item.day) }
                             }
                         },
                         onOpen: { b in
                             if let item = items.first(where: { $0.id == b.id }) {
                                 editing = EditTarget(mode: .edit(item.entry, day: item.day))
                             }
                         })
        }
        .miraEntrance()

        Card {
            CardHeader("Today", detail: tasks.isEmpty ? nil : "\(tasks.filter(\.isDone).count) of \(tasks.count)")
            FewThenMore(tasks, limit: 5) { item in
                TaskRow(item: item,
                        toggle: { session.perform { $0.toggleDone(item.entry, on: item.day) } },
                        open: { editing = EditTarget(mode: .edit(item.entry, day: item.day)) },
                        move: { moving = item },
                        tomorrow: { session.perform { $0.move(item.entry, to: .day(today.adding(days: 1))) } },
                        letGo: { session.perform { $0.letGo(item.entry, on: item.day) } })
            }
        }
        .miraEntrance(delay: 0.05)

        Card {
            CardHeader("Habits")
            HStack(spacing: 16) {
                ForEach(queries.habits().prefix(4), id: \.id) { h in
                    let stats = queries.stats(for: h, today: today, weekStart: session.weekStart)
                    Button {
                        session.perform { $0.log(h, on: today) }
                    } label: {
                        VStack(spacing: 6) {
                            HabitRing(progress: stats.progress) {
                                Text("\(stats.streak)").font(MiraTheme.Fonts.numberSmall).foregroundStyle(MiraTheme.ink)
                            }
                            .frame(width: 54, height: 54)
                            Text(h.title).font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.sub).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel("\(h.title), \(stats.streak) \(stats.streakUnit.rawValue) streak")
                }
            }
        }
        .miraEntrance(delay: 0.1)

        if let project = queries.projects().first {
            let progress = queries.progress(of: project)
            Card {
                CardHeader(project.title, detail: "\(progress.done) of \(progress.total)")
                if let next = progress.nextStep {
                    HStack(spacing: 6) {
                        Text("next").font(MiraTheme.Fonts.section).foregroundStyle(MiraTheme.sub)
                        Text(next).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                    }
                }
                if let deadline = project.deadline, let kind = project.deadlineKind {
                    Chip("\(kind == .hard ? "due" : "aim") \(DeadlinePace.label(due: deadline, today: today))", kind: .due)
                        .padding(.top, 6)
                }
            }
            .miraEntrance(delay: 0.15)
        }
    }
}

/// A task row: check, title, a few quiet chips, and swipe-free actions in a menu.
struct TaskRow: View {
    let item: DayItem
    let toggle: () -> Void
    let open: () -> Void
    let move: () -> Void
    let tomorrow: () -> Void
    let letGo: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Check(isDone: item.isDone, action: toggle)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(MiraTheme.Fonts.body)
                    .foregroundStyle(item.isDone ? MiraTheme.pencil : MiraTheme.ink)
                    .strikethrough(item.isDone, color: MiraTheme.pencil)
                if !item.entry.body.isEmpty {
                    Text(item.entry.body).font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.sub)
                }
            }
            Spacer(minLength: 8)
            if item.isDone {
                DoneStamp(item.entry.doneAt)
            } else if let project = item.entry.project {
                Chip(project.title)
            }
            Menu {
                Button("Edit", action: open)
                Button("Tomorrow", action: tomorrow)
                Button("Move to…", action: move)
                Button("Let go", action: letGo)
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(MiraTheme.faint).frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More for \(item.title)")
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
    }
}

/// Every picker, each bound to local state so they can be tried out.
struct PickerBench: View {
    let today: LocalDay
    @State private var day: LocalDay?
    @State private var minute: Int? = 16 * 60 + 45
    @State private var duration: Int? = 30
    @State private var rule: RepeatRule? = .weekly([.thursday])

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                FieldLabel("Day")
                DayPicker(day: $day, today: today)
                FieldLabel("Time")
                MiraTimePicker(minute: $minute)
                FieldLabel("Duration")
                DurationPicker(minutes: $duration)
                FieldLabel("Repeat")
                RepeatPicker(rule: $rule, start: today, today: today)
            }
        }
    }
}

/// Chips, buttons, stamps, rings, trackers, the orb and the confirm sheet.
struct PiecesBench: View {
    @Environment(MiraSession.self) private var session
    @State private var done = false
    @State private var water = 5.0
    @State private var confirm = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card {
                CardHeader("Chips")
                HStack(spacing: 6) {
                    Chip("from yesterday")
                    Chip("event · Sat 2 PM", kind: .suggested)
                    Chip("today", kind: .on)
                    Chip("due Fri", kind: .due)
                }
            }
            Card {
                CardHeader("Buttons")
                HStack(spacing: 8) {
                    Button("Dark") {}.buttonStyle(MiraButtonStyle(kind: .dark))
                    Button("Ghost") {}.buttonStyle(MiraButtonStyle(kind: .ghost))
                    Button("Soft") {}.buttonStyle(MiraButtonStyle(kind: .soft))
                    Button("Delete…") { confirm = true }.buttonStyle(MiraButtonStyle(kind: .danger))
                }
            }
            Card {
                CardHeader("Check and stamp")
                HStack(spacing: 16) {
                    Check(isDone: done) { done.toggle() }
                    DoneStamp(done ? Date() : nil).opacity(done ? 1 : 0)
                    Spacer()
                    Orb(size: 40)
                }
            }
            TrackerTile(name: "Water", value: "\(Int(water))", goal: "of 8", tint: MiraTheme.Tracker.water,
                        actionLabel: "+ Glass", action: { withAnimation { water = min(12, water + 1) } }) {
                HabitRing(progress: water / 8, tint: MiraTheme.Tracker.water, lineWidth: 6)
                    .frame(width: 56, height: 56)
            }
            TrackerTile(name: "Steps", value: "9,240", goal: "of 15,000", note: "5,760 to go",
                        tint: MiraTheme.Tracker.steps, art: {
                HabitRing(progress: 9_240 / 15_000, tint: MiraTheme.Tracker.steps, lineWidth: 6)
                    .frame(width: 56, height: 56)
            })
            Card {
                CardHeader("Pencil note")
                Text("petco is on your walk").font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.accentInk)
            }
            Button("Show a toast") { session.toasts.show(message: "Filed 6 · 1 in Inbox") }
                .buttonStyle(MiraButtonStyle(kind: .soft))
        }
        .sheet(isPresented: $confirm) {
            ConfirmSheet(title: "Delete this?", message: "This can't be undone once Trash is emptied.",
                         confirmLabel: "Delete") {
                session.toasts.show(message: "Deleted")
            }
        }
    }
}

// MARK: - Previews

#Preview("Workbench · light") {
    GalleryPreview()
}

#Preview("Workbench · dark") {
    GalleryPreview().preferredColorScheme(.dark)
}

#Preview("Item editor") {
    let container = PreviewWorld.makeContainer()
    let session = MiraSession(context: container.mainContext, today: { PreviewWorld.today })
    let entry = Queries(container.mainContext).items(on: PreviewWorld.today).first { $0.title == "bible study" }!
    return ItemEditor(.edit(entry.entry, day: PreviewWorld.today),
                      projects: Queries(container.mainContext).projects())
        .environment(session)
        .modelContainer(container)
        .onAppear { MiraFonts.register() }
}

#Preview("Move to") {
    MoveToSheet(title: "wedding guest dress", today: PreviewWorld.today, current: PreviewWorld.today,
                startMinute: nil, durationMinutes: nil) { _ in }
        .onAppear { MiraFonts.register() }
}

/// Wraps the workbench with an in-memory Dec 17 store.
struct GalleryPreview: View {
    let container = PreviewWorld.makeContainer()
    var body: some View {
        FoundationGallery()
            .environment(MiraSession(context: container.mainContext, today: { PreviewWorld.today }))
            .modelContainer(container)
            .onAppear { MiraFonts.register() }
    }
}
