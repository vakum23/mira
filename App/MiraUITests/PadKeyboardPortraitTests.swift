import XCTest

/// Build 14 hand check: on an iPad in portrait, Search opens with the keyboard up, and the shell
/// took the shorter window for landscape: a rail of place names squeezed down the left edge,
/// cut to "Calen", "Visio", "Libra".
@MainActor
final class PadKeyboardPortraitTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom != .pad, "The iPad's shell")
        XCUIDevice.shared.orientation = .portrait
    }

    func testSearchInPortraitKeepsTheBottomBarLayout() {
        let app = XCUIApplication()
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-ApplePersistenceIgnoreState", "YES", "-MiraOpen", "search"]
        app.launch()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Search didn't open")
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) { field.tap() }
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "No keyboard on Search")
        Thread.sleep(forTimeInterval: 1)
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "pad-portrait-search-keyboard"; a.lifetime = .keepAlways; add(a)
        let w = app.windows.firstMatch.frame
        XCTAssertLessThan(w.width, w.height, "The iPad isn't in portrait")
        // The rail's words sit at the left edge, under the top bar; the bottom bar steps aside for
        // the keyboard, so in portrait no place name may be left at the edge.
        for name in ["Calendar", "Vision", "Library"] {
            let onRail = app.buttons.matching(NSPredicate(format: "label == %@", name)).allElementsBoundByIndex
                .contains { $0.exists && $0.frame.minX < 80 && $0.frame.minY < w.height / 2 && $0.frame.width > 0 }
            XCTAssertFalse(onRail, "“\(name)” is on a rail down the left in portrait")
        }
    }
}
