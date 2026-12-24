import XCTest

/// Settings › Data › Import from Nebula, on a small made-up backup: review, import, All in.,
/// and the one Undo. Runs on the sample world in memory, so nothing real changes.
@MainActor
final class NebulaImportUITests: XCTestCase {
    func fixtureURL() throws -> URL {
        let now = Date().timeIntervalSince1970
        let json = """
        {"version":1,"nebulaBackup":{"version":1,
         "areas":[{"id":"A1","name":"Garden","order":0}],
         "goals":[{"id":"G1","title":"Grow tomatoes","status":"active","notes":"","order":0,"pinned":false,"area":"A1","targetDate":\(now + 90 * 86400)}],
         "milestones":[],
         "tasks":[{"id":"T1","title":"Order seeds","isDone":false,"scheduledAt":\(now + 86400),"durationMinutes":0,"recurrenceRule":"","notes":"","goal":"G1"},
                  {"id":"T2","title":"Old chore","isDone":true,"completedAt":\(now - 86400 * 30),"recurrenceRule":""}],
         "habits":[{"id":"H1","title":"Water seedlings","recurrenceRule":"daily","completedDates":[\(now - 86400)]}],
         "people":[{"id":"P1","name":"Ines","relationship":"neighbour","notes":"","checkInCadenceDays":30}],
         "cards":[{"id":"K1","name":"Listening","kindRaw":"thing","sourceRaw":"spotify","title":"Blue","order":0}],
         "conversations":[{"id":"C1","title":"Old chat"}],"messages":[]}}
        """
        let url = FileManager.default.temporaryDirectory.appending(path: "nebula-fixture-\(UUID().uuidString).json")
        try Data(json.utf8).write(to: url)
        return url
    }

    func testImportReviewFilesAndUndoes() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-MiraPreviewWorld", "YES", "-MiraStillMotion", "YES", "-MiraOpen", "settings",
                               "-MiraSettings", "data", "-MiraNebulaFile", try fixtureURL().path]
        app.launch()
        // The shared review sheet (ImportSheet): the backup's date, then where it all goes.
        let review = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Backup from ' AND label ENDSWITH %@",
                                                          ". Here's where it all goes.")).firstMatch
        XCTAssertTrue(review.waitForExistence(timeout: 10), "No review")
        XCTAssertTrue(app.staticTexts["From Nebula"].exists, "The review doesn't say where it's from")
        XCTAssertTrue(app.staticTexts["1 thing goes to Inbox for you: Listening: Blue. Mira has no home for those yet."].exists,
                      "Inbox leftovers not shown by name")
        add(shot(app, "nebula-1-review"))
        // Areas, project, open task, the done chore, habit, person + the Spotify card in Inbox = 7.
        // Done tasks come in by default, already done (build 14, 5.19); chats stay off.
        let button = app.buttons["Import 7 things"]
        if !button.isHittable { app.swipeUp() }
        XCTAssertTrue(button.waitForExistence(timeout: 3), "Import button doesn't count 7: \(app.buttons.allElementsBoundByIndex.map(\.label))")
        button.tap()
        XCTAssertTrue(app.staticTexts["All in."].waitForExistence(timeout: 10), "No summary")
        XCTAssertTrue(app.buttons["Sort the 1 in Inbox"].exists)
        add(shot(app, "nebula-2-all-in"))
        app.buttons["Undo the import"].tap()
        XCTAssertFalse(app.staticTexts["All in."].waitForExistence(timeout: 2))
    }

    private func shot(_ app: XCUIApplication, _ name: String) -> XCTAttachment {
        Thread.sleep(forTimeInterval: 0.6)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        return a
    }
}
