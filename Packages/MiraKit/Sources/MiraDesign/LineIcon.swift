import SwiftUI

/// The prototype's line icons (24 × 24, round stroke), drawn from its own path data.
/// `components.js` IC and `library.js` TG. Circles and rects are written as arcs here.
public enum MiraIcon: String, CaseIterable, Sendable {
    case search, inbox, plus, pencil, chev, chevL, chevR, close, check, mic, camera, sun, moon, fog, gear, book, loop
    case undo, redo, dots, pin, person
    case themes, spark, lock, calendar, notebook, bell, link, globe, data
    /// Trash, for its own row on Settings (build 13, 3.2).
    case trash
    /// Two sheets, for "Copy text" (build 13, 3.14: it had a tick).
    case copy
    /// A box with an arrow up out of it, for sharing and exporting (build 14, 5.46: Export as PDF had a T).
    case share
    /// Three lines with a mark before each: a list's picture, where a lone "T" read as an
    /// initial (build 14 review).
    case list
    // Notebook tools
    case fountain, ballpoint, brush, highlighter, eraser, lasso, text, marks, type, zoom

    struct Part { let d: String; var dash: [CGFloat] = []; var opacity: Double = 1 }

    var parts: [Part] {
        switch self {
        case .search: return [Part(d: "M4.5 11a6.5 6.5 0 1 0 13 0a6.5 6.5 0 1 0 -13 0"), Part(d: "M16 16l4.5 4.5")]
        case .inbox: return [Part(d: "M4 13l2.2-7.2A2 2 0 0 1 8.1 4.4h7.8a2 2 0 0 1 1.9 1.4L20 13v5a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2z"),
                             Part(d: "M4 13h4.5l1.2 2.4h4.6L15.5 13H20")]
        case .plus: return [Part(d: "M12 5v14M5 12h14")]
        case .zoom: return [Part(d: "M4.5 11a6.5 6.5 0 1 0 13 0a6.5 6.5 0 1 0 -13 0"), Part(d: "M16 16l4.5 4.5"), Part(d: "M11 8v6M8 11h6")]
        case .pencil: return [Part(d: "M4 20l1-4L16.5 4.5a2.1 2.1 0 0 1 3 3L8 19z"), Part(d: "M14.5 6.5l3 3")]
        case .chev: return [Part(d: "M6 9l6 6 6-6")]
        case .chevL: return [Part(d: "M15 6l-6 6 6 6")]
        case .chevR: return [Part(d: "M9 6l6 6-6 6")]
        case .close: return [Part(d: "M6 6l12 12M18 6L6 18")]
        case .check: return [Part(d: "M5 12.5l4.5 4.5L19 7.5")]
        case .mic: return [Part(d: "M9 6a3 3 0 0 1 6 0v5a3 3 0 0 1-6 0z"), Part(d: "M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21")]
        case .camera: return [Part(d: "M4 8h3l2-2.5h6L17 8h3v11H4z"), Part(d: "M8.5 13a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0-7 0")]
        case .sun: return [Part(d: "M8 12a4 4 0 1 0 8 0a4 4 0 1 0-8 0"),
                           Part(d: "M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4")]
        case .moon: return [Part(d: "M19 14.5A7.5 7.5 0 0 1 9.5 5a7.5 7.5 0 1 0 9.5 9.5z")]
        case .fog: return [Part(d: "M6.5 14a4 4 0 0 1 .3-8 5 5 0 0 1 9.6 1.4A3.2 3.2 0 0 1 17 14"), Part(d: "M4 17h16M7 20.5h10")]
        case .gear: return [Part(d: "M9 12a3 3 0 1 0 6 0a3 3 0 1 0-6 0"),
                            Part(d: "M19.4 15a1.6 1.6 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.6 1.6 0 0 0-2.7 1.1V21a2 2 0 1 1-4 0v-.1a1.6 1.6 0 0 0-2.7-1.1l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1A1.6 1.6 0 0 0 3.6 15H3a2 2 0 1 1 0-4h.1a1.6 1.6 0 0 0 1.1-2.7l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1A1.6 1.6 0 0 0 9 4.6V3a2 2 0 1 1 4 0v.1a1.6 1.6 0 0 0 2.7 1.1l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.6 1.6 0 0 0 1.1 2.7H21a2 2 0 1 1 0 4h-.1a1.6 1.6 0 0 0-1.5 1.3z")]
        case .book: return [Part(d: "M4 5.5A2.5 2.5 0 0 1 6.5 3H20v15H6.5A2.5 2.5 0 0 0 4 20.5z"), Part(d: "M4 20.5A2.5 2.5 0 0 0 6.5 23H20v-5")]
        case .pin: return [Part(d: "M9 4h6l-1 6 3 3H7l3-3z"), Part(d: "M12 13v8")]
        case .person: return [Part(d: "M8 8a4 4 0 1 0 8 0a4 4 0 1 0-8 0"), Part(d: "M4 21c1-4 4.5-6 8-6s7 2 8 6")]
        case .themes: return [Part(d: "M4 12a8 8 0 1 0 16 0a8 8 0 1 0-16 0"), Part(d: "M12 4v16"), Part(d: "M12 7h4.6M12 10h7.3M12 13.5h7.6M12 17h5.6", opacity: 0.9)]
        case .spark: return [Part(d: "M7.5 12a4.5 4.5 0 1 0 9 0a4.5 4.5 0 1 0-9 0"), Part(d: "M12 3v2M12 19v2M3 12h2M19 12h2")]
        case .lock: return [Part(d: "M7.5 10.5h9a2.5 2.5 0 0 1 2.5 2.5v4.5a2.5 2.5 0 0 1-2.5 2.5h-9A2.5 2.5 0 0 1 5 17.5V13a2.5 2.5 0 0 1 2.5-2.5z"), Part(d: "M8.5 10.5V8a3.5 3.5 0 0 1 7 0v2.5")]
        case .calendar: return [Part(d: "M6.5 5.5h11A2.5 2.5 0 0 1 20 8v9.5a2.5 2.5 0 0 1-2.5 2.5h-11A2.5 2.5 0 0 1 4 17.5V8a2.5 2.5 0 0 1 2.5-2.5z"), Part(d: "M4 10h16M8.5 3.5v4M15.5 3.5v4")]
        case .notebook: return [Part(d: "M6 3.5h11a2 2 0 0 1 2 2v13a2 2 0 0 1-2 2H6z"), Part(d: "M9 3.5v17M12 8h4M12 11.5h4")]
        case .bell: return [Part(d: "M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 2h-15z"), Part(d: "M10 20.5a2 2 0 0 0 4 0")]
        case .link: return [Part(d: "M10 14l4-4"), Part(d: "M8.5 11.5l-2 2a3 3 0 0 0 4.2 4.2l2-2M15.5 12.5l2-2a3 3 0 0 0-4.2-4.2l-2 2")]
        case .globe: return [Part(d: "M4 12a8 8 0 1 0 16 0a8 8 0 1 0-16 0"), Part(d: "M4 12h16M12 4c2.4 2.4 2.4 13.6 0 16M12 4c-2.4 2.4-2.4 13.6 0 16")]
        case .copy: return [Part(d: "M9 8.5h9.5a1.5 1.5 0 0 1 1.5 1.5v9.5a1.5 1.5 0 0 1-1.5 1.5H9a1.5 1.5 0 0 1-1.5-1.5V10A1.5 1.5 0 0 1 9 8.5z"), Part(d: "M16.5 8.5V5A1.5 1.5 0 0 0 15 3.5H5.5A1.5 1.5 0 0 0 4 5v9.5A1.5 1.5 0 0 0 5.5 16h2")]
        case .share: return [Part(d: "M12 3.5v11M8 7.5l4-4 4 4"), Part(d: "M8.5 10.5H7a2 2 0 0 0-2 2v6a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-6a2 2 0 0 0-2-2h-1.5")]
        case .list: return [Part(d: "M9.5 7h10M9.5 12h10M9.5 17h10"), Part(d: "M4.6 7h.01M4.6 12h.01M4.6 17h.01")]
        case .trash: return [Part(d: "M4.5 7h15M9.5 7V4.5h5V7"), Part(d: "M6.5 7l1 12.5a1.5 1.5 0 0 0 1.5 1.4h6a1.5 1.5 0 0 0 1.5-1.4L17.5 7"), Part(d: "M10 11v6M14 11v6")]
        case .data: return [Part(d: "M5 6.5a7 2.8 0 1 0 14 0a7 2.8 0 1 0-14 0"), Part(d: "M5 6.5v11c0 1.5 3.1 2.8 7 2.8s7-1.3 7-2.8v-11M5 12c0 1.5 3.1 2.8 7 2.8s7-1.3 7-2.8")]
        case .loop: return [Part(d: "M19 12a7 7 0 1 1-2.1-5M19 4v4h-4")]
        case .undo: return [Part(d: "M9 14L4 9l5-5"), Part(d: "M4 9h10a6 6 0 0 1 0 12h-3")]
        case .redo: return [Part(d: "M15 14l5-5-5-5"), Part(d: "M20 9H10a6 6 0 0 0 0 12h3")]
        case .dots: return [Part(d: "M4.8 12a1.2 1.2 0 1 0 2.4 0a1.2 1.2 0 1 0-2.4 0M10.8 12a1.2 1.2 0 1 0 2.4 0a1.2 1.2 0 1 0-2.4 0M16.8 12a1.2 1.2 0 1 0 2.4 0a1.2 1.2 0 1 0-2.4 0")]
        case .fountain: return [Part(d: "M12 3c2.6 3 4.6 5.6 4.6 8.6L12 21l-4.6-9.4C7.4 8.6 9.4 6 12 3z"), Part(d: "M12 11.5v4.5"),
                                Part(d: "M11.1 10a.9.9 0 1 0 1.8 0a.9.9 0 1 0-1.8 0")]
        case .ballpoint: return [Part(d: "M5 19l2.4-.7L18.6 7.1a1.9 1.9 0 0 0-2.7-2.7L4.7 15.6z"), Part(d: "M14.6 5.9l3.5 3.5")]
        case .brush: return [Part(d: "M14.5 4l5.5 5.5-7 7-5.5-5.5z"), Part(d: "M7.5 11c-2.2.2-3 1.8-3 3.6 0 1.6-.8 2.7-1.5 3.4 3.2.6 6.6-.4 7.4-3.3")]
        case .highlighter: return [Part(d: "M9.2 13.8L16.6 6.4l3 3-7.4 7.4"), Part(d: "M9.2 13.8l-2.7 2.7v2.5h2.6l3.1-2.2"),
                                   Part(d: "M4 21h8", opacity: 0.55)]
        case .eraser: return [Part(d: "M9 19.5h11"),
                              Part(d: "M4.7 14.7l9-9a2 2 0 0 1 2.8 0l2.8 2.8a2 2 0 0 1 0 2.8L12.4 18.2a2 2 0 0 1-1.4.6H9.2a2 2 0 0 1-1.4-.6l-3.1-3.1a1 1 0 0 1 0-1.4z"),
                              Part(d: "M9.3 10.2l5 5")]
        case .lasso: return [Part(d: "M5 9.8C5 6.7 8.1 4.3 12 4.3s7 2.4 7 5.5-3.1 5.4-7 5.4c-1.2 0-2.3-.2-3.3-.6", dash: [2.4, 2.4]),
                             Part(d: "M8.6 14.7c-1.6 1-1.2 3.3.8 3.8 1.5.4 1.4 1.9.2 2.4")]
        case .text: return [Part(d: "M6 6.5h12M12 6.5V19M9.6 19h4.8")]
        case .marks: return [Part(d: "M4 20l1-4L15.5 5.5a2.1 2.1 0 0 1 3 3L8 19z"), Part(d: "M13.5 7.5l3 3")]
        case .type: return [Part(d: "M5.5 6h13a2.5 2.5 0 0 1 2.5 2.5v7a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 15.5v-7A2.5 2.5 0 0 1 5.5 6z"),
                            Part(d: "M7 10h.01M10.5 10h.01M14 10h.01M17 10h.01M8 14h8")]
        }
    }
}

/// A line icon at a size, stroked in the current foreground style.
public struct LineIcon: View {
    let icon: MiraIcon
    let size: CGFloat
    let weight: CGFloat

    /// `weight` is the stroke in the 24-unit box: 1.7 for the shell icons, 1.5 for the notebook tools.
    public init(_ icon: MiraIcon, size: CGFloat = 16, weight: CGFloat = 1.7) {
        self.icon = icon
        self.size = size
        self.weight = weight
    }

    public var body: some View {
        ZStack {
            ForEach(Array(icon.parts.enumerated()), id: \.offset) { _, part in
                SVGPath(part.d)
                    .stroke(style: StrokeStyle(lineWidth: weight * size / 24, lineCap: .round, lineJoin: .round,
                                               dash: part.dash.map { $0 * size / 24 }))
                    .opacity(part.opacity)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
