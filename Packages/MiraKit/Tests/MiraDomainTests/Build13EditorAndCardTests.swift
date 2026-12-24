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

/// Build 13: 3.7 words, 3.10 project page, 3.14 notes, 3.15 marks, 3.16 system controls,
/// 3.17 the editor's links, 2.7 Move to, 2.9 Edit, 2.13 the item card and row menus.
@MainActor
@Suite("3.7–3.17, 2.7–2.13 editor, card and menus")
struct EditorAndCardBuild13Tests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today

    // 3.7
    @Test func deadlineChipsSayWhatTheyMean() throws {
        let src = try build13Source("Sources/MiraFeatures/Vision/VisionView.swift")
        #expect(!src.contains("ChipButton(\"Soft\"") && !src.contains("ChipButton(\"Hard\""))
        #expect(src.components(separatedBy: "ChipButton(DeadlineWords.hardWords").count - 1 == 3, "new, edit and the deadline sheet")
        let cal = try build13Source("Sources/MiraFeatures/Calendar/CalendarPages.swift")
        #expect(!cal.contains("\"hard deadline\"") && !cal.contains("\"soft deadline\""))
    }

    @Test func everyCalendarViewHasItsLine() {
        let ids = CalendarView.DayStyle.allCases.map(\.rawValue) + CalendarView.WeekStyle.allCases.map(\.rawValue)
            + CalendarView.MonthStyle.allCases.map(\.rawValue) + CalendarView.YearStyle.allCases.map(\.rawValue)
        for id in ids { #expect(CalViewsSheet.what[id]?.isEmpty == false, "\(id) has no one-line explanation") }
        #expect(CalViewsSheet.what["Blocks"] == "the day on the hours")
    }

    // 3.10
    @Test func theDeadlinePillSetsJustTheDeadline() throws {
        let c = Commands(context: context)
        let (p, _) = try c.addProject(title: "shed", why: "room for tools")
        let due = today.adding(days: 30)
        let undo = c.setDeadline(p, to: due, kind: .hard)
        #expect(p.deadline == due && p.deadlineKind == .hard && p.why == "room for tools")
        #expect(undo.message == "Deadline \(Labels.shortMonthName(due.month)) \(due.day)")
        try undo.revert()
        #expect(p.deadline == nil)
        #expect(c.setDeadline(p, to: nil, kind: .soft).message == "No deadline")
        let src = try build13Source("Sources/MiraFeatures/Vision/VisionView.swift")
        #expect(src.contains("Button { editingDeadline = true } label:"))
        #expect(src.contains("DayPicker(day: $deadline, today: session.today, noneLabel: \"None\", weekStart: session.weekStart, startsOpen: true)"))
        #expect(src.contains(".init(.linked, \"Linked\")") && !src.contains(".init(.activity, \"Activity\")"))
    }

    // 3.14
    @Test func pinnedNotesShowOnceAndTopicsCanBeMade() throws {
        let lib = try build13Source("Sources/MiraFeatures/Library/LibraryView.swift")
        #expect(!lib.contains("!$0.isPinned || true"))
        #expect(lib.contains("Dictionary(grouping: notes.filter { !$0.isPinned })"))
        #expect(lib.contains("LineIcon(.copy, size: 11); Text(\"Copy text\")"))
        #expect(MiraIcon.allCases.contains(.copy))
        #expect(NoteTopics.keys(noteTopics: ["Ideas", nil, "books"], made: ["Garden", "ideas"]) == ["books", "Garden", "Ideas", ""])
        #expect(NoteTopics.adding("Garden", to: [], existing: ["Ideas"]) == ["Garden"])
        #expect(NoteTopics.adding(" ideas ", to: [], existing: ["Ideas"]) == nil, "already a topic")
        #expect(NoteTopics.adding("  ", to: [], existing: []) == nil)
        #expect(NoteTopics.stillEmpty(["Garden", "Ideas"], noteTopics: ["ideas"]) == ["Garden"])
        var p = Preferences()
        p.madeTopics = ["Garden"]
        let back = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(p))
        #expect(back.madeTopics == ["Garden"])
        #expect(!lib.contains("d.topic = t\n"), "Add a topic no longer makes a note")
        #expect(lib.contains("session.preferences.madeTopics = next"))
    }

    // 3.15, 3.16
    @Test func noDoubleMarksAndNoSystemControls() throws {
        let nb = try build13Source("Sources/MiraFeatures/Notebook/NotebookView.swift")
        #expect(!nb.contains("Button(\"Not a task\")"))
        #expect(!nb.contains("Toggle(\"\""))
        // Build 14, 5.69 named the switch "Show Mira's notes"; still the shared switch.
        #expect(nb.contains("MiraSwitch(NotebookMoreSheet.marksLabel, isOn: $showMarks)"))
        let editor = try build13Source("Sources/MiraDesign/ItemEditor.swift")
        #expect(!editor.contains(".confirmationDialog("))
        #expect(editor.contains("confirmLabel: \"This day only\"") && editor.contains("secondaryLabel: \"Every time\""))
    }

    // 3.17
    @Test func theEditorMakesNewProjectsAndPeopleOnSave() throws {
        let c = Commands(context: context)
        let before = Queries(context).projects().count
        let made = try c.makeLinks(project: " garden shed ", people: ["Nia Okafor", "nia okafor", " "])
        #expect(made.project?.title == "garden shed")
        #expect(made.people.map(\.name) == ["Nia Okafor"], "once, and blanks skipped")
        #expect(Queries(context).projects().count == before + 1)
        #expect(made.undo.message == "Added garden shed and Nia Okafor")
        try made.undo.revert()
        #expect(Queries(context).projects().count == before)
        let editor = try build13Source("Sources/MiraDesign/ItemEditor.swift")
        #expect(editor.contains("newLabel: \"New project…\"") && editor.contains("newLabel: \"New person…\""))
        #expect(!editor.contains("if !projects.isEmpty {") && !editor.contains("if !people.isEmpty {"), "always shown")
    }

    // 2.7
    @Test func moveToHidesAnytimeForEvents() throws {
        #expect(MoveToSheet.noneLabel(anytime: true) == "Anytime")
        #expect(MoveToSheet.noneLabel(anytime: false) == nil)
        let today = try build13Source("Sources/MiraFeatures/Today/TodayView.swift")
        #expect(today.components(separatedBy: "anytime: entry.kind != .event").count - 1 >= 1)
        #expect(today.contains("anytime: m.item.entry.kind != .event"))
    }

    // 2.9
    @Test func editInAMenuGoesStraightToTheEditor() throws {
        let today = try build13Source("Sources/MiraFeatures/Today/TodayView.swift")
        #expect(today.contains("editing = EditorTarget(mode: .edit(item.entry, day: item.day), direct: true)"))
        #expect(today.contains("edit: editDirect)") && today.contains("editItem: editDirect)"))
        let cards = try build13Source("Sources/MiraFeatures/Today/TodayCards.swift")
        #expect(cards.contains("case .edit: (edit ?? open)(item)"))
        #expect(cards.contains("TaskRowMenuItems(edit: edit ?? open"))
    }

    // 2.13
    @Test func theCardHasStepsAndDeleteAndMenusShareOneOrder() throws {
        let today = try build13Source("Sources/MiraFeatures/Today/TodayView.swift")
        #expect(today.contains("$0.toggleSubtask(sub.id, of: entry)"), "the card shows and ticks steps")
        #expect(today.contains("$0.delete(entry, on: entry.isRepeating ? on : nil)"), "the card has Delete")
        #expect(TaskRowMenuItems.order == ["Edit", "Move to…", "Tomorrow", "Move up", "Move down", "Delete"])
        for file in ["Sources/MiraFeatures/Today/TodayCards.swift", "Sources/MiraFeatures/Vision/HabitsAndAnytime.swift",
                     "Sources/MiraFeatures/Vision/VisionView.swift"] {
            #expect(try build13Source(file).contains("TaskRowMenuItems("), "\(file) has its own menu order")
        }
        let sched = try build13Source("Sources/MiraFeatures/Today/StationerySchedule.swift")
        let edit = try #require(sched.range(of: "Button(\"Edit\") { menu(entry, .edit) }"))
        let move = try #require(sched.range(of: "Button(\"Move to…\") { menu(entry, .move) }"))
        let tomorrow = try #require(sched.range(of: "Button(\"Tomorrow\") { menu(entry, .tomorrow) }"))
        #expect(edit.lowerBound < move.lowerBound && move.lowerBound < tomorrow.lowerBound)
        // A step ticked from the card is one Undo.
        let c = Commands(context: context)
        let (e, _) = try c.add(EntryDraft(kind: .task, title: "pack", day: self.today, subtasks: [Subtask(title: "socks")]))
        let id = try #require(e.subtasks.first?.id)
        let u = c.toggleSubtask(id, of: e)
        #expect(e.subtasks.first?.isDone == true)
        try u.revert()
        #expect(e.subtasks.first?.isDone == false)
    }
}
#endif
