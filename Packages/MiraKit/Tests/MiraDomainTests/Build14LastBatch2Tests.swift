#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
@testable import MiraDesign
@testable import MiraFeatures
import MiraPreviewData
import MiraParse

/// Build 14, last batch part 2 (5.57–5.72).
@MainActor
@Suite("Build 14 last batch 2")
struct Build14LastBatch2Tests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today

    func session() -> MiraSession {
        let defaults = UserDefaults(suiteName: "b14-lb2-\(UUID().uuidString)")!
        return MiraSession(context: context, today: { PreviewWorld.today }, defaults: defaults)
    }

    @discardableResult
    func task(_ title: String, on day: LocalDay?) -> Entry {
        let e = Entry(kind: .task, title: title, day: day)
        e.state = .filed
        if day == nil { e.isAnytime = true }
        context.insert(e)
        try? context.save()
        return e
    }

    /// The source of a feature file, for the layout rules a test can't draw.
    static func source(_ path: String) throws -> String {
        try build13Source(path)
    }

    static func closeCard() throws -> String {
        let s = try source("Sources/MiraFeatures/Today/TodayCards.swift")
        let start = try #require(s.range(of: "private struct CloseCard"))
        let end = try #require(s.range(of: "/// A ritual card's title", range: start.upperBound..<s.endIndex))
        return String(s[start.lowerBound..<end.lowerBound])
    }

    // MARK: 5.57 Close out ticks

    @Test func aTickInCloseOutMovesTheTaskToDoneAndChangesTheCount() {
        let s = session()
        let e = task("zz post the parcel", on: today)
        let before = s.queries.taskCount(on: today, scope: .all)
        // The box in Close out is the same tick as Today's list.
        s.tick(e, on: today)
        let after = s.queries.taskCount(on: today, scope: .all)
        #expect(after.done == before.done + 1 && after.total == before.total)
        #expect(s.queries.items(on: today).first { $0.entry.id == e.id }?.isDone == true)
        // Its name, now among the done ones, unticks it.
        s.tick(e, on: today)
        #expect(s.queries.taskCount(on: today, scope: .all).done == before.done)
    }

    @Test func closeOutRowsHaveTheBoxAndTheNameOpens() throws {
        let card = try Self.closeCard()
        #expect(card.contains("Check(isDone: t.isDone"), "the square box before each name")
        #expect(card.contains("session.tick(t.entry, on: t.day)"))
        #expect(card.contains("Button { open(t) }"), "the name opens the task")
        // Still open from earlier: the same rows, three then "N more", not one cut-off sentence.
        #expect(card.contains("ForEach(shown, id: \\.id, content: openRow)"))
        #expect(!card.contains("FullDay.names(earlier"))
        #expect(CloseCardRules.earlierShown == 3)
        let view = try Self.source("Sources/MiraFeatures/Today/TodayView.swift")
        #expect(view.components(separatedBy: "RitualCard(today: today, minute: minute, open: open)").count - 1 == 4)
    }

    // MARK: 5.58 An empty day

    @Test func anEmptyDayShowsNoZeroOfZero() throws {
        let q = Queries(context)
        // Nothing planned: no "Everything's done", at any time of day.
        for minute in [9 * 60, 13 * 60, 21 * 60] {
            #expect(q.miraLine(on: today, minute: minute) == "Nothing on your list today.")
        }
        #expect(CloseCardRules.isEmptyDay(tasks: 0, habits: 0))
        #expect(!CloseCardRules.isEmptyDay(tasks: 1, habits: 0) && !CloseCardRules.isEmptyDay(tasks: 0, habits: 2))
        let card = try Self.closeCard()
        #expect(card.contains("emptyDay ? \"\" :"), "no count on an empty day")
        #expect(card.contains("if !emptyDay {"), "no Moves to tomorrow on an empty day")
        // A day whose tasks are all done still says so.
        let e = task("zz water the plants", on: today)
        e.status = .done
        try context.save()
        #expect(q.miraLine(on: today, minute: 21 * 60) == "Everything's done. Rest well.")
    }

    // MARK: 5.59 and 5.60 Today's words

    @Test func iPadTodaysListIsCalledToDo() throws {
        let s = try Self.source("Sources/MiraFeatures/Today/TodayCards.swift")
        let start = try #require(s.range(of: "struct TasksCard"))
        let card = String(s[start.lowerBound...].prefix(4000))
        #expect(card.contains("Text(\"To do\")"))
        #expect(!card.contains("Text(\"Today\")"))
    }

    @Test func theDateLineHasNoTimeAndTheBarHasOneSize() throws {
        let line = TodayHeader.dateLine(today)
        #expect(line == "THURSDAY · DECEMBER 17")
        #expect(!line.contains(":") && !line.contains("PM") && !line.contains("AM"))
        let header = try Self.source("Sources/MiraFeatures/Today/TodayView.swift")
        // The date is its own piece now, so the links can go under it at the largest text
        // (build 14 hand check); side by side, they still share its baseline.
        #expect(header.contains("Text(Self.dateLine(today)).font(MiraTheme.Fonts.kicker)"))
        #expect(header.contains("HStack(alignment: .firstTextBaseline, spacing: 10) {\n                    dateWords.fixedSize()\n                    dayLinkButtons"),
                "Thu › sits level with the date")
        // "‹ Wed" and "Thu ›" (3.9), in the same size as the date.
        #expect(header.contains("Text(link.words).font(MiraTheme.Fonts.kicker)"), "in the same size")
        #expect(TodayHeader.dayLinks(today: today).map(\.words) == ["‹ Wed", "Fri ›"])
        // Every word fits its own equal share at the size the bar picks, so none shrinks alone.
        let words = ["Today", "Calendar", "Vision", "Library"]
        for width in [320.0, 375, 402, 440] {
            let share = (width - 8) / 5
            for wanted in [17.0, 19, 21, 23] {
                let size = WordBarFit.shareSize(words: words, share: share, wanted: wanted, extra: 14)
                #expect(size <= wanted)
                if size > WordBarFit.floor {
                    #expect(words.allSatisfy { WordBarFit.width(of: $0, size: size) + 14 <= share }, "\(width) at \(wanted)")
                }
            }
        }
        let root = try Self.source("Sources/MiraFeatures/Root/RootView.swift")
        #expect(root.contains("WordBarFit.shareSize(words: words, share: (room - 8) / CGFloat(Place.bar.count)"))
    }

    // MARK: 5.61–5.65 Ask

    func engine(_ s: MiraSession) -> AskEngine {
        AskEngine(queries: s.queries, today: today, minute: 10 * 60)
    }

    /// Question 6 (5.65 withdrawn): "add milk" in Ask goes on today, at once, with one Undo.
    @Test func addMilkMakesOneTodayTaskWithOneUndoAndNoToast() throws {
        let s = session()
        let e = engine(s)
        let answer = e.answer("add milk")
        #expect(answer.actsNow, "she asked for it: no \"Want me to add this?\"")
        #expect(answer.action == .add(text: "milk"))
        var turn = AskView.Turn(question: "add milk", answer: answer, text: answer.text)
        AskView.actNow(try #require(answer.action), engine: e, session: s, turn: &turn)
        let milk = s.queries.items(on: today).filter { $0.title == "milk" }
        #expect(milk.count == 1, "no day said: today (question 6)")
        #expect(s.queries.anytime().allSatisfy { $0.title != "milk" })
        #expect(s.actionLog.count == 1)
        #expect(s.actionLog.first?.message == "Added “milk” to Today")
        #expect(turn.text == "Added “milk” to Today.")
        #expect(turn.actedNow && turn.logID == s.actionLog.first?.id)
        #expect(s.toasts.current == nil, "the reply and its Undo are enough in Ask")
        s.undoLogged(try #require(turn.logID))
        #expect(s.queries.items(on: today).allSatisfy { $0.title != "milk" })
    }

    /// Someday, anytime and "this week" wait in Anytime from Ask, Siri and Add alike; a line on a
    /// notebook page with no day goes to Anytime too.
    @Test(arguments: ["add milk someday", "add milk anytime", "add milk this week"])
    func looseWordsWaitInAnytime(_ words: String) throws {
        let s = session()
        let e = engine(s)
        let answer = e.answer(words)
        var turn = AskView.Turn(question: words, answer: answer, text: answer.text)
        AskView.actNow(try #require(answer.action), engine: e, session: s, turn: &turn)
        #expect(s.queries.anytime().contains { $0.title.hasPrefix("milk") })
        #expect(s.queries.items(on: today).allSatisfy { !$0.title.hasPrefix("milk") })
    }

    @Test func addAndSiriPutMilkOnTodayAndTheNotebookInAnytime() throws {
        let s = session()
        let p = RuleParser.parse("milk", context: s.queries.parseContext(day: today))
        #expect(AddAnythingSheet.day(for: p, event: false, anytime: false, inProject: false, capturedOn: today) == today)
        let (siri, _) = try engine(s).add("milk", with: s.commands)
        #expect(siri.day == today && !siri.isAnytime, "Siri uses the same engine add")
        let page = s.commands.page(for: today)
        _ = s.commands.file([LineToFile(parsed: RuleParser.parse("oat milk", context: s.queries.parseContext(day: today)))], on: page)
        #expect(s.queries.anytime().contains { $0.title == "oat milk" })
    }

    /// 5.74: Mira did under Filed today leaves out what Filed today lists, so no line shows twice.
    @Test func miraDidBesideFiledTodayShowsNoLineTwice() throws {
        let s = session()
        let page = s.commands.page(for: today)
        _ = s.commands.file([LineToFile(parsed: RuleParser.parse("zz buy oat milk", context: s.queries.parseContext(day: today)))], on: page)
        if page.parsedAt == nil { page.parsedAt = Date() }
        try context.save()
        let entry = try #require((try context.fetch(FetchDescriptor<Entry>())).first { $0.title == "zz buy oat milk" })
        #expect(s.queries.filedToday(today: today).contains { $0.text == "zz buy oat milk" })
        let elsewhere = s.queries.miraDid().filter { $0.targetID == entry.id }
        #expect(!elsewhere.isEmpty, "filing is in Mira did on its own page")
        #expect(s.queries.miraDidBesideFiledToday(today: today).allSatisfy { $0.targetID != entry.id })
        let inbox = try Self.source("Sources/MiraFeatures/Inbox/InboxView.swift")
        #expect(inbox.contains("FiledTodayCard(hidesWhenEmpty: true); InboxMiraDidCard(besideFiledToday: true)"))
    }

    @Test func aDaySaidIsKeptAndSaidBack() throws {
        let s = session()
        let (e, undo) = try engine(s).add("buy stamps tomorrow", with: s.commands)
        #expect(e.day == today.adding(days: 1))
        #expect(undo.message == "Added “buy stamps” to tomorrow")
        let (t, todayUndo) = try s.commands.add(EntryDraft(title: "post the card", day: today))
        #expect(t.day == today && todayUndo.message == "Added “post the card” to Today")
        let (n, noteUndo) = try s.commands.add(EntryDraft(kind: .note, title: "a thought"))
        #expect(n.kind == .note && noteUndo.message == "Added “a thought” to Notes")
    }

    @Test func aChangeAsksFirstOnlyWhenMiraIsNotSure() throws {
        let s = session()
        task("zz call the plumber", on: today)
        let sure = engine(s).answer("i did zz call the plumber")
        #expect(sure.action != nil && sure.actsNow, "the words name it: done at once")
        let guess = engine(s).answer("i did plumber")
        #expect(guess.action != nil && !guess.actsNow, "a guess is asked first")
        let move = engine(s).answer("move zz call the plumber to tomorrow")
        #expect(move.action != nil && move.actsNow)
    }

    @Test func askShowsNoToastAndOneWordForUndo() throws {
        let ask = try Self.source("Sources/MiraFeatures/Ask/AskView.swift")
        let inbox = try Self.source("Sources/MiraFeatures/Inbox/InboxView.swift")
        #expect(!ask.contains("Take back") && !inbox.contains("Take back"), "Undo everywhere")
        #expect(!ask.contains("Want me to add"))
        #expect(!ask.contains("\"Done. \\("), "says what and where, not Done.")
        #expect(ask.contains("performFromAsk(toast: false) { try engine.apply(action, scope: scope, with: $0) }"))
        #expect(!ask.contains("session.toasts.show(message: \"Already done today\")"))
        // The tab is the list's title; each entry is two lines at most.
        #expect(ask.contains("MiraDidCard(max: nil, stacked: phone, titled: false)"))
        #expect(ask.contains("if titled { CalCardHead(\"What Mira did\") }"))
        #expect(MiraDidRules.most == 2 && MiraDidRules.lines(hasWhy: true) == 1 && MiraDidRules.lines(hasWhy: false) == 2)
        // Plan my day on Today still shows its toast.
        let plan = try Self.source("Sources/MiraFeatures/Today/PlanMyDayCard.swift")
        #expect(!plan.contains("toast: false"))
    }

    @Test func thePlusKeepsTheDayOnScreen() throws {
        let root = try Self.source("Sources/MiraFeatures/Root/RootView.swift")
        #expect(root.contains(".sheet(isPresented: $adding) { AddAnythingSheet(day: shownDay) }"))
        #expect(AddTarget.for(place: .calendar, spot: .calendar(today.adding(days: 3))) == .event(today.adding(days: 3)))
    }

    // MARK: 5.66 and 5.67 Areas and Settings

    @Test func withNoAreasTheAreasTabSaysWhatOneIs() throws {
        let q = Queries(context)
        let p = Project(title: "zz paint the fence")
        context.insert(p)
        try context.save()
        let none = q.areaGroups(q.projects(), includeEmpty: true)
        #expect(none.map(\.name) == [AreaGroup.noAreaName], "the lone card that explained nothing")
        #expect(!AreaCards.hasAreas(none), "so the tab says what an area is instead")
        #expect(AreaCards.explainer == "Parts of life, like home or money. Projects and tasks can belong to one.")
        _ = PreviewWorld.commands(context).addArea("Home")
        let some = q.areaGroups(q.projects(), includeEmpty: true)
        #expect(AreaCards.hasAreas(some) && some.contains { $0.name == AreaGroup.noAreaName }, "No area once a real area exists")
        let vision = try Self.source("Sources/MiraFeatures/Vision/VisionView.swift")
        #expect(vision.contains("Button(\"Add an area\") { addingArea = true }"))
    }

    @Test func settingsOpensOnItsList() throws {
        let s = session()
        s.settingsPage = "trash"
        s.openSettingsList()
        #expect(s.settingsPage == "", "the list, not Trash")
        let root = try Self.source("Sources/MiraFeatures/Root/RootView.swift")
        #expect(root.components(separatedBy: "session.openSettingsList(); go(.settings)").count - 1 == 2, "iPhone and iPad")
        #expect(root.contains("openSettings: { session.openSettingsList(); goFromMac(.settings) }"), "the Mac")
        #expect(root.contains("{ openSettings() }"))
        #expect(!root.contains("isOn: place == .settings) { go(.settings) }"))
    }

    // MARK: 5.68 and 5.69 The iPad page

    @Test func fingerWritingIsOffByDefaultAndKeptOnTheDevice() throws {
        let defaults = UserDefaults(suiteName: "b14-finger-\(UUID().uuidString)")!
        #expect(!FingerWriting.isOn(defaults), "off, so palms don't draw")
        #expect(FingerWriting.policy(isPad: true, on: false) == .pencilOnly)
        #expect(FingerWriting.policy(isPad: true, on: true) == .anyInput)
        #expect(FingerWriting.policy(isPad: false, on: false) == .system, "the iPhone writes as before")
        #expect(FingerWriting.policy(isPad: true, on: false, debugFinger: true) == .anyInput)
        defaults.set(true, forKey: FingerWriting.key)
        #expect(FingerWriting.isOn(defaults))
        // A device key, so Delete everything forgets it, and never a synced model.
        #expect(MiraDefaults.isMira(FingerWriting.key) && MiraDefaults.isMira(FingerWriting.toldKey))
        let prefs = try Self.source("Sources/MiraDomain/Preferences.swift")
        #expect(!prefs.contains("finger"))
        // Said once, only with a pen in hand and finger writing off.
        #expect(FingerWriting.shouldTell(isPad: true, penTool: true, on: false, told: false))
        #expect(!FingerWriting.shouldTell(isPad: true, penTool: true, on: false, told: true))
        #expect(!FingerWriting.shouldTell(isPad: true, penTool: false, on: false, told: false))
        #expect(!FingerWriting.shouldTell(isPad: true, penTool: true, on: true, told: false))
        #expect(!FingerWriting.shouldTell(isPad: false, penTool: true, on: false, told: false))
        #expect(FingerWriting.tip == "Write with Apple Pencil, or turn on finger writing")
        // The switch is with the tip, in the page's ••• and in Settings › Notebook.
        let notebook = try Self.source("Sources/MiraFeatures/Notebook/NotebookView.swift")
        #expect(notebook.contains("MiraSwitch(FingerWriting.switchLabel, isOn: $fingerWriting)"))
        #expect(notebook.contains("MiraSwitch(FingerWriting.switchLabel, isOn: fingerWriting)"))
        #expect(notebook.contains("fingerWriting: Device.isPad ? $fingerWriting : nil"))
        #expect(notebook.contains("@AppStorage(FingerWriting.key) private var fingerWriting = false"))
        let settings = try Self.source("Sources/MiraFeatures/Settings/SettingsView.swift")
        #expect(settings.contains("SwitchRow(title: FingerWriting.switchLabel"))
    }

    @Test func mirasNotesAreASwitchInTheMoreSheetNotAToolbarIcon() throws {
        let notebook = try Self.source("Sources/MiraFeatures/Notebook/NotebookView.swift")
        #expect(!notebook.contains("marksButton"), "one pencil in the toolbar")
        #expect(NotebookMoreSheet.marksLabel == "Show Mira's notes")
        #expect(notebook.contains("MiraSwitch(NotebookMoreSheet.marksLabel, isOn: $showMarks)"))
    }

    // MARK: 5.71 and 5.72

    @Test func projectsShowFindOnlyPastEight() {
        #expect(!ProjectsList.showsFind(projects: 0, finding: false), "no lone search button with no projects")
        #expect(!ProjectsList.showsFind(projects: 8, finding: false))
        #expect(ProjectsList.showsFind(projects: 9, finding: false))
        #expect(ProjectsList.showsFind(projects: 3, finding: true), "a search under way stays")
    }

    @Test func nothingPlannedIsAButtonToThePage() throws {
        #expect(NothingPlanned.words == "Nothing planned.")
        #expect(NothingPlanned.button == "Write on today’s page")
        for path in ["Sources/MiraFeatures/Today/TodayCards.swift", "Sources/MiraFeatures/Calendar/CalendarPages.swift"] {
            let s = try Self.source(path)
            #expect(!s.contains("I’ll put it here"), "\(path)")
            #expect(s.contains("NothingPlanned(day:"), "\(path)")
        }
    }
}
#endif
