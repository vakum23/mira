import XCTest

/// Build 14 hand check: at the largest text on an iPhone, "‹ Wed  Fri ›" beside the date left it
/// a column a word wide: "THURSDAY", "·", "DECEMBER", "17" on four lines. The links go under it.
@MainActor
final class TodayDateLineTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = true }

    private func launch(_ size: String?) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-ApplePersistenceIgnoreState", "YES", "-MiraOpen", "today"]
        if let size { app.launchArguments += ["-UIPreferredContentSizeCategoryName", size] }
        app.launch()
        return app
    }

    func testTheDateKeepsItsWidthAtTheLargestText() {
        let app = launch("UICTContentSizeCategoryAccessibilityXXXL")
        let date = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'December'")).firstMatch
        XCTAssertTrue(date.waitForExistence(timeout: 10), "No date line on Today")
        let back = app.buttons["Open yesterday in Calendar"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "No ‹ day link")
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "today-date-axxxl"; a.lifetime = .keepAlways; add(a)
        // Two lines at most ("THURSDAY ·" / "DECEMBER 17"), not a word a line.
        XCTAssertLessThan(date.frame.height, 100, "The date is squeezed to \(date.frame) and wraps a word a line")
        // A link's frame is its 44-point tap area around the words; its middle is the words' middle.
        XCTAssertTrue(back.frame.midY > date.frame.maxY - 12 || abs(back.frame.midY - date.frame.midY) < 20,
                      "The day links are neither on the date's line nor under it: \(back.frame) vs \(date.frame)")
    }

    func testTheLinksSitOnTheDatesLineAtTheUsualSize() {
        let app = launch(nil)
        let date = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'December'")).firstMatch
        XCTAssertTrue(date.waitForExistence(timeout: 10))
        let on = app.buttons["Open tomorrow in Calendar"].firstMatch
        XCTAssertTrue(on.waitForExistence(timeout: 5))
        XCTAssertLessThan(abs(on.frame.midY - date.frame.midY), 12, "“Fri ›” isn't level with the date (5.60)")
    }
}
