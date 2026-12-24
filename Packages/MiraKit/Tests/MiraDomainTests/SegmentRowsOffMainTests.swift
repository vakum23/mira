import Testing
import Foundation
import SwiftUI
@testable import MiraDesign

/// The Mac app stopped on SwiftUI's render thread inside the segmented switch's ForEach (Dec 24,
/// `_swift_task_checkIsolatedSwift`): the row closure belonged to the main actor. The rows are now
/// built by a closure made outside the actor; this builds one off the main thread, as the render
/// thread does, and would stop the test run where the old closure stopped the app.
@Suite("The segmented switch's rows build off the main thread")
struct SegmentRowsOffMainTests {
    @Test func aRowBuildsOnABackgroundThread() async {
        let built = await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            DispatchQueue.global(qos: .userInteractive).async {
                let make = MiraSegment<Int>.rows(.capsule, selection: .constant(1), ns: Namespace().wrappedValue,
                                                 scheme: .light, small: false, iconsOnly: false,
                                                 smallHeight: 28, textScale: 1)
                let row = make((offset: 0, element: .init(1, "Day")))
                done.resume(returning: !Thread.isMainThread && row.option.label == "Day")
            }
        }
        #expect(built)
    }

    @Test func bothLayoutsUseTheOffActorRows() throws {
        let here = URL(fileURLWithPath: #filePath)
        let file = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/MiraDesign/ProtoKit.swift")
        let source = try String(contentsOf: file, encoding: .utf8)
        #expect(source.components(separatedBy: "content: Self.rows(").count == 3, "Both the capsule and the full-width switch")
        #expect(source.contains("nonisolated static func rows("))
        #expect(source.contains("nonisolated init(style: Style, option:"))
    }
}
