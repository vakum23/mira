#if canImport(PencilKit) && os(iOS)
import SwiftUI
import PencilKit
import MiraCore
import MiraDesign

/// The zoom box (GoodNotes style, after Nebula's): a big writing strip at the bottom of the
/// notebook. What you write there lands on the page at page size, inside the window shown on the
/// page, and the window moves along the line as you go.
struct ZoomBox: View {
    let canvas: PageCanvasView
    @Binding var track: ZoomTrack
    let ink: InkState
    let close: () -> Void

    @State private var box = BoxCanvasView()
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { g in
            let scale = g.size.width > 0 ? (g.size.width - 120) / track.width : 3
            HStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    NotebookPaper.sheet(scheme)
                    // The line you're writing on, at box scale.
                    Rectangle().fill(MiraTheme.Notebook.dot).frame(height: 1)
                        .offset(y: track.lineHeight * scale - 8)
                    Rectangle().fill(MiraTheme.accent.opacity(0.35)).frame(width: 1.5)
                        .frame(maxHeight: .infinity)
                        .offset(x: (g.size.width - 120) * 0.76)
                    BoxCanvas(canvas: box, ink: ink, scale: scale) { commit(scale: scale, boxWidth: g.size.width - 120) }
                }
                .frame(width: g.size.width - 120)
                .clipped()
                VStack(spacing: 6) {
                    control(.chevL, "Back") { track.back() }
                    control(.chevR, "Forward") { track.forward() }
                    control(.redo, "Next line") { track.newLine() }
                    control(.close, "Close the zoom box", action: close)
                }
                .frame(width: 120)
            }
        }
        .frame(height: 240)
        .background(MiraTheme.card)
        .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
        .miraCardShadow()
    }

    private func control(_ icon: MiraIcon, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LineIcon(icon, size: 17).foregroundStyle(MiraTheme.ink)
                .frame(width: 44, height: 44)
                .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(label)
    }

    /// Moves what's in the box onto the page, scaled down into the window, then clears the box.
    private func commit(scale: CGFloat, boxWidth: CGFloat) {
        let strokes = box.drawing.strokes
        guard !strokes.isEmpty, scale > 0 else { return }
        let maxX = strokes.map { $0.renderBounds.maxX }.max() ?? 0
        let t = CGAffineTransform(translationX: track.x, y: track.y).scaledBy(x: 1 / scale, y: 1 / scale)
        var moved = PKDrawing(strokes: strokes)
        moved.transform(using: t)
        // On the page's own stack, so the bar's Undo takes it back like a pen stroke.
        InkHistory.set(canvas.drawing.appending(moved), on: canvas, name: "Writing")
        box.drawing = PKDrawing()
        // Past three quarters of the box, move along the line.
        if maxX > boxWidth * 0.76 { track.advance(by: Double(maxX / scale)) }
        else { track.advance(by: Double(maxX / scale), gap: 6) }
    }
}

/// The box's own canvas: same pen, drawn larger by `scale`; it hands off a moment after the pen lifts.
private struct BoxCanvas: UIViewRepresentable {
    let canvas: BoxCanvasView
    let ink: InkState
    let scale: CGFloat
    let commit: () -> Void

    func makeUIView(context: Context) -> BoxCanvasView {
        canvas.overrideUserInterfaceStyle = .light
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.isScrollEnabled = false
        // As the page: Pencil only unless finger writing is on (build 14, 5.68).
        canvas.drawingPolicy = InkCanvas.pkPolicy(FingerWriting.policy(isPad: true, on: FingerWriting.isOn(), debugFinger: InkCanvas.fingerInk))
        canvas.delegate = context.coordinator
        return canvas
    }

    func updateUIView(_ view: BoxCanvasView, context: Context) {
        context.coordinator.commit = commit
        view.tool = ink.pkTool(zoom: scale)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var commit: () -> Void = {}
        private var pending: Task<Void, Never>?
        func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) { schedule() }
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) { schedule() }
        private func schedule() {
            pending?.cancel()
            pending = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(650))
                guard !Task.isCancelled else { return }
                self?.commit()
            }
        }
    }
}
#endif
