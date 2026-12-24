import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// Which kind of device the app is running on, for the shells that differ by device.
/// The one place that asks; screens read `MiraLayout` from the environment instead where they can.
public enum MiraDevice {
    @MainActor public static var isPad: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .pad
        #else
        false
        #endif
    }

    public static var isMac: Bool {
        #if os(macOS)
        true
        #else
        false
        #endif
    }
}

/// The one layout rule for every place (Mac review 22): worked out once in RootView from the
/// page's size and the device, and handed down in the environment, so Today, Calendar, Ask,
/// Inbox and Search never disagree about how wide the window is.
///
/// - `mac`: the Mac window (its minimum size always fits the Mac layout).
/// - `padL`: iPad, wider than tall and at least 880 points.
/// - `padP`: iPad in portrait, or a narrow iPad window.
/// - `phone`: a compact width (iPhone, or an iPad in a narrow split).
public enum MiraLayout: Hashable, Sendable {
    case mac, padL, padP, phone

    public static func resolve(width: CGFloat, height: CGFloat, compact: Bool, mac: Bool = MiraDevice.isMac) -> MiraLayout {
        if mac { return width > 0 && width < 900 ? .padP : .mac }
        if compact { return .phone }
        return width >= 880 && (height == 0 || width > height) ? .padL : .padP
    }

    /// The layout a device starts in, before the first size is known.
    @MainActor public static var initial: MiraLayout {
        MiraDevice.isMac ? .mac : MiraDevice.isPad ? .padP : .phone
    }

    public var isPhone: Bool { self == .phone }
    /// Side by side: the Mac and iPad landscape.
    public var isWide: Bool { self == .mac || self == .padL }

    /// A page's inset. The Mac's is the prototype's `.dev-mac .m-page` (22, 36, 40); iPhone and
    /// iPad keep each page's own top and bottom.
    public func pageInsets(top: CGFloat, bottom: CGFloat) -> EdgeInsets {
        switch self {
        case .mac: return EdgeInsets(top: 22, leading: 36, bottom: 40, trailing: 36)
        case .phone: return EdgeInsets(top: top, leading: 16, bottom: bottom, trailing: 16)
        case .padL, .padP: return EdgeInsets(top: top, leading: 28, bottom: bottom, trailing: 28)
        }
    }

    /// The page's side inset alone, for trays and links that line up with the page.
    public var pageSide: CGFloat { pageInsets(top: 0, bottom: 0).leading }
}

extension EnvironmentValues {
    /// Set once by RootView; read by every place and by the sheets and pickers.
    @Entry public var miraLayout: MiraLayout = MiraDevice.isMac ? .mac : .phone
    /// Room the page keeps at its foot for the floating + (`FloatingAdd.pageRoom` while it shows).
    @Entry public var floatingAddRoom: CGFloat = 0
}

extension View {
    /// A place's page inset from the shared layout: 36 on the Mac's sides, 22 above and 40 below,
    /// plus room under the last row for the floating + where it shows.
    public func miraPagePadding(_ layout: MiraLayout, top: CGFloat, bottom: CGFloat) -> some View {
        modifier(PagePadding(layout: layout, top: top, bottom: bottom))
    }
}

struct PagePadding: ViewModifier {
    let layout: MiraLayout
    let top: CGFloat
    let bottom: CGFloat
    @Environment(\.floatingAddRoom) private var room

    func body(content: Content) -> some View {
        content.padding(PagePadding.clearOfAdd(layout.pageInsets(top: top, bottom: bottom + room), layout: layout, addShows: room > 0))
    }

    /// iPad has width to spare: while the + shows, a row's right edge (its "1 of 3 this week")
    /// stops short of it, not under it (build 14, 5.81). iPhone keeps its width.
    static func clearOfAdd(_ insets: EdgeInsets, layout: MiraLayout, addShows: Bool) -> EdgeInsets {
        guard addShows, layout == .padP || layout == .padL else { return insets }
        var e = insets
        e.trailing = max(e.trailing, FloatingAdd.padRowClear)
        return e
    }
}
