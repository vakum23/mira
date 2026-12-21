import Testing
@testable import MiraCore

struct HourScaleTests {
    /// Now at 2:20, nothing until a 9 PM event: 3 PM to 9 PM fold into one band.
    @Test func anEmptyAfternoonFolds() {
        let s = HourScale(first: 14, last: 23, hourHeight: 50, bandHeight: 40,
                          busy: [21 * 60..<22 * 60], marks: [14 * 60 + 20])
        #expect(s.folds == [15..<21])
        #expect(s.y(15 * 60) == 50)
        #expect(s.y(21 * 60) == 90, "the band stands for six hours")
        #expect(s.y(22 * 60) == 140)
        #expect(s.height == 190)
        #expect(s.hides(hour: 16) && !s.hides(hour: 15) && !s.hides(hour: 21))
        #expect(s.hidesHalf(after: 15) && !s.hidesHalf(after: 14))
    }

    /// Two empty hours stay as hours; only three or more fold.
    @Test func shortGapsStay() {
        let s = HourScale(first: 7, last: 12, hourHeight: 50, busy: [9 * 60..<10 * 60, 10 * 60 + 30..<11 * 60])
        #expect(s.folds.isEmpty)
        #expect(s.y(9 * 60) == 100)
    }

    /// Calendar's Day from 7 AM with the first thing at 6 PM: the morning and afternoon fold.
    @Test func anEmptyMorningFoldsToo() {
        let s = HourScale(first: 7, last: 23, hourHeight: 44, busy: [18 * 60..<19 * 60])
        #expect(s.folds == [7..<18, 19..<23])
        #expect(s.fold(at: 12 * 60) == 7..<18)
        #expect(s.fold(at: 18 * 60) == nil)
    }

    /// Something that touches an hour by a minute keeps that hour.
    @Test func busyEdgesKeepTheirHour() {
        let s = HourScale(first: 8, last: 20, hourHeight: 40, busy: [8 * 60..<9 * 60 + 1, 15 * 60 + 59..<16 * 60 + 30])
        #expect(s.folds == [10..<15, 17..<20])
    }
}
