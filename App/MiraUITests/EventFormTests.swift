import XCTest

/// New event and Edit event (build 9): from Calendar's New event, by holding an empty hour, and by
/// tapping an event. On the sample day (Dec 17), with Home and Work calendars that take changes
/// and Birthdays, which doesn't. Runs on iPhone and iPad.
@MainActor
final class EventFormTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { XCUIDevice.shared.orientation = .portrait }

    private func shot(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func launch(_ open: String = "calendar", _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", open, "-MiraToastSeconds", "12",
                                "-MiraCalPeriod", "day", "-MiraCalStyle", "Blocks"] + extra
        app.launch()
        return app
    }

    private func openNew(_ app: XCUIApplication) {
        // Build 10: New event is the page's floating +.
        let new = app.buttons["add.floating"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 15), "No + in Calendar")
        XCTAssertEqual(new.label, "New event")
        new.tap()
        XCTAssertTrue(app.textFields["event.title"].waitForExistence(timeout: 5), "The form didn't open")
    }

    private func value(_ app: XCUIApplication, _ id: String) -> String { app.buttons[id].firstMatch.value as? String ?? "" }

    func testAddAnEventAndUndoIt() {
        let app = launch()
        openNew(app)
        shot(app, "event-1-new")
        app.buttons["event.save"].tap()
        XCTAssertTrue(app.staticTexts["Give it a name."].waitForExistence(timeout: 3), "An event was added with no title")
        app.textFields["event.title"].tap()
        app.textFields["event.title"].typeText("Pottery class")
        app.buttons["event.starts.time"].firstMatch.tap()
        XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 3) || app.pickers.firstMatch.exists, "No time wheel")
        shot(app, "event-2-time")
        app.buttons["event.starts.day"].firstMatch.tap()
        shot(app, "event-3-day")
        app.buttons["event.starts.day"].firstMatch.tap()
        app.swipeUp(velocity: .slow)
        shot(app, "event-4-rest")
        for field in ["Pick a calendar", "No alert"] {
            XCTAssertTrue(app.buttons[field].firstMatch.exists, "No \(field)")
        }
        app.buttons["event.save"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Added to'")).firstMatch.waitForExistence(timeout: 5))
        let made = app.buttons["Pottery class"].firstMatch
        XCTAssertTrue(made.waitForExistence(timeout: 5) || app.staticTexts["Pottery class"].exists, "It isn't on the day")
        app.buttons["Undo"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(app.buttons["Pottery class"].exists, "Undo left it there")
    }

    func testAllDayHidesTheTimes() {
        let app = launch()
        openNew(app)
        XCTAssertTrue(app.buttons["event.ends.time"].firstMatch.exists)
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'All day'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["event.ends.time"].firstMatch.waitForNonExistence(timeout: 3), "All day still shows a time")
        XCTAssertTrue(app.buttons["event.ends.day"].firstMatch.exists)
        shot(app, "event-5-all-day")
    }

    func testHoldingAnEmptyHourFillsInTheTime() {
        for (place, tag) in [("calendar", "calendar"), ("today", "today")] {
            let app = launch(place)
            if place == "today" { XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 15)) }
            else { XCTAssertTrue(app.buttons["add.floating"].firstMatch.waitForExistence(timeout: 15)) }
            app.swipeUp(velocity: .slow)
            let title = app.textFields["event.title"]
            // Holds down the page until one lands on an empty hour, not on an event. The hours
            // sit right of the hour numbers: on iPad the day is a column with pencil notes and
            // cards beside it, so a spot by the page's width can miss the day.
            // The schedule opens near now (2:20 PM on the sample day, build 13), so the morning's
            // hours are folded away and the day can end above the bottom of the screen: hold
            // beside the hour numbers that are shown, just under each one, until one is empty.
            let window = app.windows.firstMatch.frame
            let hours = (1...12).map { h in app.staticTexts.matching(NSPredicate(format: "label == %@", "\(h)")).firstMatch }
                .filter { $0.exists && $0.frame.minY > window.height * 0.12 && $0.frame.maxY < window.height * 0.85 }
            XCTAssertFalse(hours.isEmpty, "No hours shown on \(place)")
            for hour in hours where !title.exists {
                let spot = CGVector(dx: (hour.frame.maxX + 70) / window.width, dy: (hour.frame.midY + 14) / window.height)
                app.coordinate(withNormalizedOffset: spot).press(forDuration: 0.8)
                _ = title.waitForExistence(timeout: 1.5)
            }
            XCTAssertTrue(title.exists, "Holding an empty hour on \(place) did nothing")
            XCTAssertFalse(value(app, "event.starts.time").isEmpty)
            shot(app, "event-6-held-\(tag)")
            app.terminate()
        }
    }

    func testAnExistingEventOpensToEditAndAsksBeforeDeleting() {
        let app = launch("today")
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 15))
        // Work's event at 9 PM on the sample day.
        let trivia = app.buttons["Team trivia"].firstMatch
        // Clear of the tab bar too: a tap there lands on the bar (it opened Ask Mira).
        let bar = app.buttons["Today"].firstMatch.frame.minY
        for _ in 0..<8 where !(trivia.exists && trivia.isHittable && trivia.frame.maxY < bar - 12) {
            app.swipeUp(velocity: .slow)
        }
        // Let the page stop: a tap on a page still gliding only stops it.
        Thread.sleep(forTimeInterval: 1.2)
        trivia.tap()
        XCTAssertTrue(app.staticTexts["Edit event"].waitForExistence(timeout: 5), "It didn't open to edit")
        XCTAssertEqual(value(app, "event.starts.time"), "9 PM")
        shot(app, "event-7-edit")
        app.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Delete “Team trivia”?"].waitForExistence(timeout: 5), "It didn't ask first")
        shot(app, "event-8-delete")
        app.buttons.matching(identifier: "Delete").allElementsBoundByIndex.last { $0.isHittable }?.tap()
        XCTAssertTrue(app.staticTexts["Deleted Team trivia"].waitForExistence(timeout: 5))
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Team trivia"].firstMatch.waitForExistence(timeout: 5), "Undo didn't bring it back")
    }

    /// Build 9: Delete is a plain word, and the build 8 check's first tap beside it missed. A tap a
    /// little under the word opens the confirm the first time.
    func testDeleteAnswersTheFirstTapNearIt() {
        let app = launch("today")
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 15))
        let trivia = app.buttons["Team trivia"].firstMatch
        // Clear of the tab bar too: a tap there lands on the bar (it opened Ask Mira).
        let bar = app.buttons["Today"].firstMatch.frame.minY
        for _ in 0..<8 where !(trivia.exists && trivia.isHittable && trivia.frame.maxY < bar - 12) {
            app.swipeUp(velocity: .slow)
        }
        // Let the page stop: a tap on a page still gliding only stops it.
        Thread.sleep(forTimeInterval: 1.2)
        trivia.tap()
        XCTAssertTrue(app.staticTexts["Edit event"].waitForExistence(timeout: 5), "It didn't open to edit")
        let delete = app.buttons["event.delete"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        // The tap area reaches 44 points each way, well past the word itself.
        XCTAssertGreaterThanOrEqual(delete.frame.height, 44, "Delete's tap area is \(delete.frame.height) tall")
        delete.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        XCTAssertTrue(app.staticTexts["Delete “Team trivia”?"].waitForExistence(timeout: 3), "The first tap near Delete missed")
    }

    /// Largest text and, on iPad, both ways round: every part is still there to reach.
    func testTheFormFitsAtTheLargestTextAndTurned() {
        let app = launch("calendar", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        openNew(app)
        shot(app, "event-9-largest")
        XCTAssertTrue(app.buttons["event.save"].isHittable, "Add isn't reachable at the largest text")
        XCTAssertLessThanOrEqual(app.buttons["event.save"].frame.maxX, app.windows.firstMatch.frame.maxX, "The form is wider than the screen")
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1.5)
        shot(app, "event-10-landscape")
        XCTAssertTrue(app.buttons["event.save"].isHittable, "Add isn't reachable turned")
    }

    /// With calendar access not given, the event stays in Mira and only shows what Mira keeps.
    func testWithNoCalendarItStaysInMira() {
        let app = launch("calendar", ["-MiraCalendarNotAsked", "YES"])
        openNew(app)
        XCTAssertFalse(app.buttons["Pick a calendar"].exists)
        XCTAssertFalse(app.buttons["No alert"].exists)
        app.textFields["event.title"].typeText("Picnic")
        shot(app, "event-11-in-mira")
        app.buttons["event.save"].tap()
        XCTAssertTrue(app.buttons["Picnic"].firstMatch.waitForExistence(timeout: 5) || app.staticTexts["Picnic"].exists, "It wasn't kept")
    }
}
