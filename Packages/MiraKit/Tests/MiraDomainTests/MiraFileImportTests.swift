#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
@testable import MiraPreviewData

/// Mira's own file: a backup comes back exactly, a hand-written file lands where the spec says
/// and importing only ever adds.
@MainActor
@Suite(.serialized)
struct MiraFileImportTests {
    static let today = PreviewWorld.today
    static let now = Date(timeIntervalSinceReferenceDate: 820_000_000)

    /// Containers stay alive while their contexts are used.
    static var kept: [ModelContainer] = []
    static func keep(_ c: ModelContainer) -> ModelContext { kept.append(c); return c.mainContext }
    static func empty() throws -> ModelContext { keep(try MiraStoreFactory.makeContainer(.preview)) }
    static func demo() -> ModelContext { keep(PreviewWorld.makeContainer()) }

    static func importing(_ data: Data, into context: ModelContext) throws -> (MiraFileImporter, Undo) {
        let importer = MiraFileImporter(try MiraFile.read(data), commands: PreviewWorld.commands(context), today: today)
        let undo = try importer.run()
        return (importer, undo)
    }

    static func count<T: PersistentModel>(_ t: T.Type, _ context: ModelContext) -> Int { (try? context.fetchCount(FetchDescriptor<T>())) ?? -1 }

    static func counts(_ context: ModelContext) -> [String: Int] {
        var out: [String: Int] = [:]
        func n<T: PersistentModel>(_ t: T.Type) { out[String(describing: t)] = count(t, context) }
        n(Entry.self); n(Occurrence.self); n(Area.self); n(Project.self); n(Milestone.self); n(Habit.self); n(HabitLog.self)
        n(Routine.self); n(Tracker.self); n(TrackerLog.self); n(Person.self); n(LibraryCollection.self); n(CollectionItem.self)
        n(MasterList.self); n(DayRecord.self); n(CalendarLink.self); n(Page.self); n(CaptureLine.self); n(FilingRule.self); n(MiraAction.self)
        return out
    }

    /// The demo world plus the things it lacks: trackers with logs, ink, a repeat with its days
    /// archived things, Mira's memory, and something in Trash that stays behind.
    static func fillTheRest(_ context: ModelContext) throws {
        let commands = PreviewWorld.commands(context)
        var c = TrackerConfig(mode: .number); c.number = .goal
        let tracker = try commands.makeTracker(name: "Steps", config: c, unit: "steps", goal: 8000, kind: .custom)
        for (i, v) in [5000.0, 9000.25, .infinity].enumerated() {
            let log = TrackerLog(day: today.adding(days: -i), value: v, label: i == 1 ? "walk" : nil, tracker: tracker)
            log.note = i == 0 ? "hilly" : nil
            context.insert(log)
        }
        let page = commands.makePage(on: today.adding(days: -2), paper: "grid")
        page.drawing = Data((0..<4096).map { UInt8($0 % 251) })
        page.typedText = "call the vet\nbuy flour"
        let line = CaptureLine(text: "call the vet", order: 0, confidence: 0.82, page: page)
        line.bounds = LineBounds(x: 10, y: 20, width: 300.5, height: 40)
        context.insert(line)
        var walk = EntryDraft(kind: .task, title: "Walk the dog", day: today.adding(days: -7), startMinute: 7 * 60)
        walk.repeatRule = .weekly([today.weekday])
        let dog = try commands.makeEntry(walk)
        line.entry = dog
        for (i, d) in [-7, 0].enumerated() {
            let o = Occurrence(day: today.adding(days: d), entry: dog)
            context.insert(o)
            if i == 0 { o.status = .done; o.doneAt = now } else { o.isSkipped = true; o.titleOverride = "Walk the dog, short" }
        }
        let area = try #require(commands.makeArea("Old hobbies"))
        area.archivedAt = now
        let habit = try commands.makeHabit(title: "Old habit", rhythm: .timesPerWeek(3), unit: nil, startedOn: today.adding(days: -30))
        habit.archivedAt = now
        context.insert(HabitLog(day: today.adding(days: -3), value: 2, habit: habit))
        let day = DayRecord(day: today)
        day.intention = "slow morning"; day.closeNote = "good"; day.hiddenCards = ["weather"]
        context.insert(day)
        context.insert(CalendarLink(ekIdentifier: "cal-1", title: "Work", account: "iCloud", isShown: true))
        let rule = FilingRule(words: "dentist", example: "dentist friday"); rule.uses = 3; rule.projectID = nil
        context.insert(rule)
        let act = MiraAction(.filed, what: "Filed dentist", why: "you usually do", targetID: dog.id)
        act.tagsBefore = ["want"]
        context.insert(act)
        let gone = try commands.makeEntry(EntryDraft(kind: .task, title: "In the bin", day: today))
        gone.deletedAt = now
        try context.save()
    }

    /// Export, Delete everything, import, export again: the same file, ids and all.
    func roundTrip(_ context: ModelContext) throws {
        try Self.fillTheRest(context)
        let first = try MiraFile(everythingIn: context, at: Self.now)
        let data = try first.data()
        let before = Self.counts(context)
        // Every page's ink, by page: fetch order isn't fixed, so "the first page" can be another one.
        let ink = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Page>()).compactMap { p in p.drawing.map { (p.id, $0) } })
        #expect(!ink.isEmpty)

        PreviewWorld.commands(context).deleteEverything()
        #expect(Self.counts(context).values.allSatisfy { $0 == 0 })

        let (importer, _) = try Self.importing(data, into: context)
        #expect(importer.unreadable.isEmpty, "\(importer.unreadable.map(\.words))")
        #expect(importer.unknown.isEmpty)
        let second = try MiraFile(everythingIn: context, at: Self.now)
        for (name, a, b) in Self.sections(first, second) where a != b { Issue.record("\(name) differs after the round trip") }
        // The same bytes, ids included. (Not `==`: a logged value can be NaN, which never equals itself.)
        #expect(try second.data() == data)

        // By query, too: everything but Trash is back.
        var after = Self.counts(context)
        var expected = before
        expected["Entry"]! -= 1   // the one in Trash
        after = after.filter { $0.value != expected[$0.key] }
        #expect(after.isEmpty, "\(after) vs \(expected)")
        let q = Queries(context)
        let dog = try #require(try context.fetch(FetchDescriptor<Entry>()).first { $0.title == "Walk the dog" })
        #expect(dog.repeatRule == .weekly([Self.today.weekday]) && dog.occurrences?.count == 2)
        #expect(dog.sourceLine?.text == "call the vet")
        let steps = try #require(q.trackers().first { $0.name == "Steps" })
        #expect(steps.logs?.map(\.value).sorted() == [5000, 9000.25, .infinity])
        #expect(Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Page>()).compactMap { p in p.drawing.map { (p.id, $0) } }) == ink)
        #expect(try context.fetch(FetchDescriptor<Area>()).contains { $0.name == "Old hobbies" && $0.archivedAt != nil })
        #expect(!(try context.fetch(FetchDescriptor<Entry>()).contains { $0.title == "In the bin" }))
    }

    static func sections(_ a: MiraFile, _ b: MiraFile) -> [(String, AnyHashable, AnyHashable)] {
        let coder = JSONEncoder()
        coder.outputFormatting = .sortedKeys
        coder.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")
        func h<T: Encodable>(_ x: T) -> AnyHashable { (try? coder.encode(x)) ?? Data() }
        return [("areas", h(a.areas), h(b.areas)), ("projects", h(a.projects), h(b.projects)), ("tasks", h(a.tasks), h(b.tasks)),
                ("events", h(a.events), h(b.events)), ("notes", h(a.notes), h(b.notes)), ("habits", h(a.habits), h(b.habits)),
                ("routines", h(a.routines), h(b.routines)), ("people", h(a.people), h(b.people)), ("lists", h(a.lists), h(b.lists)),
                ("collections", h(a.collections), h(b.collections)), ("trackers", h(a.trackers), h(b.trackers)),
                ("inbox", h(a.inbox), h(b.inbox)), ("pages", h(a.pages), h(b.pages)), ("days", h(a.days), h(b.days)),
                ("calendars", h(a.calendars), h(b.calendars)), ("learned", h(a.learned), h(b.learned)), ("miraDid", h(a.miraDid), h(b.miraDid))]
    }

    @Test func theDemoWorldComesBackExactly() throws {
        let container = PreviewWorld.makeContainer()
        try roundTrip(container.mainContext)
    }

    @Test func theBigWorldComesBackExactly() throws {
        let container = PreviewWorld.makeContainer()
        PreviewWorld.fillTheWorld(container.mainContext)
        try roundTrip(container.mainContext)
    }

    /// Her real backup, when she points MIRA_ROUNDTRIP_BACKUP at it. Prints counts only.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MIRA_ROUNDTRIP_BACKUP"] != nil))
    func herOwnBackupComesBackExactly() throws {
        let path = try #require(ProcessInfo.processInfo.environment["MIRA_ROUNDTRIP_BACKUP"])
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        // A Nebula backup: her planner as Mira files it, then backed up, deleted and restored.
        if (try? NebulaBackup.read(data)) != nil {
            let container = PreviewWorld.makeContainer()
            PreviewWorld.importBackup(path, into: container.mainContext)
            print("Her planner from Nebula:", Self.counts(container.mainContext).sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
            try roundTrip(container.mainContext)
            return
        }
        let context = try Self.empty()
        let (importer, _) = try Self.importing(data, into: context)
        let file = importer.file
        let again = try MiraFile(everythingIn: context, at: file.exported?.date ?? Self.now)
        print("Round trip counts:", Self.counts(context).sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
        print("Unreadable \(importer.unreadable.count), unknown keys \(importer.unknown.count)")
        for (name, a, b) in Self.sections(file, again) where a != b { Issue.record("\(name) differs after the round trip") }
        #expect(importer.unreadable.isEmpty)
    }

    // MARK: The spec example

    @Test func theSpecExampleLandsWhereTheTableSays() throws {
        let context = try Self.empty()
        let (importer, _) = try Self.importing(MiraFileTestsSpec.example(), into: context)
        #expect(importer.changed.isEmpty, "\(importer.changed.map(\.words))")
        let q = Queries(context)
        let entries = try context.fetch(FetchDescriptor<Entry>())
        func e(_ t: String) throws -> Entry { try #require(entries.first { $0.title == t }) }

        let areas = try context.fetch(FetchDescriptor<Area>())
        #expect(Set(areas.map(\.name)) == ["🏃 Health", "💼 Career"])
        let health = try #require(areas.first { $0.name == "🏃 Health" })
        let vision = try e("🏃 Health vision")
        #expect(vision.kind == .note && vision.body == "Strong, rested, and running for fun" && vision.area === health)

        let run = try #require(q.projects().first { $0.title == "Run a half marathon" })
        #expect(run.area === health && run.deadline == LocalDay(iso: "2027-06-30") && run.deadlineKind == .hard && run.isFocus)
        #expect(run.doneMeans == "I cross the finish line of the June race" && run.links == ["https://example.com/training-plan"])
        #expect(run.orderedMilestones.map(\.title) == ["Run a 10k", "Run 18k"])
        #expect(try #require(try context.fetch(FetchDescriptor<Project>()).first { $0.title == "Update my portfolio" }).status == .someday)

        let shoes = try e("Buy running shoes")
        #expect(shoes.project === run && shoes.milestone?.title == "Run a 10k" && shoes.day == LocalDay(iso: "2027-01-04"))
        let long = try e("Long run")
        #expect(long.repeatRule == .weekly([.saturday]) && long.startMinute == 8 * 60 && long.durationMinutes == 90)
        let cv = try e("Rewrite my CV")
        #expect(cv.day == nil && cv.isAnytime && cv.area?.name == "💼 Career" && cv.state == .filed)
        let sam = try #require(try context.fetch(FetchDescriptor<Person>()).first)
        #expect(sam.name == "Sam" && sam.birthday == MonthDay(month: 3, day: 14))
        #expect(sam.about.contains("friend") && sam.about.contains("Check in every 14 days."))
        #expect(try e("Call Sam about the trip").livePeople.map(\.name) == ["Sam"])
        let dinner = try e("Dinner with Sam")
        #expect(dinner.kind == .event && dinner.startMinute == 19 * 60 && dinner.durationMinutes == 120 && dinner.livePeople.count == 1)
        let race = try e("Race day")
        #expect(race.kind == .event && race.startMinute == nil && race.area === health)

        let habits = q.habits()
        #expect(Set(habits.map(\.title)) == ["Stretch", "Strength training", "Drink water"])
        #expect(habits.first { $0.title == "Stretch" }?.startedOn == LocalDay(iso: "2027-01-01"))
        #expect(habits.first { $0.title == "Strength training" }?.rhythm == .onDays([.tuesday, .thursday]))
        #expect(habits.first { $0.title == "Drink water" }?.unit == "glasses")
        let morning = try #require(try context.fetch(FetchDescriptor<Routine>()).first)
        #expect(morning.timeMinute == 7 * 60 && morning.steps.map(\.title) == ["Stretch", "Drink water"])
        #expect(morning.steps.allSatisfy { $0.habitID != nil })
        #expect(Set((morning.habits ?? []).map(\.title)) == ["Stretch", "Drink water"])

        #expect(try context.fetch(FetchDescriptor<MasterList>()).first.map { [$0.lines, $0.ticks.map(String.init)] } == [["Charger", "Passport", "Running shoes"], ["false", "false", "true"]])
        let books = try #require(try context.fetch(FetchDescriptor<LibraryCollection>()).first)
        #expect(books.title == "Books for 2027" && books.itemType == .book && books.tags == ["want", "reading"])
        #expect(books.items?.map(\.title) == ["Atomic Habits"] && books.items?.first?.creator == "James Clear" && books.items?.first?.tags == ["want"])

        let trackers = q.trackers()
        let weight = try #require(trackers.first { $0.name == "Weight" })
        #expect(weight.unit == "lbs" && weight.goal == 150 && weight.mode == .number && weight.placement == .today)
        let countdown = try #require(trackers.first { $0.name == "Race countdown" })
        #expect(countdown.config.dayISO == "2027-06-30")

        #expect(Set(q.inbox().map(\.title)).isSuperset(of: ["look into a running club", "plan a spring trip"]))
    }

    // MARK: Twice, and Undo

    @Test func importingTwiceAddsNothing() throws {
        for data in [try MiraFileTestsSpec.example(), try MiraFile(everythingIn: Self.demo(), at: Self.now).data()] {
            let context = try Self.empty()
            _ = try Self.importing(data, into: context)
            let once = Self.counts(context)
            let exported = try MiraFile(everythingIn: context, at: Self.now)
            let again = MiraFileImporter(try MiraFile.read(data), commands: PreviewWorld.commands(context), today: Self.today)
            #expect(again.counts().values.allSatisfy { $0 == 0 })
            #expect(again.everythingAlreadyIn)
            _ = try again.run()
            #expect(Self.counts(context) == once)
            #expect(try MiraFile(everythingIn: context, at: Self.now) == exported, "nothing she had was changed")
        }
    }

    @Test func aBackupIntoTheSameWorldMatchesByIdAndNameAndAddsNothing() throws {
        let context = Self.demo()
        let before = Self.counts(context)
        let data = try MiraFile(everythingIn: context, at: Self.now).data()
        let importer = MiraFileImporter(try MiraFile.read(data), commands: PreviewWorld.commands(context), today: Self.today)
        #expect(importer.everythingAlreadyIn)
        _ = try importer.run()
        #expect(Self.counts(context) == before)
    }

    @Test func undoLeavesTheStoreAsItWas() throws {
        let context = Self.demo()
        let before = try MiraFile(everythingIn: context, at: Self.now)
        let counts = Self.counts(context)
        // A hand file that both adds and touches what she has (milestones, lines, Trash).
        let project = try #require(Queries(context).projects().first)
        let list = try #require(try context.fetch(FetchDescriptor<MasterList>()).first)
        let json = """
        {"mira": 1, "areas": [{"name": "Garden", "vision": "grow tomatoes"}],
         "projects": [{"title": "\(project.title)", "milestones": [{"title": "A brand new step"}]}],
         "lists": [{"title": "\(list.title)", "items": ["one more line"]}],
         "tasks": [{"title": "Plant seeds", "area": "Garden", "date": "2027-03-01"}],
         "people": [{"name": "Rin", "checkInEvery": 7}]}
        """
        let (importer, undo) = try Self.importing(Data(json.utf8), into: context)
        #expect(importer.summary.total > 0)
        #expect(Self.counts(context) != counts)
        try undo.revert()
        #expect(Self.counts(context) == counts)
        #expect(try MiraFile(everythingIn: context, at: Self.now) == before)
    }

    @Test func aLinkThatMatchesNothingIsShownAndTheThingStillComes() throws {
        let context = try Self.empty()
        let json = #"{"mira": 1, "tasks": [{"title": "Pack", "project": "Nowhere trip", "people": ["Ghost"]}]}"#
        let (importer, _) = try Self.importing(Data(json.utf8), into: context)
        let notes = importer.changed.map(\.words)
        #expect(notes.contains { $0.contains("Nowhere trip") } && notes.contains { $0.contains("Ghost") })
        #expect(try context.fetch(FetchDescriptor<Entry>()).map(\.title) == ["Pack"])
    }

    @Test func badThingsAreListedAndTheRestComesIn() throws {
        let context = try Self.empty()
        let json = #"{"mira": 1, "shoeSize": 9, "tasks": [{"title": "Good", "colour": "red"}, {"title": "Bad", "date": "someday"}, {"title": "Bad repeat", "repeat": "every blue moon"}], "events": [{"title": "No day"}]}"#
        let (importer, _) = try Self.importing(Data(json.utf8), into: context)
        #expect(try context.fetch(FetchDescriptor<Entry>()).map(\.title) == ["Good"])
        #expect(importer.unreadable.count == 3)
        #expect(importer.unknown.count == 2)
    }

    @Test func visionAndCheckInDontDoubleUp() throws {
        let context = try Self.empty()
        let json = #"{"mira": 1, "areas": [{"name": "Home", "vision": "calm"}], "people": [{"name": "Rin", "checkInEvery": 7}]}"#
        _ = try Self.importing(Data(json.utf8), into: context)
        let backup = try MiraFile(everythingIn: context, at: Self.now).data()
        // The backup brings them back once, and the hand file again adds nothing.
        let fresh = try Self.empty()
        _ = try Self.importing(backup, into: fresh)
        _ = try Self.importing(Data(json.utf8), into: fresh)
        let notes = try fresh.fetch(FetchDescriptor<Entry>()).filter { $0.kind == .note }
        #expect(notes.count == 1 && notes.first?.body == "calm")
        let rin = try #require(try fresh.fetch(FetchDescriptor<Person>()).first)
        #expect(rin.about == "Check in every week.")
    }

    // MARK: Coverage

    /// Every stored property of every model, and what the file does with it. A new property fails
    /// here until someone decides whether a backup carries it (and updates mira-format.md).
    static let coverage: [String: [String: String]] = [
        "Entry": ["id": "id", "kindRaw": "section/kind", "title": "title", "body": "notes/text", "dayISO": "date", "startMinute": "time",
                  "durationMinutes": "duration/end", "isAnytime": "anytime", "statusRaw": "done/letGo", "doneAt": "doneAt",
                  "repeatData": "days", "stateRaw": "inbox section", "subtasksData": "subtasks", "topic": "topic", "isPinned": "pinned",
                  "calendarItemID": "calendarEvent", "suggestion": "suggestion", "sortOrder": "order", "createdAt": "created",
                  "updatedAt": "updated", "deletedAt": "left out: Trash stays behind", "nebulaID": "nebula", "project": "project",
                  "milestone": "milestone", "area": "area", "people": "people", "occurrences": "history",
                  "sourceLine": "pages.lines.became"],
        "Occurrence": ["id": "id", "dayISO": "date", "statusRaw": "done/letGo", "doneAt": "doneAt", "isSkipped": "skipped",
                       "titleOverride": "title", "startMinuteOverride": "time", "durationOverride": "duration",
                       "movedToDayISO": "movedTo", "updatedAt": "updated", "entry": "nested in its task"],
        "Area": ["id": "id", "name": "name", "sortOrder": "order", "archivedAt": "archived", "deletedAt": "left out: Trash",
                 "nebulaID": "nebula", "projects": "projects.area", "entries": "tasks.area"],
        "Project": ["id": "id", "title": "title", "why": "why", "doneMeans": "doneMeans", "deadlineISO": "deadline",
                    "deadlineKindRaw": "deadlineKind", "statusRaw": "status", "isFocus": "focus", "links": "links", "sortOrder": "order",
                    "createdAt": "created", "updatedAt": "updated", "deletedAt": "left out: Trash", "nebulaID": "nebula",
                    "finishedAt": "finished", "area": "area", "entries": "tasks.project", "milestones": "milestones"],
        "Milestone": ["id": "id", "title": "title", "dayISO": "date", "isDone": "done", "order": "order", "deletedAt": "left out: Trash",
                      "nebulaID": "nebula", "project": "nested in its project", "entries": "tasks.milestone"],
        "Habit": ["id": "id", "title": "title", "rhythmData": "rhythm", "unit": "rhythm.unit", "sourceRaw": "source",
                  "healthType": "healthType", "startedOnISO": "start", "isPaused": "paused", "archivedAt": "archived",
                  "sortOrder": "order", "createdAt": "created", "deletedAt": "left out: Trash", "nebulaID": "nebula",
                  "logs": "log", "routine": "routine"],
        "HabitLog": ["id": "id", "dayISO": "date", "value": "value", "createdAt": "created", "deletedAt": "left out: Trash",
                     "habit": "nested in its habit"],
        "Routine": ["id": "id", "title": "title", "timeMinute": "time", "stepsData": "steps", "repeatData": "repeat", "sortOrder": "order",
                    "deletedAt": "left out: Trash", "nebulaID": "nebula", "habits": "habits.routine"],
        "DayRecord": ["id": "id", "dayISO": "date", "intention": "intention", "startedAt": "started", "closedAt": "closed",
                      "closeNote": "closeNote", "dismissedStart": "startDismissed", "doneStepIDs": "stepsDone",
                      "deletedAt": "left out: Trash", "hiddenCards": "hiddenCards"],
        "MasterList": ["id": "id", "title": "title", "lines": "items", "lineDone": "items.done", "sortOrder": "order", "deletedAt": "left out: Trash", "nebulaID": "nebula"],
        "CalendarLink": ["id": "id", "ekIdentifier": "calendar", "title": "name", "isHidden": "left out: the old opposite of shown",
                         "isShown": "shown", "account": "account"],
        "Tracker": ["id": "id", "kindRaw": "preset", "name": "name", "unit": "unit", "goal": "goal", "styleRaw": "style",
                    "placementRaw": "show", "readsHealth": "readsHealth", "targetDayISO": "target", "itemID": "item",
                    "sortOrder": "order", "deletedAt": "left out: Trash", "nebulaID": "nebula", "configData": "settings", "logs": "log"],
        "TrackerLog": ["id": "id", "dayISO": "date", "value": "value", "label": "label", "note": "note", "createdAt": "created",
                       "deletedAt": "left out: Trash", "tracker": "nested in its tracker"],
        "Person": ["id": "id", "name": "name", "about": "about", "birthdayData": "birthday", "contactID": "contact",
                   "sortOrder": "order", "createdAt": "created", "deletedAt": "left out: Trash", "nebulaID": "nebula", "entries": "tasks.people"],
        "LibraryCollection": ["id": "id", "title": "title", "styleRaw": "style", "statuses": "left out: legacy, already tags",
                              "tags": "tags", "startTag": "startTag", "finishTag": "finishTag", "sortOrder": "order",
                              "deletedAt": "left out: Trash", "nebulaID": "nebula", "sourceRaw": "source", "itemTypeRaw": "type", "items": "items"],
        "CollectionItem": ["id": "id", "title": "title", "creator": "creator", "status": "left out: legacy, already tags", "rating": "rating",
                           "tags": "tags", "note": "note", "startedAt": "started", "finishedAt": "finished", "coverRef": "cover",
                           "createdAt": "created", "deletedAt": "left out: Trash", "nebulaID": "nebula", "sourceID": "catalogueID",
                           "itemTypeRaw": "type", "total": "length", "runtime": "minutes", "year": "year", "link": "link",
                           "photo": "photo", "sortOrder": "order", "collection": "nested in its collection"],
        "Page": ["id": "id", "dayISO": "date", "drawing": "drawing", "typedText": "text", "parsedAt": "parsed", "paper": "paper",
                 "createdAt": "created", "updatedAt": "updated", "deletedAt": "left out: Trash", "nebulaID": "nebula", "lines": "lines"],
        "CaptureLine": ["id": "id", "text": "text", "boundsData": "bounds", "confidence": "confidence", "mark": "mark", "order": "order",
                        "page": "nested in its page", "entry": "became"],
        "FilingRule": ["id": "id", "words": "words", "example": "example", "kindRaw": "becomes", "projectID": "project", "topic": "topic",
                       "uses": "uses", "createdAt": "created", "updatedAt": "updated", "deletedAt": "left out: Trash"],
        "MiraAction": ["id": "id", "at": "at", "kindRaw": "kind", "what": "what", "why": "why", "targetID": "target",
                       "tagsBefore": "tagsBefore", "startedBefore": "startedBefore", "finishedBefore": "finishedBefore", "undoneAt": "undone"]
    ]

    @Test func everyStoredPropertyIsDecidedOn() {
        let schema = Schema(versionedSchema: MiraSchemaCurrent.self)
        var model: [String: Set<String>] = [:]
        for e in schema.entities { model[e.name] = Set(e.attributes.map(\.name) + e.relationships.map(\.name)) }
        let decided = Self.coverage.mapValues { Set($0.keys) }
        for name in Set(model.keys).union(decided.keys).sorted() {
            let new = (model[name] ?? []).subtracting(decided[name] ?? [])
            let gone = (decided[name] ?? []).subtracting(model[name] ?? [])
            #expect(model[name] != nil, "\(name) is in the coverage list but not in the schema")
            #expect(new.isEmpty, "\(name) has new properties nobody decided on: \(new.sorted())")
            #expect(gone.isEmpty, "\(name) no longer has \(gone.sorted())")
        }
    }

    // MARK: What's left out

    @Test func noSecretsOrSettingsGoIntoABackup() throws {
        let context = Self.demo()
        let text = String(decoding: try MiraFile(everythingIn: context, at: Self.now).data(), as: UTF8.self).lowercased()
        for word in ["apikey", "api_key", "token", "keychain", "password", "preferences", "nudge"] { #expect(!text.contains("\"\(word)")) }
    }

    @Test func theBackupIsNamedForItsDay() {
        #expect(MiraBackup.name(on: LocalDay(iso: "2026-12-21")!) == "Mira backup 2026-12-21.json")
    }
}

/// The spec's own example, read from Design/import/mira-format.md.
enum MiraFileTestsSpec {
    static func example() throws -> Data {
        let spec = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../../Design/import/mira-format.md").standardizedFileURL
        let text = try String(contentsOf: spec, encoding: .utf8)
        let start = try #require(text.range(of: "## Full example"))
        let open = try #require(text.range(of: "```json\n", range: start.upperBound..<text.endIndex))
        let close = try #require(text.range(of: "\n```", range: open.upperBound..<text.endIndex))
        return Data(text[open.upperBound..<close.lowerBound].utf8)
    }
}
#endif
