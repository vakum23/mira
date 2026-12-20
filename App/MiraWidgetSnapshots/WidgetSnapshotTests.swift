import XCTest
import SwiftUI
import WidgetKit
import MiraCore
import MiraDesign

/// Draws every widget family from the sample day into Design/compare/widgets/: each image is
/// light and dark (columns) at the default and largest text sizes (rows), at the smallest and
/// largest device size for that family. Lock Screen families are drawn white on a wallpaper,
/// as iOS tints them.
@MainActor
final class WidgetSnapshotTests: XCTestCase {
    struct Size { let label: String; let w: CGFloat; let h: CGFloat }

    // Apple's widget sizes: iPhone 16e-class and Pro Max-class phones, iPad 11" and 13".
    static let small = [Size(label: "iPhone 158", w: 158, h: 158), Size(label: "iPhone 170", w: 170, h: 170)]
    static let medium = [Size(label: "iPhone 338", w: 338, h: 158), Size(label: "iPhone 364", w: 364, h: 170), Size(label: "iPad 13", w: 378.5, h: 170)]
    static let large = [Size(label: "iPhone 338", w: 338, h: 354), Size(label: "iPhone 364", w: 364, h: 382), Size(label: "iPad 13", w: 378.5, h: 378.5)]
    static let xl = [Size(label: "iPad 11", w: 715.5, h: 342), Size(label: "iPad 13", w: 795, h: 378.5)]
    static let circular = [Size(label: "", w: 72, h: 72)]
    static let rectangular = [Size(label: "", w: 160, h: 72), Size(label: "", w: 172, h: 76)]
    static let inline = [Size(label: "", w: 234, h: 26)]

    override class func setUp() {
        super.setUp()
        MiraFonts.register()
    }

    /// Review part 1, architect 3: a countdown whose date has passed says "since", as Today does.
    func testCountdownAfterItsDateSaysSince() {
        let today = LocalDay(iso: "2026-12-19")!
        func words(_ iso: String) -> (String, String)? {
            if case .countdown(let big, let line, _) = WidgetReader.countdown(LocalDay(iso: iso), since: false, today: today, title: "Trip") { return (big, line) }
            return nil
        }
        XCTAssertEqual(words("2026-12-16")?.0, "3")
        XCTAssertEqual(words("2026-12-16")?.1, "days since Dec 16")
        XCTAssertEqual(words("2026-12-22")?.1, "days to go")
        XCTAssertEqual(words("2026-12-19")?.0, "Today")
    }

    func testToday() throws {
        let e = TodayEntry(date: Sample.now, snap: Sample.today)
        let empty = TodayEntry(date: Sample.now, snap: TodaySnap(day: Sample.day, schedule: [], tasks: [], habits: [], trackers: []))
        try home("today-small", Self.small) { TodayContent(entry: e, family: .systemSmall) }
        try home("today-small-standby", Self.small, dark: true) { TodayContent(entry: e, family: .systemSmall, standBy: true) }
        try home("today-medium", Self.medium) { TodayContent(entry: e, family: .systemMedium) }
        try home("today-large", Self.large) { TodayContent(entry: e, family: .systemLarge) }
        try home("today-xl", Self.xl) { TodayContent(entry: e, family: .systemExtraLarge) }
        try home("today-empty-medium", Self.medium) { TodayContent(entry: empty, family: .systemMedium) }
        try home("today-empty-large", Self.large) { TodayContent(entry: empty, family: .systemLarge) }
        try lock("today-lock-rect", Self.rectangular) { TodayContent(entry: e, family: .accessoryRectangular) }
        try lock("today-lock-inline", Self.inline) { TodayContent(entry: e, family: .accessoryInline) }
    }

    func testTracker() throws {
        func one(_ t: TrackerSnap) -> TrackerEntry { TrackerEntry(date: Sample.now, trackers: [t], pencil: nil, today: Sample.day, weekStart: .monday) }
        let all = Sample.trackerEntry(.systemExtraLarge)
        let four = TrackerEntry(date: Sample.now, trackers: Array(all.trackers.prefix(4)), pencil: all.pencil, today: Sample.day, weekStart: .monday)
        for (name, t) in [("mood", Sample.mood), ("mood-open", Sample.moodOpen), ("countdown", Sample.countdown), ("water", Sample.water),
                          ("steps", Sample.steps), ("reading", Sample.reading)] {
            try home("tracker-small-\(name)", Self.small) { TrackerContent(entry: one(t), family: .systemSmall) }
        }
        try home("tracker-medium-thing", Self.medium) { TrackerContent(entry: one(Sample.reading), family: .systemMedium) }
        try home("tracker-medium-tiles", Self.medium) { TrackerContent(entry: four, family: .systemMedium) }
        try home("tracker-large-week", Self.large) { TrackerContent(entry: four, family: .systemLarge) }
        try home("tracker-xl-week", Self.xl) { TrackerContent(entry: all, family: .systemExtraLarge) }
        try home("tracker-empty-small", Self.small) {
            TrackerContent(entry: TrackerEntry(date: Sample.now, trackers: [], pencil: nil, today: Sample.day), family: .systemSmall)
        }
        for (name, t) in [("countdown", Sample.countdown), ("mood", Sample.mood), ("steps", Sample.steps)] {
            try lock("tracker-lock-circular-\(name)", Self.circular) { TrackerContent(entry: one(t), family: .accessoryCircular) }
        }
        try lock("tracker-lock-rect", Self.rectangular) { TrackerContent(entry: one(Sample.reading), family: .accessoryRectangular) }
        try lock("tracker-lock-inline", Self.inline) { TrackerContent(entry: one(Sample.countdown), family: .accessoryInline) }
    }

    func testHabitsAndCapture() throws {
        try home("habits-small", Self.small) { HabitsContent(snap: Sample.habits, family: .systemSmall) }
        try home("habits-medium", Self.medium) { HabitsContent(snap: Sample.habits, family: .systemMedium) }
        try home("habits-empty-medium", Self.medium) { HabitsContent(snap: HabitsSnap(rows: []), family: .systemMedium) }
        try lock("habits-lock-rect", Self.rectangular) { HabitsContent(snap: Sample.habits, family: .accessoryRectangular) }
        try lock("habits-lock-circular", Self.circular) { HabitsContent(snap: Sample.habits, family: .accessoryCircular) }
        try home("capture-small", Self.small) { QuickCaptureContent(family: .systemSmall) }
        try lock("capture-lock-circular", Self.circular) { QuickCaptureContent(family: .accessoryCircular) }
    }

    func testGlances() throws {
        try home("noticed-medium", Self.medium) { NoticedContent(snap: Sample.noticed, family: .systemMedium) }
        try home("noticed-empty-medium", Self.medium) { NoticedContent(snap: nil, family: .systemMedium) }
        try lock("noticed-lock-rect", Self.rectangular) { NoticedContent(snap: Sample.noticed, family: .accessoryRectangular) }
        try home("week-large", Self.large) { WeekContent(snap: Sample.week) }
        try home("month-large", Self.large) { MonthContent(snap: Sample.month, family: .systemLarge) }
        try home("month-xl", Self.xl) { MonthContent(snap: Sample.month, family: .systemExtraLarge) }
        try home("project-small", Self.small) { ProjectContent(snap: Sample.project) }
        try home("project-empty-small", Self.small) { ProjectContent(snap: nil) }
        try home("notebook-medium", Self.medium) { NotebookContent(snap: Sample.notebook) }
        try home("notebook-empty-medium", Self.medium) { NotebookContent(snap: NotebookSnap(day: Sample.day, lines: [])) }
        try lock("inbox-lock-rect", Self.rectangular) { InboxContent(snap: Sample.inbox) }
    }

    // MARK: Drawing

    private static let out: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Design/compare/widgets")

    /// A Home Screen family: light and dark across, default and largest text down, each size.
    private func home<V: View>(_ name: String, _ sizes: [Size], dark: Bool = false, @ViewBuilder _ content: @escaping () -> V) throws {
        let schemes: [ColorScheme] = dark ? [.dark] : [.light, .dark]
        let sheet = VStack(alignment: .leading, spacing: 18) {
            Text(name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.black.opacity(0.6))
            ForEach([DynamicTypeSize.large, .xxxLarge], id: \.self) { type in
                HStack(alignment: .top, spacing: 24) {
                    ForEach(Array(sizes.enumerated()), id: \.offset) { _, s in
                        ForEach(schemes, id: \.self) { scheme in
                            VStack(alignment: .leading, spacing: 4) {
                                content()
                                    .frame(width: s.w, height: s.h)
                                    .background(Self.widgetBackground(for: name).environment(\.colorScheme, scheme))
                                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                    .environment(\.colorScheme, scheme)
                                    .environment(\.dynamicTypeSize, type)
                                Text("\(s.label) · \(scheme == .dark ? "dark" : "light")\(type == .large ? "" : " · largest text")")
                                    .font(.system(size: 10)).foregroundStyle(.black.opacity(0.5))
                            }
                        }
                    }
                }
            }
        }
        .padding(24)
        .background(Color(red: 0.906, green: 0.886, blue: 0.855))
        try save(sheet, name)
    }

    /// A Lock Screen family: white on a dark wallpaper, as iOS draws it.
    private func lock<V: View>(_ name: String, _ sizes: [Size], @ViewBuilder _ content: @escaping () -> V) throws {
        let sheet = VStack(alignment: .leading, spacing: 14) {
            Text(name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
            ForEach([DynamicTypeSize.large, .xxxLarge], id: \.self) { type in
                HStack(alignment: .top, spacing: 20) {
                    ForEach(Array(sizes.enumerated()), id: \.offset) { _, s in
                        content()
                            .frame(width: s.w, height: s.h)
                            .foregroundStyle(.white)
                            .environment(\.colorScheme, .dark)
                            .environment(\.dynamicTypeSize, type)
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                    }
                }
            }
        }
        .padding(24)
        .background(LinearGradient(colors: [Color(red: 0.23, green: 0.2, blue: 0.19), Color(red: 0.13, green: 0.12, blue: 0.16)], startPoint: .top, endPoint: .bottom))
        try save(sheet, name)
    }

    /// The container background each widget asks for (drawn here, as WidgetKit does on device).
    @ViewBuilder
    private static func widgetBackground(for name: String) -> some View {
        if name == "today-large" || name == "today-xl" || name.hasPrefix("noticed") || name.hasPrefix("notebook") || name == "today-empty-large" {
            MiraTheme.cardWarm
        } else if name == "tracker-small-countdown" {
            MiraTheme.accentSoft
        } else {
            MiraTheme.card
        }
    }

    private func save<V: View>(_ view: V, _ name: String) throws {
        let r = ImageRenderer(content: view)
        r.scale = 2
        guard let image = r.uiImage, let png = image.pngData() else { return XCTFail("Couldn't draw \(name)") }
        try FileManager.default.createDirectory(at: Self.out, withIntermediateDirectories: true)
        try png.write(to: Self.out.appendingPathComponent("\(name).png"))
    }
}
