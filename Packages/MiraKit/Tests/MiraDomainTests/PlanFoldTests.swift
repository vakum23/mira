#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
@testable import MiraFeatures
import MiraPreviewData

/// UX recheck W4: after an undone move, Plan my day opens again instead of saying what moved.
@MainActor
struct PlanFoldTests {
    @Test func undoReopensThePlan() throws {
        let container = PreviewWorld.makeContainer()
        let session = MiraSession(context: container.mainContext, today: { PreviewWorld.today }, defaults: UserDefaults(suiteName: "plan-fold-\(UUID())")!)
        let today = PreviewWorld.today
        let (e, _) = try session.commands.add(EntryDraft(kind: .task, title: "call the bank", day: today))
        let id = session.performFromAsk(why: "You said yes to Plan my day") { $0.move(e, to: .day(today.adding(days: 2))) }
        #expect(PlanMyDay.folded(doneISO: today.iso, doneID: id.uuidString, today: today, session))
        session.undoLogged(id)
        #expect(!PlanMyDay.folded(doneISO: today.iso, doneID: id.uuidString, today: today, session))
        #expect(!PlanMyDay.folded(doneISO: today.adding(days: -1).iso, doneID: "", today: today, session), "yesterday's plan doesn't fold today's")
    }
}
#endif
