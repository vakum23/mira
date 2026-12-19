import SwiftUI

/// A mood face as a plain stroke drawing (a ring, the eyes and the mouth) in the current
/// foreground style. For the Lock Screen and other tinted places, where fills turn into blobs.
public struct MoodStroke: View {
    let mood: Mood
    let size: CGFloat

    public init(_ mood: Mood, size: CGFloat) {
        self.mood = mood
        self.size = size
    }

    private func p(_ d: String) -> SVGPath { SVGPath(d, viewBox: CGRect(x: 0, y: 0, width: 120, height: 120)) }

    public var body: some View {
        let line = StrokeStyle(lineWidth: 7 * size / 120, lineCap: .round, lineJoin: .round)
        ZStack {
            Circle().stroke(style: line).padding(10 * size / 120)
            if !mood.eS.isEmpty { p(mood.eS).stroke(style: line) }
            if !mood.eF.isEmpty { p(mood.eF).fill() }
            if !mood.mS.isEmpty { p(mood.mS).stroke(style: line) }
            if !mood.mF.isEmpty { p(mood.mF).fill() }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(mood.label)
    }
}
