import XCTest

/// Build 14, 5.82: the new event form's buttons on a Mac, pressed with real clicks. The buttons
/// sit under a scrolling form; a click on Cancel opened the alert dropdown beneath it instead.
///   xcodebuild test -scheme MiraMac -only-testing:MiraMacUITests/MacEventFormTests -destination 'platform=macOS'
@MainActor
final class MacEventFormTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "calendar",
                                "-ApplePersistenceIgnoreState", "YES"]
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10))
    }

    override func tearDown() async throws {
        app.terminate()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Opens New event from the title bar's + on Calendar, and returns its title field.
    @discardableResult
    private func openNewEvent() -> XCUIElement {
        let add = app.buttons["mac.add"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10), "No + in the title bar")
        add.click()
        let title = app.textFields["event.title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5), "New event didn't open")
        Thread.sleep(forTimeInterval: 0.8)
        return title
    }

    private func assertClosed(_ title: XCUIElement, _ why: String) {
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: title)
        if XCTWaiter.wait(for: [gone], timeout: 5) != .completed {
            shot("still-open")
            XCTFail("\(why): the form is still open")
        }
        // Nothing else opened in its place: the alert list says "No alert" as its first row.
        XCTAssertFalse(app.popovers.firstMatch.exists, "\(why) opened a list instead")
    }

    func testCancelClosesWithAClick() {
        let title = openNewEvent()
        let cancel = app.buttons["event.cancel"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 3))
        cancel.click()
        assertClosed(title, "Clicking Cancel")
    }

    func testAddAddsWithAClick() {
        let title = openNewEvent()
        title.click()
        title.typeText("mac click check")
        app.buttons["event.save"].firstMatch.click()
        assertClosed(title, "Clicking Add")
        // The calendar draws an event as a button named by its title, not as loose text.
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'mac click check'")).firstMatch.waitForExistence(timeout: 5),
                      "The event isn't on the calendar")
    }

    func testEscapeCloses() {
        let title = openNewEvent()
        app.typeKey(.escape, modifierFlags: [])
        assertClosed(title, "Escape")
    }

    /// Opens a task's card from ⌘K, then its Edit: the task form (ItemEditor).
    private func openTaskEditor(_ name: String) -> XCUIElement {
        app.typeKey("k", modifierFlags: .command)
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "⌘K didn't open Search")
        field.click()
        // Search keeps what was last typed: start over.
        field.typeKey("a", modifierFlags: .command)
        field.typeText(name)
        let hit = app.buttons.containing(NSPredicate(format: "label CONTAINS[c] %@", name)).firstMatch
        XCTAssertTrue(hit.waitForExistence(timeout: 5), "No task result")
        hit.click()
        // The card's own Edit, beside its Mark done: the page behind has Edit links of its own
        // (Trackers), and the first of those isn't on the card.
        let done = app.buttons["Mark done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5), "The task's card didn't open")
        let edits = app.buttons.matching(NSPredicate(format: "label == 'Edit'")).allElementsBoundByIndex
        let edit = edits.min { abs($0.frame.midY - done.frame.midY) < abs($1.frame.midY - done.frame.midY) } ?? app.buttons["Edit"].firstMatch
        XCTAssertLessThan(abs(edit.frame.midY - done.frame.midY), 80, "No Edit on the task's card")
        edit.click()
        let save = app.buttons["editor.save"].firstMatch
        if !save.waitForExistence(timeout: 5) { shot("no-task-form"); XCTFail("The task form didn't open") }
        Thread.sleep(forTimeInterval: 0.8)
        return save
    }

    /// The task form (ItemEditor) had the same bar over its scroll view: its Cancel and Save too.
    /// Today's + now opens New event (its Event | Task switch goes to Add), so the form is reached
    /// the way she edits a task: its card, then Edit.
    func testTaskFormCancelAndAddWithClicks() {
        app.buttons["mac.place.today"].firstMatch.click()
        var save = openTaskEditor("visit three venues")
        app.buttons["editor.cancel"].firstMatch.click()
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: save)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 5), .completed, "Clicking Cancel on the task form didn't close it")
        save = openTaskEditor("visit three venues")
        app.typeText(" click check")
        save.click()
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: save)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 5), .completed, "Clicking Add on the task form didn't close it")
    }

    /// Ask's field takes a click, typing and send (5.82: the same AppKit-over-SwiftUI risk).
    func testAskTakesAClickTypingAndSend() {
        app.buttons["mac.place.ask"].firstMatch.click()
        let field = app.textFields["Ask Mira…"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "No Ask field")
        field.click()
        // A question the sample chat doesn't already hold, found wherever the chat draws it.
        field.typeText("what is on for mac click week?")
        app.buttons["Ask"].firstMatch.click()
        // On macOS a Text's accessibility label is read as its value.
        let asked = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'mac click week' OR value CONTAINS[c] 'mac click week'")).firstMatch
        if !asked.waitForExistence(timeout: 8) { shot("ask-not-sent"); XCTFail("The question wasn't sent") }
        XCTAssertEqual(field.value as? String ?? "", "", "The field kept the question after sending")
    }

    /// 5.92: a task picked in ⌘K closes Search, then opens over the page.
    func testQuickSearchTaskClosesSearchThenOpens() {
        app.buttons["mac.place.today"].firstMatch.click()
        app.typeKey("k", modifierFlags: .command)
        let close = app.buttons["Close search"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5), "⌘K didn't open Search")
        let field = app.textFields.firstMatch
        field.click()
        field.typeText("visit three venues")
        let hit = app.buttons.containing(NSPredicate(format: "label CONTAINS[c] 'visit three venues'")).firstMatch
        guard hit.waitForExistence(timeout: 5) else { shot("no-task-hit"); XCTFail("No task result"); return }
        hit.click()
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: close)
        if XCTWaiter.wait(for: [gone], timeout: 5) != .completed { shot("search-still-open"); XCTFail("Search didn't close") }
        // The task opens as its card over the page (5.92), closed with its ✕.
        let card = app.buttons["Mark done"].firstMatch
        if !card.waitForExistence(timeout: 5) { shot("task-not-open"); XCTFail("The task didn't open") }
        app.buttons["Close"].firstMatch.click()
        let shut = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: card)
        XCTAssertEqual(XCTWaiter.wait(for: [shut], timeout: 5), .completed, "The task didn't close")
    }

    func testCancelClosesAfterScrolling() {
        let title = openNewEvent()
        let notes = app.textViews.firstMatch
        let form = app.scrollViews.containing(.textField, identifier: "event.title").firstMatch
        if form.exists { form.scroll(byDeltaX: 0, deltaY: -400) } else if notes.exists { notes.scroll(byDeltaX: 0, deltaY: -400) }
        Thread.sleep(forTimeInterval: 0.8)
        app.buttons["event.cancel"].firstMatch.click()
        assertClosed(title, "Clicking Cancel after scrolling")
    }
}
