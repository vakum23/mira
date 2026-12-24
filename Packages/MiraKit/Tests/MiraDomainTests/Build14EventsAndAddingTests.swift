#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
@testable import MiraCore
import MiraModel
@testable import MiraDomain
import MiraParse
import MiraPreviewData
@testable import MiraDesign
@testable import MiraFeatures

/// Build 14, last batch part 1: "Events and days" (5.33–5.38) and "Adding things" (5.40–5.44).
@MainActor
@Suite("Build 14: events, days and adding things")
struct Build14EventsAndAddingTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func parse(_ s: String, on day: LocalDay? = nil) -> ParsedLine {
        RuleParser.parse(s, context: queries.parseContext(day: day ?? today))
    }

    func page(_ day: LocalDay) -> Page {
        let p = Page(day: day)
        context.insert(p)
        return p
    }

    /// A notebook row, read on the page's day, as the review sheet makes it.
    func pageRow(_ words: String, on day: LocalDay) -> ReviewLine {
        ReviewLine(LineToFile(parsed: queries.asLearned(parse(words, on: day))), pageDay: day)
    }

    func entry(_ title: String) throws -> Entry {
        try #require(try context.fetch(FetchDescriptor<Entry>()).first { $0.deletedAt == nil && $0.title == title })
    }

    func source(_ path: String) throws -> String { try build13Source(path) }

    // MARK: 5.33 An event always has a day, starting as the page's

    @Test func anEventWithNoDayStartsOnThePagesDayAndIsFiledThere() throws {
        let day = today.adding(days: 3)
        var row = pageRow("pottery class", on: day)
        row.choose(.event)
        #expect(!row.canBeAnytime, "an event has no Anytime")
        #expect(row.day == day, "the row starts on the page's day")
        let (summary, _) = commands.file([try #require(row.resolved())], on: page(day))
        #expect(summary.filed == 1)
        let e = try entry("pottery class")
        #expect(e.kind == .event && e.day == day && !e.isAnytime)
    }

    @Test func anytimePickedForATaskDoesNotFollowItIntoAnEvent() throws {
        let day = today.adding(days: 1)
        var row = pageRow("fern swap", on: day)
        row.choose(.task)
        row.pick(day: nil)
        #expect(row.day == nil)
        row.choose(.event)
        #expect(row.day == day)
        let l = try #require(row.resolved())
        #expect(l.parsed.kind == .event && l.parsed.day == day && !l.parsed.isAnytime)
    }

    @Test func parseNeverFilesAnEventWithNoDay() throws {
        let day = today.adding(days: 2)
        var p = ParsedLine(source: "choir", kind: .event, title: "choir")
        p.isAnytime = true
        p.confidence = 1
        _ = commands.file([LineToFile(parsed: p)], on: page(day))
        let e = try entry("choir")
        #expect(e.kind == .event && e.day == day && !e.isAnytime)
    }

    // MARK: 5.34 No invented 12 PM: an event with no time is all day

    @Test func parseFilesAnUntimedEventAllDay() throws {
        var row = pageRow("book club friday", on: today)
        row.choose(.event)
        #expect(row.startMinute == nil)
        _ = commands.file([try #require(row.resolved())], on: page(today))
        let e = try entry("book club")
        #expect(e.kind == .event && e.day != nil && e.startMinute == nil && e.durationMinutes == nil)
    }

    @Test func voiceAndPhotoFileAnUntimedEventAllDay() throws {
        var row = ReviewLine(LineToFile(parsed: queries.readCaptured("fern swap", on: today)), capturedOn: today)
        row.choose(.event)
        _ = commands.fileCaptured([try #require(row.resolved())], checked: true)
        let e = try entry("fern swap")
        #expect(e.kind == .event && e.day == today && e.startMinute == nil)
    }

    @Test func theInboxFilesAnUntimedEventAllDay() throws {
        let (line, _) = try commands.add(EntryDraft(kind: .task, title: "pottery night", state: .inbox))
        line.suggestion = "event · Today"
        _ = try commands.fileAs(line, kind: .event, day: nil, project: nil)
        #expect(line.kind == .event && line.day == today && line.startMinute == nil && line.durationMinutes == nil)
        let (other, _) = try commands.add(EntryDraft(kind: .task, title: "quiz", state: .inbox))
        other.suggestion = "event · Today"
        _ = commands.accept(other)
        #expect(other.kind == .event && other.day == today && other.startMinute == nil)
    }

    @Test func theLineCardMakesAnUntimedEventAllDayOnItsPagesDay() throws {
        let day = today.adding(days: 4)
        var p = ParsedLine(source: "buy glue", kind: .task, title: "buy glue")
        p.isAnytime = true
        p.confidence = 1
        let pg = page(day)
        _ = commands.file([LineToFile(parsed: p)], on: pg)
        let line = try #require(pg.lines?.first)
        let undo = try commands.refile(line, as: .event)
        let e = try entry("buy glue")
        #expect(e.kind == .event && e.day == day && !e.isAnytime && e.startMinute == nil)
        #expect(line.mark.hasPrefix("event"))
        try undo.revert()
        #expect(e.kind == .task && e.isAnytime)
    }

    @Test func theAddToastSaysTheRealTime() {
        var d = EntryDraft(kind: .event, title: "call", day: today, startMinute: 21 * 60 + 30, durationMinutes: 60)
        let m = AddAnythingSheet.message(for: d, eventWithoutTime: true, today: today)
        #expect(m == "Added at 9:30 PM · open it to change the time")
        #expect(!m.contains("12 PM"))
        d.day = today.adding(days: 1)
        d.startMinute = 9 * 60
        #expect(AddAnythingSheet.message(for: d, eventWithoutTime: true, today: today) == "Added tomorrow at 9 AM · open it to change the time")
    }

    @Test func theEventFormFromAnUntimedRowOpensAllDay() {
        var row = pageRow("open studio", on: today)
        row.choose(.event)
        let e = EventDraft(row, today: today)
        #expect(e.isAllDay && e.startDay == today)
        var timed = pageRow("open studio at 6pm", on: today)
        timed.choose(.event)
        let t = EventDraft(timed, today: today)
        #expect(!t.isAllDay && t.startMinute == 18 * 60)
    }

    // MARK: 5.35 One Time row

    @Test func theReviewRowHasOneTimeRow() throws {
        let src = try source("Sources/MiraFeatures/Notebook/ReviewRows.swift")
        #expect(src.components(separatedBy: "labelled(\"Time\")").count - 1 == 1)
        #expect(ReviewRows.noTime(event: true) == "All day")
        #expect(ReviewRows.noTime(event: false) == "No set time")
    }

    // MARK: 5.36 + on a project

    @Test func aProjectsPlusGivesNoDayUnlessOneIsSaid() {
        #expect(AddAnythingSheet.day(for: parse("call the plumber"), event: false, anytime: false, inProject: true, capturedOn: today) == nil)
        let friday = parse("call the plumber tomorrow")
        #expect(AddAnythingSheet.day(for: friday, event: false, anytime: false, inProject: true, capturedOn: today) == today.adding(days: 1))
        // An event always has a day; outside a project, no day said is today, as before.
        #expect(AddAnythingSheet.day(for: parse("site visit"), event: true, anytime: false, inProject: true, capturedOn: today) == today)
        #expect(AddAnythingSheet.day(for: parse("site visit"), event: true, anytime: true, inProject: false, capturedOn: today) == today)
        #expect(AddAnythingSheet.day(for: parse("call the plumber"), event: false, anytime: false, inProject: false, capturedOn: today) == today)
    }

    @Test func theSheetSaysWhichProject() throws {
        let src = try source("Sources/MiraFeatures/Root/AddSheet.swift")
        #expect(src.contains("Text(project.map { \"In \\($0.title)\" }"))
        let (p, _) = try commands.addProject(title: "shed")
        let d = EntryDraft(kind: .task, title: "buy hinges", isAnytime: true, project: p)
        #expect(AddAnythingSheet.message(for: d, eventWithoutTime: false, today: today) == "Added to shed")
    }

    // MARK: 5.37 Inbox

    @Test func theDrawerShowsTheRealDayForAnEvent() {
        let d = InboxDrawer(kind: .event, day: nil, project: nil, eventDay: today)
        #expect(d.day == today, "never Pick a date under a summary saying Today")
        var t = InboxDrawer(kind: .task, day: nil, project: nil, eventDay: today)
        #expect(t.day == nil)
        t.choose(.event, eventDay: today.adding(days: 2))
        #expect(t.kind == .event && t.day == today.adding(days: 2))
        t.choose(.task, eventDay: today)
        #expect(t.day == today.adding(days: 2), "a day she has stays")
    }

    @Test func editIsInsideChangeAndTheRingIsGone() throws {
        let src = try source("Sources/MiraFeatures/Inbox/InboxView.swift")
        #expect(!src.contains("acceptButton; changeButton; editLink"))
        #expect(src.components(separatedBy: "editLink").count - 1 == 2, "declared once, used once: inside the drawer")
        #expect(!src.contains("Text(\"More\")"))
        let start = try #require(src.range(of: "struct FiledTodayCard"))
        let card = String(src[start.lowerBound...])
        #expect(!card.prefix(2500).contains("Circle().trim"))
    }

    @Test func filedTodayCountsEachThingOnceAndOnlyWhenFiled() throws {
        let pg = page(today)
        var unsure = ParsedLine(source: "maybe repot", kind: .task, title: "maybe repot")
        unsure.confidence = 0.3
        var sure = ParsedLine(source: "call the vet", kind: .task, title: "call the vet")
        sure.confidence = 1
        sure.day = today
        let before = queries.filedToday(today: today).count
        _ = commands.file([LineToFile(parsed: unsure), LineToFile(parsed: sure)], on: pg)
        #expect(queries.filedToday(today: today).count == before + 1, "a line left in Inbox isn't filed")
        let waiting = try entry("maybe repot")
        #expect(waiting.state == .inbox)
        _ = commands.file(waiting)
        let filed = queries.filedToday(today: today)
        #expect(filed.count == before + 2)
        #expect(filed.filter { $0.text == "maybe repot" }.count == 1, "once, not as in Inbox and again as filed")
    }

    // MARK: 5.38 One name for untimed things

    @Test func untimedThingsOnADayAreNoSetTime() throws {
        #expect(TimeWords.noSetTime == "No set time")
        for (path, text) in build13Sources(under: "Sources") where path.hasSuffix(".swift") {
            let code = text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
            #expect(!code.contains("\"Any time\""), "\(path) says Any time")
            #expect(!code.contains("\"No time\""), "\(path) says No time")
            #expect(!code.contains("\"NO TIME\""), "\(path) says NO TIME")
        }
        let cal = try source("Sources/MiraFeatures/Calendar/CalendarPages.swift")
        #expect(cal.contains("FoldSection(TimeWords.noSetTime"))
    }

    // MARK: 5.40 Give it a name

    @Test func everyFormSaysGiveItANameAndGoesThere() throws {
        #expect(FormWords.needsName == "Give it a name.")
        for (path, text) in build13Sources(under: "Sources") {
            #expect(!text.contains("\"Add a title\""), "\(path)")
            #expect(!text.contains("\"Add a name\""), "\(path)")
            #expect(!text.contains("needs a name."), "\(path)")
            #expect(!text.contains("\"Give it a name\""), "\(path): the words end with a full stop")
        }
        let event = try source("Sources/MiraFeatures/Calendar/EventForm.swift")
        #expect(event.contains("guard draft.validTitle != nil else { open = nil; titleFlagged = true; titleFocused = true; return }"))
        #expect(event.contains("proxy.scrollTo(Self.titleID"))
        let editor = try source("Sources/MiraDesign/ItemEditor.swift")
        #expect(editor.contains("titleFlagged = true\n            // \"Give it a name.\" and the cursor in the name (build 14, 5.40).\n            titleFocused = true"))
        let people = try source("Sources/MiraFeatures/Library/CollectionsAndPeople.swift")
        #expect(people.contains("guard let person else { naming = true; return }"))
        let sheets = try source("Sources/MiraFeatures/Library/CollectionSheets.swift")
        #expect(sheets.contains("guard let collection else { naming = true; return }"))
        #expect(sheets.contains("guard !n.isEmpty else { failed = true; focus = 1; return }"))
    }

    // MARK: 5.41 New project

    @Test func returnInANewProjectsNameMovesOn() throws {
        let src = try source("Sources/MiraFeatures/Vision/VisionView.swift")
        let start = try #require(src.range(of: "struct NewProjectSheet"))
        let end = try #require(src.range(of: "struct ProjectTitleField"))
        let sheet = String(src[start.lowerBound..<end.lowerBound])
        #expect(sheet.contains("ProjectTitleField(title: $title, failed: failed, submit: { field = .why })"))
        #expect(!sheet.contains("submit: create"), "only Create creates")
        #expect(sheet.contains("if title.isEmpty { field = .title }"))
        let steps = try #require(sheet.range(of: "First steps"))
        let links = try #require(sheet.range(of: "part: .links"))
        #expect(steps.lowerBound < links.lowerBound, "Links last")
    }

    // MARK: 5.42 Adding steps keeps the cursor

    @Test func addingAStepKeepsTheCursorThere() throws {
        let src = try source("Sources/MiraFeatures/Vision/VisionView.swift")
        let start = try #require(src.range(of: "struct InlineAdd"))
        let inline = String(src[start.lowerBound...].prefix(1800))
        #expect(inline.contains(".focused($focused)"))
        #expect(inline.contains("try add(t)\n            text = \"\"\n            failed = false\n"))
        #expect(inline.contains("Task { @MainActor in focused = true }"))
    }

    // MARK: 5.43 Collections' +

    @Test func collectionsPlusOffersBoth() throws {
        let lib = try source("Sources/MiraFeatures/Library/LibraryView.swift")
        #expect(lib.contains("case .list: choosingNew = true"))
        #expect(LibraryView.newOnCollections.list == "New list" && LibraryView.newOnCollections.collection == "New collection")
        let lists = try source("Sources/MiraFeatures/Library/ListsInCollections.swift")
        #expect(lists.contains(".task { if list.lines.isEmpty { try? await Task.sleep(for: .milliseconds(300)); focus = .add } }"))
    }

    // MARK: 5.44 Empty pages

    @Test func emptyPagesSayWhatGoesThereAndOfferAnAdd() throws {
        #expect(EmptyWords.all.count == 5)
        for w in EmptyWords.all {
            #expect(w.none.hasSuffix("yet."))
            #expect(!w.what.isEmpty && w.what.hasSuffix("."))
            #expect(w.add.hasPrefix("Add a"))
            for word in ["entry", "kind"] { #expect(!w.what.lowercased().contains(word) && !w.add.lowercased().contains(word)) }
        }
        let lib = try source("Sources/MiraFeatures/Library/LibraryView.swift")
        let people = try source("Sources/MiraFeatures/Library/CollectionsAndPeople.swift")
        let lists = try source("Sources/MiraFeatures/Library/ListsInCollections.swift")
        let vision = try source("Sources/MiraFeatures/Vision/VisionView.swift")
        #expect(lib.contains("EmptyShelf(.notes, add: add)"))
        #expect(people.contains("EmptyShelf(.collections, add: addCollection)") && people.contains("EmptyShelf(.people, add: add)"))
        #expect(lists.contains("EmptyShelf(.lists)"))
        #expect(vision.contains("EmptyShelf(.projects)"))
        for text in [lib, people, lists] {
            for gone in ["Text(\"No notes yet.\")", "Text(\"No people yet.\")", "Text(\"No collections yet.\")", "Text(\"No lists yet.\")"] {
                #expect(!text.contains(gone))
            }
        }
    }
}
#endif
