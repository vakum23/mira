import AppKit
import SwiftUI
import Testing
@testable import MiraDesign

/// The grid every component is checked on, and a host that lays a view out at a width and reads
/// back the frames of its marked parts.
///
/// Text size: SwiftUI on macOS draws `Font.custom(_:size:relativeTo:)` at its base size whatever
/// `\.dynamicTypeSize` says (measured: "Schedule hello" is 117 points wide at xSmall and at AX5),
/// so a size step is modelled by width instead: at a step that makes text `k` times larger, the
/// component is laid out at `chrome + (w - chrome) / k`, where `chrome` is the room it takes that
/// does not grow with text (paddings, icons, the tick box). Its words then get the same share of
/// the row they get on a phone at that size. The environment's size is still set, so the
/// components' own `isAccessibilitySize` branches run.
enum Grid {
    static let widths: [CGFloat] = [320, 375, 430, 768, 1024]
    static let sizes: [DynamicTypeSize] = [.xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge,
                                           .accessibility1, .accessibility2, .accessibility3, .accessibility4, .accessibility5]
    static let schemes: [ColorScheme] = [.light, .dark]
    /// Body text at each size, from Apple's table (index 3, Large, is the default).
    static let body: [CGFloat] = [14, 15, 16, 17, 19, 21, 23, 28, 33, 40, 47, 53]

    static func scale(_ size: DynamicTypeSize) -> CGFloat { body[sizes.firstIndex(of: size)!] / 17 }
    static func room(_ w: CGFloat, _ size: DynamicTypeSize, chrome: CGFloat) -> CGFloat {
        (chrome + (w - chrome) / scale(size)).rounded(.down)
    }
    static func name(_ s: DynamicTypeSize) -> String { "\(s)" }

    /// Made-up content that has broken rows before.
    static let titles = [
        "Reorganise the supercalifragilisticexpialidocious pantry shelves before the weekend",
        "🧺 Laundry, ironing and the very long list of everything for the trip",
        "12,345",
        "",
    ]
    static let longWord = "Supercalifragilisticexpialidocious"
}

/// Frames of marked parts, in the host's coordinates.
final class Probes: @unchecked Sendable {
    /// Every frame a part was laid out at. A part can be laid out twice: `Fits` measures its
    /// wide layout as a hidden copy, so the copy's frame shows up beside the shown one.
    var frames: [String: [CGRect]] = [:]
}

extension View {
    /// Marks a part so the host can read its frame.
    func probe(_ name: String, _ probes: Probes) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .named("host")) } action: { probes.frames[name, default: []].append($0) }
    }
}

struct Laid {
    let room: CGFloat
    let size: CGSize
    let frames: [String: [CGRect]]
    /// Every button's frame, read from the focus rings AppKit keeps for them.
    var buttons: [CGRect] = []
    /// Every hit area's reach (see `HitArea`).
    var reaches: [HitReach] = []
    /// The part's frame. Of a hidden copy and the shown part, the one that ends first: the shown
    /// one, whenever the wide copy didn't fit. (A part's frame is only reported when it changes,
    /// so the frames of every pass are kept and the settled shown one is the one nearest in.)
    subscript(_ name: String) -> CGRect {
        guard let all = frames[name], !all.isEmpty else { return .null }
        return all.min { $0.maxX < $1.maxX }!
    }
}

@MainActor
enum Host {
    /// Lays `view` out `room` points wide (its height as it needs), lets its own measuring settle,
    /// and returns the frames of its marked parts. The whole component is marked "whole".
    static func lay<V: View>(_ view: V, room: CGFloat, size: DynamicTypeSize, scheme: ColorScheme,
                             probes: Probes = Probes(), touch: Bool = true) -> Laid {
        MiraFonts.register()
        let reaches = Reaches()
        let root = view.probe("whole", probes)
            .environment(\.hitAreaReport, { reaches.all.append($0) })
            .frame(width: room, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .coordinateSpace(.named("host"))
            .environment(\.dynamicTypeSize, size)
            .environment(\.colorScheme, scheme)
            .environment(\.horizontalSizeClass, room < 744 ? .compact : .regular)
            // The grid's widths are phones and iPads: measure the touch sizes (build 14, 4.1–4.3),
            // not the Mac's pointer sizes these tests happen to run on.
            .environment(\.touchSizes, touch)
        let host = NSHostingView(rootView: root)
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: room, height: 2000),
                              styleMask: .borderless, backing: .buffered, defer: true)
        window.contentView = host
        var fit = CGSize.zero
        for _ in 0..<4 {
            fit = host.fittingSize
            host.frame = CGRect(x: 0, y: 0, width: room, height: max(fit.height, 1))
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.001))
        }
        let buttons = focusRings(in: host)
        window.contentView = nil
        // A hit area reports each time it moves; the last report of each is where it settled. A
        // view placed twice (`Fits`' shown and hidden copies) reports under two ids.
        var seen: Set<UUID> = [], last: [HitReach] = []
        for r in reaches.all.reversed() where seen.insert(r.id).inserted { last.append(r) }
        return Laid(room: room, size: fit, frames: probes.frames, buttons: buttons, reaches: last)
    }

    /// AppKit keeps a focus ring view the size of each button: its frame is the button's.
    static func focusRings(in host: NSView) -> [CGRect] {
        var out: [CGRect] = []
        func walk(_ v: NSView) {
            for s in v.subviews {
                if String(describing: type(of: s)).contains("FocusRing") { out.append(s.convert(s.bounds, to: host)) }
                walk(s)
            }
        }
        walk(host)
        return out
    }

    /// Runs `check` for every width, text size and colour scheme.
    static func grid(chrome: CGFloat, _ check: (_ w: CGFloat, _ size: DynamicTypeSize, _ scheme: ColorScheme, _ room: CGFloat) -> Void) {
        for w in Grid.widths {
            for s in Grid.sizes {
                for scheme in Grid.schemes { check(w, s, scheme, Grid.room(w, s, chrome: chrome)) }
            }
        }
    }
}

final class Reaches: @unchecked Sendable { var all: [HitReach] = [] }

/// Collects what broke, and reports it, wrapped as a known issue when it's on the known list.
struct Findings {
    let component: String
    var broken: [String: [String]] = [:] // key → details
    var cases = 0

    mutating func check(_ ok: Bool, _ what: String, w: CGFloat, size: DynamicTypeSize, _ detail: @autoclosure () -> String) {
        cases += 1
        guard !ok else { return }
        broken["\(what) @\(Int(w)) \(Grid.name(size))", default: []].append(detail())
    }

    /// Fails for every break not on `known`; a known one is reported as a known issue, and fails
    /// when it stops happening, so the list is kept honest.
    func report(known: [String: String] = [:], sourceLocation: SourceLocation = #_sourceLocation) {
        for (key, details) in broken.sorted(by: { $0.key < $1.key }) {
            let line = "\(component): \(key): \(details.first ?? "")"
            print("BROKEN", line)
            if let why = known.first(where: { key.hasPrefix($0.key) })?.value {
                withKnownIssue("\(component) \(key): \(why)") { Issue.record(Comment(rawValue: line), sourceLocation: sourceLocation) }
            } else {
                Issue.record(Comment(rawValue: line), sourceLocation: sourceLocation)
            }
        }
        for (prefix, why) in known.sorted(by: { $0.key < $1.key }) where !broken.keys.contains(where: { $0.hasPrefix(prefix) }) {
            Issue.record("\(component): “\(prefix)” (\(why)) no longer happens: take it off the known list",
                         sourceLocation: sourceLocation)
        }
        print("CASES", component, cases, broken.count)
    }
}

extension CGRect {
    /// Visible, whole, and inside `room`.
    func shown(in room: CGFloat) -> Bool {
        !isNull && width > 0.5 && height > 0.5 && minX >= -0.5 && maxX <= room + 0.5
    }
}

/// A line of text at `size` points is about this tall.
func lineHeight(_ size: CGFloat) -> CGFloat { (size * 1.3).rounded(.up) }

/// Whether the title's longest word fits `room` at `size` points in `face`: only then can a
/// trailing part be blamed for breaking it.
func longestWordFits(_ title: String, _ face: TextMeasure.Face, size: CGFloat, room: CGFloat) -> Bool {
    TextMeasure.widestWord(title, face, size: size) <= room
}
