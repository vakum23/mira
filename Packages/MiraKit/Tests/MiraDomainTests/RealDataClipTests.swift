#if canImport(AppKit) && canImport(SwiftData)
import AppKit
import SwiftData
import SwiftUI
import Testing
import MiraCore
import MiraDesign
import MiraModel
import MiraPreviewData
@testable import MiraFeatures

/// The real-data crawl (Dec 21, iPad and iPhone): text it found cut or squeezed, measured at 320
/// and 375 points wide, at the default size and at XXL.
@MainActor
struct RealDataClipTests {
    static let widths: [CGFloat] = [320, 375]
    /// Large (the default) and xxLarge, as steps in `SmallPhoneFitTests.table`.
    static let sizes: [(DynamicTypeSize, Int)] = [(.large, 3), (.xxLarge, 5)]

    /// A view's height laid out at `width` (the TitleRowTests way).
    private func height(_ view: some View, width: CGFloat, size: DynamicTypeSize) -> CGFloat {
        let host = NSHostingView(rootView: view.dynamicTypeSize(size).frame(width: width))
        host.frame = NSRect(x: 0, y: 0, width: width, height: 600)
        for _ in 0..<3 { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        return host.fittingSize.height
    }

    /// 1: the now tag in the hours' gutter shows the time whole, at every hour, in the phone's
    /// narrow gutter (Today, Calendar Day) and the wider one; "Now" is in its spoken label.
    @Test func nowTagFitsTheGutter() {
        for _ in Self.widths {
            for (type, step) in Self.sizes {
                // The tag stops growing at the hours' cap; Inter 11 relative to caption.
                let capped = min(type, StationerySchedule.hourCap)
                let capStep = DynamicTypeSize.allCases.firstIndex(of: capped) ?? step
                let font = 11 * SmallPhoneFitTests.table[.caption]![capStep] / SmallPhoneFitTests.table[.caption]![3]
                let tag = ["12:59", "10:45", "11:11"].map { TextMeasure.width($0, .inter, size: font, weight: 700) }.max()! + 10
                for (asked, compact) in [(CGFloat(44), true), (44, false), (58, false)] {
                    let gut = StationerySchedule.gut(asked: asked, hourType: capped, compact: compact)
                    #expect(tag <= gut - 1, "\(type), gutter \(asked): tag \(tag) in \(gut)")
                }
            }
        }
    }

    /// 2: a habit's line under its name wraps in a narrow side panel instead of ending in "…":
    /// every word fits whole in the room left by the ring, so wrapping never breaks one.
    @Test func habitLineWrapsWhole() {
        let lines = ["Once a week · none yet this week", "Every day · none yet this week", "3 times a week · 2 of 3 this week"]
        for (_, step) in Self.sizes {
            let size = SmallPhoneFitTests.scaled(12, step: step)
            for line in lines {
                // The panel squeezed it to about 110 pt.
                #expect(TextMeasure.widestWord(line, .inter, size: size) <= 110)
            }
        }
        // And laid out, the wrapping line is taller than one line: nothing is cut.
        for w in Self.widths {
            for (type, _) in Self.sizes {
                let one = height(Text("Every day").font(MiraTheme.Fonts.inter(12)), width: 110, size: type)
                let wrapped = height(Text(lines[0]).font(MiraTheme.Fonts.inter(12)).fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: min(110, w)), width: 110, size: type)
                #expect(wrapped > one + 4, "\(w), \(type)")
            }
        }
    }

    /// 3: a Week block's title gets the block's whole width once it needs more than one line; the
    /// glyph moves under it. A short block keeps one line; a block with room shows more.
    @Test func weekBlockTitleTakesTheColumn() {
        let title = "Pick up dry cleaning and drop off the library books"
        for w in Self.widths {
            // Phone Week: three days of hours after a 40 pt gutter and the page's sides.
            let block = (w - 32 - 40) / 3 - 6
            for (_, step) in Self.sizes {
                let size = SmallPhoneFitTests.scaled(13, step: step)
                let tall = WeekBlock.plan(title: title, hasGlyph: true, width: block, height: 120, serif: size, showTime: true)
                #expect(tall.glyph == .under, "\(w), step \(step)")
                // A word wider than the whole block can't wrap without breaking it, so that block
                // keeps one cut line (the full title is in its accessibility label).
                let wordsFit = WordWidth.fits(title, in: block - 15, serif: size)
                if wordsFit { #expect(tall.lines > 1, "\(w), step \(step)") }
                // Laid out at the block's full width, less its insets, never beside the glyph.
                let needed = WordWidth.blockLines(title: title, width: block - 15, height: 120, serif: size, wantsTime: true)
                #expect(tall.lines == needed.lines)
                let short = WeekBlock.plan(title: title, hasGlyph: true, width: block, height: 18, serif: size, showTime: true)
                #expect(short.lines == 1)
                if wordsFit { #expect(tall.lines > short.lines, "\(w), step \(step)") }
            }
        }
        // The crawl's case: a 98 pt block that squeezed the title to 67 pt beside the glyph.
        let crawl = WeekBlock.plan(title: title, hasGlyph: true, width: 98, height: 90, serif: 13, showTime: false)
        #expect(crawl.glyph != .beside)
    }

    /// 4: a collection card's "Reading …" line reads the whole title, and a card says it too.
    @Test func collectionNowLineSaysTheWholeTitle() throws {
        let container = PreviewWorld.makeContainer()
        let context = container.mainContext
        let c = LibraryCollection(title: "Books", style: .shelf)
        c.startTag = "Reading"
        context.insert(c)
        let long = "The Remarkably Long and Winding Title of a Very Good Book"
        let item = CollectionItem(title: long, status: "Reading", collection: c)
        item.tags = ["Reading"]
        context.insert(item)
        #expect(CollectionNowLine.spoken(c, [item]) == "Reading, \(long)")
        // Two lines before "…": at the card's width the title is taller than one line.
        for w in Self.widths {
            for (type, _) in Self.sizes {
                let card = (w - 32 - 12) / 2 - 24
                let one = height(Text("Books").font(MiraTheme.Fonts.serifItalic(14)), width: card, size: type)
                let line = height(CollectionNowLine(collection: c, items: [item]), width: card, size: type)
                #expect(line > one + 4, "\(w), \(type)")
            }
        }
    }

    /// 6: a month cell cuts event titles short; its spoken label has every one whole.
    @Test func monthCellSaysEveryTitle() {
        let day = LocalDay(year: 2026, month: 12, day: 21)!
        let titles = ["Dentist with the new hygienist downtown", "Dinner at Maria’s, bring the pie"]
        let label = MonthGridCard.cellLabel(day, today: day, events: titles, toDo: 2, done: 1, due: [], spans: [])
        for t in titles { #expect(label.contains(t)) }
        #expect(label.contains("2 events"))
    }
}
#endif
