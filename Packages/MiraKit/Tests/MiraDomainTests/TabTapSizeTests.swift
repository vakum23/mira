#if canImport(AppKit)
import Foundation
import Testing
import MiraDesign
@testable import MiraFeatures

/// Build 10 (astrid: "a lot of the tabs are too small"): every kind of tab takes a 44-point tap
/// with no dead gap between two, and the iPhone bar's middle place is Mira's orb alone.
@MainActor
struct TabTapSizeTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/\(path)"), encoding: .utf8)
    }

    @Test func bottomBarPlacesFillTheBarAndAreTallEnough() throws {
        #expect(WordBarFit.tapHeight >= HitSize.full)
        let root = try source("MiraFeatures/Root/RootView.swift")
        let bar = String(root[root.range(of: "struct WordBar: View")!.lowerBound...])
        #expect(bar.contains(".frame(maxWidth: centred ? nil : .infinity, minHeight: WordBarFit.tapHeight)"))
        #expect(bar.contains(".contentShape(Rectangle())"))
        // No spacer between places: a tap there would land on nothing.
        let body = String(bar[..<bar.range(of: "struct WordRail")!.lowerBound])
        #expect(!body.contains("Spacer(minLength"))
    }

    @Test func iPhoneMiddlePlaceIsTheOrbAloneAndStillSaysMira() throws {
        #expect(WordBarFit.orbOnly(place: true, centred: false))
        #expect(!WordBarFit.orbOnly(place: true, centred: true))
        #expect(!WordBarFit.orbOnly(place: false, centred: false))
        #expect(WordBarFit.orb + 8 <= WordBarFit.tapHeight)
        let root = try source("MiraFeatures/Root/RootView.swift")
        #expect(root.contains(".accessibilityLabel(p == .ask ? \"Ask Mira\" : p.word)"))
    }

    /// The four words left on iPhone, at the larger size, fit the bar at every width and text size
    /// without being cut (each keeps its whole width).
    @Test(arguments: [320.0, 375.0, 393.0, 430.0, 440.0])
    func iPhoneBarWordsFit(width: Double) {
        let words = ["Today", "Calendar", "Vision", "Library"]
        for scale in [0.82, 1.0, 1.12, 1.24, 1.4, 1.7, 2.0, 2.4, 3.1] {
            let room = CGFloat(width) - 8
            let size = WordBarFit.size(words: words, width: room, wanted: 18.5 * scale,
                                       extra: 14, fixed: WordBarFit.orb + 16, gap: WordBarFit.minimumGap)
            let need = WordBarFit.needed(words: words, size: size, extra: 14, fixed: WordBarFit.orb + 16, gap: WordBarFit.minimumGap)
            #expect(need <= room || size == WordBarFit.floor, "\(width) at \(scale): \(need) > \(room)")
        }
    }

    @Test func searchAndInboxAre44Points() {
        #expect(ToolsPill.tap >= HitSize.full)
        #expect(ToolsPill.glyph >= 20)
    }

    @Test func sectionTabsAndFiltersLeaveNoDeadGapAndReach44() throws {
        let kit = try source("MiraDesign/ProtoKit.swift")
        let tabs = String(kit[kit.range(of: "public struct SectionTabs")!.lowerBound..<kit.range(of: "public enum SectionTabsFit")!.lowerBound])
        #expect(tabs.contains("HStack(alignment: .firstTextBaseline, spacing: 0)"))
        #expect(tabs.contains(".padding(.horizontal, half)\n                        .hitArea()"))
        let vision = try source("MiraFeatures/Vision/VisionView.swift")
        #expect(vision.contains(".frame(minHeight: HitSize.full)"))
        #expect(!vision.contains("frame(minHeight: 36)"))
    }
}
#endif
