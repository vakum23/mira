import Testing
import Foundation
import SwiftData
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Build 14 review: a note's topic is the words under its title (S), and Search puts open tasks
/// before done ones (Y).
@MainActor
@Suite("Build 14: note topic and search order")
struct Build14NoteTopicAndSearchOrderTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    var today: LocalDay { PreviewWorld.today }

    static var sources: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
    }

    static func source(_ rel: String) throws -> String {
        try String(contentsOf: sources.appendingPathComponent(rel), encoding: .utf8)
    }

    /// The text of `NotePage`, from its declaration to the next top-level type.
    static func notePage() throws -> String {
        let all = try source("MiraFeatures/Library/LibraryView.swift")
        let start = try #require(all.range(of: "struct NotePage: View"))
        let rest = all[start.upperBound...]
        let end = rest.range(of: "\n/// ")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    /// The body of one `var name: some View` in `NotePage`, up to the next member.
    static func member(_ name: String, in src: String) throws -> String {
        let start = try #require(src.range(of: "var \(name): some View"))
        let rest = src[start.upperBound...]
        let end = rest.range(of: "\n    /// ")?.lowerBound ?? rest.range(of: "\n    private ")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    // MARK: S: the topic under the title is the menu

    @Test func theTopicUnderTheTitleIsTheMenu() throws {
        let page = try Self.notePage()
        let body = try Self.member("body", in: page)
        #expect(body.contains("topicLine"), "the words under the title are the topic line")
        let menu = try Self.member("topicMenu", in: page)
        #expect(menu.contains("MiraMenu"), "the topic is the shared menu")
        #expect(menu.contains("\"No topic\""))
        #expect(menu.contains("\"New topic…\""))
        #expect(menu.contains("moveTo") || page.contains("Button { moveTo(topic) }"), "a choice moves the note")
        #expect(menu.contains("\"Topic: \\("), "it reads as “Topic: Things to remember”")
    }

    @Test func theButtonRowNoLongerRepeatsTheTopic() throws {
        let page = try Self.notePage()
        let toolbar = try Self.member("toolbar", in: page)
        #expect(!toolbar.contains("MiraDropdown"), "the cut-off Topic button is gone from the row")
        #expect(!toolbar.lowercased().contains("topic"), "the row doesn't repeat the topic")
        #expect(!page.contains("MiraDropdown(\"Topic\""))
    }

    @Test func newTopicOpensRightUnderTheMenu() throws {
        let page = try Self.notePage()
        let body = try Self.member("body", in: page)
        let line = try #require(body.range(of: "topicLine"))
        let row = try #require(body.range(of: "newTopicRow"))
        #expect(line.lowerBound < row.lowerBound)
        #expect(!body.contains("toolbar; newTopicRow"), "the name row is with the menu, not the button row")
    }

    // MARK: Y: open tasks before done ones

    @Test func aDoneTaskIsMarkedDoneInTheIndex() throws {
        let (open, _) = try commands.add(EntryDraft(kind: .task, title: "zebra crossing open", day: today))
        let (done, _) = try commands.add(EntryDraft(kind: .task, title: "zebra crossing done", day: today))
        _ = commands.toggleDone(done)
        let docs = queries.searchDocs(today: today)
        #expect(docs.first { $0.id == "e:\(open.id.uuidString)" }?.isDone == false)
        #expect(docs.first { $0.id == "e:\(done.id.uuidString)" }?.isDone == true)
    }

    @Test func notesAndEventsAreNeverDone() throws {
        let (note, _) = try commands.add(EntryDraft(kind: .note, title: "zebra notes"))
        let docs = queries.searchDocs(today: today)
        #expect(docs.first { $0.id == "e:\(note.id.uuidString)" }?.isDone == false)
    }

    @Test func searchListsOpenTasksFirst() throws {
        // The done one is the exact match, so it scores highest; it still waits behind the open ones.
        let (done, _) = try commands.add(EntryDraft(kind: .task, title: "quokka", day: today))
        let (open, _) = try commands.add(EntryDraft(kind: .task, title: "quokka feed", day: today))
        _ = commands.toggleDone(done)
        let ran = Search.run("quokka", in: queries.searchDocs(today: today), today: today)
        let ids = Search.openFirst(ran).map(\.id)
        let o = try #require(ids.firstIndex(of: "e:\(open.id.uuidString)"))
        let d = try #require(ids.firstIndex(of: "e:\(done.id.uuidString)"))
        #expect(o < d)
    }

    @Test func theSearchScreenOrdersOpenFirst() throws {
        let src = try Self.source("MiraFeatures/Search/SearchView.swift")
        #expect(src.contains("Search.openFirst(Search.run(q, in: all"))
    }

    // MARK: U: back from a result, the field stays unfocused

    @Test func backFromAResultDoesNotFocusTheField() throws {
        let src = try Self.source("MiraFeatures/Search/SearchView.swift")
        // The open focus waits behind the returning check.
        let check = try #require(src.range(of: "if SearchView.returningFromResult {"))
        let focus = try #require(src.range(of: "try? await Task.sleep(for: .milliseconds(200))\n            focused = true"))
        #expect(check.lowerBound < focus.lowerBound)
        let between = String(src[check.lowerBound..<focus.lowerBound])
        #expect(between.contains("SearchView.returningFromResult = false"), "the flag is used once")
        #expect(between.contains("return"), "coming back skips the focus")
    }

    @Test func openingAResultMarksTheWayBackAndDropsFocus() throws {
        let src = try Self.source("MiraFeatures/Search/SearchView.swift")
        let open = try #require(src.range(of: "private func open(_ doc: SearchDoc)"))
        let body = String(src[open.lowerBound...])
        #expect(body.contains("else { SearchView.returningFromResult = true }"), "a result in another place marks the return")
        #expect(body.contains("focused = false"))
        #expect(src.contains(".sheet(item: $editing, onDismiss: { focused = false })"), "closing a result over Search leaves the field alone")
    }
}
