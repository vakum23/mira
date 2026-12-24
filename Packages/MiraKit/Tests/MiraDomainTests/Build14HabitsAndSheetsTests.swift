#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
@testable import MiraCore
import MiraModel
@testable import MiraDomain
@testable import MiraParse
import MiraPreviewData
@testable import MiraDesign
@testable import MiraFeatures

/// Build 14, from using the running app: 5.3–5.12 (habits, the set-the-total sheet, Today's empty
/// schedule, "this week", sheets' buttons, the notifications question), 5.16 (the soft button in
/// dark themes), 5.23 (room under the +), 3.19 / 5.17 (the top bar), 3.18 (the Watch) and 3.13.
@MainActor
@Suite("Build 14: habits, sheets, Today's empty state, nudges, the + and the top bar")
struct Build14HabitsAndSheetsTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    var commands: Commands { Commands(context: context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func task(_ title: String, on day: LocalDay?, at minute: Int? = nil) -> Entry {
        let e = Entry(kind: .task, title: title)
        e.day = day
        e.startMinute = minute
        e.isAnytime = day == nil
        e.state = .filed
        context.insert(e)
        try? context.save()
        return e
    }

    // MARK: 5.3 — a typed number survives a new day

    @Test func aTypedTotalStaysWhenTheDayChanges() throws {
        #expect(DayTotalSheet.shownText(current: "7", typed: true, loaded: 3) == "7", "what she typed stays")
        #expect(DayTotalSheet.shownText(current: "", typed: true, loaded: 4) == "", "she emptied it herself")
        #expect(DayTotalSheet.shownText(current: "3", typed: false, loaded: 5) == "5", "a loaded number is replaced")
        #expect(DayTotalSheet.shownText(current: "3", typed: false, loaded: 0) == "", "nothing for no total")
        let sheet = try build13Source("Sources/MiraDesign/DayTotalSheet.swift")
        #expect(sheet.components(separatedBy: "typed = true").count - 1 == 2, "typing and the + buttons both count as hers")
        #expect(sheet.contains("text = Self.shownText(current: text, typed: typed, loaded: total(on: d))"))
        // The field writes its text back as it takes focus: that isn't her typing, or the day's
        // loaded total stays on the next day she picks (build 14 iPhone run).
        #expect(sheet.contains("guard kept != text else { return }\n                        text = kept\n                        typed = true"))
    }

    // MARK: 5.4 — "5 of 10" opens the day's total; only the circle adds

    @Test func anAmountRowOpensItsTotal() throws {
        let (water, _) = try commands.addHabit(title: "Water", rhythm: .amountPerDay(10), unit: "glasses")
        let (read, _) = try commands.addHabit(title: "Read", rhythm: .daily)
        let (walk, _) = try commands.addHabit(title: "Walk", rhythm: .amountPerDay(8000), unit: "steps")
        walk.source = .health
        #expect(HabitsCard.rowTap(water) == .setTotal)
        #expect(HabitsCard.rowTap(read) == .log, "Today's rows still tick a check")
        #expect(HabitsCard.rowTap(walk) == .open, "Apple Health's opens the habit")
        let cards = try build13Source("Sources/MiraFeatures/Today/TodayCards.swift")
        #expect(cards.contains(".sheet(item: $totalFor) { DayTotalSheet(habit: $0, day: today) }"))
        #expect(cards.contains("Button { totalFor = h } label: { words.hitArea(minWidth: 0) }"))
        #expect(cards.contains("case .setTotal: totalFor = h"))
    }

    // MARK: 5.5 — a met amount habit is filled with its tick

    @Test func aFinishedAmountHabitLooksFinished() throws {
        let (water, _) = try commands.addHabit(title: "Water", rhythm: .amountPerDay(10))
        let (read, _) = try commands.addHabit(title: "Read", rhythm: .daily)
        #expect(HabitCheck.showsTick(water, met: true, showsCount: false), "10 of 10 is a tick, not an empty ring")
        #expect(!HabitCheck.showsTick(water, met: false, showsCount: false))
        #expect(!HabitCheck.showsTick(water, met: true, showsCount: true), "the habit page's big ring shows the amount")
        #expect(HabitCheck.showsTick(read, met: true, showsCount: true))
        // Met at 10 and at 15 of 10.
        _ = try commands.setTotal(water, on: today, to: 10)
        #expect(queries.mark(of: water, on: today, today: today) == .done)
        _ = try commands.setTotal(water, on: today, to: 15)
        #expect(queries.mark(of: water, on: today, today: today) == .done)
        let check = try build13Source("Sources/MiraDesign/HabitCheck.swift")
        #expect(!check.contains("if met && !habit.rhythm.isAmount {"))
    }

    // MARK: 5.6 — back from a habit returns to where she came from

    @Test func aHabitOpenedFromTodayGoesBackToToday() throws {
        #expect(VisionView.cameFrom("today") == .today)
        #expect(VisionView.cameFrom("calendar") == .calendar)
        #expect(VisionView.cameFrom("vision") == nil)
        #expect(VisionView.cameFrom(nil) == nil)
        #expect(VisionView.habitBackWord(.today) == "Today")
        #expect(VisionView.habitBackWord(nil) == "Habits")
        let cards = try build13Source("Sources/MiraFeatures/Today/TodayCards.swift")
        #expect(cards.contains("session.openedFrom = Place.today.rawValue; session.opening = .habit(h.id)"))
        let vision = try build13Source("Sources/MiraFeatures/Vision/VisionView.swift")
        #expect(vision.contains("backLink(Self.habitBackWord(habitFrom))"))
        #expect(vision.contains("HabitsList(open: { habitFrom = nil; habit = $0 }"), "from the list, back is Habits")
    }

    // MARK: 5.7 — an empty schedule leads to what there is to do

    @Test func anEmptyScheduleSaysWhatThereIsToDo() throws {
        #expect(DayCountWords.nothingTimed == "Nothing at a set time")
        #expect(DayCountWords.thingsToDo(1) == "1 thing to do")
        #expect(DayCountWords.thingsToDo(2) == "2 things to do")
        #expect(DayCountWords.opensOnToDo(scheduleEmpty: true, toDo: 2))
        #expect(!DayCountWords.opensOnToDo(scheduleEmpty: false, toDo: 2))
        #expect(!DayCountWords.opensOnToDo(scheduleEmpty: true, toDo: 0))

        _ = task("water the plants", on: today)
        _ = task("call grandma", on: today)
        _ = task("from yesterday", on: today.adding(days: -1))
        let done = task("done one", on: today); done.status = .done
        #expect(queries.openToDo(on: today, today: today) == 3, "today's two and yesterday's one")
        #expect(queries.openToDo(on: today.adding(days: 1), today: today) == 0)
        #expect(ScheduleCard.isEmpty(queries, events: [], on: today), "nothing at a time")
        _ = task("dentist", on: today, at: 15 * 60)
        #expect(!ScheduleCard.isEmpty(queries, events: [], on: today))

        let cards = try build13Source("Sources/MiraFeatures/Today/TodayCards.swift")
        #expect(cards.contains("PencilNote(DayCountWords.nothingTimed, size: 19)"))
        #expect(cards.contains("Button(DayCountWords.thingsToDo(toDo), action: showToDo)"))
        let view = try build13Source("Sources/MiraFeatures/Today/TodayView.swift")
        #expect(view.contains("showToDo: miraLayout.isPhone ? { section = .todo } : nil"))
        #expect(view.contains("if DayCountWords.opensOnToDo(scheduleEmpty: empty"))
    }

    // MARK: 5.8 — "this week" waits in Anytime under This week

    @Test func thisWeekIsAnytimeUnderThisWeek() throws {
        let ctx = ParseContext(pageDay: today, people: [], projects: [], habits: [])
        let p = RuleParser.parse("book a dentist visit this week", context: ctx)
        #expect(p.day == nil && p.isAnytime)
        #expect(p.title == "book a dentist visit")
        #expect(RuleParser.parse("clean the garage this weekend", context: ctx).day == LocalDay(iso: "2026-12-19"), "a weekend is still a day")
        #expect(RuleParser.parse("wrap the draft by end of the week", context: ctx).day == LocalDay(iso: "2026-12-18"))
        #expect(RuleParser.parse("call the vet this week at 3pm", context: ctx).day == today, "a time puts it on today")
        #expect(RuleParser.saysThisWeek("Book a dentist visit THIS week"))
        #expect(!RuleParser.saysThisWeek("clean the garage this weekend"))
        #expect(WelcomeGroup.of(nil, today: today, span: .week) == .week, "the welcome's own page groups it")
        #expect(WelcomeGroup.of(nil, today: today, span: nil) == .anytime)

        // Filed from a page, it's in Anytime, under This week, for this week only.
        let now = LocalDay.today()
        let page = commands.page(for: now)
        let line = LineToFile(parsed: RuleParser.parse("book a dentist visit this week", context: ParseContext(pageDay: now, people: [], projects: [], habits: [])))
        _ = commands.file([line], on: page)
        let anytime = queries.anytime()
        let made = try #require(anytime.first { $0.title == "book a dentist visit" })
        #expect(made.day == nil)
        let plain = task("fix the bike light", on: nil)
        #expect(queries.anytimeThisWeek(anytime + [plain], today: now, weekStart: .monday).map(\.id) == [made.id])
        #expect(queries.anytimeThisWeek(anytime, today: now.adding(days: 7), weekStart: .monday).isEmpty, "next week it sits with the rest")
        let list = try build13Source("Sources/MiraFeatures/Vision/HabitsAndAnytime.swift")
        #expect(list.contains("FoldSection(\"This week\", id: \"anytime.thisweek\""))
    }

    // MARK: 5.9 — New habit fits its form, with the cursor in Name

    @Test func newHabitFitsAndFocuses() throws {
        let src = try build13Source("Sources/MiraFeatures/Vision/HabitsAndAnytime.swift")
        let sheet = try #require(src.components(separatedBy: "struct HabitEditSheet: View {").last?.components(separatedBy: "private var rhythm: HabitRhythm").first)
        #expect(sheet.contains(".miraSheet(.small)"), "as tall as the form")
        #expect(!sheet.contains("ScrollView {"), "not a full-height page")
        #expect(sheet.contains(".focused($naming)") && sheet.contains("naming = true"), "the cursor starts in Name")
        #expect(sheet.contains(".autocorrectionDisabled()"), "no autocorrect on the unit")
    }

    // MARK: 5.10 — forms: title at the top, Cancel and the main button pinned in the footer

    @Test func formSheetsPinTheirButtonsInTheFooter() throws {
        #expect(FormFooter.cancelDefault == "Cancel" && FormFooter.saveDefault == "Save")
        #expect(FormFooter.saveID == "form.save" && FormFooter.cancelID == "form.cancel")
        let forms: [(String, String, String)] = [
            ("Sources/MiraFeatures/Vision/HabitsAndAnytime.swift", "FormSheetTitle(habit == nil ? \"New habit\" : \"Edit habit\")", "FormFooter(canSave: !(mode == .onDays && days.isEmpty), onCard: true, save: save)"),
            ("Sources/MiraFeatures/Vision/HabitsAndAnytime.swift", "FormSheetTitle(routine == nil ? \"New routine\" : \"Edit routine\")", "FormFooter(save: save)"),
            ("Sources/MiraFeatures/Vision/VisionView.swift", "FormSheetTitle(\"New project\")", "FormFooter(saveWord: \"Create\", save: create)"),
            ("Sources/MiraFeatures/Vision/VisionView.swift", "FormSheetTitle(\"Edit project\")", "FormFooter(save: save)"),
            ("Sources/MiraFeatures/Vision/VisionView.swift", "FormSheetTitle(\"Edit milestone\")", "FormFooter(save: save)"),
            ("Sources/MiraFeatures/Vision/VisionView.swift", "FormSheetTitle(\"Deadline\")", "FormFooter(onCard: true) {"),
            ("Sources/MiraFeatures/Vision/ArchivedFold.swift", "FormSheetTitle(\"Rename area\")", "FormFooter(onCard: true, save: save)"),
            ("Sources/MiraFeatures/Vision/ArchivedFold.swift", "FormSheetTitle(\"New area\")", "FormFooter(saveWord: \"Create\", onCard: true, save: create)"),
            ("Sources/MiraFeatures/Library/CollectionsAndPeople.swift", "FormSheetTitle(person.map", "FormFooter(onCard: true, save: save)"),
            ("Sources/MiraFeatures/Library/CollectionSheets.swift", "FormSheetTitle(collection == nil ? \"New collection\"", "FormFooter(saveWord: collection == nil ? \"Create\" : \"Save\""),
            ("Sources/MiraFeatures/Today/TrackerTiles.swift", "FormSheetTitle(tracker.name.capitalizedFirst)", "FormFooter(onCard: true, save: save)"),
            ("Sources/MiraFeatures/Today/TrackerQuickActions.swift", "FormSheetTitle(tracker.name.capitalizedFirst)", "FormFooter(canSave: day != nil, onCard: true)"),
            ("Sources/MiraDesign/DayTotalSheet.swift", "FormSheetTitle(name)", "FormFooter(cancelWord: fromHealth ? \"Close\""),
        ]
        for (file, title, footer) in forms {
            let src = try build13Source(file)
            #expect(src.contains(title), "\(file): \(title)")
            #expect(src.contains(".formButtonBar { " + footer), "\(file): the footer is pinned, \(footer)")
        }
        // No form left with its own Cancel under it.
        for file in ["Sources/MiraFeatures/Vision/HabitsAndAnytime.swift", "Sources/MiraFeatures/Vision/VisionView.swift",
                     "Sources/MiraFeatures/Vision/ArchivedFold.swift", "Sources/MiraFeatures/Today/TrackerTiles.swift",
                     "Sources/MiraFeatures/Today/TrackerQuickActions.swift", "Sources/MiraFeatures/Today/TrackerBuilder.swift",
                     "Sources/MiraDesign/DayTotalSheet.swift"] {
            #expect(!(try build13Source(file)).contains("Button(\"Cancel\")"), "\(file) has a Cancel of its own")
        }
        // A form never also has the ✕: that is for cards that only show something.
        let person = try build13Source("Sources/MiraFeatures/Library/CollectionsAndPeople.swift")
        let edit = try #require(person.components(separatedBy: "struct PersonEditSheet: View {").last?.components(separatedBy: ".miraSheet(.small)").first)
        #expect(!edit.contains("SheetClose()"))
    }

    // MARK: 5.11 — the notifications question comes with its reason

    @Test func nudgesAreAskedForWithAReason() throws {
        let r = PlannedNudge(id: "reminder.x", kind: .reminder, day: today, minute: 600, title: "Call the vet", body: "", subjectID: "x", offersActions: true)
        let p = PlannedNudge(id: "pacing.x", kind: .pacing, day: today, minute: 600, title: "Garden", body: "", subjectID: "y", offersActions: false)
        #expect(NudgeAsk.shows(notAsked: true, dismissed: false, planned: [r]))
        #expect(!NudgeAsk.shows(notAsked: true, dismissed: false, planned: []), "nothing to nudge about, nothing asked")
        #expect(!NudgeAsk.shows(notAsked: false, dismissed: false, planned: [r]), "iOS already asked")
        #expect(!NudgeAsk.shows(notAsked: true, dismissed: true, planned: [r]), "she said not now")
        #expect(NudgeAsk.line([p, r]).contains("“Call the vet”"))
        #expect(NudgeAsk.line([p]) == "Mira can nudge you before timed things and when a project falls behind.")
        let welcome = try build13Source("Sources/MiraFeatures/Onboarding/OnboardingView.swift")
        #expect(!welcome.contains("scheduler.requestAccess()"), "finishing the welcome doesn't ask")
        let today = try build13Source("Sources/MiraFeatures/Today/TodayView.swift")
        #expect(today.components(separatedBy: "NudgeAskLine()").count - 1 == 4, "every layout of Today")
        let line = try build13Source("Sources/MiraFeatures/Today/NudgeAskLine.swift")
        #expect(line.contains("Button(NudgeAsk.allow)") && line.contains("Button(NudgeAsk.notNow)"))
    }

    // MARK: 5.12 — no dead ends on empty Habits and Trackers

    @Test func emptyHabitsOfferOneAndEmptyTrackersHaveNoEdit() throws {
        #expect(HabitsCard.addWords == "Add a habit")
        let cards = try build13Source("Sources/MiraFeatures/Today/TodayCards.swift")
        #expect(cards.contains("Button { addingHabit = true } label: { Text(HabitsCard.addWords).hitArea() }"))
        #expect(cards.contains(".sheet(isPresented: $addingHabit) { HabitEditSheet(habit: nil) }"))
        #expect(!TrackersHeader.showsEdit(trackers: 0))
        #expect(TrackersHeader.showsEdit(trackers: 1))
    }

    // MARK: 5.16 — the soft button is a step lighter than the card in dark themes

    static func luminance(_ hex: UInt32) -> Double {
        func ch(_ s: UInt32) -> Double {
            let c = Double((hex >> s) & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * ch(16) + 0.7152 * ch(8) + 0.0722 * ch(0)
    }
    static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    @Test func theSoftButtonStandsOffTheCardInEveryDarkTheme() throws {
        let dark = MiraPalette.themes.filter(\.dark)
        #expect(dark.count >= 4)
        for t in dark {
            let card = t.tokens["card"] ?? 0x2A2623
            let soft = MiraPalette.softButton(hover: false, dark: true, theme: t.id)
            let hover = MiraPalette.softButton(hover: true, dark: true, theme: t.id)
            #expect(Self.luminance(soft) > Self.luminance(card), "\(t.name): lighter than its card")
            #expect(Self.contrast(soft, card) >= 1.25, "\(t.name): \(Self.contrast(soft, card)) against its card")
            #expect(Self.luminance(hover) > Self.luminance(soft), "\(t.name): the pointer deepens it")
            // The old fill, paper2, was darker than the card: the bug.
            if let paper2 = t.tokens["paper2"] { #expect(Self.luminance(paper2) < Self.luminance(card)) }
        }
        let toast = try build13Source("Sources/MiraDesign/Toast.swift")
        #expect(toast.contains("case .soft: return MiraTheme.softButton\n"))
        #expect(toast.contains("case .soft: return MiraTheme.softButtonHover"))
    }

    // MARK: 5.23 — the last row scrolls clear of the +

    @Test func everyPageHasRoomUnderThePlus() throws {
        #expect(FloatingAdd.room(lift: 0) == FloatingAdd.pageRoom)
        for inset in [FloatingAdd.phoneInset, FloatingAdd.padInset] {
            for lift in [0, 44, 160, 320] as [CGFloat] {
                #expect(FloatingAdd.room(lift: lift) >= FloatingAdd.reach(inset: inset, lift: lift) + 8,
                        "inset \(inset), lifted \(lift): the last row ends above the button")
            }
        }
        let root = try build13Source("Sources/MiraFeatures/Root/RootView.swift")
        #expect(root.contains(".environment(\\.floatingAddRoom, showsFloatingAdd ? FloatingAdd.room(lift: addLift) : 0)"))
    }

    // MARK: 3.19 / 5.17 — nothing is cut across under the top bar

    @Test func pagesFadeIntoASolidTopBar() throws {
        #expect(TopBarEdge.fade > 0 && TopBarEdge.fade <= 8, "less than any page's own top padding")
        let root = try build13Source("Sources/MiraFeatures/Root/RootView.swift")
        #expect(root.components(separatedBy: ".topBarFill()").count - 1 == 2, "the iPhone's bar and the iPad's")
        #expect(root.contains(".fadesUnderTopBar(place != .notebook && !Device.isMac)"))
    }

    // MARK: 3.18 — the Watch says what it knows, and names habits whole

    @Test func theWatchSaysNothingElseInMira() throws {
        #expect(WatchNextWords.nothingElse == "Nothing else in Mira today")
        let watch = try build13Source("../../App/MiraWatch/MiraWatchApp.swift")
        #expect(!watch.contains("\"Nothing else today\""))
        #expect(watch.contains("Text(WatchNextWords.nothingElse)"))
        #expect(!watch.contains("ring.habit.title.split(separator: \" \").first"), "the whole name, not its first word")
        #expect(watch.contains(".lineLimit(2).multilineTextAlignment(.center)"))
        let face = try build13Source("../../App/MiraWatchWidgets/MiraComplications.swift")
        #expect(!face.contains("\"Nothing else today\""))
    }

    // MARK: 3.13 — Day closed's tick is a mark, not a control

    @Test func dayClosedHasAPlainTick() throws {
        let cards = try build13Source("Sources/MiraFeatures/Today/TodayCards.swift")
        let closed = try #require(cards.components(separatedBy: "private struct ClosedCard: View {").last?.components(separatedBy: "// MARK: - Schedule").first)
        #expect(closed.contains("LineIcon(.check, size: 18, weight: 2.4)"))
        #expect(closed.contains(".accessibilityHidden(true)"))
        #expect(!closed.contains("Check("), "no check box that does nothing")
        #expect(!closed.contains("HabitCheck("))
    }
}
#endif
