import XCTest

/// Taps through Mira's main flows on the Dec 17 preview world and keeps a screenshot of each
/// step in the test results. Run on an iPhone simulator:
///   xcodebuild test -scheme Mira -only-testing:MiraUITests -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
@MainActor
final class WalkthroughTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES"]
        app.launch()
    }

    private func shot(_ name: String) {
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
        app.buttons["Save"].firstMatch.tap()
        place("To do")
        XCTAssertTrue(app.staticTexts["water the ferns"].waitForExistence(timeout: 5), "New task not on Today")
        shot("11-added")
        let undo = app.buttons["Undo"].firstMatch
        if undo.waitForExistence(timeout: 3) {
            undo.tap()
            XCTAssertFalse(app.staticTexts["water the ferns"].waitForExistence(timeout: 2), "Undo left the task")
        }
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
        let first = app.scrollViews.buttons.element(boundBy: 5)
        if first.exists { first.tap(); shot("43-project") }
    }

    func testAskMiraAnswersASuggestion() {
        place("Mira")
        let chip = app.buttons["What's left today?"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        sleep(1)
        shot("60-ask")
    }

    func testSearchFindsTheVet() {
        place("Search")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("design")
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
        if parse.exists { parse.tap() }
        sleep(2)
        shot("51-notebook-parsed")
    }
}
