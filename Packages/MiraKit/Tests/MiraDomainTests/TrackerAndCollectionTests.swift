#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

@MainActor
@Suite("Trackers and collections")
struct TrackerAndCollectionTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    @Test func trackingAThingOutsideTheLibraryAddsItQuietly() throws {
        let before = queries.collections().count
        let pick = ThingPick(title: "Frieren", type: .anime, sourceID: "anilist:154587", total: 28)
        let (t, item, undo) = try commands.trackThing(pick)
        #expect(item.collection != nil)
        #expect(item.itemType == .anime)
        #expect(t.itemID == item.id)
        #expect(t.unit == "episodes")
        #expect(queries.collections().count == before + 1)  // the world has no anime collection
        #expect(queries.collections().contains { $0.title == "Anime" && $0.source == .aniList })
        // A second anime goes in the same one.
        let (_, second, _) = try commands.trackThing(ThingPick(title: "Mushishi", type: .anime))
        #expect(second.collection?.id == item.collection?.id)
        try undo.revert()
        #expect(queries.trackers().allSatisfy { $0.id != t.id })
    }

    @Test func aBookJoinsTheBooksCollection() throws {
        let books = queries.collection(for: .book)
        #expect(books != nil)
        let (_, item, _) = try commands.trackThing(ThingPick(title: "Piranesi", type: .book, total: 272))
        #expect(item.collection?.id == books?.id)
    }

    @Test func startingAWantItemMovesItToInProgress() throws {
        let (c, _) = try commands.addCollection(title: "Books to read", source: .openLibrary)
        let (i, _) = try commands.addItem("The Hobbit", to: c)
        #expect(i.status == "want to")
        _ = try commands.trackThing(ThingPick(itemID: i.id, title: i.title, type: .book))
        #expect(i.status == "in progress")
    }

    @Test func reachingTheEndAsksOnce() throws {
        let (t, item, _) = try commands.trackThing(ThingPick(title: "Short one", type: .book, total: 100))
        let first = commands.logThing(t, amount: 60, on: today)
        #expect(!first.askToFinish)
        let second = commands.logThing(t, amount: 45, on: today)
        #expect(second.askToFinish)
        let undo = commands.answerFinish(t, finished: true)
        #expect(item.isDone)
        #expect(item.finishedAt != nil)
        #expect(!commands.logThing(t, amount: 5, on: today).askToFinish)
        try undo.revert()
        #expect(!item.isDone)
    }

    @Test func sayingNoStillNeverAsksAgain() throws {
        let (t, item, _) = try commands.trackThing(ThingPick(title: "Long show", type: .show, total: 2))
        #expect(commands.logThing(t, amount: 2, on: today).askToFinish)
        _ = commands.answerFinish(t, finished: false)
        #expect(!item.isDone)
        #expect(!commands.logThing(t, amount: 1, on: today).askToFinish)
    }

    @Test func anOlderTrackerKeepsItsLengthAsItsGoal() throws {
        // Watching, from before version 2: Harbor Lights is 8 episodes, kept as the goal.
        let t = try #require(queries.trackers().first { $0.kind == .watching })
        #expect(queries.item(of: t)?.total == nil)
        let goal = try #require(t.goal)
        let left = goal - queries.runningTotal(of: t, through: today)
        #expect(left > 0)
        #expect(queries.thingProgress(t, through: today).total == goal)
        #expect(commands.logThing(t, amount: left, on: today).askToFinish)
    }

    @Test func aFilmIsDoneWhenWatched() throws {
        let (t, _, _) = try commands.trackThing(ThingPick(title: "Past Lives", type: .film, runtime: 106))
        #expect(t.unit == nil)
        #expect(commands.logThing(t, amount: 1, on: today).askToFinish)
    }

    @Test func builtInTrackersReadAsTheNewKinds() {
        let byKind = Dictionary(queries.trackers().map { ($0.kind, $0) }, uniquingKeysWith: { a, _ in a })
        #expect(byKind[.mood]?.config.check == .faces)
        #expect(byKind[.water]?.config.check == .count)
        #expect(byKind[.steps]?.config.check == .health)
        #expect(byKind[.steps]?.config.healthMetric == "steps")
    }

    @Test func customTrackersCanBeMadeEditedAndReordered() throws {
        var c = TrackerConfig(mode: .number, number: .total, from: .calendar)
        c.phrase = "date night"; c.period = .month
        let (t, _) = try commands.addTracker(name: "Date nights", config: c)
        #expect(t.config.phrase == "date night")
        #expect(queries.trackers().last?.id == t.id)
        c.period = .year
        let undo = try commands.update(t, name: "Date nights this year", config: c, unit: nil, goal: 24)
        #expect(t.config.resolvedPeriod == .year)
        try undo.revert()
        #expect(t.config.resolvedPeriod == .month && t.name == "Date nights")
        let order = queries.trackers()
        _ = commands.reorder([t] + order.filter { $0.id != t.id })
        #expect(queries.trackers().first?.id == t.id)
    }

    @Test func aPhotoListKeepsItsPhotos() throws {
        let (rocks, _) = try commands.addCollection(title: "Rocks", source: SourceMatcher.source(for: "Rocks").source)
        #expect(rocks.source == .photoList)
        let (r, _) = try commands.addPhotoItem("Amethyst geode", photo: Data([1, 2, 3]), to: rocks)
        #expect(r.photo == Data([1, 2, 3]))
        #expect(queries.items(in: rocks).map(\.title) == ["Amethyst geode"])
    }
}

@MainActor
@Suite("Read-only trackers")
struct ReadOnlyTrackerTests {
    /// Dec 18: Steps showed "+1,500" that did nothing. Anything read from Health or the calendar
    /// shows no manual log.
    @Test func healthAndCalendarTrackersTakeNoManualLogs() throws {
        let container = PreviewWorld.makeContainer()
        let commands = PreviewWorld.commands(container.mainContext)
        let (steps, _) = commands.addTracker(.steps)
        steps.readsHealth = true
        #expect(steps.readOnlySource == .health)
        #expect(!steps.takesManualLogs)

        var cal = TrackerConfig(mode: .number, from: .calendar)
        cal.phrase = "date night"
        let (dates, _) = try commands.addTracker(name: "Date nights", config: cal, unit: nil, goal: nil, kind: .custom)
        #expect(dates.readOnlySource == .calendar)

        let (sleep, _) = try commands.addTracker(name: "Sleep", config: TrackerConfig(mode: .check, check: .health), unit: nil, goal: nil, kind: .custom)
        #expect(sleep.readOnlySource == .health)

        let (water, _) = commands.addTracker(.water)
        #expect(water.takesManualLogs)
    }
}

/// A version 1 store on disk opens as version 2, with old trackers and collections filled in.
@MainActor
@Suite("Schema migration")
struct SchemaMigrationTests {
    @Test func versionOneMovesToVersionTwo() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "mira-v1-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        do {
            let schema = Schema(versionedSchema: MiraSchemaV1.self)
            let c = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
            let ctx = ModelContext(c)
            let mood = MiraSchemaV1.Tracker(); mood.kindRaw = "mood"; mood.name = "mood"; mood.styleRaw = "faces"
            let count = MiraSchemaV1.Tracker(); count.kindRaw = "countdown"; count.name = "trip"; count.targetDayISO = "2027-03-01"
            let books = MiraSchemaV1.LibraryCollection(); books.title = "Books"
            let rocks = MiraSchemaV1.LibraryCollection(); rocks.title = "Rocks"; rocks.styleRaw = "stamp"
            for m in [mood, count] as [any PersistentModel] { ctx.insert(m) }
            ctx.insert(books); ctx.insert(rocks)
            try ctx.save()
        }
        let schema = Schema(versionedSchema: MiraSchemaV2.self)
        let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                   configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
        let ctx = ModelContext(c)
        let trackers = try ctx.fetch(FetchDescriptor<Tracker>())
        #expect(trackers.allSatisfy { $0.configData != nil })
        #expect(trackers.first { $0.name == "mood" }?.config.check == .faces)
        #expect(trackers.first { $0.name == "trip" }?.config.number == .until)
        #expect(trackers.first { $0.name == "trip" }?.config.dayISO == "2027-03-01")
        let cols = try ctx.fetch(FetchDescriptor<LibraryCollection>())
        #expect(cols.first { $0.title == "Books" }?.source == .openLibrary)
        #expect(cols.first { $0.title == "Rocks" }?.source == .photoList)
    }
}
#endif
