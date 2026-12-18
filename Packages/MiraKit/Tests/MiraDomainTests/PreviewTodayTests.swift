import Testing
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
@testable import MiraPreviewData

@MainActor
struct PreviewTodayTests {
    @Test func todaysPageLinesPointAtTheirEntries() throws {
        let container = PreviewWorld.makeContainer()
        let q = Queries(container.mainContext)
        let today = PreviewWorld.today
        let lines = q.pages().filter { $0.dayISO == today.iso }.flatMap { $0.lines ?? [] }
        let noted = lines.filter { $0.marginNote != nil && $0.entry != nil }
        #expect(noted.contains { $0.entry?.title == "draft ch 7" })
        #expect(noted.contains { $0.entry?.title.hasPrefix("cat food") == true })
    }

    @Test func readingTrackerFollowsTheSaltOrchard() throws {
        let container = PreviewWorld.makeContainer()
        let q = Queries(container.mainContext)
        let reading = try #require(q.trackers().first { $0.kind == .reading })
        let item = try #require(reading.itemID.flatMap { q.collectionItem(id: $0) })
        #expect(item.title == "The Salt Orchard")
        #expect(q.runningTotal(of: reading, through: PreviewWorld.today) == 142)
    }
}
