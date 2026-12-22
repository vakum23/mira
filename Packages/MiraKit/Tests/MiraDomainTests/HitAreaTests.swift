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

#if canImport(AppKit)
import Foundation

/// Build 9: the shared pills and segments themselves give a 44-point tap, so no screen can ship a
/// small pill that's hard to hit.
@MainActor
struct PillTapSizeTests {
    private func source(_ file: String) throws -> String {
        let here = URL(fileURLWithPath: #filePath)
        let url = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/MiraDesign/\(file)")
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test func pillsAndSegmentsTakeA44PointTap() throws {
        #expect(MiraButtonStyle.tapSize >= HitSize.full)
        let toast = try source("Toast.swift")
        let style = String(toast[toast.range(of: "public struct MiraButtonStyle")!.lowerBound...])
        #expect(style.contains(".hitArea(minWidth: Self.tapSize, minHeight: Self.tapSize)"))
        let kit = try source("ProtoKit.swift")
        let segment = String(kit[kit.range(of: "public struct MiraSegment")!.lowerBound...])
        #expect(segment.contains(".hitArea(minWidth: MiraButtonStyle.tapSize, minHeight: MiraButtonStyle.tapSize)"))
    }

    @Test func smallPillKeepsItsDrawnSizeWithTheBiggerTap() {
        let host = NSHostingView(rootView: Button("Skip") {}.buttonStyle(MiraButtonStyle(kind: .soft, small: true)).fixedSize())
        host.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        for _ in 0..<4 { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        // Still drawn as a small pill: the tap grows, the layout doesn't.
        #expect(host.fittingSize.height < HitSize.full, "\(host.fittingSize)")
    }
}
#endif
