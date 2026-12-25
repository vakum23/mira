import XCTest

/// Taps through Mira's main flows on the Dec 17 preview world and keeps a screenshot of each
/// step in the test results. Run on an iPhone simulator:
///   xcodebuild test -scheme Mira -only-testing:MiraUITests -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
@MainActor
final class WalkthroughTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = true
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "The iPad has its own shell; see PadWalkthroughTests")
        app = XCUIApplication()
        // Toasts stay 12 s here: the test taps far slower than a person (debug builds only).
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraToastSeconds", "12"]
        app.launch()
    }

    private func shot(_ name: String, settle: Bool = true) {
        // Let page changes and cross-fades finish, so each picture shows one screen.
        if settle { Thread.sleep(forTimeInterval: 1.2) }
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func place(_ word: String) {
        // The middle place is "Mira", like the top switch's Mira, so it goes by its identifier.
        let button = word == "Ask Mira" ? app.buttons["tab.ask"].firstMatch
            : app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", word)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No \(word) in the bar")
        button.tap()
        // A tap in the first moment after launch can land while the first screen is still
        // settling; tab-bar places show as selected once they open, so tap once more if not.
        let selected = NSPredicate(format: "isSelected == true")
        if ["Today", "Calendar", "Vision", "Library"].contains(word),
           XCTWaiter.wait(for: [expectation(for: selected, evaluatedWith: button)], timeout: 2) != .completed {
            button.tap()
        }
    }

    func testPlacesOpen() {
        shot("01-today")
        // The bar's Mira place reads "Mira" to VoiceOver; place() finds it by its identifier.
        for word in ["Calendar", "Ask Mira", "Vision", "Library", "Inbox", "Search", "Settings", "Today"] {
            place(word)
            shot("02-\(word.lowercased())")
        }
    }

    func testAddTaskShowsOnTodayAndUndoRemovesIt() {
        // Build 10: on Today's Day the + adds an event; held, it offers Add anything.
        let plus = app.buttons["add.floating"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 5), "No + on Today")
        XCTAssertEqual(plus.label, "New event")
        plus.press(forDuration: 0.8)
        let anything = app.buttons["Say or write anything"].firstMatch
        XCTAssertTrue(anything.waitForExistence(timeout: 3), "Holding the + opened no menu")
        anything.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("water the ferns")
        shot("10-add-sheet")
        // + opens Add anything. Its button reads "Add"; the identifier tells it apart from the + button.
        app.buttons["capture.add"].firstMatch.tap()
        place("To do")
        XCTAssertTrue(app.staticTexts["water the ferns"].waitForExistence(timeout: 5), "New task not on Today")
        let undo = app.buttons["Undo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 3), "No Undo after adding")
        shot("11-added", settle: false)
        undo.tap()
        XCTAssertTrue(app.staticTexts["water the ferns"].waitForNonExistence(timeout: 3), "Undo left the task")
        shot("12-undone")
    }

    func testInboxAcceptFilesItem() {
        place("Inbox")
        shot("20-inbox")
        let accept = app.buttons["Accept"].firstMatch
        guard accept.waitForExistence(timeout: 5) else { return }
        // One card is on top with Accept; filing it brings the next one up.
        let filed = accept.label
        accept.tap()
        XCTAssertTrue(app.buttons[filed].waitForNonExistence(timeout: 5), "“\(filed)” is still waiting")
        shot("21-accepted")
    }

    func testCalendarPeriodsAndJump() {
        place("Calendar")
        for period in ["Week", "Month", "Year", "Day"] {
            app.buttons[period].firstMatch.tap()
            shot("30-calendar-\(period.lowercased())")
        }
        // The neighbour after the title: "Fri, Dec 18 ›".
        let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Next:")).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 5), "No next day button")
        next.tap()
        // The day title is a button (it opens the jump-to picker): "TOMORROW, Fri, Dec 18".
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Fri, Dec 18")).firstMatch.waitForExistence(timeout: 5),
                      "Next didn't move to Dec 18")
        shot("31-calendar-next-day")
    }

    /// Picks a Calendar view from the View sheet. Mira keeps the last one chosen, so a test that
    /// needs a view picks it.
    private func pickView(_ name: String) {
        let view = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "View:")).firstMatch
        XCTAssertTrue(view.waitForExistence(timeout: 5), "No View button")
        if view.label == "View: \(name)" { return }
        view.tap()
        let choice = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5), "No \(name) in the View sheet")
        choice.tap()
    }

    /// Audit, Dec 18: on the phone's month, the + on the picked day's card did nothing. Build 10:
    /// the page's floating + adds an event on the picked day.
    func testPhoneMonthPlusOpensANewPlanForThatDay() {
        place("Calendar")
        app.buttons["Month"].firstMatch.tap()
        pickView("Grid")
        let plus = app.buttons["add.floating"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 5), "No + on the month")
        XCTAssertEqual(plus.label, "New event")
        plus.tap()
        XCTAssertTrue(app.textFields["event.title"].waitForExistence(timeout: 5), "The + did nothing")
        shot("34-calendar-month-add")
    }

    /// The phone's week in Blocks: a strip of seven days and three days of hours. Picking Monday
    /// in the strip shows Monday to Wednesday (this view once crashed on fewer than seven days).
    func testPhoneWeekStripPicksTheDaysShown() {
        place("Calendar")
        app.buttons["Week"].firstMatch.tap()
        pickView("Schedule")
        let monday = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Monday 14")).firstMatch
        XCTAssertTrue(monday.waitForExistence(timeout: 5), "No week strip")
        shot("32-calendar-week-strip")
        monday.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Monday 14")).firstMatch.isSelected,
                      "Monday isn't picked")
        XCTAssertTrue(app.state == .runningForeground, "Mira closed")
        shot("33-calendar-week-monday")
    }

    func testVisionProjectsHabitsAnytime() {
        place("Vision")
        shot("40-projects")
        app.buttons["Habits"].firstMatch.tap()
        shot("41-habits")
        app.buttons["Anytime"].firstMatch.tap()
        shot("42-anytime")
        app.buttons["Projects"].firstMatch.tap()
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Of All the Stars")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5), "No first project card")
        first.tap()
        XCTAssertTrue(app.staticTexts["Of All the Stars"].waitForExistence(timeout: 5), "Project page didn't open")
        shot("43-project")
    }

    func testAskMiraAnswersASuggestion() {
        place("Ask Mira")
        let chip = app.buttons["What's left today?"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        let answer = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "things today")).firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 5), "No answer to What's left today?")
        shot("60-ask")
        let thinking = app.staticTexts["Thinking…"]
        XCTAssertFalse(thinking.waitForExistence(timeout: 1) && !thinking.waitForNonExistence(timeout: 20),
                       "Thinking… never went away")
        let times = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "12 PM: lunch")).firstMatch
        XCTAssertTrue(times.exists, "The answer lost its times after rewording")
        // The number it says is the number it lists, with "+N more" for the rest.
        let said = answer.label
        let total = said.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init).first ?? 0
        let listed = app.descendants(matching: .any).matching(identifier: "Ask line").count
        let more = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "\\+[0-9]+ more")).firstMatch
        let rest = more.exists ? Int(more.label.filter(\.isNumber)) ?? 0 : 0
        XCTAssertGreaterThan(listed, 0, "The answer lists nothing: \(said)")
        XCTAssertEqual(listed + rest, total, "The answer lists \(listed) things and \(rest) more but says: \(said)")
        shot("61-ask-settled")
    }

    func testSearchFindsTheVet() {
        place("Search")
        let field = app.textFields.firstMatch
        // Like the bar's places, a tap in the first moment after launch can land while Today settles.
        if !field.waitForExistence(timeout: 3) { place("Search") }
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Search didn't open")
        // On iPhone the keyboard waits for a tap, so it doesn't cover Jump to.
        field.tap()
        field.typeText("vet")
        let hit = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "vet")).firstMatch
        XCTAssertTrue(hit.waitForExistence(timeout: 5), "Search found nothing for vet")
        shot("70-search")
    }

    func testLibrarySections() {
        place("Library")
        for s in ["Notes", "Collections", "People", "Notebook"] {
            app.buttons[s].firstMatch.tap()
            shot("80-library-\(s.lowercased())")
        }
    }

    func testNotebookTypeAndParse() {
        place("Library")
        // Build 14, 5.47: the notebook's pencil is gone; a page opens from its row on the Notebook tab.
        app.buttons["Notebook"].firstMatch.tap()
        let open = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "the club, ")).firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 5), "No notebook page in Library")
        open.tap()
        let field = app.textFields["Type a line"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("call the vet friday at 10am\n")
        shot("50-notebook-typed")
        let parse = app.buttons["Parse"].firstMatch
        XCTAssertTrue(parse.waitForExistence(timeout: 5), "No Parse button")
        parse.tap()
        // Nothing is added until she's checked what Mira read.
        let add = app.buttons["Add to Mira"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 8), "No review before adding")
        XCTAssertTrue(app.staticTexts["Here's what I found"].exists)
        shot("51-notebook-review")
        add.tap()
        let filed = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Filed")).firstMatch
        XCTAssertTrue(filed.waitForExistence(timeout: 5), "Parse didn't file the line")
        shot("52-notebook-parsed")
    }
}
