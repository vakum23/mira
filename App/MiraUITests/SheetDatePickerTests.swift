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

    /// Today › Habits, then the "reading" habit's circle for Tue, Dec 15: its day total opens.
    private func openReadingTotal(_ app: XCUIApplication) {
        let circle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Set reading’s total for", "Dec 15")).firstMatch
        if !circle.waitForExistence(timeout: 2) { openReadingPage(app) }
        XCTAssertTrue(circle.waitForExistence(timeout: 5), "No day circle for reading")
        bringIntoView(app, circle)
        circle.tap()
        XCTAssertTrue(app.buttons["Save"].firstMatch.waitForExistence(timeout: 5), "The day's total didn't open")
        // The total field takes the keyboard as the sheet opens; let the sheet finish rising with it.
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 3)
        Thread.sleep(forTimeInterval: 0.8)
    }

    private func openReadingPage(_ app: XCUIApplication) {
        // iPhone: Today's Habits tab. iPad shows Today in columns, its habits further down.
        let habits = app.buttons["Habits"].firstMatch
        let reading = app.buttons["reading"].firstMatch
        if habits.waitForExistence(timeout: 10) {
            habits.tap()
            if !reading.waitForExistence(timeout: 5) { habits.tap() }   // the first tap can land while Today settles
        }
        XCTAssertTrue(reading.waitForExistence(timeout: 10), "No reading habit on Today")
        bringIntoView(app, reading)
        // Open the amount habit; its page has "This week".
        reading.tap()
    }

    /// Scrolls until `el` sits well inside the window, clear of the edges and the tab bar.
    private func bringIntoView(_ app: XCUIApplication, _ el: XCUIElement) {
        let h = app.windows.firstMatch.frame.height
        for _ in 0..<12 {
            if el.exists, el.isHittable, el.frame.midY > h * 0.15, el.frame.midY < h * 0.7 {
                Thread.sleep(forTimeInterval: 0.8)   // let the scroll come to rest before a press
                return
            }
            if el.exists, el.frame.midY < h * 0.15 { app.swipeDown(velocity: .slow) } else { app.swipeUp(velocity: .slow) }
        }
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
        shot(app, "after-pick")
    }

    func testDayTotalSavesForThePickedDayAfterThePickerCloses() {
        let app = launch("today")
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
        let app = launch("today")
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
        let app = launch("today")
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
        // iPhone shows To do on its own; iPad shows the list beside the schedule.
        let todo = app.buttons["To do"].firstMatch
        if todo.waitForExistence(timeout: 10) { todo.tap() }
        // The list row, not its mention in Plan my day.
        let combined = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "cat food for nebula, petco")).firstMatch
        let row = combined.waitForExistence(timeout: 5) ? combined
            : app.staticTexts.matching(NSPredicate(format: "label == %@", "cat food for nebula")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No sample task in To do")
        bringIntoView(app, row)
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

    /// The task form: pick a day, then Save still saves where it's drawn.
    func testTaskFormStillTakesTapsAfterThePickerCloses() {
        let app = launch("today")
        // iPhone shows To do on its own; iPad shows the list beside the schedule.
        let todo = app.buttons["To do"].firstMatch
        if todo.waitForExistence(timeout: 10) { todo.tap() }
        // The list row, not its mention in Plan my day.
        let combined = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "cat food for nebula, petco")).firstMatch
        let row = combined.waitForExistence(timeout: 5) ? combined
            : app.staticTexts.matching(NSPredicate(format: "label == %@", "cat food for nebula")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No sample task in To do")
        bringIntoView(app, row)
        // A tap opens the task; its Edit opens the form. (iPad's Today has other Edit buttons, such
        // as the habits card's, so take the one that came with the task.)
        let edits = app.buttons.matching(NSPredicate(format: "label == 'Edit'"))
        let before = Set(edits.allElementsBoundByIndex.map { NSCoder.string(for: $0.frame) })
        row.tap()
        var edit: XCUIElement?
        for _ in 0..<10 where edit == nil {
            edit = edits.allElementsBoundByIndex.first { !before.contains(NSCoder.string(for: $0.frame)) && $0.isHittable }
            if edit == nil { Thread.sleep(forTimeInterval: 0.5) }
        }
        XCTAssertNotNil(edit, "No Edit on the task")
        edit?.tap()
        let save = app.buttons["editor.save"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 10), "The task form didn't open")
        pick(app, "Sat, Dec 12")
        XCTAssertTrue(save.isHittable, "Save is out of reach after the picker closed")
        save.tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: save)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.buttons["Previous month"].exists, "Save opened the month instead of saving")
    }

    /// The event form: pick the start day, then Save still saves where it's drawn.
    func testEventFormStillTakesTapsAfterThePickerCloses() {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "calendar", "-MiraToastSeconds", "3",
                                "-MiraCalPeriod", "day", "-MiraCalStyle", "Blocks"]
        app.launch()
        let new = app.buttons["add.floating"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 15), "No + in Calendar")
        new.tap()
        let title = app.textFields["event.title"].firstMatch
        // A tap in the first moment after launch can land while Calendar settles: tap once more.
        if !title.waitForExistence(timeout: 3) { new.tap() }
        XCTAssertTrue(title.waitForExistence(timeout: 5), "The form didn't open")
        title.tap()
        title.typeText("picker check")
        let day = app.buttons["event.starts.day"].firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 3))
        day.tap()
        let dec12 = app.buttons["Sat, Dec 12"].firstMatch
        XCTAssertTrue(dec12.waitForExistence(timeout: 5), "No Dec 12 in the month")
        dec12.tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["Previous month"].firstMatch)
        waitForExpectations(timeout: 5)
        Thread.sleep(forTimeInterval: 0.8)
        XCTAssertEqual(day.value as? String, "Sat, Dec 12", "The picked day didn't stick")
        let save = app.buttons["event.save"].firstMatch
        save.tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
    }
}
