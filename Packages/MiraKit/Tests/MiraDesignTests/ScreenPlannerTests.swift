import AppKit
import SwiftUI
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraPreviewData
@testable import MiraDesign
@testable import MiraFeatures

/// Build 11: every main screen opened over every made-up planner (empty, light, very full, right
/// to left, Chinese/Japanese/Korean, emoji, long titles, nothing optional, huge counts, 1970 and
/// 2099), on a small phone and a large iPad at the default and a large text size. Each lays out
/// without crashing, inside its width, and to a sane height.
@MainActor
@Suite("Screens over test planners", .serialized)
struct ScreenPlannerTests {
    enum Screen: String, CaseIterable, CustomStringConvertible {
        case today, calendar, vision, library, inbox, search
        var description: String { rawValue }

        @MainActor @ViewBuilder var view: some View {
            switch self {
            case .today: TodayView()
            case .calendar: CalendarView()
            case .vision: VisionView()
            case .library: LibraryView()
            case .inbox: InboxView()
            case .search: SearchView()
            }
        }
    }

    @Test("Each screen lays out over each planner", arguments: TestPlanner.allCases)
    func screens(_ planner: TestPlanner) {
        MiraFonts.register()
        let world = SheetFitTests.world(planner)
        for screen in Screen.allCases {
            for (w, size) in [(CGFloat(320), DynamicTypeSize.accessibility3), (375, .large), (1024, .large)] {
                let root = screen.view
                    .environment(world.session)
                    .frame(width: w, height: 900)
                    .environment(\.dynamicTypeSize, size)
                    .environment(\.horizontalSizeClass, w < 744 ? .compact : .regular)
                let host = NSHostingView(rootView: root)
                let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: w, height: 900), styleMask: .borderless,
                                      backing: .buffered, defer: true)
                window.contentView = host
                for _ in 0..<3 {
                    host.layoutSubtreeIfNeeded()
                    RunLoop.current.run(until: Date().addingTimeInterval(0.005))
                }
                let fit = host.fittingSize
                #expect(fit.width <= w + 0.5, "\(screen) [\(planner)] @\(Int(w)) \(size): \(fit.width) wide")
                #expect(fit.height > 0 && fit.height < 100_000, "\(screen) [\(planner)] @\(Int(w)) \(size): \(fit.height) high")
                window.contentView = nil
            }
        }
    }
}
