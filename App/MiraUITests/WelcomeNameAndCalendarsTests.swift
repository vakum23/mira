import XCTest

/// astrid, Dec 19: the welcome asks your name, and brings only the calendars you pick (all off
/// to start), the same choice Settings › Connections shows. On the iPad in portrait and
/// landscape.
@MainActor
final class WelcomeNameAndCalendarsTests: XCTestCase {
    override func tearDown() { XCUIDevice.shared.orientation = .portrait }

    private func shot(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraShowWelcome", "YES"] + extra
        app.launch()
        XCTAssertTrue(app.staticTexts["Hello, I’m Mira."].waitForExistence(timeout: 12), "No welcome")
        return app
    }

    func testTheNameIsAskedAndRequired() {
        XCUIDevice.shared.orientation = .portrait
        let app = launch(["-MiraNoName", "YES"])
        app.buttons["Not now"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["What should I call you?"].waitForExistence(timeout: 5), "No name step")
        let field = app.textFields["Your name"].firstMatch
        XCTAssertTrue(field.exists, "No name field")
        let cont = app.buttons["Continue"].firstMatch
        XCTAssertFalse(cont.isEnabled, "Continue works with no name")
        XCTAssertFalse(app.buttons["Skip to Today"].isHittable, "The name step can be skipped")
        field.tap()
        field.typeText("   ")
        XCTAssertFalse(cont.isEnabled, "Continue works with only spaces")
        shot(app, "name-1-empty")
        field.typeText("Robin")
        XCTAssertTrue(cont.isEnabled, "Continue stays off with a name")
        shot(app, "name-2-typed")
        cont.tap()
        XCTAssertTrue(app.staticTexts["Nice to meet you, Robin. Pick the calendars you want in Mira."].waitForExistence(timeout: 5),
                      "The next step doesn't use the name")
        shot(app, "name-3-greeted")
        // Back again: the name is still there.
        app.buttons["Back"].firstMatch.tap()
        // Wait for the name step to come back before reading it (it raced the slide back).
        let back = app.textFields["Your name"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "Back didn't return to the name")
        XCTAssertEqual(back.value as? String, "Robin")
    }

    func testTheSavedNameIsFilledIn() {
        // As if Sign in with Apple (or an earlier welcome) gave Mira a first name.
        let app = launch(["-MiraName", "Sam"])
        app.buttons["Not now"].firstMatch.tap()
        let field = app.textFields["Your name"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "Sam", "The name Mira already has isn't filled in")
        XCTAssertTrue(app.buttons["Continue"].firstMatch.isEnabled)
    }

    private func switchValue(_ app: XCUIApplication, _ title: String) -> String? {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch.value as? String
    }

    private func checkCalendars(landscape: Bool) {
        XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
        let tag = landscape ? "landscape" : "portrait"
        let app = launch(["-MiraCalendarNotAsked", "YES"])
        app.buttons["Not now"].firstMatch.tap()
        // The name step slides in after Not now; tap its Continue once it's there.
        let cont = app.buttons["Continue"].firstMatch
        XCTAssertTrue(cont.waitForExistence(timeout: 5), "No name step after Not now")
        cont.tap()
        XCTAssertTrue(app.staticTexts["Bring your calendar?"].waitForExistence(timeout: 5))
        let connect = app.buttons["Connect calendars"].firstMatch
        XCTAssertTrue(connect.exists, "No Connect calendars")
        connect.tap()
        // Every calendar listed, by account, all off.
        let work = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Work'")).firstMatch
        XCTAssertTrue(work.waitForExistence(timeout: 5), "No calendar list after access")
        for t in ["Home", "Work", "Birthdays"] { XCTAssertEqual(switchValue(app, t), "Off", "\(t) didn't start off") }
        XCTAssertTrue(app.staticTexts["GMAIL"].exists && app.staticTexts["ICLOUD"].exists, "Calendars aren't grouped by account")
        XCTAssertTrue(app.buttons["Not now"].firstMatch.exists, "With none on, the button should say Not now")
        shot(app, "calendars-\(tag)-1-all-off")
        work.tap()
        XCTAssertEqual(switchValue(app, "Work"), "On")
        let bring = app.buttons["Bring 1 calendar"].firstMatch
        XCTAssertTrue(bring.waitForExistence(timeout: 3), "The button doesn't count the calendars")
        shot(app, "calendars-\(tag)-2-work-on")
        bring.tap()
        // On to Today.
        app.buttons["Skip to Today"].firstMatch.tap()
        // Welcome's own "Mira" button, if it shows; never the middle tab, which now reads "Mira" too
        // (build 11) and would leave Today.
        let mira = app.buttons.matching(NSPredicate(format: "label == 'Mira' AND identifier != 'tab.ask'")).firstMatch
        if mira.waitForExistence(timeout: 5) { mira.tap() }
        // The sample day's 4 events of its own, plus Work's "Team trivia": only Work came in.
        // The Schedule card's line now reads "5 events · 3 at a set time".
        let five = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "5 events ·")).firstMatch
        XCTAssertTrue(five.waitForExistence(timeout: 10), "Work's event isn't on Today")
        XCTAssertTrue(app.buttons["Team trivia"].firstMatch.exists || app.staticTexts["Team trivia"].firstMatch.exists, "No Team trivia from Work")
        shot(app, "calendars-\(tag)-3-today")
        app.buttons["Settings"].firstMatch.tap()
        let connections = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Connections'")).firstMatch
        XCTAssertTrue(connections.waitForExistence(timeout: 5))
        connections.tap()
        XCTAssertTrue(work.waitForExistence(timeout: 5))
        XCTAssertEqual(switchValue(app, "Work"), "On", "Settings doesn't show the welcome's choice")
        XCTAssertEqual(switchValue(app, "Home"), "Off", "Settings doesn't show the welcome's choice")
        shot(app, "calendars-\(tag)-4-settings")
    }

    func testCalendarsStartOffPortrait() { checkCalendars(landscape: false) }
    func testCalendarsStartOffLandscape() { checkCalendars(landscape: true) }
}
