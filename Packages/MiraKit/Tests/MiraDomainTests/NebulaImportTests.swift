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
      {"id":"T4","title":"old errand","isDone":true,"completedAt":\(t("2026-11-02")),"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","order":3,"createdAt":0,"excludedDates":[],"completedDates":[]}],
     "events":[
      {"id":"E1","title":"Mum's birthday","type":"important_date","recurrenceRule":"yearly","source":"","notes":"","startDate":\(t("2027-02-03")),"isAllDay":true,"isEditable":true,"excludedDates":[],"createdAt":0},
      {"id":"E2","title":"Dentist","type":"event","recurrenceRule":"","source":"","notes":"","startDate":\(t("2027-01-05", 9)),"endDate":\(t("2027-01-05", 10)),"isAllDay":false,"isEditable":true,"excludedDates":[],"createdAt":0},
      {"id":"E3","title":"Last year's party","type":"event","recurrenceRule":"","source":"","notes":"","startDate":\(t("2025-12-20", 19)),"isAllDay":false,"isEditable":true,"excludedDates":[],"createdAt":0}],
     "habits":[{"id":"H1","title":"Stretch","recurrenceRule":"daily","notes":"","streakCount":2,"completedDates":[\(t("2026-12-15")),\(t("2026-12-16"))],"createdAt":\(t("2026-12-01"))}],
     "routines":[{"id":"R1","title":"Morning","recurrenceRule":"daily","scheduledTime":\(t("2026-12-01", 7, 15)),"createdAt":0}],
     "routineSteps":[{"id":"S1","order":0,"completedDates":[],"createdAt":0,"routine":"R1","habit":"H1"}],
     "lists":[{"id":"L1","title":"Films to see","icon":"","createdAt":0,"updatedAt":0}],
     "listItems":[{"id":"I1","title":"Paterson","linkURL":"","linkTitle":"","noteText":"","isDone":false,"order":0,"createdAt":0,"list":"L1"},
                  {"id":"I2","title":"Perfect Days","linkURL":"","linkTitle":"","noteText":"","isDone":true,"order":1,"createdAt":0,"list":"L1"}],
     "notes":[{"id":"N1","title":"Ideas","icon":"","blocksJSON":"","templateType":"","journalDay":"","lastParsedTextHash":"","bodyRTF":"\(Data("plain words here".utf8).base64EncodedString())","drawingData":"","lastParsedStrokeCount":0,"createdAt":0,"updatedAt":0},
              {"id":"N2","title":"","icon":"","blocksJSON":"","templateType":"journal","journalDay":"2026-12-10","lastParsedTextHash":"","bodyRTF":"","drawingData":"\(Data([1,2,3]).base64EncodedString())","lastParsedStrokeCount":3,"createdAt":0,"updatedAt":0}],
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
        #expect(c[.areas] == 2 && c[.projects] == 1 && c[.openTasks] == 3 && c[.doneTasks] == 1)
        #expect(c[.events] == 2, "last year's one-off party stays behind")
        #expect(c[.habits] == 1 && c[.routines] == 1 && c[.people] == 1)
        #expect(c[.lists] == 2, "one list and one book")
        #expect(c[.trackers] == 3, "two Reading cards are one tracker; Spotify goes to Inbox")
        #expect(c[.notes] == 2 && c[.chats] == 1)
        #expect(b.inboxLeftovers == ["Listening: Blue"])
    }

    @Test func filesEverythingInItsPlace() throws {
        let container = try empty()
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        let q = Queries(ctx)
        let importer = NebulaImporter(backup: try backup(), commands: c, today: Self.today, map: [:])
        let groups = Set(NebulaGroup.allCases.filter(\.onByDefault))
        _ = importer.run(groups)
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
        #expect(!entries.contains { $0.title == "old errand" }, "done tasks stay out by default")
        #expect(!entries.contains { $0.title == "Last year's party" })
        let birthday = try #require(entries.first { $0.title == "Mum's birthday" })
        #expect(birthday.kind == .event && birthday.startMinute == nil && birthday.repeatRule?.every == 12)
        #expect(entries.first { $0.title == "Dentist" }?.durationMinutes == 60)
        let habit = try #require(try ctx.fetch(FetchDescriptor<Habit>()).first { $0.title == "Stretch" })
        #expect(habit.logs?.count == 2 && habit.routine?.title == "Morning")
        #expect(habit.routine?.steps.first?.habitID == habit.id && habit.routine?.timeMinute == 7 * 60 + 15)
        let zoya = try #require(try ctx.fetch(FetchDescriptor<Person>()).first { $0.name == "Zoya" })
        #expect(zoya.birthday == MonthDay(month: 5, day: 9, year: 1994) && zoya.about.contains("Check in every 14 days."))
        #expect(q.masterLists().first { $0.title == "Films to see" }?.lines == ["Paterson", "✓ Perfect Days"])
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
        let first = NebulaImporter(backup: try backup(), commands: c, today: Self.today, map: [:])
        _ = first.run(all)
        let entries = try ctx.fetchCount(FetchDescriptor<Entry>())
        let areas = Queries(ctx).areas().count
        let second = NebulaImporter(backup: try backup(), commands: c, today: Self.today, map: first.map)
        #expect(second.counts().values.allSatisfy { $0 == 0 })
        #expect(second.inboxLeftovers.isEmpty)
        _ = second.run(all)
        #expect(try ctx.fetchCount(FetchDescriptor<Entry>()) == entries && Queries(ctx).areas().count == areas)
        #expect(second.summary.total == 0)
    }

    @Test func oneUndoTakesItAllBack() throws {
        let container = PreviewWorld.makeContainer()
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        func count<T: PersistentModel>(_ t: T.Type) throws -> Int { try ctx.fetchCount(FetchDescriptor<T>()) }
        let before = (try count(Entry.self), try count(Project.self), try count(Area.self), try count(Habit.self), try count(Tracker.self), try count(Page.self))
        let importer = NebulaImporter(backup: try backup(), commands: c, today: Self.today, map: [:])
        let undo = importer.run(Set(NebulaGroup.allCases))
        #expect(try count(Entry.self) > before.0)
        try undo.revert()
        let after = (try count(Entry.self), try count(Project.self), try count(Area.self), try count(Habit.self), try count(Tracker.self), try count(Page.self))
        #expect(after == before)
        // Undone, so importing again brings it all back.
        #expect(NebulaImporter(backup: try backup(), commands: c, today: Self.today, map: importer.map).counts()[.projects] == 1)
    }

    @Test func anAreaSheAlreadyHasIsUsedNotCopied() throws {
        let container = try empty()
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        _ = c.addArea("making things")
        let n = Queries(ctx).areas().count
        let importer = NebulaImporter(backup: try backup(), commands: c, today: Self.today, map: [:])
        _ = importer.run([.areas])
        #expect(Queries(ctx).areas().count == n + 1, "only Home is new")
    }
}
#endif
