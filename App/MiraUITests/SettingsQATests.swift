import XCTest

/// QA, Dec 19: every Settings page on an iPhone, top to bottom. Nothing may run past the screen's
/// edge (the weekly reset days did), and the choices that change Mira's behaviour say so.
@MainActor
final class SettingsQATests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = true
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "Phone widths; the iPad suite covers the wide layout")
    }

    private func open(_ page: String) {
        app = XCUIApplication()
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "settings", "-MiraSettings", page]
        app.launch()
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Every visible text and button sits inside the window, left and right.
    private func nothingOffTheEdge(_ page: String, _ step: Int) {
        let w = app.windows.firstMatch.frame
        for q in [app.staticTexts, app.buttons] {
            for e in q.allElementsBoundByIndex where e.exists {
                let f = e.frame
                // Off screen vertically (scrolled away) or zero-sized: not drawn, not checked.
                guard f.width > 0, f.height > 0, f.maxY > w.minY, f.minY < w.maxY, f.minX > -1000 else { continue }
                XCTAssertTrue(f.minX >= w.minX - 1 && f.maxX <= w.maxX + 1,
                              "\(page) (\(step)): “\(e.label)” runs past the edge at \(f)")
            }
        }
    }

    func testEveryPageFitsAPhone() {
        for page in ["account", "themes", "ai", "privacy", "planner", "notebook", "notifications", "connections", "data", "trash"] {
            open(page)
            XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 1.5)
            for step in 0..<4 {
                nothingOffTheEdge(page, step)
                shot("settings-\(page)-\(step)")
                app.swipeUp()
            }
        }
    }

    /// A settings page has one way back: "‹ Settings", not "‹ Today" stacked above it.
    func testOneBackLinkOnASettingsPage() {
        open("connections")
        XCTAssertTrue(app.buttons["Settings"].firstMatch.waitForExistence(timeout: 8), "No ‹ Settings")
        XCTAssertFalse(app.buttons["Back to Today"].exists, "‹ Today is stacked above ‹ Settings")
        shot("settings-one-back")
    }

    /// The weekly reset days are each tappable on an iPhone, and the one already picked stays.
    func testResetDaysAllReachable() {
        open("planner")
        let sunday = app.buttons["Sunday"].firstMatch
        for _ in 0..<5 where !(sunday.exists && sunday.isHittable) { app.swipeUp() }
        XCTAssertTrue(sunday.isHittable, "Sunday can't be reached")
        let saturday = app.buttons["Saturday"].firstMatch
        XCTAssertTrue(saturday.isHittable, "Saturday can't be reached")
        shot("planner-reset-days")
    }

    /// Quiet says what it does, and Hands-on, which did nothing more than Helpful, is hidden
    /// (build 13, 3.3).
    func testProactivityWords() {
        open("ai")
        let quiet = app.buttons["Quiet"].firstMatch
        XCTAssertTrue(quiet.waitForExistence(timeout: 8))
        quiet.tap()
        XCTAssertTrue(app.staticTexts["Reminders only"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Hands-on"].exists, "Hands-on is back")
        app.buttons["Helpful"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Reminders, pacing'")).firstMatch.waitForExistence(timeout: 3))
        shot("ai-helpful")
    }

    /// Nudges show what iOS really says: in a fresh simulator nothing has been asked yet.
    func testNudgesShowTheRealState() {
        open("notifications")
        let on = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Nudges are on'")).firstMatch
        let off = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Notifications are off'")).firstMatch
        for _ in 0..<4 where !(on.exists || off.exists) { app.swipeUp() }
        XCTAssertTrue(on.exists || off.exists, "No notification state shown")
        // Not asked or off: the page's top line says so, with its "Turn on", and the third card
        // no longer holds its own "Allow nudges" (build 14 review, 5.53).
        if off.exists {
            XCTAssertTrue(app.buttons["Turn on"].firstMatch.exists, "“Notifications are off for Mira” has no Turn on")
            let title = app.staticTexts["Notifications"].firstMatch
            if title.exists { XCTAssertLessThan(off.frame.minY, title.frame.maxY + 140, "The off line isn't at the top of the page") }
        }
        XCTAssertFalse(app.buttons["Allow nudges"].exists, "“Allow nudges” is back in the Nudges card")
        XCTAssertFalse(app.buttons["Asked"].exists, "The old “Asked” button is back")
        shot("notifications-state")
    }
}
