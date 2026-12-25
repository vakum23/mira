import Foundation
import Testing
import CoreGraphics
import MiraCore
@testable import MiraDesign
@testable import MiraFeatures

/// Build 14 review: a swipe never also opens the row (Q), the row slides inside itself (O),
/// "Tomorrow" is the real tomorrow (R), Anytime's swipe and "Pick a day" (W, V), and Habits'
/// first switch says "All" (Z).
@MainActor
struct Build14SwipeAndMoveReviewTests {
    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/" + path), encoding: .utf8)
    }

    // Q
    @Test func aSidewaysPullCancelsThePress() {
        #expect(SwipeRule.cancelsPress(dx: 30, dy: 2))
        #expect(SwipeRule.cancelsPress(dx: -30, dy: 2))
        #expect(!SwipeRule.cancelsPress(dx: 4, dy: 0), "a finger's wobble is still a tap")
        #expect(!SwipeRule.cancelsPress(dx: 20, dy: 40), "a scroll leaves the press to the scroll view")
    }

    @Test func bothSwipesTurnTheRowsButtonsOffWhileSwiping() throws {
        for path in ["MiraDesign/Swipe.swift", "MiraDesign/SwipeToDelete.swift"] {
            let s = try Self.source(path)
            #expect(s.contains(".disabled(swiping)"), "\(path) lets the lift after a swipe press the row")
            #expect(s.contains("try? await Task.sleep(for: SwipeRule.swallow)"), "\(path) turns its buttons back on with the lift")
        }
    }

    // O
    @Test func theRowSlidesInsideItsOwnBounds() throws {
        let s = try Self.source("MiraDesign/Swipe.swift")
        #expect(s.contains(".clipShape(Rectangle().inset(by: open || pull != 0 ? 0 : -SwipeRule.tickDistance * 4))"))
        #expect(try Self.source("MiraDesign/SwipeToDelete.swift").contains(".clipped()"))
    }

    // R
    @Test func theCardAndMenusAskQuickMove() throws {
        let card = try Self.source("MiraFeatures/Today/TodayView.swift")
        #expect(card.contains("QuickMove.choice("))
        #expect(!card.contains("on.adding(days: 1)"), "the card's Tomorrow was the task's own day + 1")
        let vision = try Self.source("MiraFeatures/Vision/VisionView.swift")
        #expect(vision.contains("QuickMove.choice("))
        #expect(vision.contains("quick: quick,"))
        let menu = try Self.source("MiraFeatures/Today/TaskRowMenu.swift")
        #expect(menu.contains("Button(quick.label, action: tomorrow)"))
    }

    // W
    @Test func anytimeSwipesTodayAndDeleteOnly() throws {
        #expect(TaskSwipe.anytime(today: {}, delete: {}).map(\.label) == ["Today", "Delete"])
        #expect(TaskSwipe.anytime(today: {}, delete: {}).last?.destructive == true)
        let vision = try Self.source("MiraFeatures/Vision/HabitsAndAnytime.swift")
        #expect(vision.contains("actions: TaskSwipe.anytime(today:"))
        #expect(!vision.contains("move: { moving = e }, delete:"))
    }

    // V
    @Test func pickADayOpensOnTheMonth() throws {
        let sheet = try Self.source("MiraDesign/MoveToSheet.swift")
        #expect(sheet.contains("startsOpen: opensCalendar"))
        let vision = try Self.source("MiraFeatures/Vision/HabitsAndAnytime.swift")
        #expect(vision.contains("opensCalendar: true"))
    }

    // Z
    @Test func habitsFirstSwitchSaysAll() {
        #expect(HeaderPage.habitFilters.map(\.1) == ["All", "Routines"])
    }
}
