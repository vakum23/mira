import XCTest

/// astrid, Dec 19: Today's events are blocks spanning start to end. The hard cases from
/// -MiraScheduleStress (three overlapping, 15 minutes, a long title, all day, past midnight)
/// in portrait, landscape and turning, and with the largest text.
@MainActor
final class ScheduleBlocksTests: XCTestCase {
    override func tearDown() { XCUIDevice.shared.orientation = .portrait }

    private func shot(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "today",
                                "-MiraScheduleStress", "YES"] + extra
        app.launch()
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 15))
        return app
    }

    private func walk(_ app: XCUIApplication, _ tag: String) {
        shot(app, "\(tag)-1-top")
        app.swipeUp(velocity: .slow)
        shot(app, "\(tag)-2-midday")
        app.swipeUp(velocity: .slow)
        shot(app, "\(tag)-3-afternoon")
        app.swipeUp(velocity: .slow)
        shot(app, "\(tag)-4-evening")
    }

    /// Taps "Earlier" until it says "Hide earlier": a tap during the cards' entrance can be lost.
    private func unfoldEarlier(_ app: XCUIApplication) {
        let earlier = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Earlier'")).firstMatch
        let hide = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hide earlier'")).firstMatch
        XCTAssertTrue(earlier.waitForExistence(timeout: 5), "No Earlier fold on the iPhone's schedule")
        for _ in 0..<6 where !(earlier.exists && earlier.isHittable) { app.swipeUp(velocity: .slow) }
        for _ in 0..<4 where earlier.exists && !hide.exists { earlier.tap(); _ = hide.waitForExistence(timeout: 2) }
        XCTAssertTrue(hide.exists, "Earlier didn't open")
    }

    func testBlocksPortraitLandscapeAndTurning() {
        XCUIDevice.shared.orientation = .portrait
        let app = launch()
        // On an iPhone the morning before the last hour folds under "Earlier" (at the sample
        // time, 2:20 PM, all of these but design review): open it, as she would.
        if UIDevice.current.userInterfaceIdiom == .phone { unfoldEarlier(app) }
        // Every event is still there to tap, overlapping ones included.
        for t in ["Budget review", "Call the landlord", "Pick up the dry cleaning", "Quick check-in", "design review"] {
            XCTAssertTrue(app.buttons[t].firstMatch.exists || app.staticTexts[t].firstMatch.exists, "\(t) isn't on the schedule")
        }
        walk(app, "portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1.5)
        for _ in 0..<4 { app.swipeDown() }
        walk(app, "landscape")
        for o in [UIDeviceOrientation.portrait, .landscapeRight, .portrait, .landscapeLeft, .portrait] {
            XCUIDevice.shared.orientation = o
            Thread.sleep(forTimeInterval: 1.2)
        }
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 5), "Today froze after turning")
        // Tapping a block opens its editor, as before.
        let design = app.buttons["design review"].firstMatch
        for _ in 0..<6 where !(design.exists && design.isHittable) { app.swipeUp(velocity: .slow) }
        design.tap()
        XCTAssertTrue(app.buttons["Edit"].firstMatch.waitForExistence(timeout: 5),
                      "Tapping an event block didn't open it")
        shot(app, "portrait-5-opened")
    }

    func testBlocksWithTheLargestText() {
        XCUIDevice.shared.orientation = .portrait
        let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        walk(app, "largetext")
    }
}
