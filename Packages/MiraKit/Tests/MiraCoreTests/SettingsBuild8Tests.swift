import Testing
@testable import MiraCore

@Suite struct SettingsBuild8Tests {
    /// Q25: one wording for how far along something is.
    @Test func progressReadsTheSameEverywhere() {
        #expect(WhereStopped.progressLine(type: .book, reached: 142, total: 320) == "p. 142 of 320 · about 4h left")
        #expect(WhereStopped.progressLine(type: .book, reached: 320, total: 320) == "p. 320 of 320")
        #expect(WhereStopped.progressLine(type: .book, reached: 12, total: nil) == "On page 12")
        // Not started, no length: nothing, never "On page 0" (P7).
        #expect(WhereStopped.progressLine(type: .book, reached: 0, total: nil) == "")
        #expect(WhereStopped.progressLine(type: .show, reached: 0, total: nil) == "")
        #expect(WhereStopped.progressLine(type: .manga, reached: 4, total: 20) == "ch. 4 of 20")
        #expect(WhereStopped.progressLine(type: .show, reached: 3, total: 10) == "ep. 3 of 10")
        #expect(WhereStopped.progressLine(type: .show, reached: 3, total: nil) == "3 so far")
        #expect(WhereStopped.shortLine(type: .book, reached: 142, total: 320) == "p. 142 of 320")
    }

    /// Q23: the import's two columns are as even as they can be.
    @Test func importColumnsBalance() {
        let groups: [NebulaGroup] = [.areas, .projects, .openTasks, .events, .habits, .routines, .people, .lists, .collections, .trackers, .notes]
        #expect(NebulaGroup.firstColumn(groups, pastEvents: false) == 6)
        #expect(NebulaGroup.firstColumn(groups, pastEvents: true) == 5, "past events make Events two rows: 6 and 6")
        #expect(NebulaGroup.firstColumn([], pastEvents: true) == 0)
        #expect(NebulaGroup.firstColumn([.areas], pastEvents: false) == 1)
    }
}
