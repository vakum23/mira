import XCTest

/// astrid, Dec 19: on iPad in portrait the Schedule is full width with everything else under it
/// (prototype padP). Her own sizing (Schedule about two thirds wide, the rest beside it) is
/// landscape only. Turning the iPad back and forth must not freeze Today.
@MainActor
final class PadPortraitTodayTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        // The iPad's side-by-side Today; the iPhone shows Day | To do as tabs instead.
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPad only")
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "today"]
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1.2)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// The Today tasks card's count line ("6 on your list · 1 done", DayCountWords.list): where it
    /// sits says which layout is showing.
    private var tasksLine: XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]+ (on your list.*|done)$")).firstMatch
    }

    private func turn(_ o: UIDeviceOrientation) {
        XCUIDevice.shared.orientation = o
        Thread.sleep(forTimeInterval: 1.5)
        // The simulator sometimes keeps the old orientation when asked for one it was in
        // before; nudge it through the other side.
        let f = app.windows.firstMatch.frame
        if o.isLandscape, f.width < f.height {
            XCUIDevice.shared.orientation = o == .landscapeLeft ? .landscapeRight : .landscapeLeft
            Thread.sleep(forTimeInterval: 1.5)
        } else if o.isPortrait, f.width > f.height {
            XCUIDevice.shared.orientation = .portraitUpsideDown
            Thread.sleep(forTimeInterval: 1)
            XCUIDevice.shared.orientation = .portrait
            Thread.sleep(forTimeInterval: 1.5)
        }
    }

    func testPortraitScheduleIsFullWidthAndLandscapeKeepsItsSide() {
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        let schedule = app.staticTexts["Schedule"].firstMatch
        XCTAssertTrue(schedule.waitForExistence(timeout: 15), "No Schedule on Today")
        shot("portrait-top")

        // Portrait: the tasks card starts at the left edge, under the Schedule.
        for _ in 0..<8 where !(tasksLine.exists && tasksLine.isHittable) { app.swipeUp() }
        XCTAssertTrue(tasksLine.exists, "No Today tasks card")
        let w = app.windows.firstMatch.frame.width
        XCTAssertLessThan(tasksLine.frame.minX, w * 0.4, "In portrait the tasks card should sit under the Schedule, not beside it")
        shot("portrait-under")

        // Landscape: the tasks card is beside the Schedule, on the right.
        turn(.landscapeLeft)
        for _ in 0..<6 { app.swipeDown() }
        XCTAssertTrue(tasksLine.waitForExistence(timeout: 5))
        let lw = app.windows.firstMatch.frame.width
        shot("landscape-beside")
        XCTAssertGreaterThan(tasksLine.frame.minX, lw * 0.55, "In landscape the tasks card should be beside the Schedule")
        shot("landscape")

        // Back and forth a few times: Today keeps answering and lands in the right layout.
        for o in [UIDeviceOrientation.portrait, .landscapeRight, .portrait, .landscapeLeft, .portrait] { turn(o) }
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.waitForExistence(timeout: 5), "Today froze after turning")
        for _ in 0..<8 where !(tasksLine.exists && tasksLine.isHittable) { app.swipeUp() }
        XCTAssertLessThan(tasksLine.frame.minX, app.windows.firstMatch.frame.width * 0.4, "Back in portrait, the layout didn't come back")
        shot("portrait-after-turning")
    }
}
