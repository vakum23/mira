import Testing
@testable import MiraCore

struct EndTimeTests {
    @Test func anEndTimeSetsTheLength() {
        #expect(EndTime.minutes(start: 9 * 60, end: 12 * 60 + 30) == 210)
        #expect(EndTime.end(start: 9 * 60, minutes: 210) == 12 * 60 + 30)
        #expect(EndTime.minutes(start: 23 * 60, end: 60) == 120, "past midnight")
        #expect(EndTime.end(start: 23 * 60, minutes: 120) == 60)
    }
}
