#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Questions 8, 9 and 12 (Dec 21): managing areas, archived and deleted habits, and finishing a
/// thing from Library.
@MainActor
@Suite("Areas, archived habits and finishing")
struct AreasHabitsFinishTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func group(_ name: String) throws -> AreaGroup {
        try #require(queries.areaGroups(queries.projects(), includeEmpty: true).first { $0.name == name })
    }

    // MARK: Areas

    @Test func renamingRefusesEmptyAndTakenNamesAndUndoes() throws {
        let writing = try group("Writing")
        #expect(throws: DomainError.emptyTitle) { try commands.rename(writing.areas, to: "  ") }
        #expect(throws: AreaError.nameTaken) { try commands.rename(writing.areas, to: "side PROJECTS") }
        let undo = try commands.rename(writing.areas, to: " Books ")
        #expect(try group("Books").projects.count == writing.projects.count)
        try undo.revert()
        #expect(try group("Writing").id == writing.id)
        // Only the capitals change: that's the same area, not a clash.
        _ = try commands.rename(writing.areas, to: "writing")
        #expect(try group("writing").id == writing.id)
    }

    @Test func archivingAnAreaKeepsItsProjectsForWhenItComesBack() throws {
        let writing = try group("Writing")
        let ids = Set(writing.projects.map(\.id))
        #expect(!ids.isEmpty)
        let undo = commands.archive(writing.areas)
        #expect(!queries.areas().contains { $0.name == "Writing" })
        #expect(queries.archivedAreas().map(\.name) == ["Writing"])
        #expect(ids.isSubset(of: Set(try group(AreaGroup.noAreaName).projects.map(\.id))))
        #expect(writing.projects.allSatisfy { $0.liveArea == nil })
        try undo.revert()
        #expect(queries.archivedAreas().isEmpty)
        _ = commands.archive(writing.areas)
        _ = commands.unarchive(try #require(queries.archivedAreas().first).areas)
        #expect(Set(try group("Writing").projects.map(\.id)) == ids)
    }

    @Test func deletingAnAreaKeepsEverythingInIt() throws {
        let writing = try group("Writing")
        let area = try #require(writing.area)
        let (note, _) = try commands.add(EntryDraft(title: "loose line", area: area))
        let before = queries.projects().count
        let undo = commands.delete(writing.areas)
        #expect(!queries.areas().contains { $0.id == area.id })
        #expect(queries.projects().count == before)
        #expect(writing.projects.allSatisfy { $0.area == nil && $0.deletedAt == nil })
        #expect(note.area == nil && note.deletedAt == nil)
        #expect(queries.trashAll().contains { if case .area(let a) = $0 { a === area } else { false } })
        // One she files elsewhere before Undo stays where she put it.
        let moved = try #require(writing.projects.first)
        _ = commands.setArea(moved, to: try group("Side projects").area)
        try undo.revert()
        #expect(note.area === area)
        #expect(moved.area?.name == "Side projects")
        #expect(writing.projects.dropFirst().allSatisfy { $0.area === area })
    }

    // MARK: Habits

    @Test func anArchivedHabitComesBackWithItsHistory() throws {
        let h = try #require(queries.habits().first { $0.title == "vitamins" })
        let days = h.valuesByDay
        _ = commands.archive(h)
        #expect(queries.archivedHabits().map(\.id) == [h.id])
        let undo = commands.unarchive(h)
        #expect(queries.archivedHabits().isEmpty)
        #expect(queries.habits().contains { $0 === h })
        #expect(h.valuesByDay == days)
        try undo.revert()
        #expect(h.archivedAt != nil)
    }

    @Test func aDeletedHabitGoesToTrashAndBothWaysBackKeepItsHistory() throws {
        let h = try #require(queries.habits().first { $0.title == "vitamins" })
        let days = h.valuesByDay
        #expect(!days.isEmpty)
        let undo = commands.delete(h)
        #expect(!queries.habits(includeArchived: true).contains { $0 === h })
        #expect(!queries.habitsDue(on: today).contains { $0 === h })
        try undo.revert()
        #expect(queries.habits().contains { $0 === h })
        #expect(h.valuesByDay == days)
        _ = commands.delete(h)
        let trashed = try #require(queries.trashAll().first { if case .habit(let x) = $0 { x === h } else { false } })
        _ = commands.restore(trashed)
        #expect(queries.habits().contains { $0 === h })
        #expect(h.valuesByDay == days)
    }

    // MARK: Finishing in Library

    @Test func finishingInLibraryFinishesItsTrackerToo() throws {
        let pick = ThingPick(title: "Quokka Harbour", creator: "A. Writer", type: .book, total: 300)
        let (t, item, _) = try commands.trackThing(pick, name: "Reading", setup: ThingSetup(startAt: 40))
        let tags = item.tags
        let finish = try #require(queries.finishTag(for: item))
        let undo = try #require(commands.finish(item, on: today))
        #expect(item.isDone && item.tags.contains(finish) && item.finishedAt != nil)
        #expect(queries.reached(t, through: today) == 300)
        #expect(!queries.asksToFinish(t, through: today))
        // Already finished: no button, nothing to do.
        #expect(queries.finishTag(for: item) == nil)
        #expect(commands.finish(item, on: today) == nil)
        try undo.revert()
        #expect(item.tags == tags && item.finishedAt == nil && !item.isDone)
        #expect(queries.reached(t, through: today) == 40)
    }

    @Test func finishingAnItemNobodyTracksJustTagsIt() throws {
        let books = try #require(queries.collection(for: .book))
        let (item, _) = try commands.addItem("Plain Book", to: books)
        let undo = try #require(commands.finish(item, on: today))
        #expect(item.isDone)
        try undo.revert()
        #expect(!item.isDone)
    }
}
#endif
