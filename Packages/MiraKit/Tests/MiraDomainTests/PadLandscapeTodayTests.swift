import CoreGraphics
import Foundation
import Testing
import MiraDesign
@testable import MiraFeatures

/// Build 12: iPad landscape Today, checked without turning a simulator (the iPad simulator kept
/// portrait in the UI runs, so the UI test measured a portrait page). Every iPad held sideways
/// puts the Schedule beside the other cards, and the Schedule takes 5/8 to 3/4 of the width
/// (astrid's rule); held upright it stays full width.
@MainActor
@Suite("iPad landscape Today")
struct PadLandscapeTodayTests {
    /// Landscape widths and heights, in points: iPad mini, iPad and Air 11", Pro 11", Air 13", Pro 13".
    static let pads: [(CGFloat, CGFloat)] = [(1133, 744), (1180, 820), (1210, 834), (1366, 1024), (1376, 1032)]

    @Test("Sideways, every iPad sets the Schedule beside the cards")
    func sidewaysIsSideBySide() {
        for (w, h) in Self.pads {
            #expect(MiraLayout.resolve(width: w, height: h, compact: false, mac: false) == .padL, "\(Int(w))×\(Int(h))")
            #expect(MiraLayout.resolve(width: h, height: w, compact: false, mac: false) == .padP, "upright \(Int(h))×\(Int(w))")
        }
    }

    @Test("The Schedule takes 5/8 to 3/4 of the width")
    func scheduleShare() {
        for (w, _) in Self.pads {
            let share = TodayView.padScheduleWidth(w) / w
            #expect(share >= 5.0 / 8 && share <= 3.0 / 4, "\(Int(w)) wide: the Schedule is \(share) of it")
        }
    }

    @Test("In any landscape window from 880 points wide, the Schedule is 5/8 to 3/4, and the cards keep 240")
    func narrowWindows() {
        for w in stride(from: CGFloat(880), through: 1400, by: 4) {
            let sched = TodayView.padScheduleWidth(w)
            let share = sched / w
            #expect(share >= 5.0 / 8 && share <= 3.0 / 4, "\(Int(w)) wide: \(share)")
            #expect(w - 56 - 18 - sched >= 240, "\(Int(w)) wide: the cards get \(w - 56 - 18 - sched)")
        }
    }

    @Test("Today's landscape layout uses that width")
    func sourceUsesTheRule() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/MiraFeatures/Today/TodayView.swift")
        let src = try String(contentsOf: url, encoding: .utf8)
        #expect(src.contains(".frame(width: Self.padScheduleWidth(size.width))"))
    }
}
