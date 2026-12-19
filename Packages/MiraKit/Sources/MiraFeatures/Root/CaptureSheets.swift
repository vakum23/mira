import SwiftUI
import SwiftData
import PhotosUI
#if canImport(Speech)
import Speech
import AVFoundation
#endif
import MiraCore
import MiraModel
import MiraDomain
import MiraParse
import MiraDesign

// MARK: - What Mira heard or read, as rows

/// One thing Mira took from a voice note or a photo, with her guess.
struct CapturedThing: Identifiable {
    let id = UUID()
    let parsed: ParsedLine
    var keep = true

    var glyph: KindGlyph.Kind { parsed.kind == .event ? .event : .task }
    var title: String { parsed.title.isEmpty ? parsed.source : parsed.title }

    func guess(today: LocalDay) -> String { parsed.suggestionLabel(today: today) }
}

@MainActor private func parseContext(_ session: MiraSession) -> ParseContext {
    let people = (try? session.commands.context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
    return ParseContext(pageDay: session.today, people: people.map(\.name),
                        projects: session.queries.projects().map(\.title),
                        habits: session.queries.habits().map(\.title))
}

// MARK: - Voice

/// Say it (`capture-voice`): the orb breathes with two rings while Mira listens, the words write
/// in as they're heard, then "Mira heard" lists what she'll file. File N items · Say it again.
struct VoiceCaptureSheet: View {
    /// From the notebook: the heard lines go onto the page as typed lines, for Parse to read.
    var ontoPage: (([String]) -> Void)? = nil
    /// From Ask Mira: what was said becomes the question.
    var askMira: ((String) -> Void)? = nil
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var listener = SpeechListener()

    var body: some View {
        let things = heard
        VStack(spacing: 10) {
            ZStack {
                if listener.isListening {
                    ListeningRing(delay: 0)
                    ListeningRing(delay: 0.9)
                }
                Orb(size: 84, breathes: listener.isListening)
            }
            .frame(width: 84, height: 84)
            .padding(.top, 8)
            VoiceWave(still: !listener.isListening)
            Text(listener.isListening ? "LISTENING…" : (things.isEmpty ? "SAY IT" : "MIRA HEARD"))
                .font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
            HStack(spacing: 2) {
                Text(listener.text.isEmpty ? (listener.problem ?? "") : listener.text)
                    .font(MiraTheme.Fonts.serifItalic(20))
                    .foregroundStyle(listener.problem != nil && listener.text.isEmpty ? MiraTheme.sub : MiraTheme.ink)
                if listener.isListening { Caret() }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: 420, minHeight: 52)
            if !listener.isListening, !things.isEmpty {
                VStack(spacing: 8) {
                    ForEach(Array(things.enumerated()), id: \.element.id) { i, t in
                        HStack(spacing: 9) {
                            KindGlyph(t.glyph, size: 10).foregroundStyle(MiraTheme.ink)
                            Text(t.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            Spacer(minLength: 6)
                            Text(t.guess(today: session.today)).font(MiraTheme.Fonts.hand(17)).foregroundStyle(MiraTheme.accentInk).lineLimit(1)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(MiraTheme.line))
                        .transition(.offset(y: 8).combined(with: .opacity))
                        .animation(MiraTheme.Motion.spring.delay(Double(i) * 0.15), value: things.count)
                    }
                }
            }
            HStack(spacing: 10) {
                if listener.isListening {
                    Button("Done") { listener.stop() }.buttonStyle(MiraButtonStyle(kind: .ghost))
                } else {
                    if !things.isEmpty {
                        if let askMira {
                            Button("Ask Mira") { askMira(listener.text); dismiss() }
                                .buttonStyle(MiraButtonStyle(kind: .dark))
                        } else if let ontoPage {
                            Button(things.count == 1 ? "Write it on the page" : "Write \(things.count) lines on the page") {
                                ontoPage(things.map(\.parsed.source))
                                dismiss()
                            }
                            .buttonStyle(MiraButtonStyle(kind: .dark))
                        } else {
                            Button(things.count == 1 ? "File 1 item" : "File \(things.count) items") { file(things) }
                                .buttonStyle(MiraButtonStyle(kind: .dark))
                        }
                    }
                    Button(listener.text.isEmpty ? "Start listening" : "Say it again") { listener.start() }
                        .buttonStyle(MiraButtonStyle(kind: things.isEmpty ? .dark : .ghost))
                }
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.small)
        .sensoryFeedback(.start, trigger: listener.isListening)
        .onAppear { listener.start() }
        .onDisappear { listener.stop() }
    }

    private var heard: [CapturedThing] {
        let ctx = parseContext(session)
        return VoiceSplitter.lines(listener.text).map { CapturedThing(parsed: RuleParser.parse($0, context: ctx)) }
    }

    private func file(_ things: [CapturedThing]) {
        let (summary, undo) = session.commands.fileCaptured(things.map(\.parsed))
        var parts: [String] = []
        if summary.filed > 0 { parts.append("Filed \(summary.filed)") }
        if summary.inInbox > 0 { parts.append("\(summary.inInbox) in Inbox") }
        session.show(Undo(parts.joined(separator: " · "), revert: undo.revert))
        dismiss()
    }
}

private struct ListeningRing: View {
    let delay: Double
    @State private var on = false
    var body: some View {
        Circle().strokeBorder(MiraTheme.accent2, lineWidth: 2)
            .scaleEffect(on ? 1.7 : 1)
            .opacity(on ? 0 : 0.8)
            .onAppear {
                guard !MiraTheme.Motion.still else { return }
                withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false).delay(delay)) { on = true }
            }
            .accessibilityHidden(true)
    }
}

private struct VoiceWave: View {
    let still: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still || MiraTheme.Motion.still)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<22, id: \.self) { i in
                    let phase = (t / 0.9 + Double(i) * 0.078).truncatingRemainder(dividingBy: 1)
                    let h = still ? 3 : 8 + 18 * abs(sin(phase * .pi))
                    RoundedRectangle(cornerRadius: 2).fill(MiraTheme.accent.opacity(still ? 0.4 : 1))
                        .frame(width: 3, height: h)
                }
            }
            .frame(height: 30)
        }
        .accessibilityHidden(true)
    }
}

private struct Caret: View {
    @State private var on = true
    var body: some View {
        Rectangle().fill(MiraTheme.accent).frame(width: 2, height: 20)
            .opacity(on ? 1 : 0)
            .onAppear { withAnimation(.linear(duration: 0.5).repeatForever()) { on = false } }
            .accessibilityHidden(true)
    }
}

/// Live, on-device where it can be, speech to text. Asks for the mic and speech only when used.
@MainActor @Observable
final class SpeechListener {
    var text = ""
    var isListening = false
    var problem: String?

    #if canImport(Speech) && !os(watchOS)
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))

    func start() {
        stop()
        text = ""
        problem = nil
        SFSpeechRecognizer.requestAuthorization { status in
            Task { @MainActor in
                guard status == .authorized else {
                    self.problem = "Mira needs Speech Recognition on in Settings to hear you."
                    return
                }
                self.begin()
            }
        }
    }

    private func begin() {
        guard let recognizer, recognizer.isAvailable else {
            problem = "Voice isn't available right now. Type it instead."
            return
        }
        #if os(iOS)
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.record, mode: .measurement, options: .duckOthers)
        try? audio.setActive(true, options: .notifyOthersOnDeactivation)
        #endif
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        self.request = request
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else {
            problem = "Mira can't hear a microphone here."
            return
        }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        do { try engine.start() } catch {
            problem = "Mira can't hear a microphone here."
            input.removeTap(onBus: 0)
            return
        }
        isListening = true
        task = recognizer.recognitionTask(with: request) { result, error in
            let said = result?.bestTranscription.formattedString
            let final = result?.isFinal ?? false
            Task { @MainActor in
                if let said { self.text = said }
                if final || error != nil { self.stop() }
            }
        }
    }

    func stop() {
        guard isListening || task != nil else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        task = nil
        request = nil
        isListening = false
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
    #else
    func start() { problem = "Voice isn't available here." }
    func stop() {}
    #endif
}

// MARK: - Photo of paper

/// Photo of paper (`capture-photo`): take or pick a photo of a page or sticky note, Mira reads it
/// (a warm scan line passes over it), then lists what she found with ticks. File N items · Retake.
struct PhotoCaptureSheet: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var image: CGImage?
    @State private var reading = false
    @State private var things: [CapturedThing] = []
    @State private var pick: PhotosPickerItem?
    @State private var camera = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
            if image == nil {
                Text("A page or a sticky note.").font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub).padding(.top, 4)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 18) { shot; found }
                VStack(alignment: .leading, spacing: 12) { shot.frame(maxWidth: .infinity); found }
            }
            HStack(spacing: 10) {
                if image == nil {
                    #if os(iOS)
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button { camera = true } label: { HStack(spacing: 6) { LineIcon(.camera, size: 15); Text("Take photo") } }
                            .buttonStyle(MiraButtonStyle(kind: .dark))
                    }
                    #endif
                    PhotosPicker(selection: $pick, matching: .images) { Text("Choose a photo") }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                } else if !reading {
                    let n = things.filter(\.keep).count
                    if !things.isEmpty {
                        Button(n == 1 ? "File 1 item" : "File \(n) items", action: file)
                            .buttonStyle(MiraButtonStyle(kind: .dark)).disabled(n == 0)
                    }
                    Button("Retake") { image = nil; things = []; pick = nil }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                }
            }
            .padding(.top, 18)
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
        .sensoryFeedback(.success, trigger: things.count)
        .onChange(of: pick) {
            guard let pick else { return }
            Task {
                if let data = try? await pick.loadTransferable(type: Data.self) { await read(data) }
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $camera) {
            CameraPicker { data in Task { await read(data) } }.ignoresSafeArea()
        }
        #endif
    }

    private var title: String {
        if image == nil { return "Photo of paper" }
        if reading { return "Reading your page…" }
        if things.isEmpty { return "Mira couldn't read this one" }
        return things.count == 1 ? "Mira found 1 thing" : "Mira found \(things.count) things"
    }

    private var shot: some View {
        ZStack {
            LinearGradient(colors: [Color(miraHex: "#6B5A48"), Color(miraHex: "#4A3E33")], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFit().padding(10)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(["oakland venue tour sat 11am", "ask zoya re: budget", "book swap night idea!"], id: \.self) { t in
                        Text(t).font(MiraTheme.Fonts.hand(19)).foregroundStyle(Color.miraNavy).lineLimit(1)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 18)
                .frame(width: 190)
                .background(Color(miraHex: "#FFF3A8"))
                .rotationEffect(.degrees(-3))
                .shadow(color: .black.opacity(0.5), radius: 10, y: 12)
                .opacity(0.9)
            }
            if reading { ScanLine() }
        }
        .frame(width: 260, height: 200)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.top, 16)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var found: some View {
        if !things.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach($things) { $t in
                    HStack(alignment: .top, spacing: 10) {
                        Check(isDone: t.keep, size: 18, label: t.title) { t.keep.toggle() }
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                KindGlyph(t.glyph, size: 10).foregroundStyle(MiraTheme.ink)
                                Text(t.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                            }
                            Text(t.guess(today: session.today)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                        }
                    }
                    .padding(.vertical, 9)
                    .transition(.offset(y: 8).combined(with: .opacity))
                }
            }
        }
    }

    private func read(_ data: Data) async {
        guard let cg = cgImage(from: data) else { return }
        withAnimation(MiraTheme.Motion.ease) { image = cg; reading = true; things = [] }
        let lines = (try? await TextRecognizer.lines(in: cg)) ?? []
        let ctx = parseContext(session)
        let found = lines.map(\.text).filter { $0.trimmingCharacters(in: .whitespaces).count > 1 }
            .map { CapturedThing(parsed: RuleParser.parse($0, context: ctx)) }
        withAnimation(MiraTheme.Motion.spring) { reading = false; things = found }
    }

    private func cgImage(from data: Data) -> CGImage? {
        #if os(iOS)
        // A phone photo is stored sideways with a note saying which way is up; the raw pixels
        // lose that note, so a portrait page was read on its side (sweep 1). Draw it upright first.
        guard let ui = UIImage(data: data) else { return nil }
        if ui.imageOrientation == .up { return ui.cgImage }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: ui.size, format: format)
            .image { _ in ui.draw(in: CGRect(origin: .zero, size: ui.size)) }.cgImage
        #elseif os(macOS)
        return NSImage(data: data)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        #else
        return nil
        #endif
    }

    private func file() {
        let keep = things.filter(\.keep)
        let (summary, undo) = session.commands.fileCaptured(keep.map(\.parsed))
        let n = summary.filed + summary.inInbox
        session.show(Undo(n == 1 ? "Filed 1 item from your photo" : "Filed \(n) items from your photo", revert: undo.revert))
        dismiss()
    }
}

private struct ScanLine: View {
    @State private var down = false
    var body: some View {
        GeometryReader { geo in
            LinearGradient(colors: [Color(red: 1, green: 0.86, blue: 0.55).opacity(0), Color(red: 1, green: 0.86, blue: 0.55).opacity(0.55),
                                    Color(red: 1, green: 0.86, blue: 0.55).opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: 40)
                .offset(y: down ? geo.size.height - 40 : 0)
                .onAppear { withAnimation(.easeInOut(duration: 1).repeatForever()) { down = true } }
        }
    }
}

#if os(iOS)
/// The system camera, for a photo of paper.
struct CameraPicker: UIViewControllerRepresentable {
    let took: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.9) { parent.took(data) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
#endif
