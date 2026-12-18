import Testing
@testable import MiraCore

struct AwakeHoursTests {
    @Test func aDayTimeRhythm() {
        let a = AwakeHours(start: 6 * 60, end: 14 * 60)
        #expect(!a.overnight)
        #expect(a.contains(6 * 60) && a.contains(13 * 60 + 59))
        #expect(!a.contains(14 * 60) && !a.contains(3 * 60))
        #expect(a.length == 8 * 60)
        #expect(a.asleepSpans == [0..<360, 840..<1440])
    }

    @Test func aNightOwlCrossesMidnight() {
        let a = AwakeHours(start: 22 * 60, end: 4 * 60)
        #expect(a.overnight)
        #expect(a.contains(23 * 60) && a.contains(0) && a.contains(3 * 60 + 59))
        #expect(!a.contains(4 * 60) && !a.contains(12 * 60))
        #expect(a.length == 6 * 60)
        #expect(a.awakeSpans == [0..<240, 1320..<1440])
        #expect(a.asleepSpans == [240..<1320])
        #expect(a.quiet.start == 4 * 60 && a.quiet.end == 22 * 60)
    }

    @Test func freeTimeStaysInsideAwakeHours() {
        let day = AwakeHours(start: 8 * 60, end: 22 * 60)
        let gaps = day.freeGaps(busy: [(9 * 60, 12 * 60), (13 * 60, 21 * 60 + 30)])
        #expect(gaps.map { [$0.0, $0.1] } == [[480, 540], [720, 780]])

        let owl = AwakeHours(start: 22 * 60, end: 4 * 60)
        let owlGaps = owl.freeGaps(busy: [(23 * 60, 24 * 60), (60, 90)])
        #expect(owlGaps.map { [$0.0, $0.1] } == [[0, 60], [90, 240], [1320, 1380]])
        #expect(owl.freeGaps(busy: [], after: 12 * 60).map { [$0.0, $0.1] } == [[1320, 1440]])
    }

    @Test func minutesWrap() {
        #expect(AwakeHours(start: -60, end: 1500).start == 1380)
        #expect(AwakeHours(start: -60, end: 1500).end == 60)
        #expect(AwakeHours(start: 0, end: 0).contains(500))
    }
}
