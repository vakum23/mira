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
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraToastSeconds", "12"]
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

    /// Landscape: the notebook with the pen pop-over, Today's trackers, the new tracker and new
    /// collection sheets, Library and Settings all fit side to side.
    func testLandscapeScreens() {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        app.launch()
        XCTAssertTrue(app.buttons["Parse"].waitForExistence(timeout: 10), "No notebook in landscape")
        let pen = app.buttons["Fountain pen"].firstMatch
        if pen.exists { pen.tap(); pen.tap() }
        shot("land-01-notebook-pen")
        app.tap()

        app.buttons["Mira"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 5))
        app.buttons["Today"].tap()
        shot("land-02-today")
        let add = app.buttons["+, Add a tracker"].firstMatch
        for _ in 0..<6 where !add.isHittable { app.swipeUp() }
        shot("land-03-trackers")
        if add.isHittable {
            add.tap()
            XCTAssertTrue(app.staticTexts["New tracker"].waitForExistence(timeout: 5), "No New tracker sheet")
            shot("land-04-new-tracker")
            app.buttons["Close"].firstMatch.tap()
        }

        app.buttons["Library"].tap()
        shot("land-05-library")
        app.buttons["Calendar"].tap()
        shot("land-06-calendar")
        app.buttons["Settings"].firstMatch.tap()
        shot("land-07-settings")
    }

    /// Dec 18: changing the accent a few times in a row crashed on an iPad Air. Taps through
    /// the accents 20 times, quickly, with motion on, as she did.
    func testChangingTheAccentQuicklyDoesNotCrash() {
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraOpen", "settings", "-MiraSettings", "themes"]
        app.launch()
        let names = ["Amber", "Clay", "Rose", "Sage", "Harbor", "Iris", "Theme accent"]
        XCTAssertTrue(app.buttons["Clay"].firstMatch.waitForExistence(timeout: 10), "No accents in Settings › Themes")
        for i in 0..<20 {
            let b = app.buttons[names[i % names.count]].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout: 5), "Mira closed after \(i) accent changes")
            b.tap()
        }
        XCTAssertEqual(app.state, .runningForeground, "Mira crashed changing the accent")
        XCTAssertTrue(app.buttons["Clay"].firstMatch.waitForExistence(timeout: 5))
    }

    func testWelcomeAsksForHandwriting() {
        app.launchArguments += ["-MiraShowWelcome", "YES"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Hello, I’m Mira."].waitForExistence(timeout: 10), "No welcome")
        XCTAssertTrue(app.buttons["Sign in with Apple"].exists, "No Sign in with Apple")
        shot("pad-10-welcome")
        // Welcome, calendar and Health can each be passed by.
        for _ in 0..<3 { app.buttons["Not now"].firstMatch.tap() }
        XCTAssertTrue(app.staticTexts["Which hand holds the Pencil?"].waitForExistence(timeout: 5), "No Pencil step")
        app.buttons["Left hand"].tap()
        XCTAssertTrue(app.buttons["Left hand"].isSelected, "Left hand didn't stay chosen")
        shot("pad-11-pencil")
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["Coming from somewhere?"].waitForExistence(timeout: 5), "No import offer")
        shot("pad-12-import")
        app.buttons["Start fresh"].tap()
        XCTAssertTrue(app.staticTexts["What do you want to get done?"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textViews.count + app.textFields.count, 0, "iPad first prompt should be handwritten")
        let paper = app.descendants(matching: .any)["Writing space"].firstMatch
        XCTAssertTrue(paper.exists, "No writing space")
        shot("pad-13-first-prompt")
        scribble(in: paper, at: 60)
        shot("pad-14-written")
        app.buttons["Show me"].tap()
        // Mira reads the ink; the answer or her "couldn't read that" note must appear.
        let answered = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'I found'")).firstMatch
        let unreadable = app.staticTexts["I couldn't read that. Try writing a little larger."]
        XCTAssertTrue(answered.waitForExistence(timeout: 20) || unreadable.exists, "No answer to the first prompt")
        shot("pad-15-answer")
    }

    /// Dec 18: with drag and drop on its tag chips, Edit collection never opened. Opens it and
    /// checks the tags are there to edit.
    func testEditCollectionOpensWithItsTags() {
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraOpen", "library", "-MiraLibraryTab", "collections", "-MiraLibraryOpen", "Books"]
        app.launch()
        let edit = app.buttons["Edit"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 10), "No Edit button on Books")
        edit.tap()
        XCTAssertTrue(app.staticTexts["Edit collection"].waitForExistence(timeout: 5), "Edit collection didn't open")
        XCTAssertTrue(app.textFields["Add a tag"].exists || app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "Add a tag")).count > 0,
                      "No way to add a tag")
        XCTAssertTrue(app.buttons["Completed"].exists, "Books' tags are missing")
    }
}
