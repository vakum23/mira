import XCTest

/// Taps through the Mac app on the Dec 17 preview world and keeps a screenshot of each place.
///   xcodebuild test -scheme MiraMac -only-testing:MiraMacUITests -destination 'platform=macOS'
@MainActor
final class MacWalkthroughTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    func testRailOpensEveryPlace() {
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10))
        shot("01-today")
        for word in ["Calendar", "Mira", "Vision", "Library", "Search", "Inbox", "Settings", "Today"] {
            let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", word)).firstMatch
            XCTAssertTrue(b.waitForExistence(timeout: 5), "No \(word) in the rail")
            b.click()
            shot("02-\(word.lowercased())")
        }
    }

    func testKeyboardShortcuts() {
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10))
        app.typeKey("k", modifierFlags: .command)
        XCTAssertTrue(app.textFields["Search everything"].waitForExistence(timeout: 5), "⌘K did not open Search")
        shot("10-search")
        app.typeKey("2", modifierFlags: .command)
        shot("11-calendar")
    }
}
