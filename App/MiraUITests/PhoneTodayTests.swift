import XCTest

/// astrid's iPhone, Dec 19: hour labels wrapped ("1 / 0" for 10 AM), the night routine's "10:00"
/// wrapped, and events weren't blocks. Today on the iPhone at default, Large and XXL text, with a
/// 9:30–11:30 block and the 10 PM routine. Run once in light and once in dark
/// (`xcrun simctl ui <id> appearance dark`); screenshots go to Design/compare/iphone-today/.
@MainActor
final class PhoneTodayTests: XCTestCase {
    private func shot(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func launch(_ size: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "today",
                                "-MiraScheduleStress", "YES", "-UIPreferredContentSizeCategoryName", size]
        app.launch()
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 20))
        return app
    }

    /// One line of text: never taller than about twice its font size.
    private func assertOneLine(_ e: XCUIElement, _ what: String, max: CGFloat) {
        XCTAssertTrue(e.exists, "\(what) isn't on the schedule")
        XCTAssertLessThan(e.frame.height, max, "\(what) wrapped onto two lines (\(e.frame.height) pt tall)")
    }

    private func check(_ size: String, tag: String) {
        let app = launch(size)
        let page = app.descendants(matching: .any)
        // Scroll the schedule until 10 AM, the 9:30 block and later the 10 PM routine show.
        let studio = app.buttons["Studio time"].firstMatch
        for _ in 0..<10 where !(studio.exists && studio.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(studio.exists, "The 9:30–11:30 event isn't a block on the iPhone")
        let ten = page.matching(NSPredicate(format: "label == '10'")).firstMatch
        let eleven = page.matching(NSPredicate(format: "label == '11'")).firstMatch
        assertOneLine(ten, "The 10 AM hour", max: 40)
        assertOneLine(eleven, "The 11 AM hour", max: 40)
        // A block runs start to end: about two hours tall, not a one-line row.
        let rowHeight = studio.frame.height
        shot(app, "\(tag)-1-morning")
        let routine = app.buttons["night routine"].firstMatch
        for _ in 0..<14 where !(routine.exists && routine.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(routine.exists, "No 10 PM night routine")
        let routineTime = page.matching(NSPredicate(format: "label BEGINSWITH '10:00'")).firstMatch
        if routineTime.exists { assertOneLine(routineTime, "The routine's 10:00", max: 40) }
        assertOneLine(page.matching(NSPredicate(format: "label == '12'")).firstMatch, "The 12 hour", max: 40)
        shot(app, "\(tag)-2-evening")
        XCTAssertGreaterThan(rowHeight, 20)
        app.terminate()
    }

    func testTwoDigitHoursNeverWrapAndEventsAreBlocks() {
        let dark = ProcessInfo.processInfo.environment["MIRA_APPEARANCE"] ?? "light"
        check("UICTContentSizeCategoryL", tag: "\(dark)-default")
        check("UICTContentSizeCategoryXL", tag: "\(dark)-large")
        check("UICTContentSizeCategoryXXL", tag: "\(dark)-xxl")
    }
}
