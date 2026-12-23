import SwiftUI
import WidgetKit
import MiraCore
import MiraDesign

// The widget pieces, drawn from the approved mock: paper and card, Fraunces titles and
// numbers, Inter caps labels in amber, and Caveat for Mira's pencil notes.

enum W {
    static func serif(_ s: CGFloat) -> Font { MiraTheme.Fonts.serif(s) }
    static func italic(_ s: CGFloat) -> Font { MiraTheme.Fonts.serifItalic(s) }
    static func inter(_ s: CGFloat) -> Font { MiraTheme.Fonts.inter(s) }
    static func hand(_ s: CGFloat) -> Font { MiraTheme.Fonts.hand(s) }
    /// The Lock Screen's header line (prototype `.lk-r-t`: Inter 600), in place of SF's headline.
    static let lockHeader = MiraTheme.Fonts.inter(14).weight(.semibold)
    /// A Lock Screen number or short word (prototype `.lk-n`: Inter 600).
    static func lockNumber(_ s: CGFloat) -> Font { MiraTheme.Fonts.inter(s).weight(.semibold) }

    /// The widget's padding (content margins are drawn here, not by the system, so the
    /// snapshot tests see exactly what the Home Screen does).
    static let pad: CGFloat = 16

    static func tint(_ t: TrackerTint) -> Color {
        switch t {
        case .mood: moodTeal
        case .water: MiraTheme.Tracker.water
        case .steps: MiraTheme.accent
        case .sleep: MiraTheme.Tracker.sleep
        case .mindful: MiraTheme.Tracker.mindful
        case .accent: MiraTheme.accent
        }
    }

    static func soft(_ t: TrackerTint) -> Color {
        switch t {
        case .mood: moodSoft.opacity(0.32)
        case .water: MiraTheme.Tracker.waterSoft
        case .steps: MiraTheme.Tracker.stepsSoft
        case .sleep: MiraTheme.Tracker.sleepSoft
        case .mindful: MiraTheme.Tracker.mindful.opacity(0.18)
        case .accent: MiraTheme.accentSoft
        }
    }

    /// The mood tile's teal, from the calm face (tracker colours are the approved exception).
    static let moodTeal = Color(miraHex: "#4A9C8E")
    static let moodSoft = Color(miraHex: "#A2DED1")

    /// When a timeline asks again: after `minutes`, and never later than just after midnight,
    /// so no widget shows yesterday's day. The one refresh rule every provider uses.
    static func refresh(every minutes: Double, after now: Date = Date()) -> Date {
        let midnight = Calendar.current.startOfDay(for: now).addingTimeInterval(86_400 + 60)
        return min(now.addingTimeInterval(minutes * 60), midnight)
    }

    /// Deep links the app opens (see the app's `MiraLinks`).
    static func link(_ path: String) -> URL { URL(string: "mira://\(path)")! }
}

/// "THURSDAY": Inter caps, amber, tracked.
struct Kicker: View {
    let text: String
    var color: Color = MiraTheme.accent
    init(_ text: String, color: Color = MiraTheme.accent) { self.text = text; self.color = color }
    var body: some View {
        Text(text.uppercased())
            .font(W.inter(10.5).weight(.semibold))
            .tracking(0.85)
            .foregroundStyle(color)
            .lineLimit(1)
            .widgetAccentable()
    }
}

/// Mira's pencil note.
extension Text {
    /// A time ("10:00", "10 PM") never wraps onto two lines: it keeps its own width, at every
    /// text size, and what's beside it gives way instead.
    func timeLabel() -> some View {
        lineLimit(1).fixedSize(horizontal: true, vertical: false)
    }
}

struct Pencil: View {
    let text: String
    var size: CGFloat = 17
    init(_ text: String, size: CGFloat = 17) { self.text = text; self.size = size }
    var body: some View {
        Text(text).font(W.hand(size)).foregroundStyle(MiraTheme.accentInk).lineLimit(1).minimumScaleFactor(0.75)
    }
}

/// The check: an empty ring, or amber with a tick when done. A task's is a rounded square
/// (build 13: squares are tasks, circles are habits).
struct CheckMark: View {
    let done: Bool
    var size: CGFloat = 22
    var task = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: task ? (size * 0.26).rounded() : size / 2, style: .continuous)
        ZStack {
            if done {
                shape.fill(MiraTheme.accent)
                LineIcon(.check, size: size * 0.6, weight: 2.6).foregroundStyle(.white)
            } else {
                shape.strokeBorder(MiraTheme.faint, lineWidth: 1.6)
            }
        }
        .frame(width: size, height: size)
        .widgetAccentable()
    }
}

/// A soft pill button label, as `.btn` in the mock.
struct Pill: View {
    let text: String
    var quiet = false
    @Environment(\.widgetRenderingMode) private var mode
    init(_ text: String, quiet: Bool = false) { self.text = text; self.quiet = quiet }
    var body: some View {
        Text(text)
            .font(W.inter(12).weight(.semibold))
            .foregroundStyle(quiet ? MiraTheme.chipInk : MiraTheme.accentInk)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .background {
                // Tinted and Lock Screen: no fills, a simple stroke (spec).
                if mode == .fullColor {
                    Capsule().fill(quiet ? MiraTheme.chip : MiraTheme.accentSoft)
                } else {
                    Capsule().strokeBorder(.primary.opacity(0.5), lineWidth: 1)
                }
            }
            .widgetAccentable(!quiet)
    }
}

/// A mood face: the painted face in full colour, its stroke drawing when tinted or accented,
/// so it never turns into a flat silhouette.
struct WidgetMood: View {
    let mood: Mood
    let size: CGFloat
    @Environment(\.widgetRenderingMode) private var mode
    init(_ mood: Mood, size: CGFloat) { self.mood = mood; self.size = size }
    var body: some View {
        if mode == .fullColor { MoodFace(mood, size: size, floats: false) } else { MoodStroke(mood, size: size).widgetAccentable() }
    }
}

extension View {
    /// A tracker tile's soft fill, dropped when the Home Screen is tinted.
    func softFill<S: InsettableShape>(_ t: TrackerTint, in shape: S) -> some View {
        modifier(SoftFill(tint: t, shape: shape))
    }

    func softFill(_ t: TrackerTint) -> some View { softFill(t, in: Rectangle()) }
}

struct SoftFill<S: InsettableShape>: ViewModifier {
    let tint: TrackerTint
    let shape: S
    @Environment(\.widgetRenderingMode) private var mode
    func body(content: Content) -> some View {
        content.background {
            if mode == .fullColor { shape.fill(W.soft(tint)) } else { shape.strokeBorder(.primary.opacity(0.25), lineWidth: 1) }
        }
    }
}

/// A thin progress bar on the well colour.
struct Bar: View {
    let fraction: Double
    var color: Color = MiraTheme.accent
    var height: CGFloat = 6
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(MiraTheme.line)
                Capsule().fill(color).frame(width: max(fraction > 0 ? height : 0, g.size.width * min(1, max(0, fraction))))
                    .widgetAccentable()
            }
        }
        .frame(height: height)
    }
}

/// A ring with a fraction filled, from the top.
struct Ring: View {
    let fraction: Double
    var color: Color = MiraTheme.accent
    var track: Color = MiraTheme.line
    var width: CGFloat = 9
    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: width)
            Circle().trim(from: 0, to: min(1, max(0, fraction)))
                .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .widgetAccentable()
        }
        .padding(width / 2)
    }
}

/// A glass that fills, for water and other counts.
struct Glass: View {
    let fraction: Double
    var color: Color = MiraTheme.Tracker.water
    var body: some View {
        GeometryReader { g in
            let shape = UnevenRoundedRectangle(bottomLeadingRadius: g.size.width * 0.3, bottomTrailingRadius: g.size.width * 0.3)
            ZStack(alignment: .bottom) {
                Rectangle().fill(color.opacity(0.55)).frame(height: g.size.height * min(1, max(0, fraction)))
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .bottom)
            .clipShape(shape)
            .overlay(GlassOutline().stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)))
        }
    }
}

private struct GlassOutline: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let rad = r.width * 0.3
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - rad))
        p.addQuadCurve(to: CGPoint(x: r.minX + rad, y: r.maxY), control: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - rad, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY - rad), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}

/// A cover: her photo when there is one, else Mira's drawn cover from the title.
struct Cover: View {
    let title: String
    let data: Data?
    let width: CGFloat
    let height: CGFloat
    var body: some View {
        Group {
            if let data, let ui = UIImage(data: data) {
                Image(uiImage: ui).resizable().widgetAccentedRenderingMode(.desaturated).scaledToFill()
            } else {
                CoverArt(title: title, width: width, height: height, showsTitle: false)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

/// Mira's empty state: a line in her voice, and where a tap goes.
struct EmptyNote: View {
    let kicker: String
    let line: String
    let hint: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Kicker(kicker)
            Text(line).font(W.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(3).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Pencil(hint, size: 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

extension View {
    /// The widget's own padding and background.
    func widgetCard(_ background: Color, pad: CGFloat = W.pad) -> some View {
        self.padding(pad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .containerBackground(background, for: .widget)
    }
}

/// What every widget shows when it can't reach her store (no App Group in this build, or the
/// app hasn't been opened since an update): one honest line that opens Mira, never "Nothing to
/// track yet" or "A clear day." for someone who has plenty.
struct NotSetUpView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Text("Open Mira to set up").containerBackground(.clear, for: .widget)
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    Text("Open Mira").font(W.inter(10).weight(.semibold)).multilineTextAlignment(.center).padding(4)
                }
                .containerBackground(.clear, for: .widget)
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text("MIRA").font(W.inter(10.5).weight(.semibold)).tracking(0.85).widgetAccentable()
                    Text(SharedStore.notReadyLine).font(W.inter(13)).lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .containerBackground(.clear, for: .widget)
            default:
                VStack(alignment: .leading, spacing: 6) {
                    Kicker("Mira")
                    Text(SharedStore.notReadyLine).font(W.serif(17)).foregroundStyle(MiraTheme.ink).lineLimit(4)
                    Spacer(minLength: 0)
                }
                .widgetCard(MiraTheme.card)
            }
        }
        .widgetURL(W.link("today"))
    }
}

extension View {
    /// Shows `NotSetUpView` in place of the widget when there is no store it may read.
    func needsStore() -> some View { StoreGate(content: self) }
}

struct StoreGate<Content: View>: View {
    let content: Content
    var body: some View {
        if SharedStore.isReady { content } else { NotSetUpView() }
    }
}

extension LocalDay {
    var shortWeekdayDay: String { "\(weekday.short) \(day)" }
}

extension Date {
    var minuteOfDay: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: self)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}

/// The most rows that fit: tries each count, largest first, so bigger text shows fewer rows
/// instead of cutting them off.
struct Fitting<C: View>: View {
    let counts: [Int]
    @ViewBuilder let content: (Int) -> C
    init(_ counts: [Int], @ViewBuilder content: @escaping (Int) -> C) {
        self.counts = counts
        self.content = content
    }
    var body: some View {
        ViewThatFits(in: .vertical) {
            ForEach(counts, id: \.self) { content($0) }
        }
    }
}
