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

    /// Build 11: Delete and Duplicate were bare words about 18 points tall. Each now takes a
    /// 44-point tap, at every width and text size, and stays inside the sheet.
    @Test("ItemEditor: Delete and Duplicate take a 44-point tap")
    func itemEditorDeleteAndDuplicate() {
        let world = Self.world(.light)
        let task = world.all(Entry.self).first { $0.kind == .task && $0.deletedAt == nil }!
        var f = Findings(component: "ItemEditor Delete/Duplicate")
        Host.grid(chrome: Self.chrome) { w, size, scheme, room in
            let laid = Host.lay(ItemEditor(.edit(task, day: task.day), projects: [], areas: [], people: []).environment(world.session),
                                room: room, size: size, scheme: scheme)
            // Every button whole, inside, and a full tap.
            f.controls(laid, room: room, w: w, size: size)
            // Delete and Duplicate draw as plain words, well under 30 tall: both are there, and
            // each reaches 44 each way.
            let words = laid.taps.filter { $0.frame.height < HitSize.chip }
            f.check(words.count >= 2, "Delete and Duplicate missing", w: w, size: size, "\(words.count) plain-word buttons")
            for t in words {
                f.check(t.reach.height >= HitSize.full - 0.5 && t.reach.width >= HitSize.full - 0.5, "word tap under 44", w: w, size: size,
                        "\(t.frame.size) reaching \(t.reach.size)")
            }
        }
        f.report()
    }

    // MARK: Move to

    @Test("MoveToSheet: a week of quick days, a day with a time and a length", arguments: TestPlanner.allCases)
    func moveTo(_ planner: TestPlanner) {
        var f = Findings(component: "MoveToSheet [\(planner)]")
        let today = TestPlanner.today
        let week = (0..<7).map { today.adding(days: $0) }
        Host.grid(chrome: Self.chrome) { w, size, scheme, room in
            for title in planner.titles.prefix(1) {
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
                let laid = Host.lay(EventForm(mode: mode, today: today, openDay: { _ in }, more: {}).environment(world.session)
                                        // The Mac's fixed sheet width off: measured as on iPhone and iPad.
                                        .environment(\.formSheetWidth, nil),
                                    room: room, size: size, scheme: scheme)
                f.fits(laid, room: room, w: w, size: size, name)
                f.controls(laid, room: room, w: w, size: size, name)
            }
        }
        f.report(known: Known.eventForm(modes.map(\.0)))
    }
}

extension Known {
    static let itemEditor: [String: String] = [:]
    /// "Project, people and more" under the form. A Mira pill keeps its words on one line up to
    /// 250 points (`KeepWords`) and wraps between words past that. The grid models a large text
    /// size by narrowing the room with the words at their base size (see `Grid`), so the label
    /// stays at 165 points and never reaches 250: here it runs past a room it would wrap in on a
    /// phone (at AX2 on a 320-point phone the label is about 350 points, so it wraps there).
    static func eventForm(_ modes: [String]) -> [String: String] {
        let why = "the grid's width model can't reach KeepWords' 250-point wrap: on a device the pill wraps at these sizes"
        var out: [String: String] = [:]
        for mode in modes {
            for at in ["@320 accessibility", "@375 accessibility", "@430 accessibility"] {
                out["control cut or past the width (\(mode)) \(at)"] = why
            }
        }
        return out
    }
}
