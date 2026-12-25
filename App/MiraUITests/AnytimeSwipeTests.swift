import XCTest

/// Build 14 review, Q: on Vision › Anytime, swiping a task row ticked it (or showed its actions)
/// AND opened the task, 3 of 3 times: lifting the finger after the swipe also pressed the row's
/// name. A swipe must never open the task's card (the card has "Mark done").
/// Also W: the swipe's actions are Today and Delete, as "Pick a day" sits beside the row.
@MainActor
final class AnytimeSwipeTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-ApplePersistenceIgnoreState", "YES",
                                "-MiraOpen", "vision", "-MiraVisionTab", "anytime"]
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// The first Anytime row's "Pick a day", which tells us where the row is.
    private func firstRowsPickADay(_ app: XCUIApplication) -> XCUIElement {
        let pick = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Pick a day for ")).firstMatch
        XCTAssertTrue(pick.waitForExistence(timeout: 15), "No Anytime row with Pick a day")
        Thread.sleep(forTimeInterval: 1.0)   // let the page settle before dragging
        return pick
    }

    /// Drags sideways along the row's name, level with `pick`, by `dx` points.
    private func swipeRow(_ app: XCUIApplication, beside pick: XCUIElement, startX: CGFloat, dx: CGFloat) {
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let y = pick.frame.midY
        let start = origin.withOffset(CGVector(dx: startX, dy: y))
        let end = origin.withOffset(CGVector(dx: startX + dx, dy: y))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0)
    }

    private func assertNoCardOpened(_ app: XCUIApplication, _ what: String) {
        Thread.sleep(forTimeInterval: 1.2)   // a sheet would be up by now
        XCTAssertFalse(app.buttons["Mark done"].firstMatch.exists, "\(what) also opened the task's card")
        XCTAssertFalse(app.buttons["Mark not done"].firstMatch.exists, "\(what) also opened the task's card")
    }

    func testSwipingLeftShowsActionsWithoutOpeningTheTask() {
        let app = launch()
        let pick = firstRowsPickADay(app)
        // From just left of "Pick a day", on the row's name, well clear of the screen's edge.
        swipeRow(app, beside: pick, startX: pick.frame.minX - 40, dx: -160)
        shot(app, "anytime-swipe-left")
        assertNoCardOpened(app, "Swiping left")
        XCTAssertTrue(app.buttons["Delete"].firstMatch.waitForExistence(timeout: 3), "Swiping left didn't show Delete")
        XCTAssertFalse(app.buttons["Move"].firstMatch.exists, "Anytime's swipe still shows Move beside Pick a day")
    }

    func testSwipingRightTicksWithoutOpeningTheTask() {
        let app = launch()
        let pick = firstRowsPickADay(app)
        swipeRow(app, beside: pick, startX: pick.frame.minX - 160, dx: 150)
        shot(app, "anytime-swipe-right")
        assertNoCardOpened(app, "Swiping right")
    }
}
