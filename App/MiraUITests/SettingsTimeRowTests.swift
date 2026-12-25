import XCTest

/// 5.54: a time in Settings sits on its label's line, not on the line under it with a gap,
/// wherever both fit (they do on every iPhone and iPad at the usual text size).
@MainActor
final class SettingsTimeRowTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws { continueAfterFailure = true }

    private func open(_ page: String) {
        app = XCUIApplication()
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-ApplePersistenceIgnoreState", "YES",
                               "-MiraOpen", "settings", "-MiraSettings", page]
        app.launch()
    }

    /// The time picker nearest under or beside the label, and whether its middle is level with the label's.
    private func checkLevel(_ label: String, _ page: String) {
        let title = app.staticTexts[label].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 10), "\(page): no “\(label)”")
        let t = title.frame
        let near = app.datePickers.allElementsBoundByIndex
            .map(\.frame)
            .filter { $0.maxY > t.minY - 4 && $0.minY < t.maxY + 80 }
            .min { abs($0.midY - t.midY) < abs($1.midY - t.midY) }
        guard let p = near else { XCTFail("\(page): no time beside “\(label)”"); return }
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "\(page)-\(label)"; a.lifetime = .keepAlways; add(a)
        XCTAssertLessThan(abs(p.midY - t.midY), 14, "\(page): “\(label)” at \(t) but its time at \(p): the time dropped under its label")
        XCTAssertGreaterThan(p.minX, t.maxX, "\(page): the time isn't after “\(label)” on its line")
    }

    func testPlannerTimesShareTheirLabelsLine() {
        open("planner")
        for l in ["Start at", "Close out at", "Up from", "Winding down at"] { checkLevel(l, "planner") }
    }

    func testQuietHoursShareTheirLabelsLine() {
        open("notifications")
        for l in ["Quiet from", "Quiet until"] { checkLevel(l, "notifications") }
    }
}
