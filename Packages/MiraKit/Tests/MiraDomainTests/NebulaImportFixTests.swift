#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// The Nebula import reviews (Dec 19): no doubles across devices and after a stop, records made
/// through the commands, tags not statuses, covers looked up, one rule for counts and filing.
@MainActor
struct NebulaImportFixTests {
    static let today = NebulaImportTests.today
    func backup() throws -> NebulaBackup { try NebulaBackup.read(Data(NebulaImportTests.fixture.utf8)) }
    static func card(_ json: String) -> NebulaBackup.Card { try! JSONDecoder().decode(NebulaBackup.Card.self, from: Data(json.utf8)) }
    var onByDefault: Set<NebulaGroup> { Set(NebulaGroup.allCases.filter(\.onByDefault)) }

    func nebulaIDs<T: PersistentModel>(_ t: T.Type, _ id: KeyPath<T, String?>, in ctx: ModelContext) -> [String] {
        ((try? ctx.fetch(FetchDescriptor<T>())) ?? []).compactMap { $0[keyPath: id] }
    }

    /// Architect 1 and 2: an import that stops partway (and was saved by something else) picks up
    /// where it stopped. Every record carries its Nebula id, so nothing is made twice.
    @Test func aStoppedImportMakesNoDoublesWhenRunAgain() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        do {
            let first = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
            let steps = first.steps(for: onByDefault)
            for s in steps.prefix(steps.count / 2) { s.run() }
            try ctx.save()   // another command saved while the import ran; then the app was killed
        }
        let half = try ctx.fetchCount(FetchDescriptor<Entry>())
        #expect(half > 0)
        let again = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        _ = try again.run(onByDefault)
        let ids = nebulaIDs(Entry.self, \.nebulaID, in: ctx)
        #expect(ids.count == Set(ids).count, "no Nebula id twice")
        #expect(try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.title == "buy brushes" }.count == 1)
        #expect(Queries(ctx).areas().filter { $0.name == "🏡 Home" }.count == 1)
        #expect(try ctx.fetch(FetchDescriptor<Habit>()).filter { $0.title == "Stretch" }.count == 1)
    }

    /// Architect 2: the ids sync with the records, so another device (another store context with
    /// no map at all) sees them as already in.
    @Test func anotherDeviceSeesWhatCameIn() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let phone = PreviewWorld.commands(container.mainContext)
        _ = try NebulaImporter(backup: try backup(), commands: phone, today: Self.today).run(onByDefault)
        let pad = PreviewWorld.commands(ModelContext(container))
        let second = NebulaImporter(backup: try backup(), commands: pad, today: Self.today)
        #expect(second.counts().filter { onByDefault.contains($0.key) }.values.allSatisfy { $0 == 0 })
        #expect(second.everythingAlreadyIn == false || second.inboxLeftovers.isEmpty)
    }

    /// What an older build imported (its device map, no ids on the records) counts as in, and
    /// those records get their Nebula id.
    @Test func anOlderImportsMapStillCounts() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        let (area, _) = try #require(c.addArea("🏡 Home"))
        let importer = NebulaImporter(backup: try backup(), commands: c, today: Self.today, legacyMap: ["A1": area.id.uuidString])
        #expect(importer.counts()[.areas] == 1, "only Making things is new")
        _ = try importer.run([.areas])
        #expect(area.nebulaID == "A1")
    }

    /// Architect 3 and engineer item 5: made through the commands, so the rules match what she adds.
    @Test func importedRecordsFollowTheCommandsRules() throws {
        let container = PreviewWorld.makeContainer()
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        let q = Queries(ctx)
        let topHabit = q.habits(includeArchived: true).map(\.sortOrder).max() ?? 0
        let topArea = q.areas().map(\.sortOrder).max() ?? 0
        _ = try NebulaImporter(backup: try backup(), commands: c, today: Self.today).run(onByDefault)
        let stretch = try #require(q.habits(includeArchived: true).first { $0.nebulaID == "H1" })
        let walk = try #require(q.habits(includeArchived: true).first { $0.nebulaID == "H2" })
        #expect(stretch.sortOrder > topHabit && walk.sortOrder > topHabit && stretch.sortOrder != walk.sortOrder,
                "after her own habits, not all at 0")
        #expect(q.areas().filter { $0.nebulaID != nil }.allSatisfy { $0.sortOrder > topArea })
        let hallway = try #require(q.projects().first { $0.nebulaID == "G1" })
        #expect(hallway.deadlineKind == .soft, "a deadline always has a kind, as from the project sheet")
        #expect(q.routines().first { $0.nebulaID == "R1" }.map { $0.sortOrder > 0 } == true)
    }

    /// Architect 4: someone she already has is the same person; no second Zoya.
    @Test func zoyaIsNotMadeTwice() throws {
        let container = PreviewWorld.makeContainer()
        let ctx = container.mainContext
        let zoyas = { (try? ctx.fetch(FetchDescriptor<Person>()))?.filter { $0.name == "Zoya" && $0.deletedAt == nil }.count ?? 0 }
        #expect(zoyas() == 1, "the sample world has her")
        _ = try NebulaImporter(backup: try backup(), commands: PreviewWorld.commands(ctx), today: Self.today).run([.people])
        #expect(zoyas() == 1)
        #expect(try ctx.fetch(FetchDescriptor<Person>()).first { $0.name == "Zoya" }?.nebulaID == "P1")
    }

    /// Architect 9: a yes/no "Mood" never takes faces; a day she already logged keeps hers.
    @Test func trackersMergeOnlyWhenSetUpTheSameWay() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        var yesNo = TrackerConfig(); yesNo.mode = .check; yesNo.check = .yesNo
        let (mood, _) = try c.addTracker(name: "Mood", config: yesNo)
        _ = try NebulaImporter(backup: try backup(), commands: c, today: Self.today).run([.trackers])
        let moods = Queries(ctx).trackers().filter { $0.name == "Mood" }
        #expect(moods.count == 2 && (mood.logs ?? []).isEmpty, "faces went to their own tracker")

        // Faces, with a log on Dec 16 already: the import adds no second log that day.
        let other = try MiraStoreFactory.makeContainer(.preview)
        let c2 = PreviewWorld.commands(other.mainContext)
        var faces = TrackerConfig(); faces.mode = .check; faces.check = .faces
        let (mine, _) = try c2.addTracker(name: "Mood", config: faces)
        other.mainContext.insert(TrackerLog(day: LocalDay(iso: "2026-12-16")!, value: 2, tracker: mine))
        _ = try NebulaImporter(backup: try backup(), commands: c2, today: Self.today).run([.trackers])
        #expect(Queries(other.mainContext).trackers().filter { $0.name == "Mood" }.count == 1)
        #expect((mine.logs ?? []).filter { $0.dayISO == "2026-12-16" }.map(\.value) == [2])
    }

    /// Part 7: a reading book gets its shelf's start tag (not the old status field), and Mira
    /// looks up its cover, as for a book added by hand.
    @Test func aReadingBookGetsTheStartTagAndItsCover() async throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let ctx = container.mainContext
        let importer = NebulaImporter(backup: try backup(), commands: PreviewWorld.commands(ctx), today: Self.today)
        _ = try importer.run([.collections])
        let waves = try #require(try ctx.fetch(FetchDescriptor<CollectionItem>()).first { $0.title == "The Waves" })
        let shelf = try #require(waves.collection)
        #expect(shelf.startTag != nil && waves.tags == [shelf.startTag!] && waves.isStarted && waves.startedAt != nil)
        #expect(waves.status.isEmpty)
        #expect(importer.coverJobs.contains { $0.itemID == waves.id && $0.source == .openLibrary && $0.type == .book })
        var asked: [String] = []
        let found = await importer.fetchCovers { job in
            asked.append(job.title)
            return job.title == "The Waves" ? "ol:12345" : nil
        }
        #expect(asked.contains("The Waves") && found == 1)
        #expect(waves.coverRef == "ol:12345")
    }

    /// Architect 8: the review's count is the number filed, so "x of N filed" reaches N.
    @Test func theReviewCountIsTheNumberFiled() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let importer = NebulaImporter(backup: try backup(), commands: PreviewWorld.commands(container.mainContext), today: Self.today)
        let all = Set(NebulaGroup.allCases)
        let promised = importer.counts().values.reduce(0, +) + importer.inboxLeftovers.count
        _ = try importer.run(all)
        #expect(importer.summary.total == promised)
        // A card named "" with a title files under its title, counted in both.
        #expect(NebulaBackup.trackerKey(Self.card(#"{"name":" ","title":"Steps"}"#)) == "steps")
    }

    /// Design 9: the Inbox leftovers don't depend on the Trackers switch.
    @Test func inboxLeftoversComeWhateverIsOn() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let importer = NebulaImporter(backup: try backup(), commands: PreviewWorld.commands(container.mainContext), today: Self.today)
        _ = try importer.run([.areas])
        #expect(importer.summary.inbox == 1)
    }

    /// Design 10: another .json is "not a Nebula backup", never an empty review.
    @Test func anotherJSONIsNotANebulaBackup() {
        #expect(throws: NebulaBackup.ReadError.notNebula) {
            try NebulaBackup.read(Data(#"{"tasks":[],"areas":[],"projects":[]}"#.utf8))
        }
    }

    /// Architect 10: each card source maps to its tracker setup.
    @Test func everyCardSourceHasItsSetup() {
        func setup(_ kind: String, _ source: String, config: String = "") -> TrackerConfig {
            let json = try! JSONSerialization.data(withJSONObject: ["name": "x", "kindRaw": kind, "sourceRaw": source, "configJSON": config])
            return NebulaImporter.trackerSetup(try! JSONDecoder().decode(NebulaBackup.Card.self, from: json)).config
        }
        #expect(setup("number", "since").number == .since)
        let steps = setup("check", "health", config: #"{"healthMetric":"steps"}"#)
        #expect(steps.check == .health && steps.healthMetric == "steps")
        let scale = setup("check", "scale", config: #"{"scaleLow":"meh","scaleHigh":"great"}"#)
        #expect(scale.check == .scale && scale.scaleLow == "meh" && scale.scaleHigh == "great")
        #expect(setup("words", "").mode == .words)
        #expect(setup("number", "health").from == .health)
    }

    /// Architect 10: a date read in a time zone far from here lands on its own day.
    @Test func datesReadInTheirOwnTimeZone() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Pacific/Auckland")!
        var c = DateComponents(); c.year = 2027; c.month = 1; c.day = 5; c.hour = 0; c.minute = 30
        let t = cal.date(from: c)!.timeIntervalSince1970
        let json = """
        {"version":1,"nebulaBackup":{"version":1,"tasks":[{"id":"T9","title":"ferry","isDone":false,"scheduledAt":\(t),"durationMinutes":0}]}}
        """
        let container = try MiraStoreFactory.makeContainer(.preview)
        let ctx = container.mainContext
        let importer = NebulaImporter(backup: try NebulaBackup.read(Data(json.utf8)), commands: PreviewWorld.commands(ctx),
                                      today: Self.today, calendar: cal)
        _ = try importer.run([.openTasks])
        let ferry = try #require(try ctx.fetch(FetchDescriptor<Entry>()).first { $0.title == "ferry" })
        #expect(ferry.day?.iso == "2027-01-05" && ferry.startMinute == 30)
    }
}
#endif
