import Testing
@testable import MiraParse
import MiraCore

struct LineGrouperTests {
    let lh = 52.0
    func line(_ t: String, row: Int, x: Double = 60, width: Double = 400) -> LineGrouper.Line {
        .init(text: t, bounds: LineBounds(x: x, y: 80 + Double(row) * 52, width: width, height: 36))
    }

    @Test func aThoughtAcrossTwoLinesIsOneItem() async {
        let out = await LineGrouper.group([line("call the vet today for", row: 0), line("nebula's medicine", row: 1)], lineHeight: lh)
        #expect(out.map(\.text) == ["call the vet today for nebula's medicine"])
        #expect(out[0].bounds?.height == 88)
    }

    @Test func separateItemsStaySeparate() async {
        let out = await LineGrouper.group([line("Call mom.", row: 0), line("buy eggs", row: 1)], lineHeight: lh)
        #expect(out.count == 2)
    }

    @Test func bulletsStartNewItems() async {
        let out = await LineGrouper.group([line("- groceries for", row: 0), line("- pay rent", row: 1)], lineHeight: lh)
        #expect(out.count == 2)
    }

    @Test func aBlankLineSeparates() async {
        let out = await LineGrouper.group([line("pick up the", row: 0), line("dry cleaning", row: 2)], lineHeight: lh)
        #expect(out.count == 2)
    }

    @Test func aHangingIndentContinues() async {
        let out = await LineGrouper.group([line("venue tour sat 2pm", row: 0), line("the loft on 9th", row: 1, x: 110)], lineHeight: lh)
        #expect(out.map(\.text) == ["venue tour sat 2pm the loft on 9th"])
    }

    @Test func aBrokenWordJoinsWithoutASpace() async {
        let out = await LineGrouper.group([line("appoint-", row: 0), line("ment at 3", row: 1)], lineHeight: lh)
        #expect(out.map(\.text) == ["appointment at 3"])
    }

    @Test func unsurePairsAskTheJudge() async {
        let pair = [line("stretch every morning", row: 0, width: 400), line("water the plants", row: 1, width: 300)]
        #expect(LineGrouper.verdict(pair[0], pair[1], lineHeight: lh) == .unsure)
        let yes = await LineGrouper.group(pair, lineHeight: lh) { _, _ in true }
        #expect(yes.count == 1)
        let none = await LineGrouper.group(pair, lineHeight: lh)
        #expect(none.count == 2)
    }

    @Test func typedLinesWithoutBoundsNeverJoin() async {
        let out = await LineGrouper.group([.init(text: "call the", bounds: nil), .init(text: "vet", bounds: nil)], lineHeight: lh)
        #expect(out.count == 2)
    }
}
