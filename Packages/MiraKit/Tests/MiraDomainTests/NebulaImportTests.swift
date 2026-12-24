#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Import from Nebula, on a small made-up backup with the real file's shape.
@MainActor
struct NebulaImportTests {
    static let today = LocalDay(iso: "2026-12-17")!
    static func t(_ iso: String, _ hour: Int = 0, _ minute: Int = 0) -> Double {
        var c = DateComponents(); let d = LocalDay(iso: iso)!
        c.year = d.year; c.month = d.month; c.day = d.day; c.hour = hour; c.minute = minute
        return Calendar.current.date(from: c)!.timeIntervalSince1970
    }

    static let fixture: String = """
    {"version":1,"areas":8,"nebulaBackup":{"version":1,
     "areas":[{"id":"A1","name":"🏡 Home","northStar":"a calm home","colorHex":"#88A","order":0,"visitCount":0,"createdAt":0},
              {"id":"A2","name":"Making things","northStar":"","colorHex":"","order":1,"visitCount":0,"createdAt":0}],
     "goals":[{"id":"G1","title":"Paint the hallway","status":"active","notes":"before spring","targetDate":\(t("2027-03-01")),"order":0,"pinned":true,"createdAt":0,"area":"A1"}],
     "milestones":[{"id":"M1","title":"Pick a colour","notes":"","isDone":true,"order":0,"createdAt":0,"goal":"G1"}],
     "tasks":[
      {"id":"T1","title":"buy brushes","isDone":false,"scheduledAt":\(t("2026-12-18", 10, 30)),"durationMinutes":30,"priority":"","recurrenceRule":"","notes":"","order":0,"createdAt":0,"excludedDates":[],"completedDates":[],"goal":"G1","milestone":"M1"},
      {"id":"T2","title":"water plants","isDone":false,"scheduledAt":\(t("2026-12-15")),"durationMinutes":0,"priority":"","recurrenceRule":"custom:1:week:74","notes":"","order":1,"createdAt":0,"excludedDates":[],"completedDates":[\(t("2026-12-15"))],"area":"A1"},
      {"id":"T3","title":"call the plumber","isDone":false,"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","order":2,"createdAt":0,"excludedDates":[],"completedDates":[]},
      {"id":"T5","title":"tidy the desk","isDone":false,"durationMinutes":0,"priority":"","recurrenceRule":"weekly","notes":"","order":4,"createdAt":0,"excludedDates":[],"completedDates":[]},
      {"id":"T4","title":"old errand","isDone":true,"completedAt":\(t("2026-11-02")),"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","order":3,"createdAt":0,"excludedDates":[],"completedDates":[]}],
     "events":[
      {"id":"E1","title":"Mum's birthday","type":"important_date","recurrenceRule":"yearly","source":"","notes":"","startDate":\(t("2027-02-03")),"isAllDay":true,"isEditable":true,"excludedDates":[],"createdAt":0},
      {"id":"E2","title":"Dentist","type":"event","recurrenceRule":"","source":"","notes":"","startDate":\(t("2027-01-05", 9)),"endDate":\(t("2027-01-05", 10)),"isAllDay":false,"isEditable":true,"excludedDates":[],"createdAt":0},
      {"id":"E3","title":"Last year's party","type":"event","recurrenceRule":"","source":"","notes":"","startDate":\(t("2025-12-20", 19)),"isAllDay":false,"isEditable":true,"excludedDates":[],"createdAt":0}],
     "habits":[{"id":"H1","title":"Stretch","recurrenceRule":"daily","notes":"","streakCount":2,"completedDates":[\(t("2026-12-15")),\(t("2026-12-16"))],"createdAt":\(t("2026-12-01"))},
               {"id":"H2","title":"Long walk","recurrenceRule":"weekly","notes":"","streakCount":0,"completedDates":[],"createdAt":\(t("2026-12-02"))},
               {"id":"H3","title":"Floss","recurrenceRule":"daily","notes":"","streakCount":0,"completedDates":[],"createdAt":\(t("2026-12-02"))}],
     "routines":[{"id":"R1","title":"Morning","recurrenceRule":"daily","scheduledTime":\(t("2026-12-01", 7, 15)),"createdAt":0}],
     "routineSteps":[{"id":"S1","order":0,"completedDates":[],"createdAt":0,"routine":"R1","habit":"H3"}],
     "lists":[{"id":"L1","title":"Films to see","icon":"","createdAt":0,"updatedAt":0},
              {"id":"L2","title":"Books to read","icon":"","createdAt":0,"updatedAt":0},
              {"id":"L3","title":"Grocery list","icon":"","createdAt":0,"updatedAt":0},
              {"id":"L4","title":"cinephile","icon":"","createdAt":0,"updatedAt":0},
              {"id":"L5","title":"Anime watch list","icon":"","createdAt":0,"updatedAt":0},
              {"id":"L6","title":"passport heavy, wallet light","icon":"","createdAt":0,"updatedAt":0}],
     "listItems":[{"id":"I1","title":"Paterson","linkURL":"","linkTitle":"","noteText":"","isDone":false,"order":0,"createdAt":0,"list":"L1"},
                  {"id":"I2","title":"Perfect Days","linkURL":"","linkTitle":"","noteText":"","isDone":true,"order":1,"createdAt":0,"list":"L1"},
                  {"id":"I3","title":"The Overstory","linkURL":"","linkTitle":"","noteText":"from the library","isDone":false,"order":0,"createdAt":0,"list":"L2"},
                  {"id":"I6","title":"🎓 A Made-Up Novel — Some Author","linkURL":"","linkTitle":"","noteText":"","isDone":false,"order":1,"createdAt":0,"list":"L2"},
                  {"id":"I7","title":"🧿🎭 Fake Anime Title","linkURL":"","linkTitle":"","noteText":"","isDone":false,"order":0,"createdAt":0,"list":"L5"},
                  {"id":"I8","title":"Lisbonne","linkURL":"","linkTitle":"","noteText":"","isDone":false,"order":0,"createdAt":0,"list":"L6"},
                  {"id":"I4","title":"oat milk","linkURL":"","linkTitle":"","noteText":"","isDone":false,"order":0,"createdAt":0,"list":"L3"},
                  {"id":"I5","title":"lemons","linkURL":"","linkTitle":"","noteText":"","isDone":true,"order":1,"createdAt":0,"list":"L3"}],
     "notes":[{"id":"N1","title":"Ideas","icon":"","blocksJSON":"","templateType":"","journalDay":"","lastParsedTextHash":"","bodyRTF":"\(Data("plain words here".utf8).base64EncodedString())","drawingData":"","lastParsedStrokeCount":0,"createdAt":0,"updatedAt":0},
              {"id":"N2","title":"","icon":"","blocksJSON":"{\\"isPage\\":true,\\"recognizedText\\":\\"buy twine\\\\nsow peas\\",\\"textBoxes\\":[{\\"text\\":\\"window box\\"}]}","templateType":"journal","journalDay":"2026-12-10","lastParsedTextHash":"","bodyRTF":"","drawingData":"\(Data([1,2,3]).base64EncodedString())","lastParsedStrokeCount":3,"createdAt":0,"updatedAt":0},
              {"id":"N3","title":"Garden notes","icon":"","blocksJSON":"{\\"isPage\\":true,\\"recognizedText\\":\\"\\",\\"textBoxes\\":[{\\"text\\":\\"seed list for spring\\"},{\\"text\\":\\"compost in march\\"}]}","templateType":"","journalDay":"","lastParsedTextHash":"","bodyRTF":"","drawingData":"","lastParsedStrokeCount":0,"createdAt":0,"updatedAt":0},
              {"id":"N4","title":"Empty blocks","icon":"","blocksJSON":[],"templateType":"","journalDay":"","lastParsedTextHash":"","bodyRTF":"\(Data("still here".utf8).base64EncodedString())","drawingData":"","lastParsedStrokeCount":0,"createdAt":0,"updatedAt":0}],
     "references":[],
     "people":[{"id":"P1","name":"Zoya","relationship":"friend","notes":"supper club","birthday":\(t("1994-05-09")),"checkInCadenceDays":14,"createdAt":0}],
     "memories":[],
     "conversations":[{"id":"C1","title":"Planning","isMain":true,"isArchived":false,"createdAt":0}],
     "messages":[{"id":"X1","role":"user","content":"hi","messageType":"text","createdAt":1,"conversation":"C1"}],
     "cards":[
      {"id":"K1","presetKey":"","name":"Reading","kindRaw":"thing","sourceRaw":"books","configJSON":"","icon":"","colorHex":"","order":0,"createdAt":0,"updatedAt":0,"title":"Middlemarch","subtitle":"George Eliot","note":"","linkURL":"","imageURL":""},
      {"id":"K2","presetKey":"","name":"Reading","kindRaw":"thing","sourceRaw":"books","configJSON":"","icon":"","colorHex":"","order":1,"createdAt":0,"updatedAt":0,"title":"","subtitle":"","note":"","linkURL":"","imageURL":""},
      {"id":"K3","presetKey":"","name":"Mood","kindRaw":"check","sourceRaw":"faces","configJSON":"","icon":"","colorHex":"","order":2,"createdAt":0,"updatedAt":0,"title":"","subtitle":"","note":"","linkURL":"","imageURL":""},
      {"id":"K4","presetKey":"","name":"New Year's Day","kindRaw":"number","sourceRaw":"until","configJSON":"","icon":"","colorHex":"","order":3,"createdAt":0,"updatedAt":0,"title":"","subtitle":"","note":"","linkURL":"","imageURL":"","dateValue":\(t("2027-01-01"))},
      {"id":"K5","presetKey":"","name":"Listening","kindRaw":"thing","sourceRaw":"spotify","configJSON":"","icon":"","colorHex":"","order":4,"createdAt":0,"updatedAt":0,"title":"Blue","subtitle":"Joni Mitchell","note":"","linkURL":"","imageURL":""}],
     "cardEntries":[{"id":"Y1","typeRaw":"log","date":\(t("2026-12-16")),"number":4,"text":"","title":"","subtitle":"","note":"calm","createdAt":0,"card":"K3"},
                    {"id":"Y2","typeRaw":"log","date":\(t("2026-12-14")),"number":30,"text":"","title":"","subtitle":"","note":"","createdAt":0,"card":"K2"}],
     "books":[{"id":"B1","title":"The Waves","author":"Virginia Woolf","kindRaw":"read","sourceRaw":"paper","statusRaw":"reading","planJSON":"","pageRuleJSON":"","startPage":0,"firstPageIndex":0,"startDayKey":"","pageCount":228,"fileHash":"","fileName":"","fileSize":0,"coverURL":"","cardID":"","habitID":"","order":0,"createdAt":0,"updatedAt":0}]
    }}
    """

    /// An empty store: the sample world already has a Zoya and a Reading tracker.
    func empty() throws -> ModelContainer { try MiraStoreFactory.makeContainer(.preview) }

    func backup() throws -> NebulaBackup { try NebulaBackup.read(Data(Self.fixture.utf8)) }

    @Test func countsPerGroup() throws {
        let b = try backup()
        let c = b.counts(today: Self.today)
        #expect(c[.areas] == 2 && c[.projects] == 1 && c[.openTasks] == 4 && c[.doneTasks] == 1)
        #expect(c[.events] == 2, "last year's one-off party stays behind")
        #expect(c[.pastEvents] == 1, "it has its own switch")
        #expect(c[.habits] == 2 && c[.routines] == 1 && c[.people] == 1)
        #expect(c[.lists] == 2, "the grocery list and the places list stay lists")
        #expect(c[.collections] == 5, "films, books, cinephile and anime lists, and one book")
        #expect(c[.trackers] == 3, "two Reading cards are one tracker; Spotify goes to Inbox")
        #expect(c[.notes] == 4 && c[.chats] == 1)
        #expect(b.inboxLeftovers == ["Listening: Blue"])
    }

    @Test func filesEverythingInItsPlace() throws {
        let container = try empty()
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        let q = Queries(ctx)
        let importer = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        let groups = Set(NebulaGroup.allCases.filter(\.onByDefault))
        _ = try importer.run(groups)
        let entries = try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.deletedAt == nil }
        // Every task, note and event is filed except the one Spotify card.
        #expect(entries.filter { $0.state == .inbox }.count == 1)
        let brushes = try #require(entries.first { $0.title == "buy brushes" })
        #expect(brushes.project?.title == "Paint the hallway" && brushes.milestone?.title == "Pick a colour")
        #expect(brushes.project?.area?.name == "🏡 Home")
        #expect(brushes.day?.iso == "2026-12-18" && brushes.startMinute == 10 * 60 + 30 && brushes.state == .filed)
        #expect(brushes.project?.deadline?.iso == "2027-03-01")
        let plants = try #require(entries.first { $0.title == "water plants" })
        #expect(plants.repeatRule == .weekly([.tuesday, .thursday, .sunday]) && plants.startMinute == nil)
        #expect(plants.occurrences?.first?.status == .done)
        let plumber = try #require(entries.first { $0.title == "call the plumber" })
        #expect(plumber.isAnytime && plumber.state == .filed)
        // Done tasks come in by default, already done (build 14, 5.19).
        let errand = try #require(entries.first { $0.title == "old errand" }, "done tasks come in by default")
        #expect(errand.isDone && errand.state == .filed)
        #expect(!entries.contains { $0.title == "Last year's party" })
        let birthday = try #require(entries.first { $0.title == "Mum's birthday" })
        #expect(birthday.kind == .event && birthday.startMinute == nil && birthday.repeatRule?.every == 12)
        #expect(entries.first { $0.title == "Dentist" }?.durationMinutes == 60)
        let habit = try #require(try ctx.fetch(FetchDescriptor<Habit>()).first { $0.title == "Stretch" })
        #expect(habit.logs?.count == 2 && habit.routine == nil)
        // A Nebula habit used as a routine step is that step, with no habit of its own ("Steps only").
        let morning = try #require(q.routines().first { $0.title == "Morning" })
        #expect(morning.steps.map(\.title) == ["Floss"] && morning.steps.first?.habitID == nil && morning.timeMinute == 7 * 60 + 15)
        #expect(try ctx.fetch(FetchDescriptor<Habit>()).allSatisfy { $0.title != "Floss" })
        let zoya = try #require(try ctx.fetch(FetchDescriptor<Person>()).first { $0.name == "Zoya" })
        #expect(zoya.birthday == MonthDay(month: 5, day: 9, year: 1994) && zoya.about.contains("Check in every 14 days."))
        #expect(q.masterLists().first { $0.title == "Grocery list" }?.lines == ["oat milk", "✓ lemons"])
        #expect(!q.masterLists().contains { $0.title == "Films to see" }, "a list of films is a collection")
        let reading = q.trackers().filter { $0.name == "Reading" }
        #expect(reading.count == 1 && reading.first?.logs?.count == 1 && reading.first?.config.copy?.title == "Middlemarch")
        #expect(q.trackers().first { $0.name == "Mood" }?.config.check == .faces)
        #expect(q.trackers().first { $0.name == "New Year's Day" }?.targetDayISO == "2027-01-01")
        #expect(try ctx.fetch(FetchDescriptor<CollectionItem>()).contains { $0.title == "The Waves" && $0.total == 228 })
        #expect(entries.contains { $0.kind == .note && $0.title == "Ideas" && $0.body == "plain words here" })
        #expect(try ctx.fetch(FetchDescriptor<Page>()).contains { $0.dayISO == "2026-12-10" && $0.drawing == Data([1, 2, 3]) })
        #expect(entries.first { $0.state == .inbox }?.title == "Listening: Blue")
        #expect(importer.summary.inbox == 1 && importer.summary.filed[.trackers] == 3)
    }

    @Test func sameBackupTwiceMakesNoDoubles() throws {
        let container = PreviewWorld.makeContainer()
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        let all = Set(NebulaGroup.allCases)
        let first = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        _ = try first.run(all)
        let entries = try ctx.fetchCount(FetchDescriptor<Entry>())
        let areas = Queries(ctx).areas().count
        // A fresh importer knows nothing but what's in the store: the ids on the records.
        let second = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        #expect(second.counts().values.allSatisfy { $0 == 0 })
        #expect(second.inboxLeftovers.isEmpty)
        _ = try second.run(all)
        #expect(try ctx.fetchCount(FetchDescriptor<Entry>()) == entries && Queries(ctx).areas().count == areas)
        #expect(second.summary.total == 0)
    }

    /// Nebula architect 10: one Undo takes back every kind of record the import made, on a store
    /// that already has a same-named list and tracker, and puts the merged list's lines back.
    @Test func oneUndoTakesItAllBack() throws {
        let container = PreviewWorld.makeContainer()
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        let (groceries, _) = try c.addList("Grocery list")
        _ = try c.addLine("bread", to: groceries)
        func count<T: PersistentModel>(_ t: T.Type) -> Int { (try? ctx.fetchCount(FetchDescriptor<T>())) ?? -1 }
        func counts() -> [Int] { MiraSchemaCurrent.models.map { count($0) } }
        let before = counts()
        let importer = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        let undo = try importer.run(Set(NebulaGroup.allCases))
        #expect(counts() != before)
        #expect(groceries.lines == ["bread", "oat milk", "✓ lemons"])
        try undo.revert()
        #expect(counts() == before, "every model type is back to what it was")
        #expect(groceries.lines == ["bread"] && groceries.nebulaID == nil)
        // Undone, so importing again brings it all back.
        #expect(NebulaImporter(backup: try backup(), commands: c, today: Self.today).counts()[.projects] == 1)
    }

    @Test func anAreaSheAlreadyHasIsUsedNotCopied() throws {
        let container = try empty()
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        _ = c.addArea("making things")
        let n = Queries(ctx).areas().count
        let importer = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        _ = try importer.run([.areas])
        #expect(Queries(ctx).areas().count == n + 1, "only Home is new")
    }

    // MARK: Fixes from the check against a real backup (Dec 19)

    func imported(_ groups: Set<NebulaGroup> = Set(NebulaGroup.allCases.filter(\.onByDefault))) throws -> (ModelContext, NebulaImporter, ModelContainer) {
        let container = try empty()
        let ctx = container.mainContext
        let importer = NebulaImporter(backup: try backup(), commands: PreviewWorld.commands(ctx), today: Self.today)
        _ = try importer.run(groups)
        return (ctx, importer, container)
    }

    @Test func blocksJSONTextIsRead() throws {
        let b = try backup()
        let n3 = try #require(b.notes?.first { $0.id == "N3" })
        #expect(n3.blocksJSON?.boxText == "seed list for spring\ncompost in march")
        #expect(b.notes?.first { $0.id == "N4" }?.blocksJSON == NebulaBlocks(), "an empty [] is no text, not a failed note")
        // The object itself, not a string, reads the same.
        let obj = try JSONDecoder().decode(NebulaBlocks.self, from: Data(#"{"isPage":true,"recognizedText":"hi","textBoxes":[]}"#.utf8))
        #expect(obj.inkLines == ["hi"])

        let (ctx, _, c) = try imported()
        _ = c
        let entries = try ctx.fetch(FetchDescriptor<Entry>())
        #expect(entries.contains { $0.title == "Garden notes" && $0.body == "seed list for spring\ncompost in march" },
                "an empty RTF body takes the text boxes")
        #expect(entries.contains { $0.title == "Empty blocks" && $0.body == "still here" })
        let page = try #require(try ctx.fetch(FetchDescriptor<Page>()).first { $0.dayISO == "2026-12-10" })
        #expect(page.typedText == "window box")
        #expect((page.lines ?? []).sorted { $0.order < $1.order }.map(\.text) == ["buy twine", "sow peas"])
    }

    @Test func aPlainWeeklyHabitIsOnceAWeek() throws {
        let (ctx, _, c) = try imported()
        _ = c
        let walk = try #require(try ctx.fetch(FetchDescriptor<Habit>()).first { $0.title == "Long walk" })
        #expect(walk.rhythm == .timesPerWeek(1))
        #expect(try ctx.fetch(FetchDescriptor<Habit>()).first { $0.title == "Stretch" }?.rhythm == .daily)
    }

    @Test func anUndatedRepeatingTaskStartsToday() throws {
        let (ctx, _, c) = try imported()
        _ = c
        let desk = try #require(try ctx.fetch(FetchDescriptor<Entry>()).first { $0.title == "tidy the desk" })
        #expect(desk.repeatRule != nil && desk.repeatRule?.repeats == true, "it keeps its repeat")
        #expect(desk.day?.iso == Self.today.iso && !desk.isAnytime)
    }

    @Test func listsOfThingsBecomeCollectionsAndGroceriesStayAList() throws {
        let (ctx, importer, c) = try imported()
        _ = c
        let cols = try ctx.fetch(FetchDescriptor<LibraryCollection>()).filter { $0.deletedAt == nil }
        let films = try #require(cols.first { $0.title == "Films to see" })
        #expect(films.source == .tmdb && films.itemType == .film)
        let filmItems = (films.items ?? []).sorted { $0.title < $1.title }
        #expect(filmItems.map(\.title) == ["Paterson", "Perfect Days"])
        // Done items carry the collection's finish tag, never the old status field (library-architect 1).
        #expect(films.finishTag != nil && filmItems.last?.tags == [films.finishTag!] && filmItems.last?.isDone == true)
        #expect(filmItems.allSatisfy { $0.status.isEmpty })
        #expect(filmItems.first?.tags.isEmpty == true, "one still to see has no tag")
        let books = try #require(cols.first { $0.title == "Books to read" })
        #expect(books.source == .openLibrary)
        #expect(Set((books.items ?? []).map(\.title)) == ["The Overstory", "🎓 A Made-Up Novel"], "the emoji stays on the title")
        #expect(books.items?.first { $0.title.hasPrefix("🎓") }?.creator == "Some Author")
        #expect((books.items ?? []).first { $0.title == "The Overstory" }?.creator == nil)
        // By title: a relationship's order isn't kept, so `.first` was whichever came back first.
        #expect((books.items ?? []).first { $0.title == "The Overstory" }?.note == "from the library")
        #expect(Queries(ctx).masterLists().contains { $0.title == "Grocery list" })
        #expect(!cols.contains { $0.title == "Grocery list" })
        #expect(importer.summary.filed[.collections] == 5 && importer.summary.filed[.lists] == 2)
        // An empty list named only "cinephile" is a film collection; the anime watch list is anime.
        #expect(cols.first { $0.title == "cinephile" }?.itemType == .film)
        let anime = try #require(cols.first { $0.title == "Anime watch list" })
        #expect(anime.source == .aniList && anime.items?.first?.title == "🧿🎭 Fake Anime Title" && anime.items?.first?.creator == nil)
        // Mira has no kind of collection for places, so a list of places stays a list.
        #expect(Queries(ctx).masterLists().contains { $0.title == "passport heavy, wallet light" })
        #expect(SourceMatcher.thingsMatch("Board games") == SourceMatch(.photoList, .other), "things with no catalogue: a photo list")
        for name in ["cinephile", "Movies", "Films", "Film club", "Watchlist", "Watch list", "my watch list"] {
            #expect(SourceMatcher.thingsMatch(name) == SourceMatch(.tmdb, .film), "\(name)")
        }
        #expect(SourceMatcher.thingsMatch("Anime watch list")?.type == .anime && SourceMatcher.thingsMatch("TV watchlist")?.type == .show)
        #expect(SourceMatcher.match("Watchlist")?.type == .film, "the app's own collection matcher agrees")
        #expect(ThingTitle.lookup("🧿🎭 Fake Anime Title") == "Fake Anime Title")
        #expect(ThingTitle.split("🎓 A Made-Up Novel — Some Author", type: .book) == ("🎓 A Made-Up Novel", "Some Author"))
        #expect(ThingTitle.split("A Title - Someone", type: .book).creator == "Someone")
        #expect(ThingTitle.split("A Title – Someone", type: .book).creator == "Someone")
        #expect(ThingTitle.split("Show - Season 2", type: .show).creator == nil, "shows have no creator to split off")
        #expect(ThingTitle.lookup("1984") == "1984" && ThingTitle.lookup("#1 Fan") == "#1 Fan")
        #expect(SourceMatcher.thingsMatch("Packing list") == nil && SourceMatcher.thingsMatch("Anime to watch")?.source == .aniList)
    }

    @Test func pastEventsComeOnlyWhenSwitchedOn() throws {
        #expect(!NebulaGroup.pastEvents.onByDefault)
        let (ctx, _, c) = try imported()
        _ = c
        #expect(!(try ctx.fetch(FetchDescriptor<Entry>())).contains { $0.title == "Last year's party" })
        let (ctx2, importer2, c2) = try imported(Set(NebulaGroup.allCases.filter(\.onByDefault)).union([.pastEvents]))
        _ = c2
        let party = try #require(try ctx2.fetch(FetchDescriptor<Entry>()).first { $0.title == "Last year's party" })
        #expect(party.kind == .event && party.day?.iso == "2025-12-20" && party.startMinute == 19 * 60)
        #expect(importer2.summary.filed[.pastEvents] == 1 && importer2.summary.filed[.events] == 2)
    }
}
#endif
