#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraPreviewData

/// QA Q5: the sample day keeps a done time on the task itself, never as words in a margin note,
/// which would stay behind once the task was unticked.
@MainActor
@Suite("Sample world facts")
struct SampleWorldFactsTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }

    @Test func noMarginNoteSaysWhenSomethingWasDone() throws {
        let lines = try context.fetch(FetchDescriptor<CaptureLine>())
        #expect(!lines.isEmpty)
        let facts = lines.map(\.mark).filter { $0.range(of: #"\bdone\b"#, options: [.regularExpression, .caseInsensitive]) != nil }
        #expect(facts.isEmpty)
    }

    @Test func theTextedTaskWasDoneAtTwelveForty() throws {
        let e = try context.fetch(FetchDescriptor<Entry>()).first { $0.title == "text zoya re: co-host" }
        let at = try #require(e?.doneAt)
        let c = Calendar.current.dateComponents([.hour, .minute], from: at)
        #expect(c.hour == 12 && c.minute == 40)
    }
}
#endif
