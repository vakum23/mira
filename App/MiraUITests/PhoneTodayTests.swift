import XCTest

/// astrid's iPhone, Dec 19: hour labels wrapped ("1 / 0" for 10 AM), the night routine's "10:00"
/// wrapped, and events weren't blocks. Today on the iPhone at default, Large and XXL text, with a
/// 9:30–11:30 block and the 10 PM routine. Run once in light and once in dark
/// (`xcrun simctl ui <id> appearance dark`); screenshots go to Design/compare/iphone-today/.
@MainActor
final class PhoneTodayTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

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
        // At the sample time (2:20 PM) the morning is folded under "Earlier": open it, then
        // scroll until 10 AM and the 9:30 block show, and later the 10 PM routine.
        let earlier = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Earlier'")).firstMatch
        for _ in 0..<6 where !(earlier.exists && earlier.isHittable) { app.swipeUp(velocity: .slow) }
        // A tap during the cards' entrance can be lost: tap until it says "Hide earlier".
        let hide = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hide earlier'")).firstMatch
        for _ in 0..<4 where earlier.exists && !hide.exists { earlier.tap(); _ = hide.waitForExistence(timeout: 2) }
        shot(app, "\(tag)-0-unfolded")
        let studio = app.buttons["Studio time"].firstMatch
        for _ in 0..<10 where !(studio.exists && studio.isHittable) { app.swipeDown(velocity: .slow) }
        if !studio.exists {
            let dump = XCTAttachment(string: app.debugDescription); dump.name = "tree"; dump.lifetime = .keepAlways; add(dump)
        }
        XCTAssertTrue(studio.exists, "The 9:30–11:30 event isn't a block on the iPhone")
        let ten = page.matching(NSPredicate(format: "label == '10'")).firstMatch
        let eleven = page.matching(NSPredicate(format: "label == '11'")).firstMatch
        assertOneLine(ten, "The 10 AM hour", max: 40)
        assertOneLine(eleven, "The 11 AM hour", max: 40)
        // A block runs start to end: about two hours tall, not a one-line row. The title is a
        // button of its own, a line or two tall, so measure the block around it:
        // the smallest container that holds its title and no other entry.
        let block = app.otherElements.containing(.button, identifier: "Studio time").allElementsBoundByIndex
            .filter { block in
                // Other entries are buttons named by their titles. The "+1" chip that lists what's
                // at the same time (a menu, so a button inside a button) belongs to this block.
                let entries = block.buttons.allElementsBoundByIndex.filter { !$0.label.isEmpty && !$0.label.contains("more at this time") }
                return block.frame.contains(studio.frame) && entries.count <= 2
            }
            .min { $0.frame.height < $1.frame.height }
        if block == nil {
            let dump = XCTAttachment(string: app.debugDescription); dump.name = "tree-no-block"; dump.lifetime = .keepAlways; add(dump)
        }
        XCTAssertNotNil(block, "The 9:30–11:30 event has no block around its title")
        let blockFrame = block?.frame ?? studio.frame
        // 9:30 to 11:30 crosses the 10 and 11 o'clock lines.
        XCTAssertLessThan(blockFrame.minY, ten.frame.midY, "The block starts after 10 AM (\(blockFrame))")
        XCTAssertGreaterThan(blockFrame.maxY, eleven.frame.midY, "The block ends before 11 AM (\(blockFrame))")
        let rowHeight = blockFrame.height
        let hourGap = eleven.frame.midY - ten.frame.midY
        shot(app, "\(tag)-1-morning")
        let routine = app.buttons["night routine"].firstMatch
        for _ in 0..<14 where !(routine.exists && routine.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(routine.exists, "No 10 PM night routine")
        let routineTime = page.matching(NSPredicate(format: "label BEGINSWITH '10:00'")).firstMatch
        if routineTime.exists { assertOneLine(routineTime, "The routine's 10:00", max: 40) }
        assertOneLine(page.matching(NSPredicate(format: "label == '12'")).firstMatch, "The 12 hour", max: 40)
        shot(app, "\(tag)-2-evening")
        XCTAssertGreaterThan(rowHeight, hourGap, "The 9:30–11:30 block is shorter than an hour (\(rowHeight) pt tall, an hour is \(hourGap))")
        app.terminate()
    }

    func testTwoDigitHoursNeverWrapAndEventsAreBlocks() {
        let dark = ProcessInfo.processInfo.environment["MIRA_APPEARANCE"] ?? "light"
        check("UICTContentSizeCategoryL", tag: "\(dark)-default")
        check("UICTContentSizeCategoryXL", tag: "\(dark)-large")
        check("UICTContentSizeCategoryXXL", tag: "\(dark)-xxl")
    }
}
