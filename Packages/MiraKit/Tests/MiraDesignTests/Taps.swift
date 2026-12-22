import SwiftUI
import Testing
@testable import MiraDesign

/// A button as a finger meets it: its frame, the reach of any hit area inside it, and the
/// height it must reach (44, or 30 for a dense pill whose hit area asks for `HitSize.chip`).
struct Tap {
    let frame: CGRect
    let reach: CGRect
    let floor: CGFloat
}

extension Laid {
    var taps: [Tap] {
        buttons.filter { $0.width > 0.5 && $0.height > 0.5 }.map { b in
            let inside = reaches.filter { b.insetBy(dx: -1, dy: -1).contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
            let reach = inside.reduce(b) { $0.union($1.frame) }
            let dense = !inside.isEmpty && inside.allSatisfy { $0.minHeight <= HitSize.chip }
            return Tap(frame: b, reach: reach, floor: dense ? HitSize.chip : HitSize.full)
        }
    }
}

extension Findings {
    /// Every button is whole, inside the room and the piece, and takes a tap of its floor.
    /// `skip` leaves out buttons a known break already covers (by their frame).
    mutating func controls(_ laid: Laid, room: CGFloat, w: CGFloat, size: DynamicTypeSize, _ what: String = "",
                           skip: (Tap) -> Bool = { _ in false }) {
        let inside = what.isEmpty ? "" : " (\(what))"
        for t in laid.taps where !skip(t) {
            check(t.frame.shown(in: room), "control cut or past the width\(inside)", w: w, size: size, "\(t.frame) in \(room)")
            check(t.frame.minY >= -0.5 && t.frame.maxY <= laid.size.height + 0.5, "control clipped\(inside)", w: w, size: size,
                  "\(t.frame) in \(laid.size.height) high")
            check(t.reach.height >= t.floor - 0.5, "tap area under \(Int(t.floor))\(inside)", w: w, size: size,
                  "\(t.frame.size) reaching \(t.reach.size)")
        }
    }

    /// The piece stays inside its room.
    mutating func fits(_ laid: Laid, room: CGFloat, w: CGFloat, size: DynamicTypeSize, _ what: String = "") {
        check(laid["whole"].shown(in: room), "wider than its room\(what.isEmpty ? "" : " (\(what))")", w: w, size: size,
              "\(laid["whole"]) in \(room)")
    }
}

/// A word wider than `width` is cut mid-word (or broken letter by letter) wherever it is drawn.
/// Chinese and Japanese break between any two characters, so a run of them is no one word.
func cutsAWord(_ text: String, _ face: TextMeasure.Face, size: CGFloat, width: CGFloat, weight: Double = 400) -> Bool {
    let words = text.split(whereSeparator: \.isWhitespace).flatMap { w -> [String] in
        w.unicodeScalars.contains(where: isIdeographic) ? w.map(String.init) : [String(w)]
    }
    return words.contains { TextMeasure.width($0, face, size: size, weight: weight) > width + 0.5 }
}

func isIdeographic(_ s: Unicode.Scalar) -> Bool {
    (0x3040...0x30FF).contains(s.value) || (0x3400...0x9FFF).contains(s.value) || (0xF900...0xFAFF).contains(s.value)
}
