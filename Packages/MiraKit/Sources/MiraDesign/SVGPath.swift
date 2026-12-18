import SwiftUI

/// Draws SVG path data, so the prototype's line icons and drawn stickers are used as they are.
/// Supports M L H V C S Q T A Z (absolute and relative), which is all the prototype uses.
public struct SVGPath: Shape {
    let data: String
    /// The SVG viewBox the path was drawn in.
    let viewBox: CGRect

    public init(_ data: String, viewBox: CGRect = CGRect(x: 0, y: 0, width: 24, height: 24)) {
        self.data = data
        self.viewBox = viewBox
    }

    public func path(in rect: CGRect) -> Path {
        let p = SVGPath.parse(data)
        let sx = rect.width / viewBox.width, sy = rect.height / viewBox.height
        let t = CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: sx, y: sy)
            .translatedBy(x: -viewBox.minX, y: -viewBox.minY)
        return p.applying(t)
    }

    // MARK: Parsing

    private enum Token { case command(Character), number(CGFloat) }

    private static func tokenize(_ s: String) -> [Token] {
        var out: [Token] = []
        var num = ""
        var sawDot = false, sawExp = false
        func flush() {
            if !num.isEmpty, let v = Double(num) { out.append(.number(CGFloat(v))) }
            num = ""; sawDot = false; sawExp = false
        }
        for ch in s {
            if ch.isLetter && ch != "e" && ch != "E" {
                flush(); out.append(.command(ch))
            } else if ch == "-" || ch == "+" {
                if let last = num.last, last == "e" || last == "E" { num.append(ch) } else { flush(); num.append(ch) }
            } else if ch == "." {
                if sawDot || sawExp { flush() }
                num.append(ch); sawDot = true
            } else if ch == "e" || ch == "E" {
                num.append(ch); sawExp = true
            } else if ch.isNumber {
                num.append(ch)
            } else {
                flush()
            }
        }
        flush()
        return out
    }

    static func parse(_ d: String) -> Path {
        var path = Path()
        let tokens = tokenize(d)
        var i = 0
        var cmd: Character = "M"
        var cur = CGPoint.zero, start = CGPoint.zero
        var lastCtrl: CGPoint? = nil
        var lastQuad: CGPoint? = nil

        func next() -> CGFloat? {
            guard i < tokens.count, case let .number(v) = tokens[i] else { return nil }
            i += 1
            return v
        }
        // Arc flags, as written in the prototype (space separated).
        func flag() -> Bool? {
            guard i < tokens.count, case let .number(v) = tokens[i] else { return nil }
            i += 1
            return v != 0
        }

        while i < tokens.count {
            if case let .command(c) = tokens[i] { cmd = c; i += 1 }
            let rel = cmd.isLowercase
            let base = rel ? cur : .zero
            switch cmd {
            case "M", "m":
                guard let x = next(), let y = next() else { i += 1; continue }
                cur = CGPoint(x: base.x + x, y: base.y + y); start = cur
                path.move(to: cur)
                cmd = rel ? "l" : "L"
                lastCtrl = nil; lastQuad = nil
            case "L", "l":
                guard let x = next(), let y = next() else { i += 1; continue }
                cur = CGPoint(x: base.x + x, y: base.y + y)
                path.addLine(to: cur); lastCtrl = nil; lastQuad = nil
            case "H", "h":
                guard let x = next() else { i += 1; continue }
                cur = CGPoint(x: (rel ? cur.x : 0) + x, y: cur.y)
                path.addLine(to: cur); lastCtrl = nil; lastQuad = nil
            case "V", "v":
                guard let y = next() else { i += 1; continue }
                cur = CGPoint(x: cur.x, y: (rel ? cur.y : 0) + y)
                path.addLine(to: cur); lastCtrl = nil; lastQuad = nil
            case "C", "c":
                guard let x1 = next(), let y1 = next(), let x2 = next(), let y2 = next(), let x = next(), let y = next()
                else { i += 1; continue }
                let c1 = CGPoint(x: base.x + x1, y: base.y + y1), c2 = CGPoint(x: base.x + x2, y: base.y + y2)
                cur = CGPoint(x: base.x + x, y: base.y + y)
                path.addCurve(to: cur, control1: c1, control2: c2)
                lastCtrl = c2; lastQuad = nil
            case "S", "s":
                guard let x2 = next(), let y2 = next(), let x = next(), let y = next() else { i += 1; continue }
                let c1 = lastCtrl.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let c2 = CGPoint(x: base.x + x2, y: base.y + y2)
                cur = CGPoint(x: base.x + x, y: base.y + y)
                path.addCurve(to: cur, control1: c1, control2: c2)
                lastCtrl = c2; lastQuad = nil
            case "Q", "q":
                guard let x1 = next(), let y1 = next(), let x = next(), let y = next() else { i += 1; continue }
                let c = CGPoint(x: base.x + x1, y: base.y + y1)
                cur = CGPoint(x: base.x + x, y: base.y + y)
                path.addQuadCurve(to: cur, control: c)
                lastQuad = c; lastCtrl = nil
            case "T", "t":
                guard let x = next(), let y = next() else { i += 1; continue }
                let c = lastQuad.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                cur = CGPoint(x: base.x + x, y: base.y + y)
                path.addQuadCurve(to: cur, control: c)
                lastQuad = c; lastCtrl = nil
            case "A", "a":
                guard let rx = next(), let ry = next(), let rot = next(), let large = flag(), let sweep = flag(),
                      let x = next(), let y = next() else { i += 1; continue }
                let end = CGPoint(x: base.x + x, y: base.y + y)
                addArc(&path, from: cur, to: end, rx: rx, ry: ry, rotation: rot, large: large, sweep: sweep)
                cur = end; lastCtrl = nil; lastQuad = nil
            case "Z", "z":
                path.closeSubpath(); cur = start; lastCtrl = nil; lastQuad = nil
            default:
                i += 1
            }
        }
        return path
    }

    /// SVG endpoint arc to centre form, drawn as cubic segments.
    private static func addArc(_ path: inout Path, from p0: CGPoint, to p1: CGPoint, rx rxIn: CGFloat, ry ryIn: CGFloat,
                               rotation: CGFloat, large: Bool, sweep: Bool) {
        var rx = abs(rxIn), ry = abs(ryIn)
        if rx == 0 || ry == 0 || p0 == p1 { path.addLine(to: p1); return }
        let phi = rotation * .pi / 180
        let cosP = cos(phi), sinP = sin(phi)
        let dx = (p0.x - p1.x) / 2, dy = (p0.y - p1.y) / 2
        let x1p = cosP * dx + sinP * dy, y1p = -sinP * dx + cosP * dy
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1 { rx *= sqrt(lambda); ry *= sqrt(lambda) }
        let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
        let den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        var coef = sqrt(max(0, num / den))
        if large == sweep { coef = -coef }
        let cxp = coef * (rx * y1p / ry), cyp = coef * (-ry * x1p / rx)
        let cx = cosP * cxp - sinP * cyp + (p0.x + p1.x) / 2
        let cy = sinP * cxp + cosP * cyp + (p0.y + p1.y) / 2
        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            let a = atan2(ux * vy - uy * vx, ux * vx + uy * vy)
            return a
        }
        let theta1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var dTheta = angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !sweep && dTheta > 0 { dTheta -= 2 * .pi }
        if sweep && dTheta < 0 { dTheta += 2 * .pi }
        let segments = max(1, Int(ceil(abs(dTheta) / (.pi / 2))))
        let delta = dTheta / CGFloat(segments)
        let k = 4.0 / 3.0 * tan(delta / 4)
        var t = theta1
        func point(_ a: CGFloat) -> CGPoint {
            CGPoint(x: cx + rx * cos(a) * cosP - ry * sin(a) * sinP, y: cy + rx * cos(a) * sinP + ry * sin(a) * cosP)
        }
        func deriv(_ a: CGFloat) -> CGPoint {
            CGPoint(x: -rx * sin(a) * cosP - ry * cos(a) * sinP, y: -rx * sin(a) * sinP + ry * cos(a) * cosP)
        }
        for _ in 0..<segments {
            let a1 = t, a2 = t + delta
            let p1a = point(a1), p2a = point(a2), d1 = deriv(a1), d2 = deriv(a2)
            path.addCurve(to: p2a, control1: CGPoint(x: p1a.x + k * d1.x, y: p1a.y + k * d1.y),
                          control2: CGPoint(x: p2a.x - k * d2.x, y: p2a.y - k * d2.y))
            t = a2
        }
    }
}
