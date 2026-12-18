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
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES"]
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
        let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", word)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No \(word) in the bar")
        button.tap()
    }

    func testPlacesOpen() {
        shot("01-today")
        for word in ["Calendar", "Mira", "Vision", "Library", "Inbox", "Search", "Settings", "Today"] {
            place(word)
            shot("02-\(word.lowercased())")
        }
    }

    func testAddTaskShowsOnTodayAndUndoRemovesIt() {
        app.buttons["Add"].firstMatch.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("water the ferns")
        shot("10-add-sheet")
        // A new item's button reads "Add"; the identifier tells it apart from Today's + button.
        app.buttons["editor.save"].firstMatch.tap()
        place("To do")
        XCTAssertTrue(app.staticTexts["water the ferns"].waitForExistence(timeout: 5), "New task not on Today")
        // The toast only stays a few seconds, so take its picture without waiting.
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
        let before = app.buttons.matching(identifier: "Accept").count
        accept.tap()
        XCTAssertEqual(app.buttons.matching(identifier: "Accept").count, before - 1)
        shot("21-accepted")
    }

    func testCalendarPeriodsAndJump() {
        place("Calendar")
        for period in ["Week", "Month", "Year", "Day"] {
            app.buttons[period].firstMatch.tap()
            shot("30-calendar-\(period.lowercased())")
        }
        app.buttons["Next"].firstMatch.tap()
        shot("31-calendar-next-day")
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
        place("Mira")
        let chip = app.buttons["What's left today?"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        let answer = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "things today")).firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 5), "No answer to What's left today?")
        shot("60-ask")
        let thinking = app.staticTexts["Thinking…"]
        XCTAssertFalse(thinking.waitForExistence(timeout: 1) && !thinking.waitForNonExistence(timeout: 20),
                       "Thinking… never went away")
        let times = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "12 PM: lunch")).firstMatch
        XCTAssertTrue(times.exists, "The answer lost its times after rewording")
        let count = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "8 things today")).firstMatch
        XCTAssertTrue(count.exists, "The answer no longer says how many things are left")
        shot("61-ask-settled")
    }

    func testSearchFindsTheVet() {
        place("Search")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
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
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Today's page")).firstMatch.tap()
        let field = app.textFields["Write a line"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("call the vet friday at 10am\n")
        shot("50-notebook-typed")
        let parse = app.buttons["Parse"].firstMatch
        XCTAssertTrue(parse.waitForExistence(timeout: 5), "No Parse button")
        parse.tap()
        let filed = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Filed")).firstMatch
        XCTAssertTrue(filed.waitForExistence(timeout: 5), "Parse didn't file the line")
        shot("51-notebook-parsed")
    }
}
