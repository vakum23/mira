#if canImport(AppKit)
import CoreGraphics
import Testing
import MiraDesign
@testable import MiraFeatures

/// Build 9: a timed task that shares its hour with an event gets the lines its words need, so it
/// isn't cut short ("play / one ches…"). Widths of the lane on a 320, 375 and 430 phone.
struct ScheduleBesideTests {
    let serif: CGFloat = 15.5
    let lineH: CGFloat = 20.15

    @Test(arguments: [70.0, 96.0, 120.0, 150.0])
    func aTitleBesideAnEventGetsTheLinesItNeeds(width: Double) {
        let w = CGFloat(width)
        for title in ["🎻 practise cello scales", "water the fern", "call the plumber about the sink tap", "read"] {
            let need = WordWidth.lines(title, in: w, serif: serif)
            let got = StationerySchedule.besideLines(title, width: w, room: 99, lineH: lineH, serif: serif)
            guard WordWidth.fits(title, in: w, serif: serif) else { #expect(got == 1); continue }
            // Every line it needs, up to three: a short hour can still cut a very long one.
            #expect(got == min(3, need), "\(title) at \(w): needs \(need), got \(got)")
            // And the lines it gets really hold it when it needs three or fewer.
            if need <= 3 { #expect(CGFloat(got) * w >= WordWidth.whole(title, serif: serif) * 0.98) }
        }
    }

    @Test func aShortHourKeepsToItsRoom() {
        #expect(StationerySchedule.besideLines("call the plumber about the sink tap", width: 80, room: 30, lineH: lineH, serif: serif) == 1)
    }

    @Test func greedyLinesBreakBetweenWords() {
        let one = WordWidth.whole("water", serif: serif)
        #expect(WordWidth.lines("water", in: one + 1, serif: serif) == 1)
        #expect(WordWidth.lines("water water", in: one + 1, serif: serif) == 2)
        #expect(WordWidth.lines("", in: 100, serif: serif) == 1)
    }
}
#endif
