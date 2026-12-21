import Testing
import Foundation
import SwiftData
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// UX review W8: an Inbox line can go into a collection or onto a tracker, with one Undo.
@MainActor
@Suite("Inbox into a collection or a tracker")
struct InboxIntoTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }

    private func inboxLine(_ title: String) throws -> Entry {
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: title, isAnytime: true))
        e.state = .inbox
        return e
    }

    @Test func aLineBecomesAThingInTheCollection() throws {
        let collection = try #require(queries.collections().first)
        let before = queries.items(in: collection).count
        let e = try inboxLine("Listening: Blue Train")
        let waiting = queries.inbox().count
        let undo = try commands.fileIntoCollection(e, collection)
        #expect(undo.message == "Added to \(collection.title)")
        #expect(queries.items(in: collection).count == before + 1)
        #expect(queries.items(in: collection).contains { $0.title == "Blue Train" })
        #expect(queries.inbox().count == waiting - 1)
        #expect(queries.filedToday(today: PreviewWorld.today).contains { $0.text == "Listening: Blue Train" && $0.filedTo == collection.title })
        try undo.revert()
        #expect(queries.items(in: collection).count == before)
        #expect(queries.inbox().count == waiting)
        #expect(!queries.filedToday(today: PreviewWorld.today).contains { $0.text == "Listening: Blue Train" })
    }

    @Test func aLineIsLoggedOnTheTrackerWithItsNumber() throws {
        let tracker = try #require(queries.trackers().first)
        let logsBefore = (tracker.logs ?? []).filter { $0.deletedAt == nil }.count
        let e = try inboxLine("ran 5.5k by the river")
        let undo = commands.logToTracker(e, tracker)
        let logs = (tracker.logs ?? []).filter { $0.deletedAt == nil }
        #expect(logs.count == logsBefore + 1)
        #expect(logs.contains { $0.value == 5.5 && $0.label == "ran 5.5k by the river" })
        #expect(!queries.inbox().contains { $0.id == e.id })
        try undo.revert()
        #expect((tracker.logs ?? []).filter { $0.deletedAt == nil }.count == logsBefore)
        #expect(queries.inbox().contains { $0.id == e.id })
    }

    @Test func wordsReadForThingsAndCounts() {
        #expect(Commands.thingTitle(from: "Listening: Blue Train") == "Blue Train")
        #expect(Commands.thingTitle(from: "re: the long title of something: part 2") == "the long title of something: part 2")
        #expect(Commands.thingTitle(from: "Dune") == "Dune")
        #expect(Commands.trackerValue(from: "read 30 pages") == 30)
        #expect(Commands.trackerValue(from: "meditated") == 1)
    }
}
