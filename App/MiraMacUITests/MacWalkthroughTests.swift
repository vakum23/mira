import XCTest

/// Walks the Mac app on the Dec 17 preview world and keeps a screenshot of each place. Buttons
/// are found by the title bar's accessibility identifiers (`mac.place.<place>`, `mac.search`,
/// `mac.inbox`, `mac.add`, `mac.settings`), and the place on show is the one whose value is
/// "Current", so each step checks where it landed.
///   xcodebuild test -scheme MiraMac -only-testing:MiraMacUITests -destination 'platform=macOS'
@MainActor
final class MacWalkthroughTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = true
        app = XCUIApplication()
        // As the event form tests: without it macOS brings back the last run's (closed) windows.
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-ApplePersistenceIgnoreState", "YES"]
    }

    private func launch(_ extra: [String] = []) {
        app.launchArguments += extra
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10))
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func button(_ id: String) -> XCUIElement { app.buttons[id].firstMatch }

    /// The title-bar button for a place: the six words, then Search, Inbox and Settings.
    private func id(_ place: String) -> String {
        switch place {
        case "search": return "mac.search"
        case "inbox": return "mac.inbox"
        case "settings": return "mac.settings"
        default: return "mac.place.\(place)"
        }
    }

    private func assertOn(_ place: String, _ why: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = button(id(place))
        XCTAssertTrue(b.waitForExistence(timeout: 5), "No \(place) in the title bar", file: file, line: line)
        let on = NSPredicate(format: "value BEGINSWITH 'Current'")
        let landed = expectation(for: on, evaluatedWith: b)
        XCTAssertEqual(XCTWaiter.wait(for: [landed], timeout: 5), .completed, "\(why) did not open \(place)", file: file, line: line)
    }

    func testTitleBarOpensEveryPlace() {
        launch()
        assertOn("today", "Launch")
        shot("01-today")
        for place in ["notebook", "calendar", "ask", "vision", "library", "inbox", "settings", "today"] {
            button(id(place)).click()
            assertOn(place, "Clicking \(place)")
            shot("02-\(place)")
        }
    }

    func testGoMenuShortcuts() {
        launch()
        let keys: [(String, XCUIElement.KeyModifierFlags, String)] = [
            ("0", .command, "notebook"), ("1", .command, "today"), ("2", .command, "calendar"),
            ("3", .command, "vision"), ("4", .command, "library"), ("5", .command, "ask"),
            ("i", [.command, .shift], "inbox"), (",", .command, "settings"),
        ]
        for (key, mods, place) in keys {
            app.typeKey(key, modifierFlags: mods)
            assertOn(place, "\(mods.contains(.shift) ? "⇧" : "")⌘\(key)")
        }
        // Esc is Go › Back, one step at a time (final recheck F10): Ask › Inbox › Settings goes
        // back to Inbox, then to Ask Mira.
        app.typeKey(.escape, modifierFlags: [])
        assertOn("inbox", "Esc")
        app.typeKey(.escape, modifierFlags: [])
        assertOn("ask", "Esc again")
    }

    /// Q30: ⌘K and the title bar's field open a quick search over the page; Esc leaves the page
    /// as it was, and "Open full search" goes to Search.
    func testQuickSearchOpensOverThePage() {
        launch()
        app.typeKey("2", modifierFlags: .command)
        assertOn("calendar", "⌘2")
        app.typeKey("k", modifierFlags: .command)
        XCTAssertTrue(app.sheets.firstMatch.waitForExistence(timeout: 5), "⌘K did not open quick search")
        XCTAssertTrue(app.textFields["Search everything"].waitForExistence(timeout: 5), "Quick search has no field")
        shot("10-quick-search")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.sheets.firstMatch.waitForNonExistence(timeout: 5), "Esc did not close quick search")
        assertOn("calendar", "Esc from quick search")
        button("mac.search").click()
        app.buttons["Open full search"].firstMatch.click()
        assertOn("search", "Open full search")
    }

    func testNewItemOpensAddAndMenusWaitUnderIt() {
        launch()
        app.typeKey("n", modifierFlags: .command)
        XCTAssertTrue(app.sheets.firstMatch.waitForExistence(timeout: 5), "⌘N did not open Add")
        shot("20-add")
        // With a sheet up, ⌘2 doesn't change the page under it.
        app.typeKey("2", modifierFlags: .command)
        assertOn("today", "⌘2 under a sheet")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.sheets.firstMatch.waitForNonExistence(timeout: 5), "Esc did not close Add")
        app.typeKey("2", modifierFlags: .command)
        assertOn("calendar", "⌘2")
    }

    func testWelcomeFillsTheWindow() {
        launch(["-MiraShowWelcome", "YES"])
        XCTAssertTrue(app.buttons["Skip to Today"].waitForExistence(timeout: 5), "No welcome")
        // In place of the shell, not a sheet over it.
        XCTAssertFalse(button("mac.add").exists, "The title bar shows behind the welcome")
        XCTAssertEqual(app.sheets.count, 0, "The welcome is a sheet")
        shot("30-welcome")
    }

    func testNarrowWindowKeepsTheTitleBar() {
        launch()
        let window = app.windows.firstMatch
        // Drag the bottom-right corner far to the left and up: the window stops at its minimum.
        let corner = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: -2, dy: -2))
        corner.press(forDuration: 0.2, thenDragTo: corner.withOffset(CGVector(dx: -1400, dy: -900)))
        XCTAssertGreaterThanOrEqual(window.frame.width, 1059, "The window got narrower than the title bar")
        XCTAssertGreaterThanOrEqual(window.frame.height, 679)
        for id in ["mac.place.notebook", "mac.place.library", "mac.search", "mac.inbox", "mac.add", "mac.settings"] {
            XCTAssertTrue(button(id).isHittable, "\(id) is squeezed out at the minimum width")
        }
        shot("40-narrow")
    }
}
