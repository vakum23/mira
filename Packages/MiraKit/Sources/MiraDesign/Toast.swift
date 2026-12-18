import SwiftUI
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
    }

    public private(set) var current: Toast?
    /// Seconds a toast stays up.
    public var lifetime: Double = 5
    private var timer: Task<Void, Never>?

    public init() {}

    /// Shows a command's Undo as a toast.
    public func show(_ undo: Undo, onExpire: (() -> Void)? = nil) {
        present(Toast(message: undo.message, undo: undo, onExpire: onExpire))
    }

    /// Shows a plain message with no Undo.
    public func show(message: String) {
        present(Toast(message: message, undo: nil, onExpire: nil))
    }

    public func performUndo() {
        guard let toast = current else { return }
        timer?.cancel()
        withAnimation(MiraTheme.Motion.spring) { current = nil }
        try? toast.undo?.revert()
    }

    public func dismiss() {
        guard let toast = current else { return }
        timer?.cancel()
        withAnimation(MiraTheme.Motion.spring) { current = nil }
        toast.onExpire?()
    }

    private func present(_ toast: Toast) {
        // A new toast closes the old one, which counts as letting it expire.
        if let old = current { old.onExpire?() }
        timer?.cancel()
        withAnimation(MiraTheme.Motion.spring) { current = toast }
        let id = toast.id
        timer = Task { [weak self, lifetime] in
            try? await Task.sleep(for: .seconds(lifetime))
            guard !Task.isCancelled, let self, self.current?.id == id else { return }
            self.dismiss()
        }
    }
}

/// The toast itself: dark pill, message, Undo.
public struct ToastView: View {
    let toast: ToastCenter.Toast
    let undo: () -> Void

    public var body: some View {
        HStack(spacing: 14) {
            Text(toast.message)
                .font(MiraTheme.Fonts.calloutStrong)
                .foregroundStyle(MiraTheme.onDark)
            if toast.undo != nil {
                Button("Undo", action: undo)
                    .font(MiraTheme.Fonts.calloutStrong)
                    .foregroundStyle(MiraTheme.accent2)
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 44)
        .background(MiraTheme.dark, in: Capsule())
        .shadow(color: .black.opacity(0.25), radius: 20, y: 12)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Undo", undo)
    }
}

extension View {
    /// Hosts the toast for a window. Put it once, on the root view.
    public func toastHost(_ center: ToastCenter) -> some View {
        overlay(alignment: .bottom) {
            if let toast = center.current {
                ToastView(toast: toast, undo: center.performUndo)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .id(toast.id)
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
    @Environment(\.dismiss) private var dismiss

    public init(title: String, message: String? = nil, confirmLabel: String, confirm: @escaping () -> Void) {
        self.title = title
        self.message = message
        self.confirmLabel = confirmLabel
        self.confirm = confirm
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            if let message {
                Text(message).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(MiraButtonStyle(kind: .ghost))
                    .keyboardShortcut(.cancelAction)
                Button(confirmLabel) {
                    dismiss()
                    confirm()
                }
                .buttonStyle(MiraButtonStyle(kind: .danger))
            }
            .padding(.top, 6)
        }
        .padding(24)
        .background(MiraTheme.paper)
        .presentationDetents([.height(220)])
    }
}

/// Mira's buttons: dark, ghost, soft, accent and danger pills.
public struct MiraButtonStyle: ButtonStyle {
    public enum Kind: Sendable { case dark, ghost, soft, accent, danger }
    let kind: Kind
    /// Smaller pills, for rows that carry several actions.
    let small: Bool

    public init(kind: Kind = .dark, small: Bool = false) {
        self.kind = kind
        self.small = small
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(MiraTheme.Fonts.calloutStrong)
            .foregroundStyle(foreground)
            .padding(.horizontal, small ? 12 : 16)
            .frame(minHeight: small ? 30 : 36)
            .background(background, in: Capsule())
            .overlay { if kind == .ghost { Capsule().strokeBorder(MiraTheme.line) } }
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(MiraTheme.Motion.spring, value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .dark: return MiraTheme.onDark
        case .ghost, .soft: return MiraTheme.ink
        case .accent, .danger: return .white
        }
    }

    private var background: Color {
        switch kind {
        case .dark: return MiraTheme.dark
        case .ghost: return .clear
        case .soft: return MiraTheme.paper2
        case .accent: return MiraTheme.accent
        case .danger: return MiraTheme.danger
        }
    }
}
