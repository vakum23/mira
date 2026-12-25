import XCTest

/// Build 14, 5.10 (final): every form has Cancel and its main button in the shared footer
/// (`FormFooter` in `.formButtonBar`), pinned at the bottom and above the keyboard. On the
/// iPhone, with the keyboard up, the main button must be hittable, clear of the keyboard, and
/// pressing it must close the form. Each form runs at the default text size and at the largest
/// accessibility size. Sample world, Dec 17.
///
/// Run with the simulator's software keyboard showing (I/O › Keyboard › uncheck "Connect
/// Hardware Keyboard"), or the keyboard never rises and the keyboard check fails.
@MainActor
final class FormFooterKeyboardTests: XCTestCase {
    private var app = XCUIApplication()
    private var size = "default"

    override func setUp() { continueAfterFailure = false }

    private static let sizes: [(name: String, args: [String])] = [
        ("default", []),
        ("ax-xxxl", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]),
    ]

    // MARK: Helpers

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = "\(size)-\(name)"
        a.lifetime = .keepAlways
        add(a)
    }

    private func launch(_ args: [String], sizeArgs: [String]) {
        app = XCUIApplication()
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES"] + sizeArgs + args
        app.launch()
        XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 20), "Mira didn't open")
    }

    private func button(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
    }

    /// Taps a button, scrolling it clear of the edges and the tab bar first.
    private func tap(_ el: XCUIElement, _ what: String) {
        XCTAssertTrue(el.waitForExistence(timeout: 10), "\(size): no \(what)")
        let h = app.windows.firstMatch.frame.height
        for _ in 0..<10 where !(el.isHittable && el.frame.midY > h * 0.12 && el.frame.midY < h - 120) {
            if el.frame.midY < h * 0.12 { app.swipeDown(velocity: .slow) } else { app.swipeUp(velocity: .slow) }
        }
        XCTAssertTrue(el.isHittable, "\(size): \(what) can't be tapped")
        el.tap()
    }

    /// The page's +, tapped.
    private func plus() {
        tap(app.buttons["add.floating"].firstMatch, "+")
    }

    /// The page's +, held, then the menu's `label`.
    private func held(_ labels: [String]) {
        let add = app.buttons["add.floating"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10), "\(size): no +")
        add.press(forDuration: 1.0)
        let pick = app.buttons.matching(NSPredicate(format: "label IN[c] %@", labels)).firstMatch
        XCTAssertTrue(pick.waitForExistence(timeout: 5), "\(size): the held + has no \(labels)")
        pick.tap()
    }

    /// The iPad shows Today's cards side by side, with no To do or Habits tab.
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// A tab or filter by its words: "To do", "Habits", "Routines". On the iPad, Today's To do and
    /// Habits are already on screen.
    private func tab(_ label: String) {
        if isPad, ["To do", "Habits"].contains(label) { return }
        let t = button(label)
        XCTAssertTrue(t.waitForExistence(timeout: 10), "\(size): no \(label)")
        t.tap()
        Thread.sleep(forTimeInterval: 0.6)
    }

    /// Puts the keyboard up (tapping the form's first field if nothing has focus), then types.
    private func typeIntoForm(_ text: String?) {
        let keyboard = app.keyboards.firstMatch
        if !keyboard.waitForExistence(timeout: 2) {
            // The form's own field: either kind, and one that can be tapped. Choosing a kind before
            // the sheet had risen waited for something that never came, and the first field found
            // could be the page's own "Add a task" behind the sheet (Edit milestone).
            let fields = app.descendants(matching: .any).matching(NSPredicate(format: "elementType == %d OR elementType == %d",
                XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue))
            Thread.sleep(forTimeInterval: 1.0)   // the sheet rises over the page first
            var field: XCUIElement?
            let deadline = Date().addingTimeInterval(10)
            while field == nil, Date() < deadline {
                field = fields.allElementsBoundByIndex.first { $0.exists && $0.isHittable }
                if field == nil { Thread.sleep(forTimeInterval: 0.5) }
            }
            guard let field else { XCTFail("\(size): the form has no field"); return }
            field.tap()
        }
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "\(size): the keyboard didn't come up")
        if let text { app.typeText(text) }
        Thread.sleep(forTimeInterval: 0.8)   // the sheet finishes rising with the keyboard
    }

    /// The check: the main button shows above the keyboard, can be pressed, and closes the form.
    private func pressMain(_ id: String, keyboard: Bool, _ form: String) {
        let main = app.buttons[id].firstMatch
        XCTAssertTrue(main.waitForExistence(timeout: 5), "\(size) \(form): no main button (\(id))")
        shot("\(form)-open")
        XCTAssertTrue(main.isHittable, "\(size) \(form): the main button can't be pressed")
        XCTAssertTrue(main.isEnabled, "\(size) \(form): the main button is off")
        if keyboard {
            let kb = app.keyboards.firstMatch
            XCTAssertTrue(kb.exists, "\(size) \(form): the keyboard went down")
            XCTAssertLessThanOrEqual(main.frame.maxY, kb.frame.minY + 1,
                                     "\(size) \(form): the main button is under the keyboard")
            XCTAssertGreaterThanOrEqual(main.frame.minY, app.windows.firstMatch.frame.minY,
                                        "\(size) \(form): the main button is above the screen")
        }
        main.tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: main)
        waitForExpectations(timeout: 5)
        shot("\(form)-closed")
    }

    /// Opens one form at each size and runs the check.
    private func check(_ form: String, args: [String], main id: String = "form.save", keyboard: Bool = true,
                       text: String?, open: () -> Void) {
        for s in Self.sizes {
            size = s.name
            launch(args, sizeArgs: s.args)
            open()
            if keyboard { typeIntoForm(text) }
            pressMain(id, keyboard: keyboard, form)
            app.terminate()
        }
    }

    // MARK: Forms

    func testNewTask() {
        check("new-task", args: ["-MiraOpen", "today"], main: "capture.add", text: "buy stamps") {
            // The iPad's Today + adds an event (it has no To do tab); its held + offers a task.
            if isPad { held(["New task", "Task"]) } else {
                tab("To do"); plus()
                // At the largest text the To do tap can miss and the + offers every kind: take Task.
                let task = app.buttons.matching(NSPredicate(format: "label ==[c] 'Task'")).firstMatch
                if task.waitForExistence(timeout: 2) { task.tap() }
            }
        }
    }

    func testNewEvent() {
        check("new-event", args: ["-MiraOpen", "today"], main: "event.save", text: "coffee with zoya") {
            plus()
        }
    }

    func testNewProject() {
        check("new-project", args: ["-MiraOpen", "vision"], text: "garden shed") { plus() }
    }

    func testNewHabit() {
        check("new-habit", args: ["-MiraOpen", "vision", "-MiraVisionTab", "habits"], text: "stretch") { plus() }
    }

    func testNewRoutine() {
        check("new-routine", args: ["-MiraOpen", "vision", "-MiraVisionTab", "habits"], text: "wind down") {
            tab("Routines"); plus()
        }
    }

    func testSetTheTotal() {
        check("set-the-total", args: ["-MiraOpen", "today"], text: "3") {
            tab("Habits")
            let circle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@",
                                                          "Set reading’s total for", "Dec 15")).firstMatch
            if !circle.waitForExistence(timeout: 3) {
                // Not on Today's Habits: open the reading habit's page, which has its week.
                tap(button("reading"), "reading habit")
            }
            tap(circle, "reading's Dec 15 circle")
        }
    }

    func testAddAPerson() {
        check("add-a-person", args: ["-MiraOpen", "library", "-MiraLibraryTab", "people"], text: "Priya") { plus() }
    }

    func testNewCollection() {
        check("new-collection", args: ["-MiraOpen", "library", "-MiraLibraryTab", "collections"], text: "rocks") {
            held(["New collection", "Collection"])
        }
    }

    func testNewArea() {
        check("new-area", args: ["-MiraOpen", "vision", "-MiraVisionTab", "areas"], text: "garden") { plus() }
    }

    func testEditMilestone() {
        check("edit-milestone", args: ["-MiraOpen", "vision"], text: " soon") {
            let club = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'social club'")).firstMatch
            tap(club, "social club")
            tap(button("Edit find a venue"), "the milestone's pencil")
        }
    }

    /// Move to has no field of its own: its buttons are checked without the keyboard.
    func testMoveTo() {
        check("move-to", args: ["-MiraOpen", "today"], keyboard: false, text: nil) {
            tab("To do")
            // The task's own row in To do, not its name in Plan my day's "Could move" above it,
            // whose hold menu belongs to the card (it offers "Move down").
            let task = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "cat food for nebula, ")).firstMatch
            XCTAssertTrue(task.waitForExistence(timeout: 10), "\(size): no 'cat food for nebula' in To do")
            // At the largest text the row is taller than the clear band, so hold its name, and
            // only once the page has stopped: a hold on a page still gliding just stops it.
            let name = task.staticTexts.matching(NSPredicate(format: "label == %@", "cat food for nebula")).firstMatch
            XCTAssertTrue(name.waitForExistence(timeout: 5), "\(size): no name on the task's row")
            let h = app.windows.firstMatch.frame.height
            for _ in 0..<10 where !(name.isHittable && name.frame.minY > h * 0.15 && name.frame.maxY < h - 140) {
                app.swipeUp(velocity: .slow)
                Thread.sleep(forTimeInterval: 0.8)
            }
            XCTAssertTrue(name.frame.maxY < h - 140, "\(size): the task's name never came clear of the bottom bar")
            name.press(forDuration: 1.2)
            tap(button("Move to…"), "Move to…")
        }
    }
}
