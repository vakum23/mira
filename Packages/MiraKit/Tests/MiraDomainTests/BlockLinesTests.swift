import Testing
import CoreGraphics
import MiraDesign

/// UX recheck P11: an hour's event in a narrow week column shows its words before its time.
struct BlockLinesTests {
    @Test func theTitleWinsOverTheTime() {
        let narrow = WordWidth.blockLines(title: "Check in with Ama", width: 60, height: 50, serif: 13, wantsTime: true)
        #expect(narrow.lines == 2)
        #expect(!narrow.time, "two title lines fill the hour; the time gives way")
        let tall = WordWidth.blockLines(title: "Check in with Ama", width: 60, height: 120, serif: 13, wantsTime: true)
        #expect(tall.lines >= 2 && tall.time)
        let wide = WordWidth.blockLines(title: "Gym", width: 200, height: 50, serif: 13, wantsTime: true)
        #expect(wide.lines == 1 && wide.time)
        let tiny = WordWidth.blockLines(title: "Check in with Ama", width: 60, height: 18, serif: 11.5, wantsTime: true)
        #expect(tiny.lines == 1 && !tiny.time)
    }
}
