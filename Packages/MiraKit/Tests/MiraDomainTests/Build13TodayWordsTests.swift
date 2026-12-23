#if canImport(SwiftData)
import Foundation
import Testing
@testable import MiraDesign
@testable import MiraFeatures

/// Build 13, 3.6: two things were called Mira. The switch says Page | Day on every device, with
/// the pencil and no orb; the iPhone's first Today tab is "Schedule".
@MainActor
@Suite("3.6 Page | Day")
struct PageDaySwitchTests {
    @Test func theSwitchWords() {
        let o = TodaySwitch.options
        #expect(o.map(\.label) == ["Page", "Day"])
        #expect(o.map(\.value) == [true, false])
        #expect(o[0].icon == .pencil)
        #expect(o.allSatisfy { !$0.orb }, "the orb only ever means the chat")
        #expect(o.allSatisfy { $0.icon != nil }, "icons-only still shows both")
    }

    @Test func everyDeviceUsesIt() throws {
        let root = try build13Source("Sources/MiraFeatures/Root/RootView.swift")
        #expect(root.components(separatedBy: "TodaySwitch.options").count - 1 >= 2, "the iPad bar and the iPhone bar")
        #expect(!root.contains("\"Notebook\", icon: .pencil") && !root.contains("\"Planner\" , icon") && !root.contains("\"Mira\", orb: true"))
        let today = try build13Source("Sources/MiraFeatures/Today/TodayView.swift")
        #expect(today.contains("MiraSegment(TodaySwitch.options,"), "the Mac's too")
        #expect(today.contains("SectionTabs([(.day, \"Schedule\"), (.todo, \"To do\"), (.habits, \"Habits\")]"))
        #expect(!today.contains("\"Planner\", icon: .pencil"))
    }
}
#endif
