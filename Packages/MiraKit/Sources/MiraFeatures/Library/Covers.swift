import SwiftUI
import MiraCore
import MiraModel
import MiraDesign

// Designed covers, drawn in each collection's own language (prototype `library.js` front / spine /
// stampArt / recipeArt): flat cloth, paper and leather tones, one graphic idea each. A real cover
// from Open Library, when there is one, sits over the designed one.

/// A stable number from a string, so an item always gets the same look.
func coverHash(_ s: String) -> Int { s.unicodeScalars.reduce(0) { $0 + Int($1.value) } }

/// Background, ink and accent for one item.
struct CoverMat {
    let bg: Color, ink: Color, acc: Color
    private static let all: [(String, String, String)] = [
        ("#6B2B2B", "#F1E6D2", "#C9A45C"), ("#2F4A3A", "#EDE4CF", "#D9B56A"), ("#C38B2E", "#2B2420", "#F3E7CC"),
        ("#22304A", "#EDE4D0", "#D97C5C"), ("#EDE4D0", "#2B2622", "#B5452F"), ("#C99A94", "#2E2622", "#F4EADB"),
        ("#34302D", "#EDE4D0", "#C9A45C"), ("#8A9A7E", "#22281F", "#F1E8D4"), ("#2E5A5C", "#F0E6D2", "#E3B25A"),
        ("#A2522E", "#F4E9D6", "#2B2420"), ("#4F3446", "#EFE3D6", "#D9A3A0"), ("#D8C7A4", "#2B2622", "#6B2B2B"),
    ]
    init(_ title: String) {
        let m = Self.all[coverHash(title) % Self.all.count]
        bg = Color(miraHex: m.0); ink = Color(miraHex: m.1); acc = Color(miraHex: m.2)
    }
}

/// What a collection holds, for its status words.
enum CollectionKind {
    case books, shows, films, games, records, recipes, places, other

    init(_ c: LibraryCollection) {
        switch c.title.lowercased() {
        case let t where t.contains("film") || t.contains("movie"): self = .films
        case let t where t.contains("show"): self = .shows
        default:
            switch c.style {
            case .shelf: self = .books
            case .poster: self = .shows
            case .box: self = .games
            case .record: self = .records
            case .card: self = .recipes
            case .stamp: self = .places
            }
        }
    }

    /// The words for the usual old statuses: "Reading", "Want to watch", "Been".
    func label(_ status: String) -> String {
        let table: [String: String]
        switch self {
        case .books: table = ["want to": "Want to read", "in progress": "Reading", "finished": "Read", "dropped": "Stopped"]
        case .shows: table = ["want to": "Want to watch", "in progress": "Watching", "finished": "Watched", "dropped": "Stopped"]
        case .films: table = ["want to": "Want to watch", "in progress": "Watching", "finished": "Watched"]
        case .games: table = ["want to": "Want to play", "in progress": "Playing", "finished": "Played", "dropped": "Stopped"]
        case .records: table = ["want to": "Want to hear", "in progress": "Listening", "finished": "Loved"]
        case .recipes: table = ["want to": "Want to try", "in progress": "Trying", "finished": "Made it"]
        case .places: table = ["want to": "Want to go", "in progress": "Going", "finished": "Been"]
        case .other: table = [:]
        }
        return table[status] ?? status.capitalizedFirst
    }

    var rates: Bool { self != .recipes }
}

// MARK: - Fronts

/// A front cover for any item, in its collection's style. Fills the frame it is given.
struct CoverFront: View {
    let title: String
    var creator: String? = nil
    let style: CollectionStyle
    var tagline: String? = nil

    var body: some View {
        let m = CoverMat(title)
        GeometryReader { g in
            let w = g.size.width
            ZStack(alignment: .topLeading) {
                m.bg
                switch style {
                case .poster: poster(m, w)
                case .box: box(m, w)
                case .record: record(m, w)
                default: book(m, w)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: style == .record ? 3 : 4))
        }
        .accessibilityHidden(true)
    }

    // A book: one typographic idea.
    @ViewBuilder private func book(_ m: CoverMat, _ w: CGFloat) -> some View {
        let v = coverHash(title + (creator ?? "")) % 6
        GeometryReader { g in
            let h = g.size.height
            ZStack(alignment: .topLeading) {
                switch v {
                case 0: Rectangle().fill(m.acc).frame(height: h * 0.16).offset(y: h * 0.42)
                case 1: RoundedRectangle(cornerRadius: 2).strokeBorder(m.acc, lineWidth: 1.5).padding(w * 0.07)
                case 2: Text(String(title.replacingOccurrences(of: "The ", with: "").replacingOccurrences(of: "A ", with: "").prefix(1)))
                        .font(MiraTheme.Fonts.serif(w * 0.7)).foregroundStyle(m.acc.opacity(0.85)).offset(x: w * 0.12, y: h * 0.06)
                case 3: VStack(spacing: w * 0.04) { ForEach(0..<5, id: \.self) { _ in Rectangle().fill(m.acc).frame(height: w * 0.025) } }
                        .padding(.horizontal, w * 0.1).offset(y: h * 0.2)
                case 4: Rectangle().fill(m.acc.opacity(0.9)).frame(height: h * 0.45).offset(y: h * 0.55)
                default: EmptyView()
                }
                VStack(alignment: .leading, spacing: 0) {
                    if let c = creator, !c.isEmpty {
                        Text(c.uppercased()).font(MiraTheme.Fonts.inter(max(5.5, w * 0.06)).weight(.semibold)).tracking(w * 0.01)
                            .foregroundStyle(m.ink.opacity(0.8)).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if v == 5 { Rectangle().fill(m.acc).frame(width: w * 0.4, height: 1.5).padding(.bottom, w * 0.06) }
                    Text(title).font(MiraTheme.Fonts.serif(max(8.5, w * 0.13))).foregroundStyle(v == 4 ? m.bg : m.ink)
                        .lineLimit(3).minimumScaleFactor(0.7)
                    Circle().fill(m.acc).frame(width: w * 0.045, height: w * 0.045).padding(.top, w * 0.04).opacity(v == 4 ? 0 : 1)
                }
                .padding(w * 0.1)
            }
            .overlay(alignment: .leading) {
                LinearGradient(colors: [.black.opacity(0.22), .white.opacity(0.08), .clear], startPoint: .leading, endPoint: .trailing).frame(width: w * 0.08)
            }
        }
    }

    // A poster: a drawn scene, the title big at the foot.
    @ViewBuilder private func poster(_ m: CoverMat, _ w: CGFloat) -> some View {
        CoverScene(title: title, mat: m)
        LinearGradient(colors: [.clear, m.bg.opacity(0.92)], startPoint: UnitPoint(x: 0.5, y: 0.45), endPoint: .bottom)
        VStack(alignment: .leading, spacing: 2) {
            if let c = creator, !c.isEmpty {
                Text(c.uppercased()).font(MiraTheme.Fonts.inter(max(5.5, w * 0.06)).weight(.semibold)).tracking(1).foregroundStyle(m.ink.opacity(0.85))
            }
            Spacer(minLength: 0)
            Text(title.uppercased()).font(MiraTheme.Fonts.inter(max(9, w * 0.14)).weight(.heavy)).foregroundStyle(m.ink)
                .lineLimit(2).minimumScaleFactor(0.6).lineSpacing(-2)
            Text(tagline ?? "Coming to you soon.").font(MiraTheme.Fonts.serifItalic(max(5.5, w * 0.06))).foregroundStyle(m.ink.opacity(0.8)).lineLimit(2)
        }
        .padding(w * 0.08)
    }

    // A game box: the title on a coloured band, a scene, the platform.
    @ViewBuilder private func box(_ m: CoverMat, _ w: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text(title.uppercased()).font(MiraTheme.Fonts.inter(max(7, w * 0.085)).weight(.heavy)).foregroundStyle(m.bg)
                .lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, w * 0.08).padding(.vertical, w * 0.05)
                .frame(maxWidth: .infinity, alignment: .leading).background(m.acc)
            CoverScene(title: title, mat: m)
            if let c = creator, !c.isEmpty {
                Text(c.uppercased()).font(MiraTheme.Fonts.inter(max(5.5, w * 0.06)).weight(.semibold)).tracking(1.2).foregroundStyle(m.ink.opacity(0.8))
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, w * 0.08).padding(.vertical, w * 0.05)
            }
        }
    }

    // A record sleeve: one shape, the title in small sans.
    @ViewBuilder private func record(_ m: CoverMat, _ w: CGFloat) -> some View {
        CoverShape(kind: coverHash(title) % 6, acc: m.acc, ink: m.ink)
            .padding(EdgeInsets(top: w * 0.06, leading: w * 0.06, bottom: w * 0.24, trailing: w * 0.06))
        VStack(alignment: .leading, spacing: 1) {
            Spacer(minLength: 0)
            Text(title).font(MiraTheme.Fonts.inter(max(7, w * 0.08)).weight(.bold)).foregroundStyle(m.ink).lineLimit(1)
            if let c = creator { Text(c.uppercased()).font(MiraTheme.Fonts.inter(max(5, w * 0.056)).weight(.semibold)).tracking(0.8).foregroundStyle(m.ink.opacity(0.78)).lineLimit(1) }
        }
        .padding(w * 0.08)
    }
}

/// One flat scene for posters and box art: the sea, a city, a field, a window, a road, a lantern,
/// an orchard or stars, picked by title.
struct CoverScene: View {
    let title: String
    let mat: CoverMat
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 100
            let ox = (size.width - 100 * s) / 2, oy = (size.height - 100 * s) / 2
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
            func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: ox + (x - r) * s, y: oy + (y - r) * s, width: 2 * r * s, height: 2 * r * s)) }
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path { Path(CGRect(x: ox + x * s, y: oy + y * s, width: w * s, height: h * s)) }
            func poly(_ pts: [(CGFloat, CGFloat)]) -> Path { var path = Path(); path.addLines(pts.map { p($0.0, $0.1) }); path.closeSubpath(); return path }
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(mat.bg))
            switch coverHash(title) % 8 {
            case 0: // sea
                ctx.fill(circle(64, 46, 14), with: .color(mat.acc))
                ctx.fill(Path(CGRect(x: 0, y: oy + 58 * s, width: size.width, height: size.height)), with: .color(mat.ink.opacity(0.16)))
                for i in 0..<4 { ctx.fill(rect(8 + CGFloat(i) * 6, 64 + CGFloat(i) * 8, 84 - CGFloat(i) * 12, 1.4), with: .color(mat.ink.opacity(0.55 - Double(i) * 0.1))) }
                ctx.fill(poly([(18, 62), (25, 50), (32, 62)]), with: .color(mat.ink))
            case 1: // city
                ctx.fill(circle(76, 26, 7), with: .color(mat.acc))
                ctx.fill(poly([(0, 100), (0, 62), (10, 62), (10, 48), (19, 48), (19, 62), (26, 62), (26, 38), (38, 38), (38, 62), (44, 62), (44, 54), (54, 54), (54, 30), (65, 30), (65, 62), (73, 62), (73, 50), (85, 50), (85, 62), (100, 62), (100, 100)]), with: .color(mat.ink.opacity(0.9)))
            case 2: // field
                ctx.fill(poly([(0, 64), (50, 58), (100, 54), (100, 100), (0, 100)]), with: .color(mat.ink.opacity(0.18)))
                ctx.fill(poly([(0, 76), (50, 71), (100, 68), (100, 100), (0, 100)]), with: .color(mat.ink.opacity(0.28)))
                ctx.stroke(circle(24, 24, 9), with: .color(mat.acc), lineWidth: 1.6 * s)
                ctx.fill(circle(50, 38, 2.6), with: .color(mat.ink))
                var fig = Path(); fig.move(to: p(50, 41)); fig.addLine(to: p(50, 53)); fig.move(to: p(46, 50)); fig.addLine(to: p(50, 46)); fig.addLine(to: p(54, 50))
                fig.move(to: p(47, 60)); fig.addLine(to: p(50, 53)); fig.addLine(to: p(53, 60))
                ctx.stroke(fig, with: .color(mat.ink), style: StrokeStyle(lineWidth: 1.6 * s, lineCap: .round))
            case 3: // window
                ctx.fill(Path(roundedRect: CGRect(x: ox + 26 * s, y: oy + 18 * s, width: 48 * s, height: 60 * s), cornerRadius: 24 * s), with: .color(mat.acc.opacity(0.9)))
                ctx.fill(rect(49, 18, 2.4, 60), with: .color(mat.bg)); ctx.fill(rect(26, 47, 48, 2.4), with: .color(mat.bg))
                ctx.fill(circle(60, 34, 4), with: .color(mat.bg)); ctx.fill(rect(18, 78, 64, 4), with: .color(mat.ink))
            case 4: // road
                ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: oy + 50 * s)), with: .color(mat.acc.opacity(0.35)))
                ctx.fill(poly([(38, 100), (49, 50), (51, 50), (62, 100)]), with: .color(mat.ink.opacity(0.85)))
            case 5: // lantern
                ctx.fill(circle(50, 50, 30), with: .color(mat.acc.opacity(0.16)))
                ctx.fill(poly([(40, 30), (60, 30), (57, 60), (43, 60)]), with: .color(mat.acc))
                ctx.fill(rect(38, 29, 24, 2), with: .color(mat.ink)); ctx.fill(rect(40, 59, 20, 2), with: .color(mat.ink))
                ctx.fill(rect(49.2, 18, 1.6, 11), with: .color(mat.ink)); ctx.fill(rect(14, 82, 72, 1.2), with: .color(mat.ink.opacity(0.6)))
            case 6: // orchard
                for (x, y) in [(26.0, 52.0), (50, 44), (74, 52)] {
                    ctx.fill(circle(x, y, 13), with: .color(mat.ink.opacity(0.85)))
                    ctx.fill(rect(x - 1.2, y + 12, 2.4, 14), with: .color(mat.ink))
                    ctx.fill(circle(x + 4, y - 2, 2.4), with: .color(mat.acc))
                }
                ctx.fill(rect(6, 80, 88, 1.4), with: .color(mat.ink))
            default: // stars
                for (i, (x, y)) in [(18.0, 22.0), (40, 14), (70, 20), (84, 36), (28, 40), (60, 34)].enumerated() {
                    ctx.fill(circle(x, y, i % 2 == 1 ? 1 : 1.6), with: .color(mat.ink))
                }
                ctx.fill(poly([(0, 78), (22, 60), (38, 70), (62, 50), (84, 66), (100, 58), (100, 100), (0, 100)]), with: .color(mat.acc))
            }
        }
    }
}

/// The one shape on a record sleeve.
struct CoverShape: View {
    let kind: Int
    let acc: Color
    let ink: Color
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 100
            let ox = (size.width - 100 * s) / 2, oy = (size.height - 100 * s) / 2
            func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: ox + (x - r) * s, y: oy + (y - r) * s, width: 2 * r * s, height: 2 * r * s)) }
            switch kind {
            case 0: ctx.fill(circle(50, 52, 24), with: .color(acc))
            case 1:
                var a = Path(); a.addArc(center: CGPoint(x: ox + 50 * s, y: oy + 80 * s), radius: 34 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                ctx.stroke(a, with: .color(acc), lineWidth: 7 * s)
                var b = Path(); b.addArc(center: CGPoint(x: ox + 50 * s, y: oy + 80 * s), radius: 20 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                ctx.stroke(b, with: .color(acc.opacity(0.7)), lineWidth: 3 * s)
            case 2:
                ctx.fill(Path(CGRect(x: 0, y: oy + 38 * s, width: size.width, height: 22 * s)), with: .color(acc))
                ctx.stroke(circle(72, 49, 6), with: .color(ink), lineWidth: 1.6 * s)
            case 3:
                for r in [30.0, 20.0] { ctx.stroke(circle(50, 52, r), with: .color(acc), lineWidth: 2 * s) }
                ctx.fill(circle(50, 52, 10), with: .color(acc))
            case 4:
                for r in 0..<3 { for q in 0..<3 { ctx.fill(circle(30 + CGFloat(q) * 20, 32 + CGFloat(r) * 20, (r + q) % 2 == 1 ? 4 : 7), with: .color(acc)) } }
            default:
                var h = Path(); h.addArc(center: CGPoint(x: ox + 50 * s, y: oy + 70 * s), radius: 30 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false); h.closeSubpath()
                ctx.fill(h, with: .color(acc))
                ctx.fill(Path(CGRect(x: ox + 12 * s, y: oy + 75 * s, width: 76 * s, height: 2.4 * s)), with: .color(acc))
            }
        }
    }
}

// MARK: - Shelf, posters, boxes, records, cards, stamps

/// A spine on the shelf: cloth, varied type, heights and widths. The one being read sits up a little.
struct BookSpine: View {
    let item: CollectionItem
    var body: some View {
        let m = CoverMat(item.title)
        let h = coverHash(item.title + item.id.uuidString.prefix(0))
        let v = h % 4
        let need = CGFloat(item.title.count) * (v == 0 ? 7.4 : 6.6) + (v >= 2 ? 44 : 34)
        let height = min(184, max(120, max(138 + CGFloat(h % 5) * 8, need)))
        let width = min(44, max(22, CGFloat(180 + (h % 9) * 45) * 0.06 + 8))
        let small = need > 184
        VStack(spacing: 0) {
            if v == 1 { Rectangle().fill(m.acc).frame(height: 5).padding(.vertical, 4) }
            if v == 2 || v == 3 {
                spineTitle(m, v: v, small: small)
                    .padding(.vertical, 6).frame(maxWidth: .infinity, maxHeight: v == 3 ? height * 0.68 : .infinity)
                    .background(v == 2 ? AnyShapeStyle(Color(miraHex: "#F3EBDA")) : AnyShapeStyle(LinearGradient(colors: [Color(miraHex: "#DDBE74"), Color(miraHex: "#B8934C")], startPoint: .top, endPoint: .bottom)), in: RoundedRectangle(cornerRadius: 2))
                    .padding(.horizontal, 3).padding(.top, v == 2 ? 16 : 12)
                if v == 3 { Spacer(minLength: 0) }
            } else {
                spineTitle(m, v: v, small: small).frame(maxHeight: .infinity)
            }
            if v == 1 { Rectangle().fill(m.acc).frame(height: 5).padding(.vertical, 4) }
            if v == 0 || v == 2 { Circle().fill(m.acc).frame(width: 6, height: 6).padding(.top, 6) }
        }
        .padding(.vertical, 8)
        .frame(width: width, height: height)
        .background(m.bg)
        .overlay {
            LinearGradient(stops: [.init(color: .black.opacity(0.24), location: 0), .init(color: .white.opacity(0.08), location: 0.16),
                                   .init(color: .clear, location: 0.42), .init(color: .black.opacity(0.06), location: 0.78), .init(color: .black.opacity(0.26), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 3))
        .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.12), radius: 0, y: 2)
        .overlay(alignment: .top) {
            if item.isStarted {
                Rectangle().fill(MiraTheme.accent).frame(width: 5, height: 22).offset(y: height - 4)
            }
        }
        .offset(y: item.isStarted ? -8 : 0)
        .opacity(item.isSetAside ? 0.7 : 1)
        .accessibilityElement().accessibilityLabel(item.title)
    }

    private func spineTitle(_ m: CoverMat, v: Int, small: Bool) -> some View {
        let font: Font = v == 1 ? MiraTheme.Fonts.serifItalic(small ? 10.5 : 12.5) : v == 3 ? MiraTheme.Fonts.serifItalic(11) : MiraTheme.Fonts.serif(small ? 10.5 : 12)
        return Text(item.title)
            .font(font).foregroundStyle(v >= 2 ? Color(miraHex: "#2B2420") : m.ink)
            .lineLimit(1).fixedSize()
            .rotationEffect(.degrees(-90))
            .frame(width: 14)
    }
}

/// A taped-up poster, tilted a little.
struct PosterArt: View {
    let item: CollectionItem
    var width: CGFloat = 92
    var body: some View {
        CoverFront(title: item.title, creator: item.creator, style: .poster, tagline: item.note.isEmpty ? nil : item.note)
            .frame(width: width, height: width * 1.45)
            .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.35), radius: 10, y: 10)
            .overlay(alignment: .top) {
                Rectangle().fill(Color(red: 0.98, green: 0.94, blue: 0.82).opacity(0.78)).frame(width: 38, height: 14).rotationEffect(.degrees(-3)).offset(y: -7)
            }
            .rotationEffect(.degrees(Double(coverHash(item.title) % 5) - 2))
            .saturation(item.isWaiting ? 0.8 : 1)
    }
}

/// A game in its box, turned a little so the side shows.
struct BoxArt: View {
    let item: CollectionItem
    var width: CGFloat = 86
    var body: some View {
        let m = CoverMat(item.title)
        HStack(spacing: 0) {
            Rectangle().fill(m.bg).brightness(-0.25).frame(width: 8)
            CoverFront(title: item.title, creator: item.creator, style: .box).frame(width: width, height: width * 1.36)
        }
        .frame(height: width * 1.36)
        .rotation3DEffect(.degrees(-18), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.4), radius: 9, x: 4, y: 10)
    }
}

/// A record half out of its sleeve; the one playing turns.
struct RecordArt: View {
    let item: CollectionItem
    var size: CGFloat = 98
    @State private var spin = false
    var body: some View {
        let m = CoverMat(item.title)
        let playing = item.isStarted
        ZStack(alignment: .topLeading) {
            ZStack {
                Circle().fill(RadialGradient(stops: [.init(color: Color(miraHex: "#2A2623"), location: 0), .init(color: Color(miraHex: "#1E1B19"), location: 1)], center: .center, startRadius: 0, endRadius: size / 2))
                ForEach(1..<6) { i in Circle().stroke(Color.white.opacity(0.04), lineWidth: 1).padding(CGFloat(i) * size * 0.06) }
                Circle().fill(m.acc).frame(width: size * 0.36).overlay(Circle().stroke(Color(miraHex: "#1E1B19"), lineWidth: 2))
                Circle().fill(MiraTheme.paper).frame(width: 5)
            }
            .frame(width: size * 0.94, height: size * 0.94)
            .rotationEffect(.degrees(spin ? 360 : 0))
            .offset(x: size * 0.2 + (playing ? 10 : 0), y: 3)
            .shadow(color: .black.opacity(0.5), radius: 7, y: 8)
            CoverFront(title: item.title, creator: item.creator, style: .record)
                .frame(width: size, height: size)
                .shadow(color: Color(red: 0.16, green: 0.1, blue: 0.04).opacity(0.6), radius: 9, y: 12)
        }
        .frame(width: size * 1.2 + 10, height: size + 6, alignment: .topLeading)
        .onAppear {
            guard playing else { return }
            withAnimation(.linear(duration: 6).repeatForever(autoreverses: false)) { spin = true }
        }
    }
}

/// A recipe card: a coloured top with a line drawing, the name in her hand on pink-ruled card.
struct RecipeCardArt: View {
    let item: CollectionItem
    var width: CGFloat = 150
    var body: some View {
        let m = CoverMat(item.title)
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                m.bg
                LineDrawing(kind: coverHash(item.title) % 2 == 1 ? .bowl : .pan, width: 2.6).foregroundStyle(m.ink).frame(width: 44, height: 44)
            }
            .frame(height: 54)
            Rectangle().fill(Color(miraHex: "#E9B9B4")).frame(height: 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(MiraTheme.Fonts.hand(20)).foregroundStyle(Color(miraHex: "#2E3A5A")).lineLimit(2).lineSpacing(-4)
                if let c = item.creator { Text(c).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.sub) }
                Spacer(minLength: 0)
            }
            .padding(EdgeInsets(top: 8, leading: 12, bottom: 10, trailing: 12))
            .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
            .background {
                Canvas { ctx, size in
                    var y: CGFloat = 17
                    while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(Color(miraHex: "#F0DADA"))); y += 18 }
                }
            }
        }
        .frame(width: width)
        .background(Color(miraHex: "#FFFDF8"))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.45), radius: 9, y: 10)
        .rotationEffect(.degrees(Double(coverHash(item.title) % 4) - 1.5))
    }
}

/// A postage stamp for a place, franked "BEEN" once you've been.
struct StampArt: View {
    let item: CollectionItem
    var width: CGFloat = 96
    var body: some View {
        let h = coverHash(item.title)
        let paper = ["#F4ECDC", "#EFE4CF", "#F2E8E0", "#EAE6D8"][coverHash(item.id.uuidString) % 4]
        let parts = (item.creator ?? "").components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
        let city = parts.count > 1 ? parts[1] : parts.first ?? item.title
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(20 + (h % 6) * 5)").font(MiraTheme.Fonts.serif(12)).foregroundStyle(Color(miraHex: "#2B2622").opacity(0.7))
                LineDrawing(kind: [.arches, .hall, .leaf][h % 3], width: 2.2).foregroundStyle(Color(miraHex: "#2B2622").opacity(0.75))
                    .frame(width: width * 0.62, height: width * 0.5).frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                Text(city.uppercased()).font(MiraTheme.Fonts.inter(8.5).weight(.bold)).tracking(1.2).foregroundStyle(Color(miraHex: "#2B2622")).frame(maxWidth: .infinity)
                Text(item.title).font(MiraTheme.Fonts.serifItalic(9.5)).foregroundStyle(Color(miraHex: "#2B2622").opacity(0.8)).lineLimit(1).frame(maxWidth: .infinity)
            }
            .padding(8)
            .frame(width: width, height: width * 1.23)
            .background(Color(miraHex: paper))
            if item.isDone {
                VStack(spacing: 0) {
                    Text("BEEN")
                    if let f = item.finishedAt { Text(f.formatted(.dateTime.month(.abbreviated).day()).uppercased()) }
                }
                .font(MiraTheme.Fonts.inter(9).weight(.bold)).tracking(1.1).foregroundStyle(Color(red: 0.7, green: 0.25, blue: 0.2).opacity(0.7))
                .frame(width: 60, height: 60)
                .overlay(Circle().stroke(Color(red: 0.7, green: 0.25, blue: 0.2).opacity(0.55), lineWidth: 2))
                .rotationEffect(.degrees(-18))
                .offset(x: 10, y: 6)
            }
        }
        .padding(7)
        .background(Color(miraHex: "#FFFDF8"))
        .overlay {
            Rectangle().strokeBorder(MiraTheme.card, style: StrokeStyle(lineWidth: 5, dash: [0.1, 7], dashPhase: 0)).padding(-3)
        }
        .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.25), radius: 6, y: 8)
        .rotationEffect(.degrees(Double(h % 5) - 2))
    }
}

/// Small line drawings in ink, for stamps and recipe cards.
struct LineDrawing: View {
    enum Kind { case arches, hall, leaf, bowl, pan }
    let kind: Kind
    var width: CGFloat = 2.2
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 100
            let ox = (size.width - 100 * s) / 2, oy = (size.height - 100 * s) / 2
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
            var path = Path()
            func line(_ pts: [(CGFloat, CGFloat)]) { path.move(to: p(pts[0].0, pts[0].1)); for q in pts.dropFirst() { path.addLine(to: p(q.0, q.1)) } }
            func arch(_ x: CGFloat) { path.move(to: p(x, 70)); path.addLine(to: p(x, 44)); path.addArc(center: p(x + 10, 44), radius: 10 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false); path.addLine(to: p(x + 20, 70)) }
            switch kind {
            case .arches:
                arch(14); arch(40); arch(66); line([(8, 70), (92, 70)]); line([(8, 36), (92, 36)])
            case .hall:
                line([(14, 72), (14, 40), (50, 22), (86, 40), (86, 72)]); line([(14, 72), (86, 72)])
                for x in [26.0, 40, 60, 74] { line([(x, 72), (x, 46)]) }
                line([(44, 72), (44, 60), (56, 60), (56, 72)])
            case .leaf:
                line([(50, 78), (50, 40)])
                path.move(to: p(50, 58)); path.addQuadCurve(to: p(28, 36), control: p(28, 58)); path.addQuadCurve(to: p(50, 58), control: p(50, 36))
                path.move(to: p(50, 50)); path.addQuadCurve(to: p(70, 30), control: p(70, 50)); path.addQuadCurve(to: p(50, 50), control: p(50, 30))
                line([(30, 78), (70, 78)])
            case .bowl:
                path.move(to: p(20, 50)); path.addLine(to: p(80, 50)); path.addQuadCurve(to: p(20, 50), control: p(50, 92))
                line([(42, 74), (58, 74)])
                path.move(to: p(38, 40)); path.addQuadCurve(to: p(44, 28), control: p(38, 32))
                path.move(to: p(50, 40)); path.addQuadCurve(to: p(56, 28), control: p(50, 32))
            case .pan:
                path.addRoundedRect(in: CGRect(x: ox + 18 * s, y: oy + 54 * s, width: 50 * s, height: 14 * s), cornerSize: CGSize(width: 4 * s, height: 4 * s))
                line([(68, 58), (84, 58)])
                path.move(to: p(34, 46)); path.addQuadCurve(to: p(44, 46), control: p(39, 40)); path.addQuadCurve(to: p(54, 46), control: p(49, 52))
            }
            ctx.stroke(path, with: .foreground, style: StrokeStyle(lineWidth: width * s, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - A collection's stage

/// A collection drawn as itself: books on a shelf, posters on a wall, records, recipe cards, stamps.
struct CollectionStage: View {
    let collection: LibraryCollection
    let items: [CollectionItem]
    var max = 9
    var open: (CollectionItem) -> Void = { _ in }

    static func ordered(_ items: [CollectionItem]) -> [CollectionItem] {
        func rank(_ i: CollectionItem) -> Int { i.isStarted ? 0 : i.isDone ? 1 : i.isSetAside ? 3 : 2 }
        return items.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }

    var body: some View {
        let shown = Array(Self.ordered(items).prefix(max))
        if collection.source == .photoList || shown.contains(where: { $0.photo != nil }) {
            // A photo list: each one her own photo, its name underneath.
            ScaledToFit {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(shown.prefix(4)) { it in
                        Button { open(it) } label: { PhotoTile(item: it, width: 108) }.buttonStyle(PressScale())
                    }
                }
                .padding(.vertical, 14).padding(.horizontal, 8)
            }
            .frame(maxWidth: .infinity, minHeight: 200)
        } else {
            stage(shown)
        }
    }

    @ViewBuilder
    private func stage(_ shown: [CollectionItem]) -> some View {
        switch collection.style {
        case .shelf:
            let face = shown.first { $0.isStarted }
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 2) {
                    if let face {
                        Button { open(face) } label: {
                            CoverFront(title: face.title, creator: face.creator, style: .shelf)
                                .frame(width: 92, height: 138)
                                .rotationEffect(.degrees(-4), anchor: .bottomTrailing)
                                .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.4), radius: 8, x: 2, y: 6)
                        }
                        .buttonStyle(PressScale()).padding(.trailing, 6)
                    }
                    ForEach(shown.filter { $0.id != face?.id }) { it in
                        Button { open(it) } label: { BookSpine(item: it) }.buttonStyle(PressScale())
                    }
                    RoundedRectangle(cornerRadius: 2).fill(Color(miraHex: "#3A322C")).frame(width: 10, height: 44)
                }
                .frame(maxWidth: .infinity, minHeight: 192, alignment: .bottom)
                .padding(.horizontal, 16)
                Rectangle().fill(LinearGradient(colors: [Color(miraHex: "#E4D5B8"), Color(miraHex: "#D3BF99")], startPoint: .top, endPoint: .bottom))
                    .frame(height: 10).padding(.horizontal, -20)
                    .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.45), radius: 7, y: 8)
            }
        default:
            ScaledToFit {
            HStack(alignment: .center, spacing: collection.style == .card ? -18 : 18) {
                ForEach(shown) { it in
                    Button { open(it) } label: {
                        switch collection.style {
                        case .poster: PosterArt(item: it)
                        case .box: BoxArt(item: it)
                        case .record: RecordArt(item: it)
                        case .card: RecipeCardArt(item: it)
                        default: StampArt(item: it)
                        }
                    }
                    .buttonStyle(PressScale())
                }
            }
            .padding(.vertical, 18)
            .padding(.horizontal, 8)
            }
            .frame(maxWidth: .infinity, minHeight: 200)
        }
    }
}

/// "● Reading The Salt Orchard", or what's next when nothing is under way.
struct CollectionNowLine: View {
    let collection: LibraryCollection
    let items: [CollectionItem]

    /// "12 books", and "1 book", not "1 books" (sweep 12). A name with no plain singular
    /// ("Series", "Watchlist") counts items instead.
    static func countLabel(_ n: Int, _ title: String) -> String {
        let t = title.lowercased()
        guard n == 1 else { return "\(n) \(t)" }
        if t.hasSuffix("s") && !t.hasSuffix("ss") && !t.hasSuffix("ies") && !t.hasSuffix("series") && !t.contains(" ") {
            return "1 \(t.dropLast())"
        }
        return "1 item"
    }
    @State private var breathe = false
    var body: some View {
        if let cur = items.first(where: \.isStarted) {
            line(on: true, collection.startTag ?? "Now", cur.title)
        } else if let next = items.first(where: \.isWaiting) {
            line(on: false, "Next", next.title)
        } else {
            Text(Self.countLabel(items.count, collection.title)).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
        }
    }
    private func line(on: Bool, _ label: String, _ title: String) -> some View {
        HStack(spacing: 7) {
            Circle().fill(on ? MiraTheme.accent : MiraTheme.line).frame(width: 7, height: 7)
                .scaleEffect(on && breathe ? 1.25 : 1)
                .onAppear { if on { withAnimation(.easeInOut(duration: 1.2).repeatForever()) { breathe = true } } }
            Text(label).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            Text(title).font(MiraTheme.Fonts.serifItalic(14)).foregroundStyle(MiraTheme.ink).lineLimit(1)
        }
    }
}

/// Shows its content at its natural size, scaled down to fit the width it is given.
struct ScaledToFit<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var natural: CGSize = .zero
    @State private var avail: CGFloat = 0
    var body: some View {
        let scale = natural.width > 0 && avail > 0 ? min(1, avail / natural.width) : 1
        Color.clear
            .frame(height: natural.height * scale)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { avail = $0 }
            .overlay {
                content
                    .fixedSize()
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { natural = $0 }
                    .scaleEffect(scale)
            }
    }
}


/// A photo-list item: her photo, a little tilted like a print, with its name underneath.
struct PhotoTile: View {
    let item: CollectionItem
    var width: CGFloat = 120
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Rectangle().fill(MiraTheme.paper2)
                if let img = PhotoData.image(item.photo) { img.resizable().scaledToFill() }
                else if item.coverRef != nil { CoverView(item: item, width: width) }
                else { LineIcon(.camera, size: 20).foregroundStyle(MiraTheme.faint) }
            }
            .frame(width: width, height: width)
            .clipped()
            .padding(6)
            .padding(.bottom, 4)
            .background(Color.white)
            .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.18), radius: 6, y: 4)
            Text(item.title).font(MiraTheme.Fonts.hand(19)).foregroundStyle(MiraTheme.ink)
                .lineLimit(2).multilineTextAlignment(.center).frame(width: width + 12)
        }
    }
}

extension CollectionItem {
    /// Tagged with something that means she set it aside: Stopped, Did not finish, Gave away.
    var isSetAside: Bool {
        tags.contains { ["stopped", "did not finish", "gave away", "dropped"].contains($0.lowercased()) }
    }
    /// Not started and not finished, in a collection that has a start tag.
    var isWaiting: Bool { collection?.startTag != nil && !isStarted && !isDone && !isSetAside }
}
