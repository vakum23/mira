#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraDesign
@testable import MiraFeatures
import MiraPreviewData

/// Build 13: lists live in Library › Collections (not Calendar), tick-off with a box, and Search
/// finds lists, their lines, routines, their steps and trackers, each opening the thing itself.
@MainActor
@Suite(.serialized)
struct ListsInCollectionsTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    // MARK: Search (spec 1.7)

    @Test func searchFindsAListByItsName() throws {
        let (l, _) = try commands.addList("🛒 Safeway run")
        _ = try commands.addLine("oat milk", to: l)
        let hit = try #require(queries.search("safeway", today: today).first)
        #expect(hit.doc.kind == .list && hit.doc.title == "🛒 Safeway run" && hit.doc.sub == "list · 1 line")
        guard case .list(let found, let line)? = queries.target(of: hit.doc) else { Issue.record("a list opens itself"); return }
        #expect(found === l && line == nil)
    }

    @Test func searchFindsALineAndOpensTheListAtIt() throws {
        let (l, _) = try commands.addList("Packing for LA")
        for s in ["charger", "passport", "running shoes"] { _ = try commands.addLine(s, to: l) }
        _ = try commands.toggleLine(at: 1, of: l)
        let hit = try #require(queries.search("passport", today: today).first { $0.doc.kind == .list })
        #expect(hit.doc.title == "passport" && hit.doc.sub == "in Packing for LA · ticked")
        guard case .list(let found, let line)? = queries.target(of: hit.doc) else { Issue.record("a line opens its list"); return }
        #expect(found === l && line == 1)
        // The list changed since the index was built: the line is found by its words.
        _ = commands.moveLine(of: l, from: 1, before: nil)
        guard case .list(_, let moved)? = queries.target(of: hit.doc) else { Issue.record("still opens"); return }
        #expect(moved == 2)
        // A deleted list is gone from search and from its old results.
        _ = commands.delete(l)
        #expect(queries.target(of: hit.doc) == nil)
        #expect(!queries.search("passport", today: today).contains { $0.doc.kind == .list })
    }

    @Test func searchFindsARoutineByNameAndByStep() throws {
        let (r, _) = try commands.addRoutine(title: "Morning skin", timeMinute: nil, steps: ["rinse", "glow drops"])
        let byName = try #require(queries.search("morning skin", today: today).first { $0.doc.kind == .routine })
        #expect(byName.doc.sub == "routine · 2 steps")
        guard case .routine(let found)? = queries.target(of: byName.doc) else { Issue.record("a routine opens itself"); return }
        #expect(found === r)
        let byStep = try #require(queries.search("glow", today: today).first { $0.doc.kind == .routine })
        #expect(byStep.doc.title == "glow drops" && byStep.doc.sub == "step in Morning skin")
        guard case .routine(let again)? = queries.target(of: byStep.doc) else { Issue.record("a step opens its routine"); return }
        #expect(again === r)
    }

    @Test func searchFindsATrackerByName() throws {
        let (t, _) = commands.addTracker(.custom, name: "Water glasses")
        let hit = try #require(queries.search("water glasses", today: today).first { $0.doc.kind == .tracker })
        #expect(hit.doc.sub == "tracker")
        guard case .tracker(let found)? = queries.target(of: hit.doc) else { Issue.record("a tracker opens itself"); return }
        #expect(found === t)
    }

    /// Lists have their own group, called what they are (5.52); routines and trackers are plans.
    @Test func listsAreFoundUnderCollectionsAndRoutinesUnderPlans() {
        #expect(SearchView.Group(.list) == .lists && SearchView.Group.lists.label == "Lists")
        #expect(SearchView.Group(.routine) == .items && SearchView.Group(.tracker) == .items)
    }

    // MARK: Search with no result (spec 3.2)

    @Test func noResultSaysWhatTrashHolds() throws {
        let fresh = try MiraStoreFactory.makeContainer(.preview)
        let q = Queries(fresh.mainContext)
        let c = PreviewWorld.commands(fresh.mainContext)
        #expect(q.trashMatches("milk", today: today) == nil)   // empty Trash: nowhere to look
        let (l, _) = try c.addList("Oat milk run")
        _ = c.delete(l)
        #expect(q.search("oat milk", today: today).isEmpty)
        #expect(q.trashMatches("oat milk", today: today) == 1)
        #expect(q.trashMatches("lemons", today: today) == 0)
    }

    @Test func searchOffersTrashFromSettings() throws {
        let src = try Self.source("Search/SearchView.swift")
        #expect(src.contains("Button(\"Look in Trash\")") && src.contains("openPlace(.settings)"))
        #expect(SearchView.trashPage == "trash")
        // The page it opens is the one Trash is on.
        let settings = try Self.source("Settings/SettingsView.swift")
        #expect(settings.contains("case .trash: TrashSettings()"))
        #expect(SettingsView.SettingsPage(rawValue: SearchView.trashPage) == .trash)
    }

    // MARK: Where lists live

    static let features = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Sources/MiraFeatures")
    static func source(_ rel: String) throws -> String {
        try String(contentsOf: features.appendingPathComponent(rel), encoding: .utf8)
    }

    @Test func listsAreGoneFromCalendar() throws {
        #expect(!CalendarView.YearStyle.allCases.map(\.rawValue).contains("Lists"))
        #expect(CalendarView.YearStyle(rawValue: "Lists") == nil)   // a saved "Lists" falls back to Glance
        #expect(!FileManager.default.fileExists(atPath: Self.features.appendingPathComponent("Calendar/MasterListsView.swift").path))
        for rel in ["Calendar/CalendarPages.swift", "Calendar/CalendarView.swift"] {
            let src = try Self.source(rel)
            #expect(!src.contains("MasterList"), "\(rel) still shows lists")
        }
    }

    @Test func listsSitUnderTheCollections() throws {
        let page = try Self.source("Library/CollectionsAndPeople.swift")
        #expect(page.contains("ListsShelf(open: openList, naming: namingList)"))
        let library = try Self.source("Library/LibraryView.swift")
        #expect(library.contains("ListPage(list: l, line: listLine, addRequest: addLine)"))
        // The +'s question on Collections leads to a new list or a new collection.
        #expect(library.contains("case .list: choosingNew = true") && library.contains("case .collection: addingCollection = true"))
        #expect(library.contains("case .list?: namingList = true") && library.contains("case .collection?: addingCollection = true"))
        #expect(library.contains("case .list(let id, let line)?:"))
    }

    @Test func aLinesBoxIsTheSharedCheckAsARealButton() throws {
        let src = try Self.source("Library/ListsInCollections.swift")
        // The box ticks; the words are a field that changes the line.
        #expect(src.contains("Check(isDone: done, size: 22, label: text, action: toggle)\n                .frame(width: HitSize.full, height: HitSize.full)"))
        #expect(src.contains("toggleLine(at: index, of: list)"))
        #expect(src.contains(".focused($focus, equals: .line(index))"))
        #expect(Check.reach(22) * 2 + 22 >= 44)
        #expect(HitSize.full == 44)
        // The list's menu.
        #expect(src.contains("Button(\"Clear ticked\")") && src.contains("Button(\"Untick all\")"))
        // Lists reorder like everything else.
        #expect(src.contains(".reorderable(\"mira.list:\"") && src.contains("$0.moveList($1, in: $2, before: $3)"))
    }

    @Test func openingAListFromSearchGoesToLibrary() throws {
        let src = try Self.source("Ask/AskView.swift")
        #expect(src.contains("case .list(let l, let line): session.opening = .list(l.id, line: line); openPlace(.library)"))
        #expect(src.contains("case .routine(let r): session.opening = .routine(r.id); openPlace(.vision)"))
        #expect(src.contains("case .tracker(let t): session.opening = .tracker(t.id, finish: false); openPlace(.today)"))
        #expect(try Self.source("Vision/HabitsAndAnytime.swift").contains("guard case .routine(let id)? = o else { return }"))
    }
}
#endif
