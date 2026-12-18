import SwiftUI

/// A drawn cover for a book, show, film or place (prototype `U.cover`): a three-stop gradient,
/// a darker spine, an optional moon or sun, and the title in italic serif. A cover image, when
/// the item has one, sits on top.
public struct CoverArt: View {
    let title: String
    let width: CGFloat
    let height: CGFloat
    let showsTitle: Bool
    let imageURL: URL?

    public init(title: String, width: CGFloat, height: CGFloat, showsTitle: Bool = true, imageURL: URL? = nil) {
        self.title = title
        self.width = width
        self.height = height
        self.showsTitle = showsTitle
        self.imageURL = imageURL
    }

    struct Style { let angle: Double; let a: String; let b: String; let mid: Double; let c: String; let motif: Motif? }
    enum Motif { case moon, sun }

    static let known: [String: Style] = [
        "the salt orchard": Style(angle: 155, a: "#2F7A66", b: "#5DB88A", mid: 0.55, c: "#F2C6A0", motif: nil),
        "a glass of rivers": Style(angle: 160, a: "#1F3A5F", b: "#4F7FB0", mid: 0.6, c: "#C9E1F2", motif: nil),
        "ember year": Style(angle: 165, a: "#7A2E1F", b: "#D2643C", mid: 0.55, c: "#F7C98B", motif: nil),
        "quiet hours": Style(angle: 160, a: "#4A3F6B", b: "#9B87C9", mid: 0.6, c: "#EADFF7", motif: nil),
        "harbor lights": Style(angle: 170, a: "#2B2140", b: "#6E3E6E", mid: 0.55, c: "#E8836F", motif: .moon),
        "north field": Style(angle: 170, a: "#21352B", b: "#4E7A5A", mid: 0.55, c: "#D8C98A", motif: nil),
        "paper moons": Style(angle: 170, a: "#1D1B33", b: "#3D3A6B", mid: 0.6, c: "#B8A6E0", motif: .moon),
        "low tide": Style(angle: 170, a: "#0F3D4A", b: "#2E8A95", mid: 0.6, c: "#F1D7A6", motif: nil),
        "lanternfall": Style(angle: 160, a: "#3A2410", b: "#B8742E", mid: 0.6, c: "#FFE1A8", motif: .sun),
    ]
    static let palette: [Style] = Array(known.values).sorted { $0.a < $1.a } + [
        Style(angle: 160, a: "#9A2E12", b: "#E2683A", mid: 0.6, c: "#FFD08A", motif: nil),
        Style(angle: 160, a: "#7A5A12", b: "#D9A33A", mid: 0.6, c: "#FFF0B8", motif: nil),
        Style(angle: 160, a: "#5A4632", b: "#A88F6A", mid: 0.6, c: "#F1E4CB", motif: nil),
        Style(angle: 160, a: "#2F5A3A", b: "#6FA07A", mid: 0.6, c: "#E1F0D8", motif: nil),
        Style(angle: 160, a: "#3A3352", b: "#7A70A8", mid: 0.6, c: "#E4DFF5", motif: nil),
    ]

    static func style(for title: String) -> Style {
        if let s = known[title.lowercased()] { return s }
        let h = title.unicodeScalars.reduce(UInt32(5381)) { ($0 &* 33) &+ $1.value }
        return palette[Int(h % UInt32(palette.count))]
    }

    public var body: some View {
        let s = Self.style(for: title)
        let rad = s.angle * .pi / 180
        // CSS angles run clockwise from "to top".
        let dx = sin(rad) / 2, dy = -cos(rad) / 2
        ZStack(alignment: .bottomLeading) {
            LinearGradient(stops: [.init(color: Color(miraHex: s.a), location: 0), .init(color: Color(miraHex: s.b), location: s.mid),
                                   .init(color: Color(miraHex: s.c), location: 1)],
                           startPoint: UnitPoint(x: 0.5 - dx, y: 0.5 - dy), endPoint: UnitPoint(x: 0.5 + dx, y: 0.5 + dy))
            if s.motif == .moon {
                Circle().fill(Color(miraHex: "#FFE3B8")).frame(width: width * 0.12, height: width * 0.12)
                    .shadow(color: Color(miraHex: "#FFD39A"), radius: 7)
                    .position(x: width * 0.64, y: height * 0.16 + width * 0.06)
            } else if s.motif == .sun {
                Circle().fill(RadialGradient(colors: [Color(miraHex: "#FFE8B0"), Color(miraHex: "#FFE8B0").opacity(0)], center: .center, startRadius: 0, endRadius: width * 0.15))
                    .frame(width: width * 0.3, height: width * 0.3)
                    .position(x: width * 0.45, y: height * 0.18 + width * 0.15)
            }
            if let imageURL {
                AsyncImage(url: imageURL) { $0.resizable().scaledToFill() } placeholder: { Color.clear }
                    .frame(width: width, height: height).clipped()
            }
            Rectangle().fill(.black.opacity(0.18)).frame(width: max(2.5, width * 0.045))
                .frame(maxHeight: .infinity)
            if showsTitle && imageURL == nil {
                Text(title).font(.custom("Fraunces", size: max(8.5, (width * 0.15).rounded())).italic())
                    .foregroundStyle(.white).lineSpacing(-2)
                    .shadow(color: .black.opacity(0.2), radius: 1, y: 1)
                    .padding(EdgeInsets(top: 6, leading: max(6, width * 0.1), bottom: 7, trailing: 6))
            }
        }
        .frame(width: width, height: height)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: width * 0.036, bottomLeadingRadius: width * 0.036,
                                          bottomTrailingRadius: width * 0.08, topTrailingRadius: width * 0.08))
        .shadow(color: Color(red: 40 / 255, green: 25 / 255, blue: 10 / 255).opacity(0.6), radius: 10, y: 8)
        .accessibilityLabel(title)
    }
}
