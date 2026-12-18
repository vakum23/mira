#if DEBUG && canImport(PencilKit) && os(iOS)
import CoreText
import Foundation
import MiraCore
import MiraParse
import PencilKit
import UIKit

/// A debug bench for handwriting reading (-MiraInkBench YES): writes sample planner lines as
/// PencilKit strokes traced from the Caveat hand, neat and messy, then reads them the old way
/// (whole page, transparent, 2x) and with each InkReader setting, and scores the readings.
@MainActor
public enum InkBench {
    static let phrases = ["call the vet today", "venue tour sat 2pm", "buy cat food",
                          "dentist friday 10am", "text zoya re: co-host"]
    static let custom = ["Zoya", "Nebula", "social club", "Of All the Stars", "Puerto Rico trip", "spanish lesson"]

    public static func run() async -> String {
        var report: [String] = []
        let tunings: [(String, InkReader.Tuning?)] = [
            ("old: page, clear, 2x", nil),
            ("new (6a08915): 90 px, top 1", .init()),
            ("100 px, top 3", .init(rowHeightPx: 100, options: .init(candidates: 3))),
            ("130 px, top 1", .init(rowHeightPx: 130)),
            ("130 px, top 3", .init(rowHeightPx: 130, options: .init(candidates: 3))),
            ("130 px, top 5", .init(rowHeightPx: 130, options: .init(candidates: 5))),
            ("130 px, top 3, no correction", .init(rowHeightPx: 130, options: .init(languageCorrection: false, candidates: 3))),
            ("160 px, top 3", .init(rowHeightPx: 160, options: .init(candidates: 3))),
            ("200 px, top 3", .init(rowHeightPx: 200, options: .init(candidates: 3))),
        ]
        var totals = [String: (exact: Int, errors: Int, chars: Int)]()
        var samples: [(String, PKDrawing)] = [("neat", write(phrases, messy: false, size: 30, seed: 7))]
        for seed in [7, 11, 23, 42] {
            samples.append(("messy \(seed)", write(phrases, messy: true, size: 30, seed: UInt64(seed))))
            samples.append(("small messy \(seed)", write(phrases, messy: true, size: 22, seed: UInt64(seed))))
        }
        for (style, drawing) in samples {
            report.append("== \(style) ==")
            for (name, t) in tunings {
                let got: [String]
                if let t { got = await InkReader.lines(in: drawing, customWords: custom, tuning: t).map(\.text) }
                else { got = await old(drawing) }
                var exact = 0, errors = 0, chars = 0
                for (i, want) in phrases.enumerated() {
                    let g = i < got.count ? normal(got[i]) : ""
                    if g == normal(want) { exact += 1 }
                    errors += distance(g, normal(want)); chars += want.count
                }
                let sum = totals[name] ?? (0, 0, 0)
                totals[name] = (sum.exact + exact, sum.errors + errors, sum.chars + chars)
                report.append("\(name): \(exact)/5  " + got.map { "“\($0)”" }.joined(separator: " · "))
            }
        }
        report.insert("== totals over \(samples.count) pages of 5 lines ==", at: 0)
        for (i, (name, _)) in tunings.enumerated() {
            let t = totals[name]!
            report.insert(String(format: "%@: %d/%d exact, %.1f%% characters wrong", name, t.exact, samples.count * 5,
                                 Double(t.errors) / Double(t.chars) * 100), at: i + 1)
        }
        return report.joined(separator: "\n")
    }

    /// The old reader, as before 6a08915.
    static func old(_ drawing: PKDrawing) async -> [String] {
        let rect = drawing.bounds.insetBy(dx: -20, dy: -20)
        var image = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent { image = drawing.image(from: rect, scale: 2) }
        guard let cg = image.cgImage,
              let read = try? await TextRecognizer.lines(in: cg, options: .init(pinned: false, useCustomWords: false, join: false)) else { return [] }
        return read.map(\.text)
    }

    static func darkPixels(_ img: UIImage) -> Int {
        guard let cg = img.cgImage else { return -1 }
        let w = cg.width, h = cg.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(UIColor.white.cgColor); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var n = 0
        for i in stride(from: 0, to: data.count, by: 4) where Int(data[i]) + Int(data[i + 1]) + Int(data[i + 2]) < 600 { n += 1 }
        return n
    }

    static func normal(_ s: String) -> String {
        s.lowercased().split(separator: " ").joined(separator: " ")
    }

    static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var row = Array(0...b.count)
        for i in 1...a.count {
            var prev = row[0]; row[0] = i
            for j in 1...b.count {
                let cur = row[j]
                row[j] = min(row[j] + 1, row[j - 1] + 1, prev + (a[i - 1] == b[j - 1] ? 0 : 1))
                prev = cur
            }
        }
        return row[b.count]
    }

    // MARK: Writing

    /// Each phrase on its own ruled line of an iPad page, traced from Caveat's letter outlines.
    /// Messy adds a slant, a wandering baseline and letters that tilt and vary in size.
    static func write(_ lines: [String], messy: Bool, size: CGFloat, seed: UInt64) -> PKDrawing {
        var rng = SeededRandom(seed: seed)
        var strokes: [PKStroke] = []
        let ink = PKInk(.pen, color: UIColor(red: 46 / 255, green: 58 / 255, blue: 90 / 255, alpha: 1))
        for (row, text) in lines.enumerated() {
            let baseline = 130 + CGFloat(row) * 54
            let font = CTFontCreateWithName("Caveat" as CFString, size, nil)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.init(kCTFontAttributeName as String): font]))
            let slant: CGFloat = messy ? 0.18 : 0
            let drift = messy ? CGFloat(rng.next(-3, 3)) : 0
            for run in CTLineGetGlyphRuns(line) as! [CTRun] {
                let n = CTRunGetGlyphCount(run)
                var glyphs = [CGGlyph](repeating: 0, count: n)
                var positions = [CGPoint](repeating: .zero, count: n)
                CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
                CTRunGetPositions(run, CFRange(location: 0, length: n), &positions)
                for (i, g) in glyphs.enumerated() {
                    guard let path = CTFontCreatePathForGlyph(font, g, nil) else { continue }
                    let x = 80 + positions[i].x
                    let wobble = messy ? CGFloat(rng.next(-2.2, 2.2)) + drift * positions[i].x / 300 : 0
                    let tilt = messy ? CGFloat(rng.next(-0.09, 0.09)) : 0
                    let grow = messy ? CGFloat(rng.next(0.9, 1.12)) : 1
                    // Font space is y-up; the page is y-down.
                    var t = CGAffineTransform(a: grow, b: 0, c: -slant * grow, d: -grow, tx: x, ty: baseline + wobble)
                        .rotated(by: tilt)
                    guard let placed = path.copy(using: &t) else { continue }
                    for poly in polylines(placed) where poly.count > 1 {
                        let points = poly.enumerated().map { k, p in
                            PKStrokePoint(location: p, timeOffset: Double(k) * 0.01, size: CGSize(width: 3, height: 3),
                                          opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
                        }
                        strokes.append(PKStroke(ink: ink, path: PKStrokePath(controlPoints: points, creationDate: Date())))
                    }
                }
            }
        }
        return PKDrawing(strokes: strokes)
    }

    /// A path's outlines as point lists, curves sampled.
    static func polylines(_ path: CGPath) -> [[CGPoint]] {
        var out: [[CGPoint]] = []
        var cur: [CGPoint] = []
        path.applyWithBlock { el in
            let e = el.pointee
            let last = cur.last ?? .zero
            switch e.type {
            case .moveToPoint:
                if cur.count > 1 { out.append(cur) }
                cur = [e.points[0]]
            case .addLineToPoint:
                cur.append(e.points[0])
            case .addQuadCurveToPoint:
                let c = e.points[0], p = e.points[1]
                for s in 1...6 {
                    let t = CGFloat(s) / 6, u = 1 - t
                    cur.append(CGPoint(x: u * u * last.x + 2 * u * t * c.x + t * t * p.x,
                                       y: u * u * last.y + 2 * u * t * c.y + t * t * p.y))
                }
            case .addCurveToPoint:
                let c1 = e.points[0], c2 = e.points[1], p = e.points[2]
                for s in 1...8 {
                    let t = CGFloat(s) / 8, u = 1 - t
                    cur.append(CGPoint(x: u * u * u * last.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * p.x,
                                       y: u * u * u * last.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * p.y))
                }
            case .closeSubpath:
                if let first = cur.first { cur.append(first) }
                if cur.count > 1 { out.append(cur) }
                cur = []
            @unknown default: break
            }
        }
        if cur.count > 1 { out.append(cur) }
        return out
    }
}

struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next(_ lo: Double, _ hi: Double) -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return lo + Double(state >> 11) / Double(1 << 53) * (hi - lo)
    }
}
#endif
