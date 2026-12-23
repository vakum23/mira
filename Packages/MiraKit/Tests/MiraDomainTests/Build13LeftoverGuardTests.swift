import Foundation
import Testing

/// Build 12's leftovers, held in build 13: the iPad rail and Mac sidebar say "Mira" (as the tab
/// does), and every "+N more" chip is 44 by 44 to tap.
struct Build13LeftoverGuardTests {
    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/MiraFeatures/" + path), encoding: .utf8)
    }

    @Test func theRailSaysMira() throws {
        let root = try Self.source("Root/RootView.swift")
        #expect(!root.contains(#".accessibilityLabel(p == .ask ? "Ask Mira" : p.word)"#))
        #expect(root.contains("case .ask: return \"Mira\""))
    }

    @Test func moreChipsAre44() throws {
        let sched = try Self.source("Today/StationerySchedule.swift")
        let more = try #require(sched.range(of: "private func moreMenu"))
        let body = sched[more.lowerBound...].prefix(1200)
        #expect(body.contains(".hitArea()"))
        #expect(!body.contains("HitSize.chip"))
        let cal = try Self.source("Calendar/CalendarPages.swift")
        let button = try #require(cal.range(of: "struct MoreButton"))
        #expect(cal[button.lowerBound...].prefix(900).contains(".hitArea()"))
    }
}
