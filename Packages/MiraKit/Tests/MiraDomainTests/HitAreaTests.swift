#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
import MiraDesign

/// The hit-area rule (build 8 crawl): a small button's tap area is at least 44×44, and what it
/// draws and where it sits stay as they were.
@MainActor
struct HitAreaTests {
    private func settled<V: View>(_ view: V) -> NSHostingView<V> {
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(x: 0, y: 0, width: 400, height: 400)
        // The modifier measures after the first layout and pads on the next.
        for _ in 0..<4 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        return host
    }

    private func small(_ hit: Bool) -> some View {
        Button {} label: {
            Group {
                if hit { Text("All").font(.system(size: 12)).hitArea() } else { Text("All").font(.system(size: 12)) }
            }
        }
        .buttonStyle(.plain)
        .fixedSize()
    }

    @Test func smallTextButtonGetsA44PointHitAreaAndKeepsItsSize() {
        let bare = settled(small(false)).fittingSize
        let hit = settled(small(true)).fittingSize
        // The look and the layout: the same size as without the modifier, and still small.
        #expect(abs(bare.width - hit.width) < 0.5 && abs(bare.height - hit.height) < 0.5, "\(bare) vs \(hit)")
        #expect(bare.width < HitSize.full && bare.height < HitSize.full)
        // The tap area the modifier adds around that size reaches 44 each way.
        let o = HitSize.outset(for: hit, minWidth: HitSize.full, minHeight: HitSize.full)
        #expect(hit.width + o.leading + o.trailing >= 44)
        #expect(hit.height + o.top + o.bottom >= 44)
    }

    @Test func outsetIsZeroWhereAlreadyLargeAndChipsReach30() {
        let wide = HitSize.outset(for: CGSize(width: 80, height: 26), minWidth: 44, minHeight: HitSize.chip)
        #expect(wide.leading == 0 && wide.trailing == 0)
        #expect(26 + wide.top + wide.bottom == 30)
        let dot = HitSize.outset(for: CGSize(width: 9, height: 9), minWidth: 44, minHeight: 44)
        #expect(9 + dot.leading + dot.trailing == 44 && 9 + dot.top + dot.bottom == 44)
    }
}
#endif
