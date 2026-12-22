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
        #expect(ToastCenter.seconds == 8, "everyday toasts stay 8 s (UX recheck W3)")
        #expect(ToastCenter.seconds(for: "Ama deleted · in Trash") == 16, "a delete waits longer (QA Q3)")
        #expect(ToastCenter.seconds(for: "Moved 2 things") == 8)
        s.toasts.show(message: "Saved")
        s.toasts.hold(true)
        #expect(s.toasts.held)
        s.toasts.hold(false)
        #expect(!s.toasts.held)
        #expect(s.toasts.current?.message == "Saved")
    }
}
#endif

#if canImport(SwiftData)
/// UX recheck N11: "done at" is 12-hour, as the rest of Mira.
struct DoneStampWordsTests {
    @Test func twelveHour() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let at = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 2, minute: 12))!
        #expect(DoneStamp.words(at, calendar: cal) == "2:12 AM")
        let pm = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 14, minute: 5))!
        #expect(DoneStamp.words(pm, calendar: cal) == "2:05 PM")
    }
}
#endif
