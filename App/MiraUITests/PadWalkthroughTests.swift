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

    /// Scrolls the page by its right edge, clear of the schedule.
    private func scrollDown() {
        let w = app.windows.firstMatch
        w.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.8)).press(forDuration: 0.05, thenDragTo: w.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.2)))
    }

    /// The tracker walkthrough (Design/tracker-flow): name → kind suggested → look it up from →
    /// find it (hers first) → set up → Add; then "Where did you stop?", and removing the book.
    func testReadingTrackerFlow() {
        app.launchArguments += ["-MiraOpen", "today"]
        app.launch()
        let add = app.buttons["Add a tracker"].firstMatch
        for _ in 0..<8 where !(add.exists && add.isHittable) { scrollDown() }
        XCTAssertTrue(add.waitForExistence(timeout: 10), "No Add a tracker tile")
        add.tap()
        app.buttons["New tracker"].firstMatch.tap()

        // 1–2: the name picks "A thing".
        let name = app.textFields["Tracker name"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5), "No name field")
        name.tap()
        name.typeText("Bedtime reading")
        XCTAssertEqual(app.buttons["A thing"].firstMatch.value as? String, "Picked", "Reading didn't pick A thing")
        shot("tracker-1-name")
        app.buttons["Next"].tap()

        // 3: look it up from Books, suggested.
        XCTAssertTrue(app.staticTexts["Look it up from"].waitForExistence(timeout: 5), "No Look it up from")
        XCTAssertEqual(app.buttons["Books"].firstMatch.value as? String, "Picked", "Books isn't suggested")
        shot("tracker-2-source")
        app.buttons["Next"].tap()

        // 4: find it; her own book comes first, marked yours.
        let find = app.textFields["Find"].firstMatch
        XCTAssertTrue(find.waitForExistence(timeout: 5), "No search sheet")
        find.tap()
        find.typeText("Ember")
        let mine = app.buttons["Ember Year, yours"].firstMatch
        XCTAssertTrue(mine.waitForExistence(timeout: 5), "Her own book isn't offered")
        shot("tracker-3-find")
        mine.tap()

        // 5: set up: the length (unknown), the page she's on, then Add.
        let length = app.textFields["How many pages"].firstMatch
        XCTAssertTrue(length.waitForExistence(timeout: 5), "No length field for a book without one")
        length.tap()
        length.typeText("300")
        let on = app.textFields["I'm on"].firstMatch
        on.tap()
        on.typeText("40")
        XCTAssertTrue(app.buttons["Cover and progress"].firstMatch.exists, "No tile choice")
        shot("tracker-4-setup")
        app.buttons["Add tracker"].tap()

        // 6–7: the tile, then "Where did you stop?".
        let tile = app.otherElements["tracker Bedtime reading"].firstMatch
        for _ in 0..<8 where !(tile.exists && tile.isHittable) { scrollDown() }
        XCTAssertTrue(tile.waitForExistence(timeout: 8), "The new tile isn't on Today")
        XCTAssertTrue(tile.staticTexts["p. 40 of 300 · about 6h left"].exists, "The tile doesn't start at page 40")
        shot("tracker-5-tile")
        tile.buttons["Log pages"].tap()
        XCTAssertTrue(app.staticTexts["Where did you stop?"].waitForExistence(timeout: 5), "No Where did you stop?")
        app.buttons["+20"].tap()
        XCTAssertTrue(app.staticTexts["Page 60 of 300"].exists)
        XCTAssertTrue(app.staticTexts["Today 40 → 60 · 20 pages"].exists)
        shot("tracker-6-stop")
        app.buttons["Save page"].tap()
        XCTAssertTrue(app.staticTexts["Logged · Page 60 of 300"].waitForExistence(timeout: 5), "No logged toast")
        XCTAssertTrue(tile.staticTexts["p. 60 of 300 · about 6h left"].waitForExistence(timeout: 5) ||
                      tile.staticTexts["p. 60 of 300 · about 5h left"].exists, "The tile didn't move to page 60")

        // 8: I finished it, asked once.
        for _ in 0..<4 where !tile.buttons["Log pages"].isHittable { scrollDown() }
        tile.buttons["Log pages"].tap()
        app.buttons["I finished it"].tap()
        XCTAssertTrue(app.staticTexts["Mark as finished?"].waitForExistence(timeout: 5))
        app.buttons["Mark as finished"].tap()
        XCTAssertTrue(app.staticTexts["Marked as finished"].waitForExistence(timeout: 5), "No finished toast")
        XCTAssertTrue(tile.staticTexts["p. 300 of 300"].waitForExistence(timeout: 5), "The tile isn't at the end")
    }

    /// Step 9: removing a tracked book asks about the tracker; removing from both leaves the
    /// tile asking what's next.
    func testRemovingATrackedBookAsksAboutTheTracker() {
        app.launchArguments += ["-MiraOpen", "library", "-MiraLibraryTab", "collections", "-MiraLibraryOpen", "Books"]
        app.launch()
        // The book in the grid (the reading card above it is the tracker's).
        let books = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Salt Orchard"))
        XCTAssertTrue(books.firstMatch.waitForExistence(timeout: 10), "No Salt Orchard in Books")
        let book = books.element(boundBy: books.count - 1)
        book.tap()
        let remove = app.buttons["Remove"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()
        XCTAssertTrue(app.staticTexts["This is on your Reading tracker"].waitForExistence(timeout: 5), "Didn't ask about the tracker")
        shot("tracker-7-remove")
        app.buttons["Remove from both"].tap()
        XCTAssertTrue(app.staticTexts["Removed from both"].waitForExistence(timeout: 5), "No toast")
    }
}
