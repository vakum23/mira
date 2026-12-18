import SwiftUI

/// The fifteen drawn orb-face mood stickers (prototype `js/moods.js`), in a 120 × 120 box.
public struct Mood: Identifiable, Hashable, Sendable {
    public let id: String
    public let label: String
    /// 1 (low) … 5 (high), stored as the log's value so a week of moods can be charted.
    public let score: Double
    let top: String, mid: String, bot: String, ink: String
    var eS = "", eF = "", ec: String? = nil, c = "", mS = "", mF = ""
    var x = "", xFill = "none", xs = "", xc: String? = nil, bl = "", blush = "none"

    public static func named(_ id: String?) -> Mood? { all.first { $0.id == id } }

    /// Old five-word labels map onto the new faces.
    public static func forLabel(_ label: String?) -> Mood? {
        guard let label else { return nil }
        if let m = named(label) { return m }
        return named(["happy": "joyful", "okay": "content"][label] ?? label)
    }

    // Shape helpers, as in moods.js.
    private static func f(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(format: "%.3f", v) }
    static func E(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) -> String {
        "M\(f(cx - rx)) \(f(cy)) a\(f(rx)) \(f(ry)) 0 1 0 \(f(2 * rx)) 0 a\(f(rx)) \(f(ry)) 0 1 0 \(f(-2 * rx)) 0"
    }
    static func H(_ cx: Double, _ cy: Double, _ s: Double) -> String {
        "M\(f(cx)) \(f(cy + s * 0.9)) C\(f(cx - s * 1.7)) \(f(cy - s * 0.1)) \(f(cx - s * 0.8)) \(f(cy - s * 1.4)) \(f(cx)) \(f(cy - s * 0.45)) C\(f(cx + s * 0.8)) \(f(cy - s * 1.4)) \(f(cx + s * 1.7)) \(f(cy - s * 0.1)) \(f(cx)) \(f(cy + s * 0.9))Z"
    }
    static func SP(_ cx: Double, _ cy: Double, _ r: Double) -> String {
        "M\(f(cx)) \(f(cy - r)) Q\(f(cx)) \(f(cy)) \(f(cx + r)) \(f(cy)) Q\(f(cx)) \(f(cy)) \(f(cx)) \(f(cy + r)) Q\(f(cx)) \(f(cy)) \(f(cx - r)) \(f(cy)) Q\(f(cx)) \(f(cy)) \(f(cx)) \(f(cy - r))Z"
    }
    static func DROP(_ x: Double, _ y: Double, _ s: Double) -> String {
        "M\(f(x)) \(f(y)) c\(f(4 * s)) \(f(6 * s)) \(f(7 * s)) \(f(10 * s)) \(f(7 * s)) \(f(13 * s)) a\(f(7 * s)) \(f(7 * s)) 0 1 1 \(f(-14 * s)) 0 c0 \(f(-3 * s)) \(f(3 * s)) \(f(-7 * s)) \(f(7 * s)) \(f(-13 * s))z"
    }
    static func dots(_ y: Double, _ rx: Double, _ ry: Double) -> String { E(46, y, rx, ry) + " " + E(74, y, rx, ry) }
    static func cat(_ y: Double) -> String { E(47.8, y, 1.9, 1.9) + " " + E(75.8, y, 1.9, 1.9) }
    static let happy = "M39 62 Q46 52 53 62 M67 62 Q74 52 81 62"
    static let closed = "M39 59 Q46 66 53 59 M67 59 Q74 66 81 59"
    static let blushes = E(33, 75, 8, 5) + " " + E(87, 75, 8, 5)

    public static let all: [Mood] = [
        Mood(id: "joyful", label: "Joyful", score: 5, top: "#FFF6D2", mid: "#FFD866", bot: "#EFA23A", ink: "#5A3A12",
             eS: happy, mF: "M42 72 Q60 99 78 72 Q60 78 42 72Z", x: SP(100, 20, 10) + " " + SP(17, 30, 6), xFill: "#F5B32F", bl: blushes, blush: "#FF7B54"),
        Mood(id: "excited", label: "Excited", score: 5, top: "#FFE8D6", mid: "#FFAE7A", bot: "#EA6A3A", ink: "#4A200C",
             eF: dots(58, 6.5, 8), c: E(48.5, 54.5, 2.6, 2.6) + " " + E(76.5, 54.5, 2.6, 2.6), mF: "M44 74 Q60 102 76 74 Q60 80 44 74Z",
             x: SP(101, 18, 11) + " " + SP(18, 24, 6) + " " + SP(108, 44, 5), xFill: "#FFC24A", bl: blushes, blush: "#D9402A"),
        Mood(id: "loved", label: "Loved", score: 5, top: "#FFE6EE", mid: "#FFA6C2", bot: "#E5568A", ink: "#5A1430",
             eF: H(46, 59, 7.5) + " " + H(74, 59, 7.5), ec: "#D7266A", mS: "M48 78 Q60 89 72 78",
             x: H(101, 22, 9) + " " + H(18, 34, 5), xFill: "#FF4F86", bl: blushes, blush: "#FF5C8D"),
        Mood(id: "grateful", label: "Grateful", score: 4.5, top: "#EDF8E2", mid: "#AEDB8F", bot: "#5E9E48", ink: "#24451A",
             eS: happy, mS: "M46 76 Q60 89 74 76", x: H(100, 24, 8), xFill: "#F27C8E", bl: blushes, blush: "#E77A7A"),
        Mood(id: "proud", label: "Proud", score: 4.5, top: "#FFF3DC", mid: "#FFD08E", bot: "#E2963A", ink: "#563210",
             eS: "M39 60 Q46 55 53 60 M67 60 Q74 55 81 60", mS: "M45 76 Q63 90 79 72",
             x: "M41 14 l7 9 l12 -13 l12 13 l7 -9 l-3 16 h-32z", xFill: "#F5B83D", bl: blushes, blush: "#F08A5D"),
        Mood(id: "content", label: "Content", score: 4, top: "#FFEEE2", mid: "#FFC9A4", bot: "#E58E5C", ink: "#57290F",
             eF: dots(60, 5, 6.5), c: cat(57.4), mS: "M45 76 Q60 88 75 76", bl: blushes, blush: "#E86A4A"),
        Mood(id: "calm", label: "Calm", score: 4, top: "#E2F8F3", mid: "#A2DED1", bot: "#4A9C8E", ink: "#1D4842",
             eS: closed, mS: "M48 78 Q60 85 72 78", xs: "M86 20 q5 -5 10 0 t10 0 M90 30 q4 -4 8 0 t8 0", xc: "#4A9C8E"),
        Mood(id: "hopeful", label: "Hopeful", score: 4, top: "#E8F1FF", mid: "#AECBF8", bot: "#5C86D4", ink: "#1C3260",
             eF: dots(55, 5, 6.5), c: cat(51.6), mS: "M50 77 Q60 84 70 77", x: SP(100, 20, 11), xFill: "#FFD25E", bl: blushes, blush: "#8DA9EE"),
        Mood(id: "focused", label: "Focused", score: 3.5, top: "#EFEAFF", mid: "#C2B3F3", bot: "#7763C6", ink: "#2B1E5A",
             eS: "M37 50 L53 53 M83 50 L67 53", eF: dots(62, 4.6, 5), c: cat(60), mS: "M50 80 L70 80", xs: "M98 14 v14 M91 21 h14", xc: "#7763C6"),
        Mood(id: "tired", label: "Tired", score: 2.5, top: "#F1EEF7", mid: "#CCC5DF", bot: "#8981A6", ink: "#393355",
             eS: "M38 61 h15 M67 61 h15", eF: "M39 61 a6.5 5 0 0 0 13 0Z M68 61 a6.5 5 0 0 0 13 0Z", mF: E(60, 83, 5, 4),
             xs: "M86 30 h9 l-9 9 h9 M99 14 h7 l-7 7 h7", xc: "#6E6690"),
        Mood(id: "bored", label: "Meh", score: 2.5, top: "#F5F1EC", mid: "#DAD1C5", bot: "#9C9283", ink: "#413A30",
             eS: "M38 58 h15 M67 58 h15", eF: "M39 58 a6.5 6 0 0 0 13 0Z M68 58 a6.5 6 0 0 0 13 0Z", mS: "M50 81 L72 78"),
        Mood(id: "anxious", label: "Anxious", score: 2, top: "#F3EBFF", mid: "#D0B8F1", bot: "#8A5FB8", ink: "#3A1F58",
             eS: "M38 50 Q45 45 53 49 M67 49 Q75 45 82 50", eF: dots(61, 4.8, 6), c: cat(58.6), mS: "M44 83 q4 -4 8 0 t8 0 t8 0 t8 0",
             x: DROP(99, 24, 1), xFill: "#8EC3F0"),
        Mood(id: "stressed", label: "Stressed", score: 1.5, top: "#FFE6E1", mid: "#F5AA9E", bot: "#CF5A49", ink: "#5A1C14",
             eS: "M37 50 L53 56 M83 50 L67 56", eF: dots(64, 4.5, 5), mS: "M42 83 l6 -4 l6 4 l6 -4 l6 4 l6 -4 l6 4",
             x: DROP(99, 20, 1) + " " + DROP(18, 36, 0.7), xFill: "#8EC3F0"),
        Mood(id: "sad", label: "Sad", score: 1.5, top: "#E6EDF7", mid: "#AFC2DD", bot: "#5A7898", ink: "#1E3448",
             eS: "M38 53 L52 49 M82 53 L68 49", eF: dots(63, 4.6, 5.6), c: cat(60.6), mS: "M46 87 Q60 75 74 87", x: DROP(80, 68, 0.75), xFill: "#7FB6EE"),
        Mood(id: "angry", label: "Angry", score: 1, top: "#FFE0D8", mid: "#F29181", bot: "#BF3925", ink: "#4A1008",
             eS: "M37 49 L54 57 M83 49 L66 57", eF: dots(65, 4.6, 4.6), mS: "M46 87 Q60 77 74 87",
             xs: "M95 22 q-5 -5 0 -10 q5 -5 0 -10 M106 28 q-5 -5 0 -10 q5 -5 0 -10", xc: "#BF3925"),
    ]
}

/// The orb-face sticker. The little accent (sparkles, hearts, drops) floats gently.
public struct MoodFace: View {
    let mood: Mood
    let size: CGFloat
    var floats: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    public init(_ mood: Mood, size: CGFloat, floats: Bool = true) {
        self.mood = mood
        self.size = size
        self.floats = floats
    }

    private func p(_ d: String) -> SVGPath { SVGPath(d, viewBox: CGRect(x: 0, y: 0, width: 120, height: 120)) }
    private func c(_ hex: String) -> Color { Color(miraHex: hex) }

    public var body: some View {
        let ink = c(mood.ink)
        let line = StrokeStyle(lineWidth: 3.6 * size / 120, lineCap: .round, lineJoin: .round)
        ZStack {
            p(Mood.E(60, 113, 32, 4.5)).fill(c(mood.bot).opacity(0.28))
            Circle()
                .fill(RadialGradient(stops: [.init(color: c(mood.top), location: 0), .init(color: c(mood.mid), location: 0.5), .init(color: c(mood.bot), location: 1)],
                                     center: UnitPoint(x: 0.38, y: 0.28), startRadius: 0, endRadius: size * 100 / 120 * 0.78))
                .frame(width: size * 100 / 120, height: size * 100 / 120)
            Circle().strokeBorder(.white.opacity(0.6), lineWidth: 2.4 * size / 120)
                .frame(width: size * 97 / 120 + 2.4 * size / 120, height: size * 97 / 120 + 2.4 * size / 120)
            p("M27 50 A35 35 0 0 1 58 18").stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 7 * size / 120, lineCap: .round))
            p(Mood.E(72, 20, 3.2, 3.2)).fill(.white.opacity(0.95))
            if !mood.bl.isEmpty { p(mood.bl).fill(c(mood.blush).opacity(0.42)) }
            if !mood.eS.isEmpty { p(mood.eS).stroke(ink, style: line) }
            if !mood.eF.isEmpty { p(mood.eF).fill(c(mood.ec ?? mood.ink)) }
            if !mood.c.isEmpty { p(mood.c).fill(.white) }
            if !mood.mS.isEmpty { p(mood.mS).stroke(ink, style: line) }
            if !mood.mF.isEmpty { p(mood.mF).fill(ink) }
            ZStack {
                if !mood.x.isEmpty { p(mood.x).fill(c(mood.xFill)) }
                if !mood.xs.isEmpty { p(mood.xs).stroke(c(mood.xc ?? mood.ink), style: StrokeStyle(lineWidth: 3.4 * size / 120, lineCap: .round, lineJoin: .round)) }
            }
            .offset(y: up ? -size * 0.03 : 0)
        }
        .frame(width: size, height: size)
        .onAppear {
            guard floats, !reduceMotion, !MiraTheme.Motion.still else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { up = true }
        }
        .accessibilityLabel(mood.label)
    }
}
