import SwiftUI
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraPreviewData
@testable import MiraDesign
@testable import MiraFeatures

/// The shared sheets, built over each made-up planner: the item editor, Move to, and the event
/// form. On the component grid, each is never wider than its room, every button stays whole and
/// inside it, and every tap is at least 44 tall (30 for a dense pill).
@MainActor
@Suite("Sheet fit", .serialized)
struct SheetFitTests {
    /// A planner opened as the app opens it: its store and a session pinned to its today.
    @MainActor struct World {
        let container: ModelContainer
        let session: MiraSession
        var context: ModelContext { container.mainContext }
        func all<T: PersistentModel>(_: T.Type) -> [T] { (try? context.fetch(FetchDescriptor<T>())) ?? [] }
    }
    private static var kept: [ModelContainer] = []

    static func world(_ planner: TestPlanner) -> World {
        let container = planner.makeContainer()
        kept.append(container)
        let session = MiraSession(context: container.mainContext, today: { TestPlanner.today }, minuteNow: { 14 * 60 + 20 },
                                  defaults: UserDefaults(suiteName: "sheet-fit-\(planner)")!)
        return World(container: container, session: session)
    }

    /// The sides of a sheet don't grow with the text.
    static let chrome: CGFloat = 48

    // MARK: Item editor

    @Test("ItemEditor: new and edited tasks, events and notes", arguments: TestPlanner.allCases)
    func itemEditor(_ planner: TestPlanner) {
        var f = Findings(component: "ItemEditor [\(planner)]")
        let world = Self.world(planner)
        let today = TestPlanner.today
        let entries = world.all(Entry.self).filter { $0.deletedAt == nil }
        let projects = Array(world.all(Project.self).prefix(12)), areas = Array(world.all(Area.self).prefix(12))
        let people = Array(world.all(Person.self).prefix(12))
        var modes: [(String, ItemEditor.Mode)] = [
            ("new", .new(EntryDraft(kind: .task, title: planner.titles[0], day: today))),
        ]
        if let task = entries.first(where: { $0.kind == .task && $0.startMinute != nil }) ?? entries.first(where: { $0.kind == .task }) {
            modes.append(("task", .edit(task, day: task.day)))
        }
        if let event = entries.first(where: { $0.kind == .event }) { modes.append(("event", .edit(event, day: event.day))) }
        Host.grid(chrome: Self.chrome) { w, size, scheme, room in
            for (name, mode) in modes {
                let laid = Host.lay(ItemEditor(mode, projects: projects, areas: areas, people: people).environment(world.session),
                                    room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size, name)
                f.controls(laid, room: room, w: w, size: size, name)
            }
        }
        f.report(known: Known.itemEditor)
    }

    // MARK: Move to

    @Test("MoveToSheet: a week of quick days, a day with a time and a length", arguments: TestPlanner.allCases)
    func moveTo(_ planner: TestPlanner) {
        var f = Findings(component: "MoveToSheet [\(planner)]")
        let today = TestPlanner.today
        let week = (0..<7).map { today.adding(days: $0) }
        Host.grid(chrome: Self.chrome) { w, size, scheme, room in
            for title in planner.titles.prefix(2) {
                for (current, start, quick) in [(today, Optional(10 * 60), week), (LocalDay?.none, Int?.none, [LocalDay]())] {
                    let laid = Host.lay(MoveToSheet(title: title, today: today, current: current, startMinute: start, durationMinutes: 45,
                                                    quickDays: quick) { _ in },
                                        room: room, size: size, scheme: scheme)
                    f.fits(laid, room: room, w: w, size: size)
                    f.controls(laid, room: room, w: w, size: size)
                }
            }
        }
        f.report()
    }

    // MARK: Event form

    @Test("EventForm: a new event and one kept in Mira", arguments: TestPlanner.allCases)
    func eventForm(_ planner: TestPlanner) {
        var f = Findings(component: "EventForm [\(planner)]")
        let world = Self.world(planner)
        let today = TestPlanner.today
        var modes: [(String, EventFormTarget.Mode)] = [
            ("new", .new(EventDraft(title: planner.titles[0], startDay: today, startMinute: 23 * 60 + 30, minutes: 90))),
        ]
        if let event = world.all(Entry.self).first(where: { $0.kind == .event && $0.deletedAt == nil }) {
            modes.append(("mira", .mira(event, day: event.day)))
        }
        Host.grid(chrome: Self.chrome) { w, size, scheme, room in
            for (name, mode) in modes {
                let laid = Host.lay(EventForm(mode: mode, today: today, openDay: { _ in }, more: {}).environment(world.session),
                                    room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size, name)
                f.controls(laid, room: room, w: w, size: size, name)
            }
        }
        f.report(known: Known.eventForm)
    }
}

extension Known {
    static let itemEditor: [String: String] = [:]
    static let eventForm: [String: String] = [:]
}
