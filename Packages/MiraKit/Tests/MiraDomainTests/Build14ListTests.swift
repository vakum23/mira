#if canImport(SwiftData)
import Foundation
import SwiftData
import SwiftUI
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
@testable import MiraDesign
@testable import MiraFeatures
import MiraPreviewData

/// Build 14, the lists astrid hit (spec 5.24 to 5.32): writing a list line by line, Return,
/// empty lines, Make it a task, the count, names that wrap, and the •••.
@MainActor
@Suite(.serialized)
struct Build14ListTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: MiraDomain.Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }

    func list(_ lines: [String], ticks: [Bool] = []) throws -> MasterList {
        let l = MasterList(title: "Safeway run", lines: lines, lineDone: ticks)
        context.insert(l)
        try context.save()
        return l
    }

    /// Each line with its tick, to check ticks stay with their own lines.
    func pairs(_ l: MasterList) -> [String: Bool] {
        Dictionary(uniqueKeysWithValues: zip(l.lines, l.ticks).map { ($0, $1) })
    }

    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static func source(_ rel: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(rel), encoding: .utf8)
    }
    static let page = "Sources/MiraFeatures/Library/ListsInCollections.swift"

    /// The text of one function or view in a source file: from its line to the next `private func`
    /// or `///` at the same indent.
    static func body(of start: String, in src: String) -> String {
        guard let r = src.range(of: start) else { return "" }
        let rest = src[r.upperBound...]
        let end = rest.range(of: "\n    /// ")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    // MARK: 5.26 Return opens a line under the one being written

    @Test func insertingALineUnderAnotherKeepsEveryTickOnItsOwnLine() throws {
        let l = try list(["eggs", "milk", "bread", "salt"], ticks: [true, false, true, false])
        let before = pairs(l)
        let undo = try commands.insertLine("lemons", after: 1, of: l)
        #expect(l.lines == ["eggs", "milk", "lemons", "bread", "salt"])
        #expect(l.lineDone == [true, false, false, true, false])
        for (line, tick) in before { #expect(pairs(l)[line] == tick, "\(line) lost its tick") }
        #expect(undo.message == "Added")
        try undo.revert()
        #expect(l.lines == ["eggs", "milk", "bread", "salt"] && l.lineDone == [true, false, true, false])
    }

    /// The spec's test: Return in the middle of a ticked list, several times over, as she writes
    /// line after line under the one she was on.
    @Test func returnInTheMiddleOfATickedListKeepsEveryTick() throws {
        let l = try list(["charger", "passport", "shoes", "socks"], ticks: [true, true, false, true])
        let before = pairs(l)
        var at = 1 // Return on "passport"
        var undos: [Undo] = []
        for words in ["adapter", "headphones", "book"] {
            undos.append(try commands.insertLine(words, after: at, of: l))
            at += 1 // the opened line moves down under the one just saved
        }
        #expect(l.lines == ["charger", "passport", "adapter", "headphones", "book", "shoes", "socks"])
        #expect(l.ticks == [true, true, false, false, false, false, true])
        for (line, tick) in before { #expect(pairs(l)[line] == tick, "\(line) lost its tick") }
        for u in undos.reversed() { try u.revert() }
        #expect(l.lines == ["charger", "passport", "shoes", "socks"] && l.lineDone == [true, true, false, true])
    }

    @Test func insertingAtTheTopAndAtTheEnd() throws {
        let l = try list(["b"], ticks: [true])
        _ = try commands.insertLine("a", after: -1, of: l)
        _ = try commands.insertLine("c", after: 1, of: l)
        #expect(l.lines == ["a", "b", "c"] && l.ticks == [false, true, false])
        // Ticks written short (an older list) are read as unticked, and stay in step.
        let old = try list(["x", "y"])
        _ = try commands.insertLine("z", after: 0, of: old)
        #expect(old.lines == ["x", "z", "y"] && old.lineDone == [false, false, false])
    }

    @Test func anEmptyOrMisplacedLineIsRefused() throws {
        let l = try list(["a"])
        #expect(throws: DomainError.emptyTitle) { try commands.insertLine("   ", after: 0, of: l) }
        #expect(throws: DomainError.notFound) { try commands.insertLine("b", after: 1, of: l) }
        #expect(throws: DomainError.notFound) { try commands.insertLine("b", after: -2, of: l) }
        #expect(l.lines == ["a"])
    }

    @Test func theOpenedLineSitsUnderItsLine() {
        #expect(ListSlot.slots(lines: 3, opened: nil) == [.line(0), .line(1), .line(2)])
        #expect(ListSlot.slots(lines: 3, opened: 1) == [.line(0), .line(1), .opened, .line(2)])
        #expect(ListSlot.slots(lines: 3, opened: -1) == [.opened, .line(0), .line(1), .line(2)])
        // A stale place (the list got shorter) shows no opened line.
        #expect(ListSlot.slots(lines: 1, opened: 4) == [.line(0)])
    }

    @Test func theCursorFollowsItsLineWhenLinesComeAndGo() {
        #expect(ListSlot.shifted(.line(4), removedAt: 2) == .line(3))
        #expect(ListSlot.shifted(.line(1), removedAt: 2) == .line(1))
        #expect(ListSlot.shifted(.line(2), removedAt: 2) == nil)
        #expect(ListSlot.shifted(.add, removedAt: 0) == .add)
        #expect(ListSlot.shifted(.line(3), insertedAt: 3) == .line(4))
        #expect(ListSlot.shifted(.line(2), insertedAt: 3) == .line(2))
        #expect(ListSlot.shifted(nil, insertedAt: 0) == nil)
    }

    @Test func returnSavesAndOpensALineAndAnEmptyLineFinishes() throws {
        let src = try Self.source(Self.page)
        let onLine = Self.body(of: "private func returnInLine(", in: src)
        #expect(onLine.contains("opened = index") && onLine.contains("focus = .opened"))
        #expect(onLine.contains("focus = .add"))       // on the last line
        #expect(onLine.contains("focus = nil"))        // on an empty line
        let inOpened = Self.body(of: "private func returnInOpened(", in: src)
        #expect(inOpened.contains("insertLine(words, after: at, of: list)") && inOpened.contains("opened = at + 1"))
        let add = Self.body(of: "private func addLine(", in: src)
        #expect(add.contains("guard !words.isEmpty else { focus = nil; return }"))
    }

    // MARK: 5.27 An emptied line is deleted

    /// The spec's test: an empty line deletes, and Undo brings it back with its tick.
    @Test func anEmptiedLineDeletesAndUndoRestoresItWithItsTick() throws {
        let l = try list(["eggs", "milk", "bread"], ticks: [false, true, false])
        let undo = try commands.deleteLine(at: 1, of: l)
        #expect(l.lines == ["eggs", "bread"] && l.ticks == [false, false])
        #expect(!undo.message.isEmpty)
        try undo.revert()
        #expect(l.lines == ["eggs", "milk", "bread"] && l.lineDone == [false, true, false])
    }

    @Test func leavingALineEmptyDeletesItInsteadOfBringingBackTheOldWords() throws {
        let src = try Self.source(Self.page)
        let save = Self.body(of: "private func saveLine(", in: src)
        #expect(save.contains("if words.isEmpty {") && save.contains("deleteLine(index)"))
        #expect(!save.contains("!= list.lines[index] else { return }\n        _ = try? session.perform { try $0.editLine(at: index, of: list, to: t) }"))
    }

    @Test func backspaceInAnEmptyLineIsSeen() throws {
        let mark = EmptyLineKey.mark
        #expect(EmptyLineKey.shown("") == mark && EmptyLineKey.shown("milk") == "milk")
        #expect(EmptyLineKey.change(was: "", now: "") == .backspaceWhenEmpty)
        #expect(EmptyLineKey.change(was: "m", now: "") == .words(""))
        #expect(EmptyLineKey.change(was: "", now: mark + "b") == .words("b"))
        #expect(EmptyLineKey.change(was: "mil", now: "milk") == .words("milk"))
        // The mark is never saved.
        #expect(EmptyLineKey.change(was: "", now: "b" + mark) == .words("b"))
        // Away from the cursor an empty field is truly empty, so "Add a line" shows.
        #expect(EmptyLineKey.shown("", armed: false) == "")
        #expect(EmptyLineKey.change(was: "", now: "", armed: false) == .words(""))
        let src = try Self.source(Self.page)
        #expect(src.contains("EmptyLineKey.binding($newLine, armed: focus == .add"))
    }

    @Test func backspaceDeletesTheLineAndGoesToTheLineAbove() throws {
        let src = try Self.source(Self.page)
        let back = Self.body(of: "private func backspaceInLine(", in: src)
        #expect(back.contains("deleteLine(index)") && back.contains("focus = index > 0 ? .line(index - 1) : nil"))
    }

    // MARK: 5.24, 5.25 No buttons on a tapped line; Make it a task

    /// The spec's test: no button appears on a line when it is tapped. The line's only button is
    /// its box; the rest is on the press-and-hold menu, a swipe, and VoiceOver.
    @Test func noButtonAppearsOnATappedLine() throws {
        let src = try Self.source(Self.page)
        let row = Self.body(of: "private func lineRow(", in: src)
        #expect(!row.isEmpty)
        let fields = row.components(separatedBy: ".contextMenu")[0]
        #expect(!fields.contains("Button("), "a button is drawn on the line")
        #expect(!fields.contains("if active"))
        #expect(!src.contains("→ Anytime") && !src.contains("Send to Anytime"))
        let menu = row.components(separatedBy: ".contextMenu")[1]
        for item in ["Button(done ? \"Untick\" : \"Tick\"", "ReorderMenuItems(lineMoves(index))",
                     "Button(ListLineWords.makeTask", "Button(ListLineWords.delete, role: .destructive"] {
            #expect(menu.contains(item), "\(item) missing from the menu")
        }
        #expect(ListLineWords.makeTask == "Make it a task" && ListLineWords.delete == "Delete line")
        // Swipe left deletes, with the delete command's Undo.
        #expect(row.contains(".swipeToDelete(action: delete)"))
        #expect(src.contains("_ = try? session.perform { try $0.deleteLine(at: index, of: list) }"))
    }

    @Test func aSwipeOpensDeleteOrDeletesAndAScrollLeavesTheRow() {
        #expect(SwipeReach.reach(dx: -10, dy: 0) == .closed)
        #expect(SwipeReach.reach(dx: -SwipeReach.button, dy: 4) == .open)
        #expect(SwipeReach.reach(dx: -SwipeReach.all - 1, dy: 10) == .delete)
        #expect(SwipeReach.reach(dx: 60, dy: 0) == .closed)
        // Mostly up or down: a scroll.
        #expect(SwipeReach.reach(dx: -200, dy: 260) == .closed)
        #expect(SwipeReach.button >= HitSize.full)
    }

    @Test func makeItATaskKeepsTheLineAndSaysWhereTheTaskWent() throws {
        let l = try list(["call the vet", "milk"], ticks: [false, true])
        let before = queries.anytime().count
        let (task, undo) = try commands.makeTask(fromLineAt: 1, of: l)
        #expect(undo.message == "Task made, in Anytime")
        #expect(task.title == "milk" && task.isAnytime)
        #expect(queries.anytime().count == before + 1)
        #expect(l.lines == ["call the vet", "milk"] && l.ticks == [false, true])
        try undo.revert()
        #expect(queries.anytime().count == before)
        #expect(l.lines == ["call the vet", "milk"] && l.ticks == [false, true])
        #expect(throws: DomainError.notFound) { try commands.makeTask(fromLineAt: 9, of: l) }
        // The toast offers Open beside Undo.
        let src = try Self.source(Self.page)
        #expect(src.contains("session.show(undo, open: { session.opening = .entry(task.id) })"))
    }

    // MARK: 5.28 A way to finish

    @Test func doneSitsAboveTheOnScreenKeyboardOnly() throws {
        #expect(OnScreenKeyboard.isUp(height: 336, top: 476, screenHeight: 812))
        // An iPad's own keyboard leaves a short strip: no Done.
        #expect(!OnScreenKeyboard.isUp(height: 55, top: 1311, screenHeight: 1366))
        // Gone below the screen.
        #expect(!OnScreenKeyboard.isUp(height: 336, top: 812, screenHeight: 812))
        let library = try Self.source("Sources/MiraFeatures/Library/LibraryView.swift")
        #expect(library.contains(".keyboardDoneBar(writingList)"))
        let bar = try Self.source("Sources/MiraDesign/KeyboardBar.swift")
        #expect(bar.contains("#if os(iOS)") && bar.contains(".scrollDismissesKeyboard(.interactively)"))
        #expect(bar.contains("Button(\"Done\")") && bar.contains(".safeAreaInset(edge: .bottom"))
        // What's being written is scrolled clear.
        #expect(try Self.source(Self.page).contains("if let id = Self.scrollID(focus)"))
        #expect(ListPage.scrollID(.line(3)) == ListPage.lineID(3) && ListPage.scrollID(.add) == ListPage.addID)
    }

    // MARK: 5.29 No blue tick key

    @Test func noFieldUsesTheBlueDoneKey() throws {
        let sources = Self.root.appendingPathComponent("Sources")
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(files.count > 50)
        for url in files {
            let text = try String(contentsOf: url, encoding: .utf8)
            #expect(!text.contains(".submitLabel(.done)"), "\(url.lastPathComponent) still uses the blue tick key")
        }
        // Lists use the plain return key.
        let src = try Self.source(Self.page)
        #expect(!src.contains(".submitLabel(.next)") && src.contains(".submitLabel(.return)"))
        // The event's title moves on to its place.
        let form = try Self.source("Sources/MiraFeatures/Calendar/EventForm.swift")
        #expect(form.contains(".submitLabel(inCalendar ? .next : .return)") && form.contains("placeFocused = true"))
    }

    // MARK: 5.30 Names wrap, and Return saves them

    @Test func returnInANameSavesItAndNeverAddsALineBreak() {
        #expect(TitleReturn.read("Packing for LA", was: "Packing for L") == ("Packing for LA", false))
        // Return at the end, or with the cursor in the middle.
        #expect(TitleReturn.read("Packing for LA\n", was: "Packing for LA") == ("Packing for LA", true))
        #expect(TitleReturn.read("Packing\n for LA", was: "Packing for LA") == ("Packing for LA", true))
        // Lines pasted in become one line.
        #expect(TitleReturn.read("Packing\nfor LA", was: "") == ("Packing for LA", false))
        #expect(TitleReturn.read("a\n\nb\n", was: "x") == ("a b", false))
        // The empty line's mark still in the field after the first letter (build 14, iPhone).
        #expect(TitleReturn.read("\u{200B}teh\n", was: "teh") == ("teh", true))
        // Autocorrect commits the word with the Return: her words are the new ones.
        #expect(TitleReturn.read("the\n", was: "teh") == ("the", true))
        // A break in the middle with other changes is still a paste.
        #expect(TitleReturn.read("the\nend", was: "teh") == ("the end", false))
    }

    @Test func everyNameIsATitleFieldThatWraps() throws {
        let src = try Self.source(Self.page)
        #expect(src.contains("TitleField(\"Name this list\", text: $title"))
        #expect(src.contains("TitleField(\"Name this list\", text: $newTitle, submit: addList)"))
        #expect(src.contains(".lineLimit(3).multilineTextAlignment(.leading)"))
        let library = try Self.source("Sources/MiraFeatures/Library/LibraryView.swift")
        #expect(library.contains("TitleField(\"Title\", text: $title, submit: save)"))          // a note
        #expect(library.contains("foregroundStyle(Color.miraNavy).lineLimit(3)"))              // a page's heading
        #expect(try Self.source("Sources/MiraFeatures/Vision/VisionView.swift")
            .contains("PlainField(placeholder: \"What is it?\", text: $title, failed: failed, wraps: true"))   // a project
        #expect(try Self.source("Sources/MiraFeatures/Library/CollectionSheets.swift")
            .contains("text: $title, failed: failed, wraps: true, submit: save)"))                 // a collection
        #expect(try Self.source("Sources/MiraFeatures/Library/CollectionsAndPeople.swift")
            .contains("PlainField(placeholder: \"Name\", text: $name, failed: failed, wraps: true"))  // a person
        let field = try Self.source("Sources/MiraFeatures/Root/PlainField.swift")
        #expect(field.contains("TitleField(placeholder, text: $text, submit: submit)"))
        let title = try Self.source("Sources/MiraDesign/TitleField.swift")
        #expect(title.contains("axis: .vertical") && !title.contains("lineLimit"))
    }

    // MARK: 5.31 Count what's done

    @Test func aListCountsWhatsDone() throws {
        #expect(ListLeft(left: 11, total: 12).words == "1 of 12 done")
        #expect(ListLeft(left: 12, total: 12).words == "12 lines")
        #expect(ListLeft(left: 1, total: 1).words == "1 line")
        #expect(ListLeft(left: 0, total: 12).words == "All done")
        #expect(ListLeft(left: 0, total: 0).words == "")
        let l = try list(Array(repeating: "x", count: 12).enumerated().map { "line \($0.offset)" }, ticks: [true])
        #expect(queries.linesLeft(in: l).words == "1 of 12 done")
        #expect(queries.linesLeft(in: l).done == 1)
        // The Collections row and VoiceOver say the same words as the page.
        let src = try Self.source(Self.page)
        #expect(src.contains("let left = session.queries.linesLeft(in: l).words"))
        #expect(src.contains(".accessibilityValue(left)"))
        #expect(src.contains("Text(left.words)"))
    }

    // MARK: 5.32 The •••

    @Test func aLoneMoreIsAFullTapInTheSearchIconsInk() throws {
        #expect(MoreDots.side == HitSize.full)
        #expect(MoreDots.ink == MiraTheme.ink)
        let src = try Self.source(Self.page)
        #expect(src.contains("MoreDots()") && !src.contains("IconTap(.dots"))
        // No lone ••• anywhere is small or faint.
        let features = Self.root.appendingPathComponent("Sources/MiraFeatures")
        let files = FileManager.default.enumerator(at: features, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        for url in files {
            let text = try String(contentsOf: url, encoding: .utf8)
            #expect(!text.contains("IconTap(.dots"), "\(url.lastPathComponent) draws its own •••")
        }
    }
}
#endif
