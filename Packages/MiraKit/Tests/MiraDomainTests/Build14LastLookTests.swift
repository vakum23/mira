import Foundation
import Testing

/// Build 14's last Mac look (5.96–5.98), held in code.
struct Build14LastLookTests {
    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/" + path), encoding: .utf8)
    }

    /// 5.96: on a Mac a compact time is a small field, not a wide grey bar.
    @Test func compactTimeIsSmallOnAMac() throws {
        let pickers = try Self.source("MiraDesign/Pickers.swift")
        let mac = try #require(pickers.range(of: "#if os(macOS)\n        switch style {"))
        let branch = pickers[mac.upperBound...].prefix(400)
        #expect(branch.contains("case .compact:"))
        #expect(branch.contains(".fixedSize()"))
    }

    /// 5.97: a task in search ticks, with Undo, and its name opens it.
    @Test func searchTasksTick() throws {
        let search = try Self.source("MiraFeatures/Search/SearchView.swift")
        #expect(search.contains("Check(isDone: done, size: 20, label: task.title) { session.tick(task, on: day) }"))
        #expect(search.contains("openRow(doc, mark: false)"))
    }

    /// 5.98: the sleep ring shows the number alone; the milestone count is readable; the name field
    /// has one box; Settings' card shadows have room.
    @Test func smallOnes() throws {
        #expect(!(try Self.source("MiraFeatures/Today/TrackersGrid.swift")).contains("Text(\"sleep score\")"))
        let vision = try Self.source("MiraFeatures/Vision/VisionView.swift")
        #expect(vision.contains("count) of \\(tasks.count) done\").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)"))
        let settings = try Self.source("MiraFeatures/Settings/SettingsView.swift")
        #expect(settings.contains("TextField(\"What should Mira call you?\", text: $text)\n                // Plain"))
        #expect(settings.contains(".padding(.horizontal, Self.shadowRoom)"))
    }
}
