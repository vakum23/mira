#if canImport(AppKit) && canImport(SwiftData)
import AppKit
import SwiftUI
import Testing
import MiraDesign

/// The title rule (Dec 21, astrid's area page): a title shares its row only while the row holds
/// everything whole; else the count and buttons go on the line under it. Measured in a real
/// layout at 320 and 375 points, at default size and at XXL.
@MainActor
struct TitleRowTests {
    private func height(_ title: String, width: CGFloat, size: DynamicTypeSize) -> CGFloat {
        let row = TitleRow {
            Text(title).font(.system(size: 30))
        } meta: {
            Text("4 projects").font(.system(size: 13))
        } trailing: {
            Text("+ New project").font(.system(size: 13)).fixedSize()
        }
        .dynamicTypeSize(size)
        .frame(width: width)
        let host = NSHostingView(rootView: row)
        host.frame = NSRect(x: 0, y: 0, width: width, height: 400)
        // Fits measures after the first layout and switches on the next.
        for _ in 0..<4 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        return host.fittingSize.height
    }

    @Test func longTitleTakesItsOwnLinesAndTheRestGoesUnder() {
        for width in [CGFloat(320), 375] {
            for size in [DynamicTypeSize.large, .xxLarge] {
                let short = height("Home", width: width, size: size)
                let long = height("Home renovation and garden", width: width, size: size)
                // The long one stacks: taller than one line of title by at least the meta line.
                #expect(long > short + 10, "width \(width), \(size)")
            }
        }
    }

    @Test func shortTitleKeepsOneLine() {
        let one = height("Home", width: 375, size: .large)
        let bare = NSHostingView(rootView: Text("Home").font(.system(size: 30)).frame(width: 375)).fittingSize.height
        #expect(one <= bare + 4, "title, count and button on one line")
    }
}
#endif
