import XCTest

/// Feature review part 1 on the iPad: a sheet and a half-typed line survive a turn (UI 1), and
/// Today reads well in light and dark, portrait and landscape.
@MainActor
final class TodayReviewTests: XCTestCase {
    override func tearDown() { XCUIDevice.shared.orientation = .portrait }

    private func shot(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "today"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 15))
        return app
    }

    func testTheTrackerSheetStaysOpenWhileTurning() {
        XCUIDevice.shared.orientation = .portrait
        let app = launch()
        shot(app, "1-portrait-top")
        // On an iPhone, Today's trackers sit under its Habits tab (Day · To do · Habits).
        if UIDevice.current.userInterfaceIdiom == .phone {
            let habits = app.buttons["Habits"].firstMatch
            XCTAssertTrue(habits.waitForExistence(timeout: 5), "No Habits tab on Today")
            habits.tap()
            XCTAssertTrue(app.staticTexts["Trackers"].firstMatch.waitForExistence(timeout: 5), "The Habits tab has no trackers")
        }
        let edit = app.buttons["Edit"].firstMatch
        // Scroll until Edit sits clear of the bottom bar: "hittable" alone can be true while the
        // bar covers it, and the tap then lands on the bar.
        let bottom = app.windows.firstMatch.frame.maxY - 140
        for _ in 0..<16 where !(edit.exists && edit.isHittable && edit.frame.maxY < bottom) { app.swipeUp(velocity: .slow) }
        shot(app, "2-portrait-trackers")
        XCTAssertTrue(edit.isHittable, "No Edit on the trackers card")
        edit.tap()
        let sheet = app.staticTexts["Yours, in the order they sit on Today."].firstMatch
        let opened = sheet.waitForExistence(timeout: 5)
        shot(app, "3-tracker-list-open")
        XCTAssertTrue(opened, "The tracker list didn't open")
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 2)
        shot(app, "4-landscape-still-open")
        XCTAssertTrue(sheet.exists, "Turning closed the tracker list")
        XCUIDevice.shared.orientation = .portrait
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(sheet.exists, "Turning back closed the tracker list")
    }
}
