import XCTest

/// The iPad shell and the iPad welcome, on the Dec 17 preview world. Run on an iPad simulator:
///   xcodebuild test -scheme Mira -only-testing:MiraUITests/PadWalkthroughTests -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)'
@MainActor
final class PadWalkthroughTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = true
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPad only")
        app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES"]
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1.2)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Writes a short scribble on the page, like a word.
    private func scribble(in element: XCUIElement, at y: CGFloat) {
        let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 120, dy: y))
        let mid = start.withOffset(CGVector(dx: 60, dy: 30))
        let end = start.withOffset(CGVector(dx: 160, dy: -10))
        start.press(forDuration: 0.05, thenDragTo: mid)
        mid.press(forDuration: 0.05, thenDragTo: end)
    }

    func testOpensOnTheNotebookAndSwitchesToMira() {
        app.launch()
        let notebook = app.buttons["Notebook"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 10), "No Notebook | Mira switch")
        XCTAssertTrue(notebook.isSelected, "iPad should open on the notebook")
        XCTAssertTrue(app.buttons["Parse"].exists, "No Parse button on the notebook page")
        XCTAssertFalse(app.textFields["Write a line"].exists, "iPad notebook should take ink, not typing")
        shot("pad-01-notebook")

        scribble(in: app.windows.firstMatch, at: 220)
        shot("pad-02-ink")

        app.buttons["Mira"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 5), "Mira half should show the places")
        shot("pad-03-mira-today")

        app.buttons["Notebook"].tap()
        XCTAssertTrue(app.buttons["Parse"].waitForExistence(timeout: 5))
        shot("pad-04-back-to-notebook")
    }

    func testWelcomeAsksForHandwriting() {
        app.launchArguments += ["-MiraShowWelcome", "YES"]
        app.launch()
        let begin = app.buttons["Begin"]
        XCTAssertTrue(begin.waitForExistence(timeout: 10))
        shot("pad-10-welcome")
        begin.tap()
        for _ in 0..<3 { app.buttons["Not now"].firstMatch.tap() }
        XCTAssertTrue(app.staticTexts["Write with Pencil"].waitForExistence(timeout: 5), "No Pencil step")
        app.buttons["Left hand"].tap()
        shot("pad-11-pencil")
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["Bring your lists"].waitForExistence(timeout: 5), "No import offer")
        shot("pad-12-import")
        app.buttons["Not now"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["What do you want to get done?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["One thing"].exists, "iPad first prompt should be handwritten")
        XCTAssertTrue(app.otherElements["Writing space"].exists || app.descendants(matching: .any)["Writing space"].exists)
        shot("pad-13-first-prompt")
        scribble(in: app.descendants(matching: .any)["Writing space"].firstMatch, at: 60)
        shot("pad-14-written")
        app.buttons["Parse"].tap()
        Thread.sleep(forTimeInterval: 4)
        shot("pad-15-answer")
    }
}
