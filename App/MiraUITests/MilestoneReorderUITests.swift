import XCTest

/// astrid, Dec 21: "I can't reorder milestones." In the sample world's "social club", long-press
/// "founding members", Move up: it now comes before "find a venue".
@MainActor
final class MilestoneReorderUITests: XCTestCase {
    private func shot(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 1)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    func testAMilestoneMovesUpFromItsMenu() {
        let app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "vision"]
        app.launch()

        let club = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'social club'")).firstMatch
        XCTAssertTrue(club.waitForExistence(timeout: 15), "No social club in Vision")
        club.tap()

        let venue = app.staticTexts["find a venue"].firstMatch
        let members = app.staticTexts["founding members"].firstMatch
        XCTAssertTrue(venue.waitForExistence(timeout: 10), "No milestone 'find a venue'")
        XCTAssertTrue(members.waitForExistence(timeout: 5), "No milestone 'founding members'")
        XCTAssertLessThan(venue.frame.minY, members.frame.minY, "The sample order changed")
        shot(app, "reorder-1-before")

        members.press(forDuration: 1.2)
        let up = app.buttons["Move up"].firstMatch
        XCTAssertTrue(up.waitForExistence(timeout: 5), "No Move up in the milestone's menu")
        up.tap()
        Thread.sleep(forTimeInterval: 1)
        shot(app, "reorder-2-moved")
        XCTAssertLessThan(members.frame.minY, venue.frame.minY, "Move up didn't put 'founding members' before 'find a venue'")
    }
}
