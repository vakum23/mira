import XCTest

/// Build 13, auditor 5.1 and 5.2: a sheet with an inline date picker. Open the picker, choose a
/// day, let it close, then tap Save or Cancel where it's drawn. Before the fix the sheet stepped
/// down to a shorter height when the picker closed and touches kept landing on the taller layout:
/// Save picked a date, Cancel picked another, and the sheet couldn't be saved or closed. Also:
/// a day's total can't be set for a day still to come. On the sample day (Dec 17).
@MainActor
final class SheetDatePickerTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func launch(_ open: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", open, "-MiraToastSeconds", "3"]
        app.launch()
        return app
    }

    /// Vision › Habits, then the "reading" habit's circle for Tue, Dec 15: its day total opens.
    private func openReadingTotal(_ app: XCUIApplication) {
        let habits = app.buttons["Habits"].firstMatch
        XCTAssertTrue(habits.waitForExistence(timeout: 15), "No Habits tab")
        habits.tap()
        let circle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Set reading’s total for", "Dec 15")).firstMatch
        for _ in 0..<6 where !(circle.exists && circle.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(circle.waitForExistence(timeout: 5), "No day circle for reading")
        circle.tap()
        XCTAssertTrue(app.buttons["Save"].firstMatch.waitForExistence(timeout: 5), "The day's total didn't open")
    }

    /// Opens the sheet's date picker and picks `label`; waits for the month to close.
    private func pick(_ app: XCUIApplication, _ label: String) {
        let open = app.buttons["Pick a date"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 5), "No date button")
        open.tap()
        let day = app.buttons[label].firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 5), "No \(label) in the month")
        day.tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.buttons["Previous month"].firstMatch)
        waitForExpectations(timeout: 5)
        Thread.sleep(forTimeInterval: 0.8)   // the sheet settles
    }

    func testDayTotalSavesForThePickedDayAfterThePickerCloses() {
        let app = launch("vision")
        openReadingTotal(app)
        pick(app, "Sat, Dec 12")
        let field = app.textFields.matching(NSPredicate(format: "label BEGINSWITH 'Total for'")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        XCTAssertTrue(field.label.contains("Dec 12"), "The picked day didn't stick: \(field.label)")
        field.tap()
        if let v = field.value as? String, !v.isEmpty, v != "0" {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: v.count))
        }
        field.typeText("7")
        shot(app, "total-1-before-save")
        let save = app.buttons["Save"].firstMatch
        save.tap()
        let closed = NSPredicate(format: "exists == false")
        expectation(for: closed, evaluatedWith: save)
        waitForExpectations(timeout: 5)
        // The month must not have opened from the tap (it picked a date before the fix).
        XCTAssertFalse(app.buttons["Previous month"].exists, "Save opened the month instead of saving")

        // It saved for Dec 12: open again, pick Dec 12, and the total reads 7.
        openReadingTotal(app)
        pick(app, "Sat, Dec 12")
        let again = app.textFields.matching(NSPredicate(format: "label BEGINSWITH 'Total for'")).firstMatch
        XCTAssertEqual(again.value as? String, "7", "The total wasn't saved for the picked day")
        shot(app, "total-2-saved")
    }

    func testCancelClosesAfterThePickerCloses() {
        let app = launch("vision")
        openReadingTotal(app)
        pick(app, "Sat, Dec 12")
        let cancel = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.exists)
        cancel.tap()
        let closed = NSPredicate(format: "exists == false")
        expectation(for: closed, evaluatedWith: app.buttons["Save"].firstMatch)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.buttons["Previous month"].exists, "Cancel opened the month instead of closing")
    }

    /// 5.2: a day's total is for a day that has happened.
    func testDaysToComeCantBePicked() {
        let app = launch("vision")
        openReadingTotal(app)
        app.buttons["Pick a date"].firstMatch.tap()
        let tomorrow = app.buttons["Tomorrow"].firstMatch
        XCTAssertTrue(tomorrow.waitForExistence(timeout: 5))
        XCTAssertFalse(tomorrow.isEnabled, "A day still to come can be picked")
        XCTAssertFalse(app.buttons["Thu, Dec 31"].firstMatch.isEnabled, "Dec 31 can be picked")
        XCTAssertTrue(app.buttons["Yesterday"].firstMatch.isEnabled)
    }

    /// Move to: pick a day, then the sheet's own buttons still work where they're drawn.
    func testMoveToStillTakesTapsAfterThePickerCloses() {
        let app = launch("today")
        let row = app.staticTexts["wedding guest dress"].firstMatch
        for _ in 0..<6 where !(row.exists && row.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(row.waitForExistence(timeout: 15), "No sample task on Today")
        row.press(forDuration: 1.0)
        let move = app.buttons["Move to…"].firstMatch
        XCTAssertTrue(move.waitForExistence(timeout: 5), "No Move to… in the menu")
        move.tap()
        pick(app, "Sat, Dec 12")
        let cancel = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 3), "No Cancel on Move to")
        cancel.tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["Previous month"].firstMatch)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(cancel.exists && cancel.isHittable, "Move to didn't close")
    }
}
