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
        #expect(root.contains(".accessibilityLabel(p.word)"))
        #expect(root.contains(".accessibilityIdentifier(\"tab.\\(p.rawValue)\")"))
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

    /// iPad and Mac: five words (Mira's with its orb) and 56 pt gaps fit the bar's width at every
    /// text size, counting each word's padding as it is drawn; and no word is fixedSize, which made
    /// every page wider than the screen at the largest sizes (build 10, iPad at AX XXXL).
    @Test(arguments: [500.0, 744.0, 834.0, 1024.0, 1032.0, 1376.0])
    func iPadBarWordsFitAndNeverWidenThePage(width: Double) throws {
        let words = ["Today", "Calendar", "Mira", "Vision", "Library"]
        for scale in [0.82, 1.0, 1.4, 2.0, 2.4, 3.1] {
            let room = CGFloat(width)
            let size = WordBarFit.size(words: words, width: room, wanted: 26 * scale, extra: 14, fixed: 20, gap: 56)
            let need = WordBarFit.needed(words: words, size: size, extra: 14, fixed: 20, gap: 56)
            #expect(need <= room || size == WordBarFit.floor, "\(width) at \(scale): \(need) > \(room)")
        }
        let root = try source("MiraFeatures/Root/RootView.swift")
        let bar = String(root[root.range(of: "struct WordBar: View")!.lowerBound...])
        let body = String(bar[..<(bar.range(of: ".onGeometryChange")?.lowerBound ?? bar.endIndex)])
        #expect(!body.contains(".fixedSize()"))
        #expect(body.contains("extra: 6 + 8,"))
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
        // The header's one control (Projects' All / Active / Paused…, Habits' All | Routines…):
        // each option fills its share of a 44-pt row and its tap reaches the full row.
        #expect(HeaderFit.row >= HitSize.full)
        let fill = String(kit[kit.range(of: "private var fillRow: some View")!.lowerBound...])
        #expect(fill.contains(".hitArea(minWidth: MiraButtonStyle.tapSize, minHeight: HeaderFit.row)"))
        #expect(fill.contains(".frame(maxWidth: .infinity, minHeight: HeaderFit.pill)"))
        let vision = try source("MiraFeatures/Vision/VisionView.swift")
        #expect(!vision.contains("frame(minHeight: 36)"))
    }
}
#endif
