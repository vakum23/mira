import XCTest

/// astrid's iPhone, Dec 20: the Library tabs read "Noteboo / k" and "Collection / s". This walks
/// every iPhone screen and sheet at default, Large and XXL text and fails where a word is broken
/// over two lines, or a short tab or button label wraps. Run it before every build, on an
/// iPhone 17 and on the narrowest iPhone, in light and dark. TEST_RUNNER_MIRA_APPEARANCE names the
/// pictures (Design/compare/iphone-sweep/); TEST_RUNNER_MIRA_SIZES=default runs one size only.
/// TEST_RUNNER_MIRA_WORLD=big runs it on a full-size made-up planner (20 projects, 45 habits,
/// 244 Anytime tasks), and =full on a day with 34 tasks. It also fails where words or a button
/// run past the edge of the screen (astrid's iPhone, Dec 21).
@MainActor
final class PhoneWordSweepTests: XCTestCase {
    private struct Broken: Hashable { let screen, label, why: String }
    private var found: [Broken: CGRect] = [:]
    private var app: XCUIApplication!
    private var tag = ""

    override func setUp() async throws {
        continueAfterFailure = true
        executionTimeAllowance = 3600
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "iPhone screens; the iPad suites cover the wide layout")
    }

    private var sizes: [(name: String, category: String)] {
        let all = [("default", "UICTContentSizeCategoryL"), ("large", "UICTContentSizeCategoryXL"), ("xxl", "UICTContentSizeCategoryXXL")]
        guard let only = ProcessInfo.processInfo.environment["MIRA_SIZES"] else { return all }
        return all.filter { only.contains($0.0) }
    }

    // MARK: The rule

    /// How wide `text` is for its height on one line, in the narrowest face Mira uses. A frame
    /// far narrower than that holds the text on more than one line, or cut short.
    private func oneLineShape(_ text: String) -> CGFloat {
        let s = (text as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 17)])
        return s.width / s.height
    }

    /// Names from the sample world. A name may take two lines, between its words.
    private let names: Set<String> = ["Player vs. Love", "Puerto Rico trip", "walk 15k steps", "The Salt Orchard", "Of All the Stars", "social club"]

    /// Words or a button past the side of the screen, unless they sit in a row that scrolls sideways.
    private func edges(_ e: XCUIElementSnapshot, screen: String, window: CGRect) {
        if e.elementType == .scrollView, e.frame.height < 120 { return }
        if e.elementType == .staticText || e.elementType == .button, e.frame.width > 0, e.frame.intersects(window), !e.label.isEmpty,
           e.frame.minX < window.minX - 2 || e.frame.maxX > window.maxX + 2 {
            found[Broken(screen: screen, label: e.label, why: "runs off the side of the screen")] = e.frame
        }
        for c in e.children { edges(c, screen: screen, window: window) }
    }

    private func check(_ e: XCUIElementSnapshot, button: String?, screen: String, window: CGRect) {
        let button = e.elementType == .button ? e.label : button
        let inButton = button != nil
        // Covers and page thumbnails are drawn small inside a tile that says its own name.
        let drawing = inButton && button != e.label && (screen.hasSuffix("library-collections") || screen.hasSuffix("library-notebook"))
        if !drawing, e.elementType == .staticText, e.frame.width > 0, e.frame.height > 0, e.frame.intersects(window) {
            let label = e.label.trimmingCharacters(in: .whitespacesAndNewlines)
            let words = label.split(whereSeparator: \.isWhitespace)
            let shape = e.frame.width / e.frame.height
            if label.count >= 4, !label.contains("\n"), label.contains(where: \.isLetter) || label.contains(":") {
                // A lone word in a 44 pt tap area ("‹ Settings") is whole when it is as wide as the
                // word: two lines inside 44 pt would be smaller type, and so narrower than this.
                let whole = inButton && e.frame.height <= 45
                    && e.frame.width >= (label as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 17)]).width
                if words.count == 1, !whole, shape < oneLineShape(label) * 0.58 {
                    found[Broken(screen: screen, label: label, why: "a word is broken or cut")] = e.frame
                } else if button == label, label != "Add a tracker", words.count > 1, words.count <= 3, label.count <= 18, !names.contains(label),
                          // Not the drawn thumbnails: tiny pages, book spines, calendar tiles.
                          e.frame.height >= 16, e.frame.width >= 26, shape < oneLineShape(label) * 0.5,
                          // A short label in a 44 pt tap area is on one line when the area is at
                          // least as wide as the whole label at the smallest size Mira uses (11 pt):
                          // wrapped, it would be about half that.
                          !(inButton && e.frame.height <= 45
                            && e.frame.width >= (label as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 11)]).width) {
                    found[Broken(screen: screen, label: label, why: "a short label wraps")] = e.frame
                }
            }
        }
        if inButton, !drawing, e.elementType == .staticText, e.label.contains(where: \.isLetter), e.frame.width < 4, e.frame.height > 0, e.frame.intersects(window) {
            found[Broken(screen: screen, label: e.label, why: "a button's words are squeezed away")] = e.frame
        }
        for c in e.children { check(c, button: button, screen: screen, window: window) }
    }

    // MARK: Walking

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = "\(tag)-\(name)"
        a.lifetime = .keepAlways
        add(a)
    }

    /// Checks what's on screen, then the rest of the page, a screenful at a time.
    private func look(_ name: String, pages: Int = 1) {
        for i in 0..<pages {
            Thread.sleep(forTimeInterval: i == 0 ? 1.2 : 0.7)
            guard let s = try? app.snapshot() else { XCTFail("\(tag) \(name): no screen to read"); return }
            check(s, button: nil, screen: "\(tag) \(name)", window: app.windows.firstMatch.frame)
            edges(s, screen: "\(tag) \(name)", window: app.windows.firstMatch.frame)
            // The bar at the foot is as wide as the page: past the edge, the page is too wide.
            let window = app.windows.firstMatch.frame
            for word in ["Today", "Library"] {
                let b = app.buttons[word].firstMatch
                if b.exists, b.frame.minX < window.minX - 1 || b.frame.maxX > window.maxX + 1 {
                    found[Broken(screen: "\(tag) \(name)", label: word, why: "the page is wider than the screen")] = b.frame
                }
            }
            if i < 2 { shot(i == 0 ? name : "\(name)-\(i + 1)") }
            if i < pages - 1 { app.swipeUp() }
        }
    }

    private func open(_ category: String, _ args: [String]) {
        app = XCUIApplication()
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraScheduleStress", "YES",
                               "-UIPreferredContentSizeCategoryName", category] + args
        switch ProcessInfo.processInfo.environment["MIRA_WORLD"] {
        case "big": app.launchArguments += ["-MiraBigWorld", "YES"]
        case "full": app.launchArguments += ["-MiraFullDay", "YES"]
        default: break
        }
        app.launch()
        XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 20), "Mira didn't open")
    }

    /// Taps the first button that starts with `label`, scrolling to it; says so if there's none.
    @discardableResult
    private func tap(_ label: String, scroll: Int = 8) -> Bool {
        let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
        _ = b.waitForExistence(timeout: 4)
        // Clear of the bar at the foot, which takes a tap meant for what is under it.
        let foot = app.windows.firstMatch.frame.maxY - 100
        for _ in 0..<scroll where !(b.exists && b.isHittable && b.frame.midY < foot) { app.swipeUp(velocity: .slow) }
        guard b.exists, b.isHittable else { XCTFail("\(tag): no “\(label)” to tap"); return false }
        b.tap()
        return true
    }

    private func everySize(_ walk: (String) -> Void) {
        let look = ProcessInfo.processInfo.environment["MIRA_APPEARANCE"] ?? "light"
        for s in sizes { tag = "\(look)-\(s.name)"; walk(s.category) }
        for (b, f) in found.sorted(by: { $0.key.screen < $1.key.screen }) {
            XCTFail("\(b.screen): “\(b.label)” \(b.why) (\(Int(f.width))×\(Int(f.height)) at \(Int(f.minX)),\(Int(f.minY)))")
        }
    }

    // MARK: Screens

    func testToday() {
        everySize { size in
            open(size, ["-MiraOpen", "today"]); look("today-day", pages: 6)
            for s in ["To do", "Habits"] {
                open(size, ["-MiraOpen", "today"])
                if tap(s) { look("today-\(s == "Habits" ? "habits" : "todo")", pages: 4) }
            }
            open(size, ["-MiraOpen", "today"])
            if tap("Page") { look("today-page") }
        }
    }

    func testTodaySheets() {
        everySize { size in
            open(size, ["-MiraOpen", "today"])
            // Build 10: adding is the page's floating +; held, it offers Add anything.
            let plus = app.buttons["add.floating"].firstMatch
            if plus.waitForExistence(timeout: 4) {
                plus.tap(); look("sheet-new-event", pages: 2)
                open(size, ["-MiraOpen", "today"])
                let again = app.buttons["add.floating"].firstMatch
                _ = again.waitForExistence(timeout: 4)
                again.press(forDuration: 1.0)
                if tap("Say or write anything", scroll: 0) { look("sheet-add") }
            } else { XCTFail("\(tag): no + on Today") }
            open(size, ["-MiraOpen", "today"])
            if tap("sprint planning") { look("sheet-event", pages: 2) }
            open(size, ["-MiraOpen", "today"])
            if tap("Habits"), tap("Add a tracker", scroll: 14) { look("sheet-tracker", pages: 2) }
        }
    }

    /// A long message at the foot shortens, and Undo stays on screen (astrid's iPhone, Dec 21).
    func testToastFits() {
        everySize { size in
            open(size, ["-MiraOpen", "calendar", "-MiraCalPeriod", "day", "-MiraCalStyle", "Agenda", "-MiraFullDay", "YES", "-MiraToastSeconds", "30"])
            // A full day folds its untimed tasks under "No set time" (build 14, 5.38): open it (it remembers being opened).
            let anyTime = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'No set time'")).firstMatch
            if anyTime.waitForExistence(timeout: 4), anyTime.value as? String == "Closed" {
                guard tap("No set time", scroll: 10) else { return }
            }
            XCTAssertEqual(anyTime.value as? String, "Open", "\(tag): No set time didn't open")
            guard tap("Mark 🏡 clean the whole apartment", scroll: 10) else { return }
            let undo = app.buttons["Undo"].firstMatch
            guard undo.waitForExistence(timeout: 5) else { XCTFail("\(tag): no Undo after ticking"); return }
            let w = app.windows.firstMatch.frame
            XCTAssertTrue(undo.frame.minX > w.minX && undo.frame.maxX < w.maxX, "\(tag): Undo is off the screen (\(undo.frame))")
            look("toast")
        }
    }

    func testCalendar() {
        everySize { size in
            for (scale, views) in [("day", ["Agenda", "Blocks", "Journal"]), ("week", ["List", "Blocks", "Spread", "Habits", "Projects"]),
                                   ("month", ["Grid", "Due", "Spread", "Habits", "Projects"]), ("year", ["Glance", "Ahead"])] {
                for v in views {
                    open(size, ["-MiraOpen", "calendar", "-MiraCalPeriod", scale, "-MiraCalStyle", v])
                    look("calendar-\(scale)-\(v.lowercased())", pages: 3)
                }
            }
            open(size, ["-MiraOpen", "calendar", "-MiraCalPeriod", "day", "-MiraCalStyle", "Agenda"])
            if tap("View:", scroll: 0) { look("sheet-calendar-view") }
            open(size, ["-MiraOpen", "calendar", "-MiraCalPeriod", "day", "-MiraCalStyle", "Agenda"])
            if tap("Next:", scroll: 0) { look("calendar-tomorrow", pages: 3) }
        }
    }

    func testVision() {
        everySize { size in
            for t in ["projects", "habits", "anytime", "areas"] {
                open(size, ["-MiraOpen", "vision", "-MiraVisionTab", t]); look("vision-\(t)", pages: 4)
            }
            open(size, ["-MiraOpen", "vision", "-MiraVisionProject", "Of All the Stars"]); look("vision-project", pages: 5)
            open(size, ["-MiraOpen", "vision", "-MiraVisionHabit", "walk"]); look("vision-habit", pages: 3)
        }
    }

    func testLibrary() {
        everySize { size in
            for t in ["notebook", "notes", "collections", "people"] {
                open(size, ["-MiraOpen", "library", "-MiraLibraryTab", t]); look("library-\(t)", pages: 3)
            }
            // Build 14, 5.47: the notebook's pencil is gone; a page opens from its row, which leads with its heading.
            open(size, ["-MiraOpen", "library", "-MiraLibraryTab", "notebook"])
            if tap("the club, ") { look("notebook") }
        }
    }

    func testAskSearchInbox() {
        everySize { size in
            open(size, ["-MiraOpen", "ask"]); look("ask", pages: 2)
            if tap("What Mira did", scroll: 0) { look("ask-log", pages: 2) }
            open(size, ["-MiraOpen", "search"]); look("search", pages: 2)
            open(size, ["-MiraOpen", "inbox"]); look("inbox", pages: 3)
            // One list since build 13 (3.1): no Unsorted tab.
            for s in ["Filed"] {
                open(size, ["-MiraOpen", "inbox"])
                if tap(s, scroll: 0) { look("inbox-\(s.lowercased())", pages: 2) }
            }
        }
    }

    func testSettings() {
        everySize { size in
            open(size, ["-MiraOpen", "settings"]); look("settings", pages: 2)
            for p in ["account", "themes", "ai", "privacy", "planner", "notebook", "notifications", "connections", "data", "trash"] {
                open(size, ["-MiraOpen", "settings", "-MiraSettings", p]); look("settings-\(p)", pages: 4)
            }
        }
    }

    func testWelcome() {
        everySize { size in
            open(size, ["-MiraShowWelcome", "YES", "-MiraCalendarNotAsked", "YES", "-MiraName", "Sam"])
            look("welcome-1")
            guard tap("Not now", scroll: 0) else { return }
            look("welcome-2-name")
            for i in 3..<9 {
                let go = ["Continue", "Not now", "Skip"].map { app.buttons[$0].firstMatch }.first { $0.exists && $0.isHittable && $0.isEnabled }
                guard let go else { break }
                go.tap()
                look("welcome-\(i)")
            }
        }
    }
}
