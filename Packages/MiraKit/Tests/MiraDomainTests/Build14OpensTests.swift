import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraParse
import MiraPreviewData

/// Build 14, 2.3 finished: a row that looks pressable opens the thing it names. An area's
/// Coming up rows and Due rows open their project, Year › Ahead's rows their project, person or
/// task, people on the item card their page, and Filed today rows what was filed (a deleted one
/// says "In Trash" and opens nothing). Made-up data only.
@MainActor
@Suite("Build 14 opens (2.3)")
struct Build14OpensTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today

    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/" + path), encoding: .utf8)
    }

    @Test func aheadRowsSayWhatTheyOpen() throws {
        let q = Queries(context)
        let c = PreviewWorld.commands(context)
        // One of each: a project's deadline, a birthday, a dated task.
        _ = try c.addProject(title: "zz paint the shed", deadline: today.adding(days: 20), deadlineKind: .hard)
        let soon = today.adding(days: 12)
        _ = try c.addPerson(name: "Zed Quill", birthday: MonthDay(month: soon.month, day: soon.day))
        let task = Entry(kind: .task, title: "zz post the forms", day: today.adding(days: 5))
        task.state = .filed
        context.insert(task)
        try context.save()
        let items = q.ahead(today: today)
        #expect(items.contains { $0.kind == .birthday } && items.contains { $0.kind == .task })
        let deadlines = items.filter { $0.kind == .hard || $0.kind == .soft }
        #expect(!deadlines.isEmpty)
        for d in deadlines { guard case .project? = d.opens else { Issue.record("\(d.title) should open its project"); continue } }
        for b in items where b.kind == .birthday { guard case .person? = b.opens else { Issue.record("\(b.title) should open its person"); continue } }
        for t in items where t.kind == .task { guard case .entry? = t.opens else { Issue.record("\(t.title) should open itself"); continue } }
        // A calendar's plan has nothing of Mira's to open: it opens its day.
        #expect(AheadItem(id: "ev-1", day: today, title: "Trip", kind: .span, detail: "").opens == nil)
        let view = try Self.source("MiraFeatures/Calendar/AheadTimeline.swift")
        #expect(view.contains("return Button { open(item) } label: {"))
        #expect(view.contains("case nil: openDay(item.day)"))
    }

    @Test func dueAndComingUpRowsOpenTheProject() throws {
        let cal = try Self.source("MiraFeatures/Calendar/CalendarPages.swift")
        #expect(cal.contains("Button { session.opening = .project(d.project.id); openPlace(.vision) } label: {"))
        #expect(!cal.contains("Button { openDay(d.day) } label: {"), "Due rows open the project, not the day")
        let vision = try Self.source("MiraFeatures/Vision/VisionView.swift")
        #expect(vision.contains("Button { open(d.project) } label: {"))
    }

    @Test func peopleOnTheItemCardOpenTheirPage() throws {
        let today = try Self.source("MiraFeatures/Today/TodayView.swift")
        #expect(today.contains("Button { dismiss(); session.opening = .person(person.id); openPlace(.library) } label: {"))
        #expect(!today.contains("row(\"With\", Text(entry.livePeople"))
    }

    @Test func filedTodayRowsOpenWhatWasFiledOrSayInTrash() throws {
        let q = Queries(context)
        let c = PreviewWorld.commands(context)
        let page = c.page(for: today)
        _ = c.file([LineToFile(parsed: RuleParser.parse("zz return the hedge trimmer", context: q.parseContext(day: today)))], on: page, gate: 0)
        try context.save()
        let row = try #require(q.filedToday(today: today).first { $0.text == "zz return the hedge trimmer" })
        let id = try #require(row.id, "the row carries the thing's id")
        let entry = try #require(try context.fetch(FetchDescriptor<Entry>()).first { $0.id == id })
        #expect(entry.title == "zz return the hedge trimmer" && !row.inTrash)
        _ = c.delete(entry)
        let gone = try #require(q.filedToday(today: today).first { $0.text == "zz return the hedge trimmer" })
        #expect(gone.inTrash, "a deleted thing says In Trash")
        let inbox = try Self.source("MiraFeatures/Inbox/InboxView.swift")
        #expect(inbox.contains("static func opens(_ f: FiledLine) -> Bool { f.id != nil && !f.inTrash }"))
        #expect(inbox.contains("static func under(_ f: FiledLine) -> String { f.inTrash ? \"In Trash\" : f.filedTo }"))
        #expect(inbox.contains("Button { session.opening = .entry(id) } label:"))
        // 5.74 matches on the same ids.
        let rules = try Self.source("MiraDomain/InboxRules.swift")
        #expect(rules.contains("let filed = Set(filedToday(today: today).compactMap(\\.id))"))
    }

    /// Every arrow sits on something that opens: a Button's label, a row with a press action, or
    /// a menu. An arrow on a plain row would promise a press that does nothing.
    @Test func everyArrowIsOnSomethingThatOpens() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
        let press = try NSRegularExpression(pattern: #"Button|NavigationLink|onTapGesture|isButton|Menu|label:"#)
        for folder in ["MiraFeatures", "MiraDesign"] {
            let dir = root.appendingPathComponent(folder)
            for url in FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil)!.compactMap({ $0 as? URL }) where url.pathExtension == "swift" {
                let lines = try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")
                for (i, l) in lines.enumerated() where l.contains("LineIcon(.chevR") && !l.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                    let window = lines[max(0, i - 60)...i].joined(separator: "\n")
                    #expect(press.firstMatch(in: window, range: NSRange(window.startIndex..., in: window)) != nil,
                            "\(url.lastPathComponent):\(i + 1) has an arrow on a row that opens nothing")
                }
            }
        }
    }
}
