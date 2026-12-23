import Foundation
import Testing

/// Build 13, 1.2: a past day's open task, opened from Calendar, can be moved: "Move to today" and
/// "Move to…" show (the prototype hid every move there).
struct PastDayMoveTests {
    @Test func aPastTaskOffersMoves() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let s = try String(contentsOf: root.appendingPathComponent("Sources/MiraFeatures/Today/TodayView.swift"), encoding: .utf8)
        let start = try #require(s.range(of: "struct ItemDetailSheet"))
        let sheet = String(s[start.lowerBound...].prefix(7000))
        #expect(sheet.contains("if !done && late {\n                        Button(\"Move to today\")"))
        #expect(sheet.contains("if !done || !late {\n                    Button(\"Move to…\")"))
        #expect(!sheet.contains("if !late {\n                    Button(\"Move to…\")"))
    }
}
