#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
import MiraPreviewData

/// UX review W2 and W3: a tick shows the shared toast with Undo, and the toast waits long enough.
@MainActor
struct TickToastTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)

    func session() -> MiraSession {
        let defaults = UserDefaults(suiteName: "tick-toast-\(UUID().uuidString)")!
        return MiraSession(context: container.mainContext, today: { PreviewWorld.today }, defaults: defaults)
    }

    @Test func tickingAndUntickingEachShowUndo() throws {
        let s = session()
        let e = Entry(kind: .task, title: "call the bank", day: PreviewWorld.today)
        container.mainContext.insert(e)
        s.tick(e, on: PreviewWorld.today)
        #expect(e.isDone)
        #expect(s.toasts.current?.message == "call the bank · done")
        #expect(s.toasts.current?.undo != nil)
        s.toasts.performUndo()
        #expect(!e.isDone, "Undo on the toast takes the tick back")
        s.tick(e, on: PreviewWorld.today)
        s.tick(e, on: PreviewWorld.today)
        #expect(!e.isDone)
        #expect(s.toasts.current?.message == "call the bank · not done")
        s.toasts.performUndo()
        #expect(e.isDone, "Undo on an untick ticks it again")
    }

    @Test func aRepeatingTaskTicksForTheDay() {
        let s = session()
        let e = Entry(kind: .task, title: "vitamins", day: PreviewWorld.today)
        e.repeatRule = .daily
        container.mainContext.insert(e)
        s.tick(e, on: PreviewWorld.today)
        #expect(s.toasts.current?.message == "vitamins · done")
    }

    @Test func theToastWaitsAndHolds() {
        let s = session()
        #expect(ToastCenter.seconds == 6)
        #expect(ToastCenter.seconds(for: "Ama deleted · in Trash") == 12, "a delete waits longer (QA Q3)")
        #expect(ToastCenter.seconds(for: "Moved 2 things") == 6)
        s.toasts.show(message: "Saved")
        s.toasts.hold(true)
        #expect(s.toasts.held)
        s.toasts.hold(false)
        #expect(!s.toasts.held)
        #expect(s.toasts.current?.message == "Saved")
    }
}
#endif
