import XCTest

/// astrid's iPhone, build 7: "Why can't I check off repeat tasks?" In Calendar › Day › Agenda a
/// repeating task has the same box as any task: tapping it ticks that day, shows Undo, and the
/// box reads ticked. Run in light and in dark (`xcrun simctl ui <id> appearance dark`).
@MainActor
final class RepeatTickTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testARepeatingTaskTicksInAgenda() {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraFullDay", "YES",
                                "-MiraOpen", "calendar", "-MiraCalPeriod", "day", "-MiraCalStyle", "Agenda",
                                "-MiraToastSeconds", "30"]
        app.launch()
        let title = "♟️ solve a chess puzzle"
        let box = app.buttons["Mark \(title) done"].firstMatch
        // Clear of the tab bar too: a box sliding under the bar is still "hittable", but the tap lands on the bar.
        let bar = app.buttons["Today"].firstMatch.frame.minY
        for _ in 0..<12 where !(box.exists && box.isHittable && box.frame.maxY < bar - 12) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(box.waitForExistence(timeout: 10), "The repeating task has no box to tick")
        Thread.sleep(forTimeInterval: 1.0)   // a tap on a page still gliding only stops it
        box.tap()
        XCTAssertTrue(app.buttons["Undo"].firstMatch.waitForExistence(timeout: 5), "No Undo after ticking a repeating task")
        // A ticked row goes to the Done fold: open it if it's closed.
        let ticked = app.buttons["Mark \(title) not done"].firstMatch
        if !ticked.waitForExistence(timeout: 3) {
            let fold = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Done'")).firstMatch
            for _ in 0..<8 where !(fold.exists && fold.isHittable) { app.swipeUp(velocity: .slow) }
            if fold.exists { fold.tap() }
        }
        for _ in 0..<8 where !(ticked.exists && ticked.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(ticked.waitForExistence(timeout: 5), "The box doesn't read ticked")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "agenda-repeat-ticked"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
