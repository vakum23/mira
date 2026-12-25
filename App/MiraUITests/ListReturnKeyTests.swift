import XCTest

/// Build 14 blocker: on the iPhone, a list's "Add a line" lost what was typed. Return put a line
/// break in the field and Done dropped the words. Typed on the on-screen keyboard's own keys, not
/// typeText or a hardware keyboard, since that is where the empty line's mark and autocorrect
/// came in. Sample world.
///
/// Run with the simulator's software keyboard showing (I/O › Keyboard › uncheck "Connect
/// Hardware Keyboard").
@MainActor
final class ListReturnKeyTests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "library"]
        app.launch()
        XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 20), "Mira didn't open")
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Library › Collections › "learn this year", the cursor in "Add a line", keyboard up.
    private func openAddALine() -> XCUIElement {
        let collections = app.buttons["Collections"].firstMatch
        XCTAssertTrue(collections.waitForExistence(timeout: 10), "No Collections in Library")
        collections.tap()
        let list = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "learn this year")).firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 10), "No 'learn this year' list")
        list.tap()
        let field = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "Add a line")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "No Add a line")
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "The on-screen keyboard didn't rise")
        return field
    }

    private func key(_ k: String) {
        let el = app.keyboards.keys[k].firstMatch
        XCTAssertTrue(el.waitForExistence(timeout: 3), "No \(k) key")
        el.tap()
    }

    /// A line holding these words, out of "Add a line".
    private func line(_ words: [String]) -> XCUIElement {
        let p = NSCompoundPredicate(orPredicateWithSubpredicates: words.map { NSPredicate(format: "value ==[c] %@", $0) })
        return app.textFields.matching(p).firstMatch
    }

    func testReturnAddsTheLine() {
        let field = openAddALine()
        for k in ["t", "e", "h"] { key(k) }
        let ret = app.keyboards.buttons.matching(NSPredicate(format: "label ==[c] 'return'")).firstMatch
        XCTAssertTrue(ret.waitForExistence(timeout: 3), "No Return key")
        ret.tap()
        shot("after-return")
        // Autocorrect may make it "the" as Return commits the word: either is her line.
        XCTAssertTrue(line(["teh", "the"]).waitForExistence(timeout: 5), "Return didn't add the line")
        let left = (field.value as? String) ?? ""
        XCTAssertFalse(left.contains("teh") || left.contains("the") || left.contains("\n"), "Add a line kept the words: \(left.debugDescription)")
    }

    func testLeavingTheFieldKeepsTheWords() {
        _ = openAddALine()
        for k in ["o", "k", "r", "a"] { key(k) }
        // Leave the field the way she did: the keyboard's Done, else a tap on the page.
        let done = app.buttons["Done"].firstMatch
        if done.exists && done.isHittable {
            done.tap()
        } else {
            // The list's name: the cursor moves there, out of Add a line.
            let title = app.textFields.matching(NSPredicate(format: "value ==[c] %@", "learn this year")).firstMatch
            XCTAssertTrue(title.waitForExistence(timeout: 3), "No Done and no list name to tap")
            title.tap()
        }
        shot("after-leaving")
        XCTAssertTrue(line(["okra", "Okra"]).waitForExistence(timeout: 5), "Leaving Add a line lost the words")
    }
}
