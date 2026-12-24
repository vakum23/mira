#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
@testable import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData
@testable import MiraDesign
@testable import MiraFeatures

/// Build 14, last batch part 1: the line card (5.45), the page's ••• sheet (5.46), Library ›
/// Notebook (5.47), the calendar prompt (5.48) and Calendar words (5.49).
@MainActor
@Suite("5.45–5.49 notebook and calendar")
struct NotebookCalendarBuild14Tests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today

    private func slice(_ src: String, from: String, to: String) -> String {
        guard let a = src.range(of: from), let b = src.range(of: to, range: a.upperBound..<src.endIndex) else { return "" }
        return String(src[a.lowerBound..<b.lowerBound])
    }

    // MARK: 5.45 the line card

    @Test func theLineCardSaysLeaveAsWritingAndGivesTheDateItsOwnRow() throws {
        let src = try build13Source("Sources/MiraFeatures/Notebook/NotebookView.swift")
        let card = slice(src, from: "struct MarkPopover: View", to: "// MARK: - Toolbar")
        #expect(!card.isEmpty)
        #expect(MarkPopover.leaveAsWriting == "Leave as writing")
        #expect(card.contains("Text(Self.leaveAsWriting)"))
        #expect(!card.contains("Text(\"Undo\")"), "the button read as undoing the last step")
        #expect(!card.contains("\"Not a task\""), "3.15: Note does the same")
        // When: its label above, the date button on a row of its own, as wide as the card.
        #expect(!card.contains("popRow(\"When\")"))
        #expect(card.contains("popLabel(\"When\")"))
        #expect(card.contains(".frame(maxWidth: .infinity, alignment: .leading)"))
        // Labels sit at the top of their row, not at mid height.
        #expect(card.contains("HStack(alignment: .top, spacing: 10)"))
        #expect(!card.contains("HStack(alignment: .center, spacing: 10)"))
    }

    // MARK: 5.46 the page's ••• sheet

    @Test func deletingTheOnlyPageLeavesABlankOneAndUndoBringsItBack() throws {
        let c = Commands(context: context, today: { self.today })
        let (only, _) = c.newPage(on: today.adding(days: -3), paper: "grid")
        only.typedText = "# shed plans\nbuy hinges"
        try context.save()
        let q = Queries(context)
        #expect(q.pages().count == 1)

        let undo = c.delete(only, deleteItems: false, blankPaper: "dotted")
        let left = q.pages()
        #expect(left.count == 1, "a blank page takes its place")
        #expect(left.first?.id != only.id)
        #expect(left.first?.dayISO == today.iso)
        #expect(left.first?.paperID == "dotted")
        #expect((left.first?.typedText ?? "").isEmpty && left.first?.drawing == nil)
        #expect(only.deletedAt != nil)
        #expect(undo.message == "Page in Trash · items kept · new blank page")

        try undo.revert()
        #expect(q.pages().map(\.id) == [only.id], "Undo takes the blank page away and brings the page back")
        #expect(only.deletedAt == nil)
    }

    @Test func deletingOneOfSeveralPagesMakesNoBlankPage() throws {
        let c = Commands(context: context, today: { self.today })
        let (a, _) = c.newPage(on: today.adding(days: -1))
        _ = c.newPage(on: today.adding(days: -2))
        let undo = c.delete(a, deleteItems: false)
        #expect(Queries(context).pages().count == 1)
        #expect(undo.message == "Page in Trash · items kept")
    }

    @Test func theDeleteSheetHasNoDeadEnd() throws {
        let src = try build13Source("Sources/MiraFeatures/Notebook/NotebookView.swift")
        let sheet = slice(src, from: "struct DeletePageSheet: View", to: "#if canImport(PencilKit)")
        #expect(!sheet.contains("Your only page") && !sheet.contains("Button(\"OK\")"))
        #expect(sheet.contains("blankPaper: blank"))
        #expect(DeletePageSheet.subtitle(items: 0, onlyPage: false) == "")
        #expect(DeletePageSheet.subtitle(items: 2, onlyPage: false) == "2 items came from this page.")
        #expect(DeletePageSheet.subtitle(items: 0, onlyPage: true) == "It's your only page, so a blank one takes its place.")
    }

    @Test func theMoreSheetHasOneSwitchForNewPagesAndPlainWords() throws {
        let src = try build13Source("Sources/MiraFeatures/Notebook/NotebookView.swift")
        let sheet = slice(src, from: "struct NotebookMoreSheet: View", to: "struct DeletePageSheet: View")
        #expect(NotebookMoreSheet.useForNewPages == "Use for new pages too")
        #expect(NotebookMoreSheet.turnPagesBy == "Turn pages by")
        #expect(sheet.contains("MiraSwitch(Self.useForNewPages"))
        #expect(!sheet.contains("\"New pages use this paper\").font"), "the line that contradicted the paper choice")
        #expect(!sheet.contains("Button(\"Use for new pages\")"))
        #expect(sheet.contains("menuRow(icon: nil, Self.turnPagesBy)"))
        #expect(!sheet.contains("\"All pages and search\""), "the back link already goes there")
        #expect(sheet.contains("menuLabel(.share, \"Export as PDF\")"))
        #expect(MiraIcon.allCases.contains(.share))
        // The same stored settings, no new ones.
        #expect(sheet.contains("session.preferences.paper = next"))
        #expect(sheet.contains("session.preferences.pageFlow = $0"))
    }

    @Test func turningTheSwitchOffGoesBackToTheEarlierPaper() {
        #expect(NotebookMoreSheet.paperWhenOff(page: .grid, before: .dot) == .dot)
        #expect(NotebookMoreSheet.paperWhenOff(page: .grid, before: .grid) == .lined)
        #expect(NotebookMoreSheet.paperWhenOff(page: .grid, before: nil) == .lined)
        #expect(NotebookMoreSheet.paperWhenOff(page: .lined, before: .lined) == .plain)
        for p in Preferences.Paper.allCases {
            for b in Preferences.Paper.allCases + [nil] {
                #expect(NotebookMoreSheet.paperWhenOff(page: p, before: b) != p, "off must change what new pages use")
            }
        }
    }

    // MARK: 5.47 Library › Notebook

    @Test func libraryNotebookHasOneBlackButtonAndOneSearch() throws {
        #expect(HeaderPage.notebook.control == .search(button: nil))
        #expect(HeaderFit.controlWidth(.search(button: nil), scale: 1) == HeaderFit.searchField)
        #expect(HeaderFit.controlWidth(.search(button: "x"), scale: 1) == HeaderFit.searchField + HeaderFit.below + HitSize.full)
        let lib = try build13Source("Sources/MiraFeatures/Library/LibraryView.swift")
        #expect(lib.contains("HeaderSearch(\"Search your handwriting\", text: $notebookQuery)"))
        #expect(!lib.contains("icon: .pencil,"))
        #expect(lib.components(separatedBy: "HeaderSearch(").count - 1 == 1, "one search on the page")
    }

    @Test func aPageRowLeadsWithItsHeadingOrFirstLine() throws {
        let c = Commands(context: context, today: { self.today })
        let (p, _) = c.newPage(on: today)
        #expect(NotebookOverview.rowTitle(p) == nil, "nothing written: the date alone")
        p.typedText = "buy hinges\ncall Sam"
        #expect(NotebookOverview.rowTitle(p) == "buy hinges")
        p.typedText = "buy hinges\n# shed plans"
        #expect(NotebookOverview.rowTitle(p) == "shed plans")
        let lib = try build13Source("Sources/MiraFeatures/Library/LibraryView.swift")
        let row = slice(lib, from: "private func phoneRow", to: "private func tile")
        let title = try #require(row.range(of: "if let title { Text(title)"))
        let date = try #require(row.range(of: "if let day {"))
        #expect(title.lowerBound < date.lowerBound, "the heading first, the date under it")
    }

    // MARK: 5.48 the calendar prompt

    @Test func theCalendarPromptIsOneSlimLine() throws {
        let src = try build13Source("Sources/MiraFeatures/Calendar/CalendarView.swift")
        #expect(src.contains("CalendarConnectLine { connectDismissed = true }"))
        #expect(!src.contains("Mira reads them from your calendars and never copies them."))
        let line = slice(src, from: "struct CalendarConnectLine: View", to: "private var text")
        #expect(!line.contains("Card {"))
        #expect(line.contains("ViewThatFits(in: .horizontal)"))
        #expect(CalendarConnectLine.words == "See your calendar events here too.")
    }

    // MARK: 5.49 Calendar words

    @Test func theDaysHoursAreItsSchedule() {
        #expect(DayMainCard.heading(.blocks) == "Schedule")
        #expect(DayMainCard.heading(.agenda) == "Agenda")
    }

    /// 5.49 as decided: a zero count is left out, on one line, the same words spoken.
    @Test func theTrayPillLeavesOutZeros() throws {
        #expect(TrayWords.pill(anytime: 5, inbox: 0) == "Anytime 5")
        #expect(TrayWords.pill(anytime: 0, inbox: 2) == "Inbox 2")
        #expect(TrayWords.pill(anytime: 5, inbox: 2) == "Anytime 5 · Inbox 2")
        #expect(TrayWords.pill(anytime: 0, inbox: 0) == "Anytime")
        #expect(TrayWords.spoken(anytime: 5, inbox: 0) == "Anytime 5")
        let src = try build13Source("Sources/MiraFeatures/Calendar/CalendarKit.swift")
        let pill = slice(src, from: "struct TrayPill: View", to: "enum TrayWords")
        #expect(!pill.isEmpty)
        #expect(!pill.contains("ViewThatFits"), "no two-line fallback")
        let pages = try build13Source("Sources/MiraFeatures/Calendar/CalendarPages.swift")
        #expect(!pages.contains("· Inbox \\(inbox.count)"), "the iPad and Mac tray use the same words")
    }

    @Test func yearAheadIncludesDatedTasksAndNextYears() {
        let soon = Entry(kind: .task, title: "return library books", day: today.adding(days: 4))
        let nextYear = Entry(kind: .task, title: "renew passport", day: LocalDay(year: today.year + 1, month: 6, day: 2))
        let done = Entry(kind: .task, title: "already done", day: today.adding(days: 5))
        done.status = .done
        let repeating = Entry(kind: .task, title: "water plants", day: today.adding(days: 6))
        repeating.repeatRule = .daily
        let todays = Entry(kind: .task, title: "today's own", day: today)
        let inbox = Entry(kind: .task, title: "unsorted", day: today.adding(days: 7), state: .inbox)
        let event = Entry(kind: .event, title: "dentist", day: today.adding(days: 8))
        for e in [soon, nextYear, done, repeating, todays, inbox, event] { context.insert(e) }
        try? context.save()

        let items = Queries(context).ahead(today: today)
        let titles = Set(items.filter { $0.kind == .task }.map(\.title))
        #expect(titles == ["return library books", "renew passport"])
        #expect(items.first { $0.title == "renew passport" }?.day.year == today.year + 1)
        let (months, _) = Ahead.months(items, today: today)
        #expect(!months.isEmpty, "not \"Nothing coming up yet\" while dated tasks exist")
    }
}
#endif
