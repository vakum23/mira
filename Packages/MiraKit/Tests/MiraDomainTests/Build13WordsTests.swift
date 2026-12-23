#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
@testable import MiraCore
import MiraModel
@testable import MiraDomain
import MiraServices
import MiraPreviewData

/// Reads a package source file, for the source guards below.
func build13Source(_ path: String) throws -> String {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
}

/// Every Swift file under a package folder, path and text.
func build13Sources(under folder: String) -> [(String, String)] {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let dir = root.appendingPathComponent(folder)
    let files = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
    return files.filter { $0.pathExtension == "swift" }.compactMap { url in
        (try? String(contentsOf: url, encoding: .utf8)).map { (url.path.replacingOccurrences(of: root.path + "/", with: ""), $0) }
    }
}

/// Build 13, 1.5: "Let go" meant two things. Now it is "Delete" (to Trash, with Undo) everywhere,
/// "Skip this time" on one day of a repeat, and tasks let go before are listed in Trash.
@MainActor
@Suite("1.5 Delete, not Let go")
struct DeleteNotLetGoTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today

    @Test func deleteGoesToTrashWithUndo() throws {
        let c = Commands(context: context)
        let (e, _) = try c.add(EntryDraft(kind: .task, title: "post the parcel", day: today))
        let undo = c.delete(e, on: today)
        #expect(e.deletedAt != nil && e.status == .open)
        #expect(undo.message == "Deleted post the parcel · in Trash")
        #expect(Queries(context).trash().contains { $0 === e })
        try undo.revert()
        #expect(e.deletedAt == nil)
        #expect(Commands.deleteWord(repeating: false, onADay: true) == "Delete")
    }

    @Test func oneDayOfARepeatIsSkipThisTime() throws {
        let c = Commands(context: context)
        let (e, _) = try c.add(EntryDraft(kind: .task, title: "water the ferns", day: today, repeatRule: .daily))
        let undo = c.delete(e, on: today)
        #expect(e.deletedAt == nil, "the series stays")
        #expect(e.occurrence(on: today)?.isSkipped == true)
        #expect(undo.message == "Skipped water the ferns this time")
        try undo.revert()
        #expect(e.occurrence(on: today)?.isSkipped != true)
        #expect(Commands.deleteWord(repeating: true, onADay: true) == "Skip this time")
        #expect(Commands.deleteWord(repeating: true, onADay: false) == "Delete")
    }

    @Test func tasksLetGoEarlierAreListedAndNotEmptied() throws {
        let c = Commands(context: context)
        let q = Queries(context)
        let (e, _) = try c.add(EntryDraft(kind: .task, title: "old let go", day: today))
        _ = c.letGo(e)
        #expect(q.letGoEarlier().contains { $0 === e })
        #expect(!q.trashAll().contains { $0.id == e.persistentModelID }, "not in Trash itself")
        #expect(q.trashRowCount() == q.trashAll().count + q.letGoEarlier().count)
        _ = c.emptyAllTrash()
        c.commitPendingPurge()
        #expect(q.letGoEarlier().contains { $0 === e }, "Empty trash never takes them")
        let back = c.bringBack(e)
        #expect(e.status == .open && !q.letGoEarlier().contains { $0 === e })
        try back.revert()
        #expect(e.status == .letGo, "the stored status stays, so files still import and export")
    }

    @Test func theNotificationSaysDelete() {
        #expect(LocalNudgeScheduler.deleteTitle == "Delete")
        #expect(NudgeAction.delete.rawValue == "mira.letgo", "a nudge already delivered still answers")
    }

    /// No screen offers "Let go" any more; only the "Let go earlier" list names it.
    @Test func noScreenSaysLetGo() {
        let pattern = try! Regex(#""[^"\n]*\b[Ll]et (it )?go\b[^"\n]*""#)
        for (path, src) in build13Sources(under: "Sources") + build13Sources(under: "../../App") {
            for line in src.split(separator: "\n") where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                let code = line.components(separatedBy: " // ").first ?? String(line)
                guard code.contains(pattern) else { continue }
                if code.contains("Let go earlier") || code.contains("Tasks you let go before") || code.contains("Undo(\"Let go of") { continue }
                Issue.record("\(path): \(line)")
            }
            if path.hasPrefix("Sources/MiraFeatures") || path.hasPrefix("Sources/MiraServices") {
                #expect(!src.contains(".letGo("), "\(path) still lets things go")
            }
        }
    }
}
#endif
