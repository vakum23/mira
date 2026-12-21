#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraParse
@testable import MiraDomain
import MiraPreviewData

/// The notebook's Parse review (Dec 21): what she sets in the rows is what's filed. A learned rule
/// or a heading never changes it, and a line set to Inbox waits there.
@MainActor
@Suite("Parse review picks")
struct ParseReviewPicksTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func page() -> Page {
        let p = Page(day: today.adding(days: 40))
        context.insert(p)
        return p
    }

    func row(_ words: String) -> ReviewLine {
        ReviewLine(LineToFile(parsed: queries.asLearned(RuleParser.parse(words, context: queries.parseContext(day: today)))))
    }

    func file(_ rows: [ReviewLine], toInbox: Bool = false) -> (FileSummary, Undo) {
        commands.file(rows.compactMap { $0.resolved(allToInbox: toInbox) }, on: page())
    }

    func entry(_ title: String) throws -> Entry {
        try #require(try context.fetch(FetchDescriptor<Entry>()).first { $0.deletedAt == nil && $0.title == title })
    }

    func noteRule() -> FilingRule {
        let rule = FilingRule(words: LineWords.key(LineWords.of("quokka report")), example: "quokka report")
        rule.kindRaw = EntryKind.note.rawValue
        context.insert(rule)
        return rule
    }

    @Test func theRowShowsTheLearnedRuleAndItIsCounted() throws {
        let rule = noteRule()
        let r = row("quokka report")
        #expect(r.choice == .note)
        let (_, undo) = file([r])
        #expect(try entry("quokka report").kind == .note)
        #expect(rule.uses == 1)
        try undo.revert()
        #expect(rule.uses == 0)
    }

    @Test func herPickBeatsALearnedRule() throws {
        let rule = noteRule()
        var r = row("quokka report")
        r.choose(.task)
        _ = file([r])
        #expect(try entry("quokka report").kind == .task)
        #expect(rule.uses == 0)
    }

    @Test func aLineSetToInboxStaysThere() throws {
        let rule = noteRule()
        var r = row("quokka report")
        r.choose(.inbox)
        let (summary, _) = file([r])
        #expect(summary.filed == 0 && summary.inInbox == 1)
        #expect(try entry("quokka report").state == .inbox)
        #expect(rule.uses == 0)
    }

    @Test func sendAllToInboxHoldsEveryLine() throws {
        _ = noteRule()
        let (summary, _) = file([row("quokka report"), row("social club"), row("water ferns every monday")], toInbox: true)
        #expect(summary.filed == 0 && summary.inInbox == 3)
    }

    /// "No project" under a project's heading stays with no project; an untouched line goes to it.
    @Test func noProjectBeatsAHeading() throws {
        var alone = row("quokka plain")
        alone.pick(project: nil)
        _ = file([row("social club"), row("quokka under"), alone])
        #expect(try entry("quokka under").project?.title == "social club")
        #expect(try entry("quokka plain").project == nil)
    }

    /// Said to be a task, "every monday" is a repeating task, not a new habit.
    @Test func aPickedTaskThatRepeatsStaysATask() throws {
        var r = row("polish brass every monday")
        r.choose(.task)
        let habits = queries.habits().count
        _ = file([r])
        #expect(queries.habits().count == habits)
        #expect(try context.fetch(FetchDescriptor<Entry>()).contains { $0.title.contains("polish brass") && $0.isRepeating })
    }
}
#endif
