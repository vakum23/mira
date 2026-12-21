#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraParse
import MiraPreviewData

/// Design/feature-review/questions-decided.md, the capture, Inbox, Ask and Search questions.
@MainActor
@Suite("Build 8: capture, Inbox, Ask and Search")
struct CaptureBuild8Tests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func engine(minute: Int = 9 * 60) -> AskEngine { AskEngine(queries: queries, today: today, minute: minute) }

    // MARK: Q6, where Siri puts something with no day

    @Test func siriPutsALineWithNoDayOnToday() throws {
        let (e, _) = try engine().add("buy seeds", with: commands)
        #expect(e.day == today)
        #expect(!e.isAnytime)
    }

    @Test(arguments: ["buy seeds someday", "buy seeds anytime"])
    func siriKeepsSomedayInAnytime(_ words: String) throws {
        let (e, _) = try engine().add(words, with: commands)
        #expect(e.day == nil)
        #expect(e.isAnytime)
    }

    @Test func siriKeepsADayThatWasSaid() throws {
        let (e, _) = try engine().add("buy seeds tomorrow", with: commands)
        #expect(e.day == today.adding(days: 1))
    }

    /// The notebook is unchanged: a line with no day still goes to Anytime.
    @Test func theNotebookStillFilesALineWithNoDayInAnytime() throws {
        let page = commands.page(for: today)
        let line = LineToFile(parsed: RuleParser.parse("buy seeds", context: queries.parseContext(day: today)))
        _ = commands.file([line], on: page)
        #expect(queries.anytime().contains { $0.title == "buy seeds" })
    }
}
#endif
