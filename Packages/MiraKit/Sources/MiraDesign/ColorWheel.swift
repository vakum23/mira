import SwiftUI

/// Mira's own colour picker (GoodNotes style): a hue and saturation wheel, a brightness slider,
/// a hex field and recent swatches. Hex is the single source of truth, so anything can be typed.
public struct ColorWheelPicker: View {
    @Binding var hex: UInt32
    @State private var field = ""
    @State private var brightness: Double = 1
    @FocusState private var typing: Bool
    var diameter: CGFloat

    public init(hex: Binding<UInt32>, diameter: CGFloat = 168) {
        self._hex = hex
        self.diameter = diameter
    }

    public var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center, spacing: 18) {
                wheel.frame(width: diameter, height: diameter)
                VStack(alignment: .leading, spacing: 12) {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(MiraPalette.color(hex))
                        .frame(height: 52)
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.black.opacity(0.08)))
                    Text("HEX").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.3).foregroundStyle(MiraTheme.faint)
                    HStack(spacing: 4) {
                        Text("#").foregroundStyle(MiraTheme.faint)
                        TextField("D18A26", text: $field)
                            .textFieldStyle(.plain)
                            .focused($typing)
                            #if os(iOS)
                            .textInputAutocapitalization(.characters)
                            #endif
                            .autocorrectionDisabled()
                            .onSubmit(readField)
                            .onChange(of: field) { _, v in if v.count == 6 { readField() } }
                            .accessibilityLabel("Hex colour")
                    }
                    .font(MiraTheme.Fonts.inter(15).monospacedDigit())
                    .foregroundStyle(MiraTheme.ink)
                    .padding(.horizontal, 12).frame(height: 38)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(typing ? MiraTheme.accent : MiraTheme.line))
                }
                .frame(minWidth: 150)
            }
            HStack(spacing: 10) {
                LineIcon(.moon, size: 13).foregroundStyle(MiraTheme.faint)
                GeometryReader { g in
                    let (h, s, _) = Self.hsb(hex)
                    ZStack(alignment: .leading) {
                        Capsule().fill(LinearGradient(colors: [.black, Color(hue: h, saturation: s, brightness: 1)], startPoint: .leading, endPoint: .trailing))
                        Circle().fill(MiraPalette.color(hex)).frame(width: 24, height: 24)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2.5)).shadow(radius: 2, y: 1)
                            .offset(x: CGFloat(brightness) * max(g.size.width - 24, 0))
                    }
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                        let x: Double = Double(v.location.x - 12) / Double(max(g.size.width - 24, 1))
                        brightness = max(0.05, min(1, x))
                        hex = Self.hex(h: h, s: s, b: brightness)
                    })
                }
                .frame(height: 24)
                .accessibilityElement()
                .accessibilityLabel("Brightness")
                .accessibilityValue("\(Int(brightness * 100)) percent")
                .accessibilityAdjustableAction { dir in
                    let (h, s, _) = Self.hsb(hex)
                    brightness = max(0.05, min(1, brightness + (dir == .increment ? 0.1 : -0.1)))
                    hex = Self.hex(h: h, s: s, b: brightness)
                }
                LineIcon(.sun, size: 13).foregroundStyle(MiraTheme.faint)
            }
        }
        .onAppear { sync() }
        .onChange(of: hex) { if !typing { sync() } }
        .sensoryFeedback(.selection, trigger: hex)
    }

    private var wheel: some View {
        GeometryReader { g in
            let r = min(g.size.width, g.size.height) / 2
            let (h, s, _) = Self.hsb(hex)
            ZStack {
                Circle().fill(AngularGradient(colors: Self.hues, center: .center))
                Circle().fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center, startRadius: 0, endRadius: r))
                Circle().fill(Color.black.opacity(1 - brightness))
                Circle()
                    .fill(MiraPalette.color(hex))
                    .frame(width: 26, height: 26)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                    .offset(Self.knob(h: h, s: s, radius: r - 6))
            }
            .contentShape(Circle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let dx = v.location.x - r, dy = v.location.y - r
                var hue: Double = -Double(atan2(dy, dx)) / (2 * Double.pi)
                if hue < 0 { hue += 1 }
                let dist: Double = Double(sqrt(dx * dx + dy * dy))
                let sat: Double = min(1, dist / Double(r - 6))
                hex = Self.hex(h: hue, s: sat, b: brightness)
            })
        }
        .accessibilityElement()
        .accessibilityLabel("Colour wheel")
        .accessibilityValue("#" + Self.string(hex))
    }

    public static let hues: [Color] = (0...12).map { (i: Int) -> Color in Color(hue: 1 - Double(i) / 12, saturation: 1, brightness: 1) }

    static func knob(h: Double, s: Double, radius: CGFloat) -> CGSize {
        let a: Double = -h * 2 * Double.pi
        return CGSize(width: CGFloat(cos(a) * s) * radius, height: CGFloat(sin(a) * s) * radius)
    }

    private func sync() {
        field = Self.string(hex)
        brightness = max(0.05, Self.hsb(hex).2)
    }

    private func readField() {
        let t = field.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).uppercased()
        guard t.count == 6, let v = UInt32(t, radix: 16) else { return }
        hex = v
        brightness = max(0.05, Self.hsb(v).2)
    }

    public static func string(_ hex: UInt32) -> String { String(format: "%06X", hex & 0xFFFFFF) }
    /// Reads "#2E3A5A" or "2E3A5A".
    public static func value(_ s: String) -> UInt32? {
        let t = s.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        guard t.count == 6 else { return nil }
        return UInt32(t, radix: 16)
    }

    static func hsb(_ hex: UInt32) -> (Double, Double, Double) {
        let r = Double((hex >> 16) & 0xFF) / 255, g = Double((hex >> 8) & 0xFF) / 255, b = Double(hex & 0xFF) / 255
        let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
        var h = 0.0
        if d > 0 {
            if mx == r { h = ((g - b) / d).truncatingRemainder(dividingBy: 6) }
            else if mx == g { h = (b - r) / d + 2 }
            else { h = (r - g) / d + 4 }
            h /= 6
            if h < 0 { h += 1 }
        }
        return (h, mx == 0 ? 0 : d / mx, mx)
    }

    static func hex(h: Double, s: Double, b: Double) -> UInt32 {
        let i = Int(h * 6) % 6, f = h * 6 - floor(h * 6)
        let p = b * (1 - s), q = b * (1 - f * s), t = b * (1 - (1 - f) * s)
        let r: Double, g: Double, bl: Double
        switch i {
        case 0: r = b; g = t; bl = p
        case 1: r = q; g = b; bl = p
        case 2: r = p; g = b; bl = t
        case 3: r = p; g = q; bl = b
        case 4: r = t; g = p; bl = b
        default: r = b; g = p; bl = q
        }
        func c(_ v: Double) -> UInt32 { UInt32((max(0, min(1, v)) * 255).rounded()) }
        return c(r) << 16 | c(g) << 8 | c(bl)
    }
}
