#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
@testable import MiraFeatures

/// Build 13: a deleted tracker goes to Trash and comes back with its history (spec 1.8); one word,
/// "Delete tracker"; a tile's long press offers Edit, Set amount, Move, Delete tracker (2.11); the
/// editor speaks the making flow's words in its order (2.10); week and month habit progress is a
/// bar and a month tile opens the habit (2.2); Habits loses its extra "New routine" (3.11).
@MainActor
@Suite("Trackers: Trash, words and menus")
struct TrackerTrashTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    let today = LocalDay(iso: "2026-12-17")!
    var context: ModelContext { container.mainContext }
    var commands: Commands { Commands(context: context, today: { today }) }
    var queries: Queries { Queries(context) }

    func count(_ name: String) throws -> Tracker {
        var c = TrackerConfig(mode: .check)
        c.check = .count
        return try commands.addTracker(name: name, config: c, unit: "cups", goal: 6).0
    }

    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    func read(_ p: String) throws -> String { try String(contentsOf: Self.root.appendingPathComponent("Sources/" + p), encoding: .utf8) }

    // MARK: 1.8

    @Test func aDeletedTrackerIsInTrashAndComesBackWithItsHistory() throws {
        let t = try count("cups of cocoa")
        _ = commands.log(t, on: today.adding(days: -4), value: 2)
        _ = commands.log(t, on: today, value: 1)
        let undo = commands.remove(t)
        #expect(undo.message == "Cups of cocoa deleted · in Trash")
        #expect(!queries.trackers().contains { $0.id == t.id })
        let inTrash = queries.trashAll().first { if case .tracker(let x) = $0 { x.id == t.id } else { false } }
        let thing = try #require(inTrash, "Trash lists the tracker")
        #expect(thing.what == "tracker")
        #expect(queries.removedTrackers().map(\.id) == [t.id], "Put back lists it")
        #expect(queries.lastUsed(t) == today)
        _ = commands.restore(thing)
        #expect(queries.trackers().contains { $0.id == t.id })
        #expect(queries.dayTotal(of: t, on: today.adding(days: -4)) == 2, "its history came back with it")
        #expect(queries.removedTrackers().isEmpty)
    }

    @Test func undoingAnAddLeavesNothingInTrash() throws {
        var c = TrackerConfig(mode: .check)
        c.check = .yesNo
        let (_, undo) = try commands.addTracker(name: "stretched", config: c)
        try undo.revert()
        #expect(queries.removedTrackers().isEmpty, "a tracker that never was isn't kept")
        #expect(!queries.trashAll().contains { if case .tracker = $0 { true } else { false } })
    }

    @Test func theOneWordIsDeleteTracker() throws {
        let sheet = try read("MiraFeatures/Today/TrackerBuilder.swift")
        #expect(!sheet.contains("off Today\")"), "no ✕ that takes it 'off Today'")
        #expect(sheet.contains("Button(\"Delete tracker\")"))
        #expect(sheet.contains("session.queries.removedTrackers()"), "Put back lists the real ones first")
        #expect(sheet.range(of: "ForEach(removed)")!.lowerBound < sheet.range(of: "ForEach(missing")!.lowerBound)
        let passed = try read("MiraFeatures/Today/TrackerQuickActions.swift")
        #expect(!passed.contains("Take off Today") || passed.contains("\"Delete tracker\""))
        #expect(!passed.contains("Button(\"Take off Today\")"))
    }

    // MARK: 2.11

    @Test func aTilesLongPressMenu() throws {
        let grid = try read("MiraFeatures/Today/TrackersGrid.swift")
        let menu = try #require(grid.range(of: ".contextMenu {")).upperBound
        let order = ["Button(\"Edit\")", "Button(\"Set amount\")", "ReorderMenuItems(moves)", "Button(\"Delete tracker\""]
        var at = menu
        for item in order {
            let r = try #require(grid.range(of: item, range: at..<grid.endIndex), "\(item) in the tile's menu, in order")
            at = r.upperBound
        }
        #expect(grid.contains("moves: moves, menu: false"), "one menu, not two")
        #expect(try read("MiraFeatures/Today/TodayView.swift").contains("TrackerBuilderSheet(tracker: t)"))
    }

    // MARK: 2.10

    @Test func editingSaysWhatMakingSaysInItsOrder() throws {
        let words = ["\"Days until\"", "\"Days since\"", "\"A total\"", "\"Where it comes from\"", "\"I add it\"", "\"Apple Health\"", "\"Count in my calendar\""]
        for file in ["MiraFeatures/Today/TrackerFlow.swift", "MiraFeatures/Today/TrackerBuilder.swift"] {
            let src = try read(file)
            var at = src.startIndex
            for w in words {
                let r = try #require(src.range(of: w, range: at..<src.endIndex), "\(file): \(w) in the making flow's order")
                at = r.upperBound
            }
        }
        let editor = try read("MiraFeatures/Today/TrackerBuilder.swift")
        for gone in ["\"Show it as\"", "\"Comes from\"", "\"Progress to a goal\"", "\"A running total\""] {
            #expect(!editor.contains(gone), "the editor's own word \(gone) is gone")
        }
        #expect(TrackerBuilderSheet.totalKind(goal: 20) == .goal)
        #expect(TrackerBuilderSheet.totalKind(goal: nil) == .total)
        #expect(try read("MiraFeatures/Today/TrackerFlow.swift").contains("TrackerBuilderSheet.totalKind(goal: number(goal))"),
                "making a total with a goal shows its progress too")
    }

    // MARK: 2.2 and 3.11

    @Test func progressIsABarAndAMonthTileOpensTheHabit() throws {
        let pages = try read("MiraFeatures/Calendar/CalendarPages.swift")
        let month = try #require(pages.range(of: "struct MonthHabitsCard"))
        let tile = pages[month.lowerBound...]
        // Build 14 (5.6): it also says where it was opened from, so Back returns to Calendar.
        #expect(tile.contains("Button { session.openedFrom = Place.calendar.rawValue; session.opening = .habit(h.id); openPlace(.vision) } label:"), "a month tile opens the habit")
        // Build 14, 5.77: the month's progress is its row of days, without a bar saying it twice.
        let tileEnd = tile.dropFirst().range(of: "\nstruct ")?.lowerBound ?? tile.endIndex
        #expect(!tile[..<tileEnd].contains("ProgressLine("))
        #expect(tile[..<tileEnd].contains("ForEach(days, id: \\.self)"))
        let week = try #require(pages.range(of: "struct WeekHabitsCard"))
        #expect(pages[week.lowerBound...].contains("ProgressLine(pct)"))
        let vision = try read("MiraFeatures/Vision/HabitsAndAnytime.swift")
        #expect(vision.contains("ProgressLine(Double(done) / Double(total))"), "a routine's progress is a bar")
    }

    @Test func habitsHasOneWayToMakeARoutine() throws {
        let vision = try read("MiraFeatures/Vision/HabitsAndAnytime.swift")
        #expect(!vision.contains("Text(\"New routine\")"), "the page's + makes a routine; no second link")
        #expect(try read("MiraFeatures/Root/HeaderPages.swift").contains("[(.all, \"Habits\"), (.routines, \"Routines\")]"))
    }
}
#endif
