import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif
import Observation
import MiraCore

/// Shows one toast at a time at the bottom of the window. Every destructive or moving
/// action shows one, with Undo.
@MainActor
@Observable
public final class ToastCenter {
    public struct Toast: Identifiable {
        public let id = UUID()
        public let message: String
        public let undo: Undo?
        /// Runs when the toast closes without Undo, such as deleting Trash for good.
        public let onExpire: (() -> Void)?
        /// "Open": takes her to what was just added (Quick Add's toast).
        public var open: (() -> Void)? = nil
    }

    public private(set) var current: Toast?
    /// Seconds a toast stays up: 8 (UX recheck W3: 6 still went before a thumb on the iPad), and twice that with VoiceOver on, so Undo can be reached
    /// (UX review W3: 4.2 was gone before a thumb got there). It stays up while touched.
    /// Debug builds take -MiraToastSeconds N (UI tests, which are slow to tap).
    public static let seconds: Double = 8
    /// A delete's Undo is the only way back short of Trash: it stays twice as long (QA Q3).
    public static func seconds(for message: String) -> Double {
        let m = message.lowercased()
        return m.contains("trash") || m.contains("deleted") ? seconds * 2 : seconds
    }
    public func lifetime(for message: String) -> Double {
        #if DEBUG
        let set = UserDefaults.standard.double(forKey: "MiraToastSeconds")
        if set > 0 { return set }
        #endif
        let base = Self.seconds(for: message)
        #if os(iOS)
        if UIAccessibility.isVoiceOverRunning { return base * 2 }
        #elseif os(macOS)
        if NSWorkspace.shared.isVoiceOverEnabled { return base * 2 }
        #endif
        return base
    }
    private var timer: Task<Void, Never>?
    /// A finger (or the pointer) is on the toast: it waits, and its time starts again on letting go.
    public private(set) var held = false
    /// Just closed on its own: for a moment its place still takes taps, so a late tap on Undo
    /// never lands on the card underneath (UX review W3).
    public private(set) var justClosed = false
    /// The toast's own size, so the catcher covers the toast and nothing beside it.
    public var shownSize: CGSize = .zero

    public init() {}

    /// Shows a command's Undo as a toast. Returns the toast's id.
    @discardableResult
    public func show(_ undo: Undo, onExpire: (() -> Void)? = nil, open: (() -> Void)? = nil) -> UUID {
        let toast = Toast(message: undo.message, undo: undo, onExpire: onExpire, open: open)
        present(toast)
        return toast.id
    }

    /// Shows a plain message with no Undo.
    public func show(message: String) {
        present(Toast(message: message, undo: nil, onExpire: nil))
    }

    /// "Open" on the toast: it closes as if it ran out, and she goes to the thing.
    public func performOpen() {
        guard let toast = current, let open = toast.open else { return }
        dismiss()
        open()
    }

    public func performUndo() {
        guard let toast = current else { return }
        timer?.cancel()
        withAnimation(MiraTheme.Motion.spring) { current = nil }
        try? toast.undo?.revert()
    }

    /// Takes the toast down without running Undo or its expiry, when its change was undone elsewhere (⌘Z).
    public func withdraw() {
        guard current != nil else { return }
        timer?.cancel()
        withAnimation(MiraTheme.Motion.spring) { current = nil }
    }

    public func dismiss() {
        guard let toast = current else { return }
        timer?.cancel()
        withAnimation(MiraTheme.Motion.spring) { current = nil }
        toast.onExpire?()
    }

    /// Touch down on the toast (true) or up (false).
    public func hold(_ on: Bool) {
        guard current != nil, on != held else { return }
        held = on
        if on { timer?.cancel() } else if let id = current?.id { startTimer(id) }
    }

    /// The toast is on screen: its time counts from here, not from when it was asked for, so a
    /// slow first draw doesn't eat it (QA Q3).
    public func appeared(_ id: UUID) {
        guard current?.id == id, !held else { return }
        startTimer(id)
    }

    private func startTimer(_ id: UUID) {
        timer?.cancel()
        let lifetime = lifetime(for: current?.message ?? "")
        timer = Task { [weak self, lifetime] in
            try? await Task.sleep(for: .seconds(lifetime))
            guard !Task.isCancelled, let self, self.current?.id == id, !self.held else { return }
            self.dismiss()
            self.justClosed = true
            try? await Task.sleep(for: .seconds(1.5))
            self.justClosed = false
        }
    }

    private func present(_ toast: Toast) {
        // A new toast closes the old one, which counts as letting it expire.
        if let old = current { old.onExpire?() }
        timer?.cancel()
        held = false
        justClosed = false
        withAnimation(MiraTheme.Motion.spring) { current = toast }
        startTimer(toast.id)
    }
}

/// The toast itself: dark pill, message, Undo.
public struct ToastView: View {
    let toast: ToastCenter.Toast
    let undo: () -> Void
    var open: () -> Void = {}
    @Environment(\.colorScheme) private var scheme

    public var body: some View {
        HStack(spacing: 14) {
            Text(toast.message)
                .font(Font.custom("Inter", size: 13.5, relativeTo: .callout))
                .foregroundStyle(scheme == .dark ? Color(red: 0x2A / 255, green: 0x26 / 255, blue: 0x23 / 255)
                                                 : Color(red: 0xF6 / 255, green: 0xF0 / 255, blue: 0xE6 / 255))
                // A long message ends in "…"; it never pushes Undo off the screen (astrid's iPhone, Dec 21).
                .lineLimit(1).truncationMode(.middle)
            if toast.open != nil {
                Button("Open", action: open)
                    .font(Font.custom("Inter", size: 12.5, relativeTo: .callout).weight(.semibold))
                    .foregroundStyle(scheme == .dark ? Color(red: 0x2A / 255, green: 0x26 / 255, blue: 0x23 / 255)
                                                     : Color(red: 0xF6 / 255, green: 0xF0 / 255, blue: 0xE6 / 255))
                    .underline()
                    .buttonStyle(PressScale())
                    .fixedSize()
                    .layoutPriority(2)
            }
            if toast.undo != nil {
                Button("Undo", action: undo)
                    .font(Font.custom("Inter", size: 12.5, relativeTo: .callout).weight(.semibold))
                    .foregroundStyle(scheme == .dark ? Color(red: 0x9A / 255, green: 0x64 / 255, blue: 0x20 / 255)
                                                     : Color(red: 1, green: 0xD8 / 255, blue: 0x9A / 255))
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(scheme == .dark ? Color.black.opacity(0.08) : Color.white.opacity(0.12), in: Capsule())
                    .buttonStyle(PressScale())
                    // "Undo" never gives up its room (it was cut to "Un…" on iPad portrait).
                    .fixedSize()
                    .layoutPriority(2)
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, toast.undo != nil ? 12 : 18)
        .padding(.vertical, 10)
        .fixedSize(horizontal: false, vertical: true)
        // Always the dark pill in light themes, the light pill in dark ones (`.m-toast`).
        .background(scheme == .dark ? Color(red: 0xF2 / 255, green: 0xEC / 255, blue: 0xE3 / 255)
                                    : Color(red: 0x2B / 255, green: 0x23 / 255, blue: 0x20 / 255), in: Capsule())
        .shadow(color: .black.opacity(0.5), radius: 20, y: 18)
        // The message reads first, then Undo as its own button (so it can be found and pressed).
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Undo", undo)
        .accessibilityAction(named: "Open") { if toast.open != nil { open() } }
    }
}

extension View {
    /// Hosts the toast for a window. Put it once, on the root view.
    public func toastHost(_ center: ToastCenter) -> some View {
        overlay(alignment: .bottom) {
            ZStack(alignment: .bottom) {
                // A late tap where the toast just was is caught here, never passed to what's
                // under it (UX review W3: a late "Undo" opened the tracker editor). Only the
                // toast's own place: a wider band ate the first tap on buttons beside it, such
                // as a card's after a sheet closed with a toast (final recheck, still open #5).
                if center.justClosed && center.shownSize != .zero {
                    Color.clear.frame(width: center.shownSize.width, height: center.shownSize.height)
                        .contentShape(Rectangle())
                        .onTapGesture {}
                        .accessibilityHidden(true)
                        .padding(.bottom, 28)
                }
                if let toast = center.current {
                    ToastView(toast: toast, undo: center.performUndo, open: center.performOpen)
                        .simultaneousGesture(DragGesture(minimumDistance: 0)
                            .onChanged { _ in center.hold(true) }
                            .onEnded { _ in center.hold(false) })
                        #if !os(watchOS)
                        .onHover { center.hold($0) }
                        #endif
                        .onAppear { center.appeared(toast.id) }
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                            if center.shownSize != size { center.shownSize = size }
                        }
                        .padding(.bottom, 28).padding(.horizontal, 14)
                        .transition(.offset(y: 16).combined(with: .opacity))
                        .id(toast.id)
                }
            }
        }
    }
}

// MARK: - Confirm sheet

/// Confirms a permanent or destructive action. Cancel is the default; the danger button confirms.
public struct ConfirmSheet: View {
    let title: String
    let message: String?
    let confirmLabel: String
    let confirm: () -> Void
    let secondaryLabel: String?
    let secondary: (() -> Void)?
    let danger: Bool
    @Environment(\.dismiss) private var dismiss
    /// Set by the first tap: the sheet empties and takes no more taps while it slides away (QA Q7).
    @State private var acted = false

    /// `danger: false` for a choice that loses nothing (a merge, say): the button is dark, not red.
    /// `secondaryLabel` adds a second choice on the left, e.g. "Delete the whole series".
    public init(title: String, message: String? = nil, confirmLabel: String, danger: Bool = true,
                secondaryLabel: String? = nil, secondary: (() -> Void)? = nil, confirm: @escaping () -> Void) {
        self.danger = danger
        self.title = title
        self.message = message
        self.confirmLabel = confirmLabel
        self.secondaryLabel = secondaryLabel
        self.secondary = secondary
        self.confirm = confirm
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            if let message {
                Text(message).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            // Side by side when they fit; stacked on a narrow iPhone or with large text.
            ViewThatFits(in: .horizontal) {
                HStack {
                    secondaryButton
                    Spacer()
                    cancelButton
                    confirmButton
                }
                VStack(alignment: .leading, spacing: 10) {
                    confirmButton
                    cancelButton
                    secondaryButton
                }
            }
            .padding(.top, 6)
        }
        // Gone the moment a choice is made: the page behind may change under it (a person
        // deleted from their own page) and hold the sheet up for a second; it must not look live.
        .opacity(acted ? 0 : 1)
        .allowsHitTesting(!acted)
        .interactiveDismissDisabled(acted)
        // As tall as what it holds, not a fixed 220 points that larger text overflows.
        .miraSheet(.small)
    }

    @ViewBuilder private var secondaryButton: some View {
        if let secondaryLabel, let secondary {
            // A real choice, so a real button: as a text link it read as no choice at all (QA Q11).
            Button(secondaryLabel) { act(secondary) }
                .buttonStyle(MiraButtonStyle(kind: .ghost))
        }
    }

    private var cancelButton: some View {
        Button("Cancel") { dismiss() }
            .buttonStyle(MiraButtonStyle(kind: .ghost))
            #if !os(watchOS)
            .keyboardShortcut(.cancelAction)
            #endif
            .miraShortcut(.cancelAction)
    }

    private var confirmButton: some View {
        Button(confirmLabel) { act(confirm) }
        .buttonStyle(MiraButtonStyle(kind: danger ? .danger : .dark))
    }

    /// One tap only: close first, then act once the sheet is on its way down, so the change
    /// behind it can't keep it on screen.
    private func act(_ run: @escaping () -> Void) {
        guard ConfirmOnce.take(&acted) else { return }
        dismiss()
        Task { @MainActor in run() }
    }
}

/// The confirm sheet's one-tap rule, apart so it can be tested.
public enum ConfirmOnce {
    /// True the first time only.
    public static func take(_ acted: inout Bool) -> Bool {
        guard !acted else { return false }
        acted = true
        return true
    }
}

/// Mira's buttons: dark, ghost, soft, accent and danger pills.
public struct MiraButtonStyle: ButtonStyle {
    public enum Kind: Sendable { case dark, ghost, soft, accent, danger, link }
    let kind: Kind
    /// Smaller pills, for rows that carry several actions.
    let small: Bool

    public init(kind: Kind = .dark, small: Bool = false) {
        self.kind = kind
        self.small = small
    }

    public func makeBody(configuration: Configuration) -> some View {
        // On the Mac the pointer gets an answer (components.css:30-35): ghost pills wash in paper,
        // soft pills deepen, links underline, and the filled ones dim a touch.
        HoverReader { over in
            KeepWords { configuration.label }
                .font(Font.custom("Inter", size: small ? 12 : 13, relativeTo: .callout).weight(.semibold))
                .foregroundStyle(foreground)
                .underline(over && kind == .link)
                .padding(.horizontal, kind == .link ? 2 : small ? 10 : 15)
                .frame(minHeight: kind == .link ? nil : small ? 26 : 34)
                .background(hoverBackground(over), in: Capsule())
                .overlay { if kind == .ghost { Capsule().strokeBorder(MiraTheme.line) } }
                .opacity(over && (kind == .dark || kind == .accent || kind == .danger) ? 0.9 : 1)
                .scaleEffect(configuration.isPressed ? 0.93 : 1)
                .animation(MiraTheme.Motion.pop, value: configuration.isPressed)
        }
    }

    private func hoverBackground(_ over: Bool) -> Color {
        guard over else { return background }
        switch kind {
        case .ghost: return MiraTheme.paper2
        case .soft: return MiraTheme.line
        default: return background
        }
    }

    private var foreground: Color {
        switch kind {
        case .dark: return MiraTheme.onDark
        case .ghost, .soft: return MiraTheme.ink
        case .accent, .danger: return .white
        case .link: return MiraTheme.accent
        }
    }

    private var background: Color {
        switch kind {
        case .dark: return MiraTheme.dark
        case .ghost, .link: return .clear
        case .soft: return MiraTheme.paper2
        case .accent: return MiraTheme.accent
        case .danger: return MiraTheme.danger
        }
    }
}

/// A button's words stay on one line and are never squeezed: the row around them gives way. Only
/// a label too long for a phone's row (a name inside it) may wrap, between words.
struct KeepWords: Layout {
    var longest: CGFloat = 250
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first.map { $0.sizeThatFits(room(proposal, $0)) } ?? .zero
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? {
        guard let s = subviews.first, guide == .firstTextBaseline || guide == .lastTextBaseline else { return nil }
        let d = s.dimensions(in: ProposedViewSize(width: bounds.width, height: bounds.height))
        return bounds.minY + (bounds.height - d.height) / 2 + d[guide]
    }
    private func room(_ p: ProposedViewSize, _ s: LayoutSubview) -> ProposedViewSize {
        s.sizeThatFits(.unspecified).width <= longest ? .unspecified : p
    }
}

// MARK: - Shake

/// A short side-to-side shake when a field refuses what was typed (an empty name, a bad date).
/// Respects Reduce Motion: then the red border alone says it.
struct ShakeEffect: GeometryEffect {
    var travel: CGFloat = 7
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(animatableData * .pi * 4), y: 0))
    }
}

private struct ShakeOnRefuse: ViewModifier {
    let refused: Bool
    @State private var shakes: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .modifier(ShakeEffect(animatableData: shakes))
            .onChange(of: refused) { _, now in
                guard now, !reduceMotion else { return }
                withAnimation(.linear(duration: 0.35)) { shakes += 1 }
            }
    }
}

extension View {
    /// Shakes once each time `refused` turns true.
    public func shake(when refused: Bool) -> some View { modifier(ShakeOnRefuse(refused: refused)) }
}
