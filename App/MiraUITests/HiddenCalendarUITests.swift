import XCTest

/// astrid, Dec 19: a calendar switched off in Settings › Connections left its event on Today.
/// Switching Work off takes its event off Today at once, in landscape and in portrait.
@MainActor
final class HiddenCalendarUITests: XCTestCase {
    override func tearDown() { XCUIDevice.shared.orientation = .portrait }

    private func shot(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    func testASwitchedOffCalendarLeavesToday() {
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "today"]
        app.launch()
        // The sample day has 4 events of its own plus Work's "Team trivia" at 9 PM.
        // Only the events are counted here: the sample day's tasks change as the sample does.
        func counted(_ n: Int) -> XCUIElement {
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "\(n) events ·")).firstMatch
        }
        let five = counted(5)
        XCTAssertTrue(five.waitForExistence(timeout: 15), "The Work event isn't counted on Today to begin with")
        shot(app, "hidden-1-before")

        app.buttons["Settings"].firstMatch.tap()
        let connections = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Connections'")).firstMatch
        XCTAssertTrue(connections.waitForExistence(timeout: 5), "No Connections in Settings")
        connections.tap()
        let work = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Work'")).firstMatch
        XCTAssertTrue(work.waitForExistence(timeout: 5), "No Work calendar switch")
        work.tap()
        shot(app, "hidden-2-switched-off")

        app.buttons["Today"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(counted(4).waitForExistence(timeout: 5), "A switched-off calendar's event still counts on Today (landscape)")
        XCTAssertFalse(app.staticTexts["Team trivia"].exists)
        shot(app, "hidden-3-today-landscape")

        XCUIDevice.shared.orientation = .portrait
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(counted(4).waitForExistence(timeout: 5), "A switched-off calendar's event still counts on Today (portrait)")
        shot(app, "hidden-4-today-portrait")
    }
}
