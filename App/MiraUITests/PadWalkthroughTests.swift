import XCTest

/// The iPad shell and the iPad welcome, on the Dec 17 preview world. Run on an iPad simulator:
///   xcodebuild test -scheme Mira -only-testing:MiraUITests/PadWalkthroughTests -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)'
@MainActor
final class PadWalkthroughTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = true
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPad only")
        // A test that stopped while turned would leave the next one sideways.
        XCUIDevice.shared.orientation = .portrait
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
        // Build 13 (3.6): the switch says Page | Day on every device.
        let notebook = app.buttons["Page"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 10), "No Page | Day switch")
        XCTAssertTrue(notebook.isSelected, "iPad should open on the notebook")
        XCTAssertTrue(app.buttons["Parse"].exists, "No Parse button on the notebook page")
        XCTAssertFalse(app.textFields["Write a line"].exists, "iPad notebook should take ink, not typing")
        shot("pad-01-notebook")

        scribble(in: app.windows.firstMatch, at: 220)
        shot("pad-02-ink")

        app.buttons.matching(NSPredicate(format: "label == 'Day' AND identifier != 'tab.ask'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 5), "Day half should show the places")
        shot("pad-03-mira-today")

        app.buttons["Page"].tap()
        XCTAssertTrue(app.buttons["Parse"].waitForExistence(timeout: 5))
        shot("pad-04-back-to-notebook")
    }

    /// Landscape: the notebook with the pen pop-over, Today's trackers, the new tracker and new
    /// collection sheets, Library and Settings all fit side to side.
    /// astrid, Dec 19: turning the iPad left the notebook page at the old width (cut off on one
    /// side), and the next turn froze Mira. Turn it ten times, writing and zoomed in: the page,
    /// its ink and the bar fit every time and Mira still answers.
    func testNotebookRefitsEveryTurn() {
        // Nothing turns this iPadOS simulator, so Mira's space changes the way a turn changes
        // it (test builds only): ten swaps, seven seconds apart, across the 900-point switch.
        app.launchArguments += ["-MiraFingerInk", "YES", "-MiraTurn", "10", "-MiraTurnSeconds", "7"]
        app.launch()
        let parse = app.buttons["Parse"].firstMatch
        XCTAssertTrue(parse.waitForExistence(timeout: 10), "No notebook")
        let page = app.descendants(matching: .any)["Notebook page"].firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 5), "No page")
        var seenWide = false, seenTall = false
        var last: CGSize?
        var zoomed = false
        var checkedNarrow = 0
        for i in 0..<34 {
            Thread.sleep(forTimeInterval: 1.5)
            // A frozen app can't answer this query in time.
            XCTAssertTrue(parse.waitForExistence(timeout: 5), "sample \(i): Mira stopped answering")
            let window = app.windows.firstMatch.frame
            // The test build says which width Mira has right now.
            let turn = app.descendants(matching: .any)["Mira turn"].firstMatch
            XCTAssertTrue(turn.exists, "sample \(i): no turn marker")
            let wide = turn.label == "wide"
            let w = CGRect(x: window.minX, y: window.minY, width: turn.frame.width, height: window.height)
            if wide { seenWide = true } else { seenTall = true }
            // Check only once the turn has settled (the same shape twice running).
            if let last, (last.width > 0) == wide {
                let f = page.frame
                XCTAssertGreaterThanOrEqual(f.minX, w.minX - 1, "sample \(i): the page starts off the left edge (\(f) in \(w))")
                if !zoomed {
                    XCTAssertLessThanOrEqual(f.width, w.width + 1, "sample \(i): the page is wider than the screen (\(f) in \(w))")
                }
                XCTAssertTrue(parse.isHittable && parse.frame.maxX <= w.maxX + 1, "sample \(i): Parse is off screen")
                if !wide { checkedNarrow += 1 }
                shot("rotate-\(i)-\(wide ? "wide" : "tall")")
            }
            last = CGSize(width: wide ? 1 : 0, height: 0)
            if i == 5 {
                // Write a line mid-run.
                let a = page.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.2))
                a.press(forDuration: 0.05, thenDragTo: page.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.21)))
            }
            if i == 14 { page.pinch(withScale: 1.6, velocity: 1); zoomed = true }
            if i == 22 {
                let fit = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Fit the page'")).firstMatch
                if fit.exists { fit.tap() }
                zoomed = false
            }
        }
        XCTAssertTrue(seenWide && seenTall, "Mira never turned (wide: \(seenWide), tall: \(seenTall))")
        XCTAssertGreaterThanOrEqual(checkedNarrow, 3, "Too few checks at the narrow width")
    }

    func testLandscapeScreens() {
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        app.launch()
        XCTAssertTrue(app.buttons["Parse"].waitForExistence(timeout: 10), "No notebook in landscape")
        let pen = app.buttons["Fountain pen"].firstMatch
        if pen.exists { pen.tap(); pen.tap() }
        shot("land-01-notebook-pen")
        app.tap()

        app.buttons.matching(NSPredicate(format: "label == 'Day' AND identifier != 'tab.ask'")).firstMatch.tap()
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

    /// Dec 19: "Trip Countdown" froze an iPad Air on the set-up step: the new-tracker sheet sat
    /// on top of the trackers list and the two sized each other without end. Now the list
    /// closes first, the kind comes before the source, and the date is a calendar.
    func testCountdownFromTheTrackersList() {
        app.launchArguments += ["-MiraOpen", "today"]
        app.launch()
        let edit = app.buttons["Edit"].firstMatch
        let trackers = app.staticTexts["Trackers"].firstMatch
        // Scroll until the trackers' Edit sits clear of the tab bar, not just on screen.
        let bottom = app.windows.firstMatch.frame.maxY - 140
        func trackersEdit() -> XCUIElement? {
            guard trackers.exists else { return nil }
            return app.buttons.matching(identifier: "Edit").allElementsBoundByIndex
                .first { abs($0.frame.midY - trackers.frame.midY) < 30 }
        }
        for _ in 0..<10 where !((trackersEdit()?.frame.maxY ?? .infinity) < bottom) { scrollDown() }
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        XCTAssertNotNil(trackersEdit(), "No Edit beside Trackers")
        trackersEdit()?.tap()
        let newTracker = app.buttons["New tracker"].firstMatch
        XCTAssertTrue(newTracker.waitForExistence(timeout: 5), "No trackers list")
        newTracker.tap()

        let name = app.textFields["Tracker name"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5), "No name field")
        XCTAssertFalse(app.staticTexts["Yours, in the order they sit on Today."].exists, "The trackers list is still open underneath")
        name.tap()
        name.typeText("Trip Countdown")
        // The pick follows the name as it's typed; give the last keystroke a moment to land.
        let number = app.buttons["A number"].firstMatch
        let picked = expectation(for: NSPredicate(format: "value == 'Picked'"), evaluatedWith: number)
        XCTAssertEqual(XCTWaiter.wait(for: [picked], timeout: 3), .completed, "A countdown should be a number")
        app.buttons["Next"].tap()

        XCTAssertTrue(app.staticTexts["What date?"].waitForExistence(timeout: 5), "No date question for a countdown")
        XCTAssertFalse(app.staticTexts["Where it comes from"].exists, "Where it comes from is only for totals")
        XCTAssertFalse(app.buttons["Add tracker"].isEnabled, "Add before a date is picked")
        app.buttons["Next month"].firstMatch.tap()
        let day = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'jan' AND label CONTAINS '15'")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 3), "No January days in the calendar")
        day.tap()
        shot("countdown-1-date")
        XCTAssertTrue(app.buttons["Add tracker"].isEnabled)
        app.buttons["Add tracker"].tap()

        // Still responsive, and the new tile is on Today.
        let tile = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'trip countdown'")).firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 8), "No Trip Countdown tile")
        shot("countdown-2-tile")
    }

    /// Dec 19: on the Reading tracker's editor, "Track something from your collection" offered
    /// a show, and a new book picked there didn't replace the old one on the tile.
    func testSwappingTheBookOnTheReadingTracker() {
        app.launchArguments += ["-MiraOpen", "today"]
        app.launch()
        let trackers = app.staticTexts["Trackers"].firstMatch
        for _ in 0..<8 where !(trackers.exists && trackers.isHittable) { scrollDown() }
        XCTAssertTrue(trackers.waitForExistence(timeout: 10))
        app.buttons.matching(identifier: "Edit").allElementsBoundByIndex.last { $0.isHittable }?.tap()
        let pencil = app.buttons.matching(NSPredicate(format: "label ==[c] 'Edit reading'")).firstMatch
        XCTAssertTrue(pencil.waitForExistence(timeout: 5), "No Edit Reading in the list")
        pencil.tap()

        XCTAssertTrue(app.buttons["Change"].waitForExistence(timeout: 5), "No current book in the editor")
        app.buttons["Change"].tap()
        XCTAssertTrue(app.staticTexts["One of your books?"].waitForExistence(timeout: 3), "Should ask about her books, plainly")
        // Only the rows under "One of your books?" count: the show's tile on the trackers card
        // behind the sheet is still on the page.
        let header = app.staticTexts["One of your books?"].firstMatch.frame
        let offeredShows = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Harbor Lights'")).allElementsBoundByIndex
            .filter { $0.frame.minY > header.maxY && $0.frame.minX >= header.minX - 30 && $0.frame.minX < header.minX + 60 }
        XCTAssertTrue(offeredShows.isEmpty, "A show offered on a reading tracker")
        shot("swap-1-her-books")
        app.buttons["Find a new one"].firstMatch.tap()
        let field = app.textFields["Its name"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.tap()
        field.typeText("Maame")
        // Live search results arrive and push "Use “Maame”" down; tap it once they've settled,
        // and check the pick by its "Change" button (a search result also reads "Maame").
        let use = app.buttons["Use “Maame”"].firstMatch
        XCTAssertTrue(use.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 3)
        use.tap()
        let change = app.buttons["Change"].firstMatch
        if !change.waitForExistence(timeout: 3), use.exists { use.tap() }
        XCTAssertTrue(change.waitForExistence(timeout: 3) && app.staticTexts["Maame"].exists, "Maame isn't the pick")
        // Put the keyboard away: tap the title, or the keyboard's own hide key when the
        // (taller since the month arrows grew) editor has scrolled the title out of view.
        let title = app.staticTexts["Edit tracker"].firstMatch
        // With a hardware-style keyboard on the iPad there may be no keys on screen to put away.
        let hideKey = app.keyboards.buttons["Hide keyboard"].firstMatch
        if title.isHittable { title.tap() } else if hideKey.exists { hideKey.tap() }
        let save = app.buttons["Save"].firstMatch
        for _ in 0..<3 where !save.isHittable { app.swipeUp() }
        save.tap()

        let tile = app.otherElements.matching(NSPredicate(format: "identifier ==[c] 'tracker reading'")).firstMatch
        for _ in 0..<6 where !(tile.exists && tile.isHittable) { scrollDown() }
        XCTAssertTrue(tile.staticTexts["Maame"].waitForExistence(timeout: 5), "The tile still shows the old book")
        XCTAssertFalse(tile.staticTexts["The Salt Orchard"].exists)
        shot("swap-2-tile")
    }

    /// Dec 19: on Film study, after swapping Endgame for Age of Ultron, "Done today" did
    /// nothing: Endgame's log counted for the new film. Every one-tap tile's button works, on
    /// the first thing and after a swap, and once done it shows as done.
    func testFilmAndGameButtonsWorkBeforeAndAfterASwap() {
        app.launchArguments += ["-MiraOpen", "today", "-MiraMoreTrackers", "YES"]
        app.launch()
        let film = app.otherElements["tracker Film study"].firstMatch
        for _ in 0..<10 where !(film.exists && film.isHittable) { scrollDown() }
        XCTAssertTrue(film.waitForExistence(timeout: 8), "No Film study tile")
        XCTAssertFalse(film.staticTexts.matching(NSPredicate(format: "label CONTAINS 'so far'")).firstMatch.exists, "A film has no count")

        film.buttons["Watched it"].tap()
        XCTAssertTrue(film.staticTexts["Watched ✓ · today"].waitForExistence(timeout: 3), "Watched it did nothing")
        XCTAssertTrue(film.buttons["What's next"].exists, "No next film offered")
        shot("film-1-watched")

        // A game: played in sessions, once a day.
        let game = app.otherElements["tracker Playing"].firstMatch
        // Clear of the tab bar, which sits over the bottom of the page.
        let bar = app.windows.firstMatch.frame.maxY - 140
        for _ in 0..<6 where !(game.exists && game.buttons["Log today"].isHittable && game.buttons["Log today"].frame.maxY < bar) { scrollDown() }
        XCTAssertTrue(game.buttons["Log today"].waitForExistence(timeout: 3), "No Played today button")
        game.buttons["Log today"].tap()
        XCTAssertTrue(game.staticTexts["Played today ✓"].waitForExistence(timeout: 3), "Played today did nothing")
        XCTAssertFalse(game.buttons["Log today"].exists, "A done-today button stays live")
        shot("game-1-played")

        // Swap to another film in the editor: it starts unwatched and its button works.
        let trackers = app.staticTexts["Trackers"].firstMatch
        for _ in 0..<10 where !(trackers.exists && trackers.isHittable) { app.swipeDown() }
        app.buttons.matching(identifier: "Edit").allElementsBoundByIndex.last { $0.isHittable }?.tap()
        let pencil = app.buttons.matching(NSPredicate(format: "label ==[c] 'Edit film study'")).firstMatch
        XCTAssertTrue(pencil.waitForExistence(timeout: 5))
        pencil.tap()
        XCTAssertTrue(app.buttons["Change"].waitForExistence(timeout: 5))
        app.buttons["Change"].tap()
        let findNew = app.buttons["Find a new one"].firstMatch
        if findNew.waitForExistence(timeout: 2) { findNew.tap() }
        let field = app.textFields["Its name"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.tap()
        field.typeText("Age of Ultron")
        app.buttons["Use “Age of Ultron”"].firstMatch.tap()
        let title = app.staticTexts["Edit tracker"].firstMatch
        if title.isHittable { title.tap() }   // put the keyboard away
        let save = app.buttons["Save"].firstMatch
        for _ in 0..<3 where !save.isHittable { app.swipeUp() }
        save.tap()

        for _ in 0..<10 where !(film.exists && film.isHittable) { scrollDown() }
        XCTAssertTrue(film.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Age of Ultron'")).firstMatch.waitForExistence(timeout: 5), "The swap didn't stick")
        XCTAssertFalse(film.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Endgame'")).firstMatch.exists, "Still shows Endgame")
        XCTAssertTrue(film.buttons["Watched it"].exists, "The new film shows as already watched")
        // Clear of the tab bar: a tap on a button under it lands on the bar (it opened Vision).
        let watched = film.buttons["Watched it"]
        for _ in 0..<6 where !(watched.isHittable && watched.frame.maxY < bar) { scrollDown() }
        watched.tap()
        XCTAssertTrue(film.staticTexts["Watched ✓ · today"].waitForExistence(timeout: 3), "Watched it did nothing after the swap")
        shot("film-2-after-swap")

    }

    /// Dec 19: long titles were cut short on the schedule though the margin beside them was
    /// empty, and From your page ran off the right edge in landscape. Both ways round, with
    /// long titles: the card stays inside the screen; screenshots show the titles whole.
    func testLongTitlesFitBothWaysRound() {
        app.launchArguments += ["-MiraLongTitles", "YES", "-MiraOpen", "today"]
        for (name, way) in [("land", UIDeviceOrientation.landscapeLeft), ("port", .portrait)] {
            app.launch()
            XCUIDevice.shared.orientation = way
            Thread.sleep(forTimeInterval: 1.5)
            let mira = app.buttons.matching(NSPredicate(format: "label == 'Day' AND identifier != 'tab.ask'")).firstMatch
            if mira.waitForExistence(timeout: 5), !app.buttons["Today"].exists { mira.tap() }
            XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 8))
            app.buttons["Today"].tap()
            XCTAssertTrue(app.buttons["night routine with skin care and reading in bed"].waitForExistence(timeout: 8),
                          "No long title on the schedule")
            shot("long-\(name)-1-schedule")
            let card = app.otherElements["From your page"].firstMatch
            for _ in 0..<6 where !(card.exists && card.isHittable) { app.swipeUp() }
            XCTAssertTrue(card.exists, "No From your page card")
            let screen = app.windows.firstMatch.frame
            XCTAssertLessThanOrEqual(card.frame.maxX, screen.maxX - 12, "From your page runs off the edge (\(name))")
            XCTAssertTrue(app.staticTexts["Eat my chicken for dinner tonight, the one in the freezer"].exists)
            shot("long-\(name)-2-from-your-page")
        }
        XCUIDevice.shared.orientation = .portrait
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

    /// Audit, Dec 18: left or right hand changed nothing. Left-handed, the notebook bar mirrors:
    /// undo, Read and More go to the left, the page's name to the right.
    func testLeftHandMirrorsTheNotebookBar() {
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraOpen", "settings", "-MiraSettings", "notebook"]
        app.launch()
        let left = app.buttons["Left"].firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 10), "No hand choice in Settings › Notebook")
        left.tap()
        let done = app.buttons["Close"].firstMatch
        if done.exists { done.tap() }
        app.buttons["Page"].firstMatch.tap()
        let more = app.buttons["More"].firstMatch
        let next = app.buttons["Next page"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 8) && next.exists, "No notebook bar")
        XCTAssertLessThan(more.frame.midX, next.frame.midX, "Left-handed, More should sit left of the page's name")
        shot("pad-notebook-left-handed")
        // Put it back, or every test after this one gets a left-handed bar.
        app.terminate()
        app.launch()
        let right = app.buttons["Right"].firstMatch
        if right.waitForExistence(timeout: 8) { right.tap() }
    }

    func testWelcomeAsksForHandwriting() {
        app.launchArguments += ["-MiraShowWelcome", "YES"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Hello, I’m Mira."].waitForExistence(timeout: 10), "No welcome")
        XCTAssertTrue(app.buttons["Sign in with Apple"].exists, "No Sign in with Apple")
        shot("pad-10-welcome")
        // Welcome, calendar and Health can each be passed by. A connection that's already on
        // (the sample world's calendar) says Continue instead of asking again (Dec 19).
        app.buttons["Not now"].firstMatch.tap()
        // astrid, Dec 19: then your name; the sample world's name is filled in.
        XCTAssertTrue(app.staticTexts["What should I call you?"].waitForExistence(timeout: 5), "No name step")
        app.buttons["Continue"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Bring your calendar?"].waitForExistence(timeout: 5), "No calendar step")
        let bring = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bring '")).firstMatch
        let brought = bring.exists
        if brought { bring.tap() }
        for step in brought ? ["Health"] : ["See your calendar", "Health"] {
            let notNow = app.buttons["Not now"].firstMatch
            let cont = app.buttons["Continue"].firstMatch
            XCTAssertTrue(notNow.waitForExistence(timeout: 4) || cont.exists, "No way past the \(step) step")
            // The step's own title, so a tap can't land on the last step's button as it leaves.
            let title = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH '?'")).firstMatch.label
            (notNow.exists ? notNow : cont).tap()
            let gone = NSPredicate(format: "label == %@", title)
            _ = XCTWaiter.wait(for: [expectation(for: NSPredicate(format: "exists == false"),
                                                 evaluatedWith: app.staticTexts.matching(gone).firstMatch)], timeout: 5)
        }
        // Audit, Dec 18: nothing asked for location, so the weather never showed.
        XCTAssertTrue(app.staticTexts["The weather on Today?"].waitForExistence(timeout: 5), "No weather step")
        // Off, it offers "Show the weather" or "Not now"; already on (the sample world's sky), "Continue".
        let on = app.buttons["Continue"].firstMatch
        XCTAssertTrue(app.buttons["Show the weather"].exists || on.exists, "No way past the weather step")
        shot("pad-10b-weather")
        (app.buttons["Not now"].firstMatch.exists ? app.buttons["Not now"].firstMatch : on).tap()
        XCTAssertTrue(app.staticTexts["Which hand holds the Pencil?"].waitForExistence(timeout: 5), "No Pencil step")
        app.buttons["Left hand"].tap()
        XCTAssertTrue(app.buttons["Left hand"].isSelected, "Left hand didn't stay chosen")
        shot("pad-11-pencil")
        app.buttons["Continue"].tap()
        // astrid, Dec 19: no "Coming from somewhere?" step; importing lives in Settings › Data.
        XCTAssertTrue(app.staticTexts["What do you want to get done?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Coming from somewhere?"].exists, "The import step is back in the welcome")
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

    /// astrid, Dec 19: the sample is an idea of what to write, made up and about no one. It can
    /// be cleared on the prompt, taken back on "I found", and cleared from Today afterwards,
    /// taking only what the sample made.
    func testTheWelcomeSampleClearsAway() {
        app.launchArguments += ["-MiraShowWelcome", "YES"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Hello, I’m Mira."].waitForExistence(timeout: 10), "No welcome")
        app.buttons["Not now"].firstMatch.tap()
        for _ in 0..<6 where !app.staticTexts["What do you want to get done?"].exists {
            let notNow = app.buttons["Not now"].firstMatch
            let cont = app.buttons["Continue"].firstMatch
            _ = notNow.waitForExistence(timeout: 3)
            if app.buttons["Right hand"].exists { app.buttons["Right hand"].tap() }
            let bring = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bring '")).firstMatch
            (bring.exists ? bring : notNow.exists ? notNow : cont).tap()
            _ = app.staticTexts["What do you want to get done?"].waitForExistence(timeout: 2)
        }
        XCTAssertTrue(app.staticTexts["What do you want to get done?"].waitForExistence(timeout: 5))
        let writeSample = app.buttons["Write a sample for me"]
        writeSample.tap()
        XCTAssertTrue(app.buttons["Clear and write my own"].waitForExistence(timeout: 5), "No way to clear the sample")
        shot("sample-1-written")
        app.buttons["Clear and write my own"].tap()
        XCTAssertTrue(writeSample.waitForExistence(timeout: 3), "Clearing didn't bring the blank page back")
        shot("sample-2-cleared")

        writeSample.tap()
        app.buttons["Show me"].tap()
        let answered = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'I found'")).firstMatch
        XCTAssertTrue(answered.waitForExistence(timeout: 20), "No answer to the sample")
        XCTAssertTrue(app.staticTexts["sample"].firstMatch.exists, "The sample's things aren't marked")
        XCTAssertTrue(app.staticTexts["water the plants"].exists, "The sample isn't the new made-up one")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'nebula'")).firstMatch.exists)
        shot("sample-3-found")
        app.buttons["Use my own words instead"].tap()
        XCTAssertTrue(writeSample.waitForExistence(timeout: 5), "Didn't go back to the blank prompt")

        writeSample.tap()
        app.buttons["Show me"].tap()
        XCTAssertTrue(answered.waitForExistence(timeout: 20))
        app.buttons["Open Today"].tap()
        // Open Today lands on Today (UX review B4); the switch is only a fallback.
        let mira = app.buttons.matching(NSPredicate(format: "label == 'Day' AND identifier != 'tab.ask'")).firstMatch
        if mira.waitForExistence(timeout: 5) { mira.tap() }
        let card = app.staticTexts["These are sample things so you can see how Mira works."]
        XCTAssertTrue(card.waitForExistence(timeout: 8), "No sample card on Today")
        shot("sample-4-today-card")
        app.buttons["Clear the sample"].tap()
        XCTAssertTrue(card.waitForNonExistence(timeout: 5), "The sample card stayed after clearing")
        XCTAssertFalse(app.staticTexts["water the plants"].exists, "A sample task is still on Today")
        // The sample world's own things are untouched.
        XCTAssertTrue(app.staticTexts["Schedule"].firstMatch.exists)
        shot("sample-5-cleared-today")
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

    /// Call-out 39 (Dec 19): a new project takes an area from a dropdown, a new area made right
    /// there, "done means" and a link, and the project page shows them.
    func testNewProjectTakesAreaDoneMeansAndLinks() {
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraOpen", "vision"]
        app.launch()
        // Build 10: New project is the page's floating +.
        let new = app.buttons["add.floating"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 10), "No + on Projects")
        XCTAssertEqual(new.label, "New project")
        new.tap()
        let title = app.textFields["What is it?"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5), "No new project sheet")
        title.tap(); title.typeText("Pottery class")
        let done = app.textFields["What finished looks like"].firstMatch
        XCTAssertTrue(done.exists, "No Done means field")
        done.tap(); done.typeText("Six bowls glazed")
        let area = app.buttons["Pick an area"].firstMatch
        XCTAssertTrue(area.exists, "Area isn't a dropdown")
        area.tap()
        let newArea = app.buttons["New area…"].firstMatch
        XCTAssertTrue(newArea.waitForExistence(timeout: 4), "No New area in the dropdown")
        shot("project-area-dropdown")
        newArea.tap()
        let name = app.textFields["Name"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 3), "No name field for the new area")
        name.tap()
        name.typeText("Making things\n")
        XCTAssertEqual(area.value as? String, "Making things", "The new area wasn't picked")
        // Build 14, 5.41: Links come last, under First steps; scroll the form to them.
        let link = app.textFields["Paste a link"].firstMatch
        let foot = app.buttons["Create"].firstMatch.frame.minY
        for _ in 0..<6 where !(link.isHittable && link.frame.maxY < foot - 4) {
            // The form's own scroll view, not a field (a swipe on the focused field moved nothing).
            app.scrollViews.containing(.textField, identifier: "Paste a link").firstMatch.swipeUp(velocity: .slow)
        }
        link.tap()
        link.typeText("example.com/pottery\n")
        XCTAssertTrue(app.staticTexts["https://example.com/pottery"].waitForExistence(timeout: 3), "The link wasn't added")
        shot("project-new-filled")
        app.buttons["Create"].firstMatch.tap()
        // The row reads its title and area together ("Pottery class, Making things").
        let made = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Pottery class")).firstMatch
        XCTAssertTrue(made.waitForExistence(timeout: 5), "The project wasn't made")
        // It lands at the bottom of the list, under the tab bar: bring it up first.
        let tabs = app.buttons["Today"].firstMatch.frame.minY
        for _ in 0..<4 where made.frame.maxY > tabs - 10 { app.swipeUp() }
        made.tap()
        XCTAssertTrue(app.staticTexts["Six bowls glazed"].waitForExistence(timeout: 5), "Done means doesn't show on the page")
        shot("project-page-done-means")
    }

    /// The Library, Notebook, Inbox and Ask sweep: Undo and Redo are off until there's ink to
    /// take back, and a person found from search opens on her page, not just the Library.
    func testUndoFollowsInkAndPeopleOpenFromSearch() {
        app.launchArguments += ["-MiraFingerInk", "YES"]
        app.launch()
        let undo = app.buttons["Undo"].firstMatch
        let redo = app.buttons["Redo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "No Undo on the notebook bar")
        XCTAssertFalse(undo.isEnabled, "Undo is on with nothing to undo")
        XCTAssertFalse(redo.isEnabled, "Redo is on with nothing to redo")
        scribble(in: app.windows.firstMatch, at: 260)
        XCTAssertTrue(NSPredicate(format: "isEnabled == true").evaluate(with: undo) || {
            Thread.sleep(forTimeInterval: 1); return undo.isEnabled }(), "Undo stayed off after writing")
        undo.tap()
        // The undo manager reports after PencilKit finishes the undo; give it a moment.
        let redoOn = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: redo)
        XCTAssertEqual(XCTWaiter().wait(for: [redoOn], timeout: 3), .completed, "Redo stayed off after an undo")
        shot("lib-01-undo")

        app.buttons.matching(NSPredicate(format: "label == 'Day' AND identifier != 'tab.ask'")).firstMatch.tap()
        let search = app.buttons["Search"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "No Search")
        search.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        // On iPad, Search opens without the keyboard (it would cover Jump to); tap to type.
        field.tap()
        field.typeText("Maria")
        let hit = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Maria")).firstMatch
        XCTAssertTrue(hit.waitForExistence(timeout: 5), "Search didn't find Maria")
        hit.tap()
        // Delete lives in the page's More menu (UX review P16), named for her.
        XCTAssertTrue(app.buttons["More for Maria"].waitForExistence(timeout: 6), "Maria's page didn't open")
        shot("lib-02-person")
    }

    /// Typed text never sits on handwriting (astrid, Dec 21): ink written over a typed line moves
    /// the line to the next clear one, the ink stays, and it still holds after a turn.
    func testTypedTextMovesClearOfInk() {
        app.launchArguments += ["-MiraFingerInk", "YES"]
        app.launch()
        let line = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "finished ember year")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 10), "The sample page has no typed line to write on")
        let before = line.frame
        shot("boxes-1-before")
        let w = app.windows.firstMatch
        func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { w.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)) }
        // A few tall strokes across the words, as writing is.
        for i in 0..<5 {
            let x = before.minX + 10 + CGFloat(i) * 24
            at(x, before.minY + 6).press(forDuration: 0.05, thenDragTo: at(x + 16, before.maxY - 6))
        }
        // It moves once the pen lifts and the page has saved.
        Thread.sleep(forTimeInterval: 3)
        shot("boxes-2-after")
        XCTAssertGreaterThan(line.frame.minY, before.minY + before.height * 0.6, "The typed line stayed under the ink")
        XCUIDevice.shared.orientation = .portrait
        Thread.sleep(forTimeInterval: 2)
        shot("boxes-3-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 2)
        shot("boxes-4-landscape")
        XCTAssertTrue(line.exists, "The typed line went missing after a turn")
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
        // The list closes before the flow opens: wait for the field to settle before typing.
        let settled = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: name)
        wait(for: [settled], timeout: 5)
        name.tap()
        name.typeText("Bedtime reading")
        XCTAssertEqual(name.value as? String, "Bedtime reading", "The name wasn't typed")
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
