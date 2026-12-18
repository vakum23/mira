import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Today: the date and Mira's line, the ritual card, the schedule, today's tasks with the
/// Anytime fold, habits and trackers. Everything is a query over the store.
///
/// On iPhone the page splits into section tabs so no section runs past about a screen and a half.
public struct TodayView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var section: Section = .plan
    @State private var editing: EditorTarget?
    @State private var moving: MovingItem?
    /// The page's own width: on iPad Today can share the screen with the notebook.
    @State private var width: CGFloat = 0

    enum Section: Hashable { case plan, todo, habits }

    public init() {}

    public var body: some View {
        let _ = session.revision
        let today = session.today
        let minute = session.minuteNow()
        let queries = session.queries

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header(today: today, minute: minute, queries: queries)
                if sizeClass == .compact {
                    compact(today: today, minute: minute, queries: queries)
                } else if width < 820 {
                    narrow(today: today, minute: minute)
                } else {
                    regular(today: today, minute: minute, queries: queries)
                }
            }
            .padding(.horizontal, sizeClass == .compact ? 16 : 28)
            .padding(.vertical, 20)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(MiraTheme.paper)
        .sheet(item: $editing) { target in
            EditorSheet(target: target)
        }
        .sheet(item: $moving) { m in
            MoveToSheet(title: m.item.title, today: today, current: m.item.day,
                        startMinute: m.item.startMinute, durationMinutes: m.item.durationMinutes) { target in
                session.perform { $0.move(m.item.entry, to: target, scope: m.item.isOccurrence ? .thisDayOnly : .everyTime, from: m.item.day) }
            }
        }
    }

    // MARK: Layouts

    @ViewBuilder
    private func compact(today: LocalDay, minute: Int, queries: Queries) -> some View {
        SectionTabs(selection: $section, tabs: [(.plan, "Plan"), (.todo, "To do"), (.habits, "Habits")])
        switch section {
        case .plan:
            RitualCard(today: today, minute: minute)
            ScheduleCard(today: today, minute: minute, open: open)
        case .todo:
            TasksCard(today: today, open: open, move: { moving = MovingItem(item: $0) })
        case .habits:
            HabitsCard(today: today)
            TrackersGrid(today: today, columns: 2)
        }
    }

    /// One column, for iPad when Today shares the screen with the notebook.
    @ViewBuilder
    private func narrow(today: LocalDay, minute: Int) -> some View {
        RitualCard(today: today, minute: minute)
        ScheduleCard(today: today, minute: minute, open: open)
        TasksCard(today: today, open: open, move: { moving = MovingItem(item: $0) })
        HabitsCard(today: today)
        TrackersGrid(today: today, columns: 3)
    }

    @ViewBuilder
    private func regular(today: LocalDay, minute: Int, queries: Queries) -> some View {
        RitualCard(today: today, minute: minute)
        HStack(alignment: .top, spacing: 18) {
            VStack(spacing: 18) {
                ScheduleCard(today: today, minute: minute, open: open)
            }
            .frame(maxWidth: .infinity)
            VStack(spacing: 18) {
                TasksCard(today: today, open: open, move: { moving = MovingItem(item: $0) })
                HabitsCard(today: today)
            }
            .frame(maxWidth: .infinity)
        }
        TrackersGrid(today: today, columns: 4)
    }

    private func header(today: LocalDay, minute: Int, queries: Queries) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Weekday.name(today.weekday))
                    .font(MiraTheme.Fonts.display)
                    .foregroundStyle(MiraTheme.ink)
                Text("\(Labels.monthName(today.month)) \(today.day)")
                    .font(MiraTheme.Fonts.callout)
                    .foregroundStyle(MiraTheme.sub)
                Text(queries.miraLine(on: today, minute: minute))
                    .font(MiraTheme.Fonts.section)
                    .foregroundStyle(MiraTheme.accentInk)
                    .padding(.top, 4)
            }
            Spacer()
            Button {
                editing = EditorTarget(mode: .new(EntryDraft(day: today)))
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(MiraTheme.onDark)
                    .frame(width: 40, height: 40)
                    .background(MiraTheme.dark, in: Circle())
            }
            .buttonStyle(PressScale())
            .accessibilityLabel("Add")
            .keyboardShortcut("n", modifiers: .command)
        }
        .miraEntrance()
    }

    private func open(_ item: DayItem) {
        editing = EditorTarget(mode: .edit(item.entry, day: item.day))
    }

    struct MovingItem: Identifiable {
        let item: DayItem
        var id: String { item.id }
    }
}

/// Plain section tabs for iPhone pages.
struct SectionTabs<S: Hashable>: View {
    @Binding var selection: S
    let tabs: [(S, String)]

    var body: some View {
        HStack(spacing: 18) {
            ForEach(tabs, id: \.0) { tab, label in
                Button {
                    withAnimation(MiraTheme.Motion.spring) { selection = tab }
                } label: {
                    Text(label)
                        .font(selection == tab ? MiraTheme.Fonts.bodyStrong : MiraTheme.Fonts.body)
                        .foregroundStyle(selection == tab ? MiraTheme.ink : MiraTheme.sub)
                        .padding(.bottom, 4)
                        .overlay(alignment: .bottom) {
                            if selection == tab { Capsule().fill(MiraTheme.accent).frame(height: 2) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
            Spacer()
        }
    }
}

extension Weekday {
    static func name(_ w: Weekday) -> String {
        ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][w.rawValue]
    }
}

// MARK: - Editor sheet

/// What the item editor opens on.
struct EditorTarget: Identifiable {
    let id = UUID()
    let mode: ItemEditor.Mode
}

/// The item editor with the lists it picks from.
struct EditorSheet: View {
    let target: EditorTarget
    @Environment(MiraSession.self) private var session

    var body: some View {
        let context = session.commands.context
        ItemEditor(target.mode,
                   projects: session.queries.projects().filter { $0.status != .done },
                   areas: (try? context.fetch(FetchDescriptor<Area>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [],
                   people: (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [])
    }
}
