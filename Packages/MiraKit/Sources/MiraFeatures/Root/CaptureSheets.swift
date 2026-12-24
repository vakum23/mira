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

// MARK: - What Mira heard, as rows

/// One line heard on its way to a notebook page or to Ask, with Mira's guess. Lines filed from
/// here are `ReviewLine`s instead, which she can change first.
struct CapturedThing: Identifiable {
    let id = UUID()
    let parsed: ParsedLine

    /// The same glyph as the guess chip: a habit, a note or a routine reads as itself (UI 5).
    func glyph(today: LocalDay) -> KindGlyph.Kind { GuessChip.glyph(for: guess(today: today)) }
    var title: String { parsed.title.isEmpty ? parsed.source : parsed.title }
    func guess(today: LocalDay) -> String { parsed.suggestionLabel(today: today) }
}

// MARK: - Voice

/// Say it (`capture-voice`): the orb breathes with two rings while Mira listens, the words write
/// in as they're heard, then "Mira heard" lists what she'll file, in the same rows as Parse so each
/// can be put right first (question 5). File N items · Say it again.
struct VoiceCaptureSheet: View {
    /// From the notebook: the heard lines go onto the page as typed lines, for Parse to read.
    var ontoPage: (([String]) -> Void)? = nil
    /// From Ask Mira: what was said becomes the question.
    var askMira: ((String) -> Void)? = nil
    /// The day Add was opened on: a line with no day lands there.
    var capturedOn: LocalDay? = nil
    /// Called once the lines are filed, so the sheet that opened this one can close too.
    var filed: (() -> Void)? = nil
    @Environment(MiraSession.self) private var session
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var listener = SpeechListener()
    @State private var rows: [ReviewLine] = []

    /// Filed from here, so she checks each line; a page or Ask only takes the words.
    private var files: Bool { ontoPage == nil && askMira == nil }
    private var day: LocalDay { capturedOn ?? session.today }

    var body: some View {
        let things = files ? [] : heard
        let checking = files && !listener.isListening && !rows.isEmpty
        let going = rows.filter(\.isGoing).count
        VStack(spacing: 10) {
            ZStack {
                if listener.isListening {
                    ListeningRing(delay: 0)
                    ListeningRing(delay: 0.9)
                }
                // Smaller once she's checking, so the rows have the room.
                Orb(size: checking ? 44 : 84, breathes: listener.isListening)
            }
            .frame(width: checking ? 44 : 84, height: checking ? 44 : 84)
            .padding(.top, 8)
            if !checking { VoiceWave(still: !listener.isListening) }
            Text(listener.isListening ? "LISTENING…" : (things.isEmpty && !checking ? "SAY IT" : "MIRA HEARD"))
                .font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
            HStack(spacing: 2) {
                Text(listener.text.isEmpty ? (listener.problem ?? "") : listener.text)
                    .font(MiraTheme.Fonts.serifItalic(20))
                    .foregroundStyle(listener.problem != nil && listener.text.isEmpty ? MiraTheme.sub : MiraTheme.ink)
                if listener.isListening { Caret() }
            }
            .multilineTextAlignment(.center)
            .lineLimit(checking ? 3 : nil)
            .frame(maxWidth: 420, minHeight: checking ? 0 : 52)
            if checking {
                SheetRows(besides: 330, most: 420) {
                    ReviewRows(rows: $rows, inHand: false) { session.queries.readCaptured($0, on: day) }
                }
            }
            if !listener.isListening, !things.isEmpty {
                VStack(spacing: 8) {
                    ForEach(Array(things.enumerated()), id: \.element.id) { i, t in
                        HStack(alignment: .firstTextBaseline, spacing: 9) {
                            KindGlyph(t.glyph(today: session.today), size: 10).foregroundStyle(MiraTheme.ink)
                            // The guess goes under the title when both don't fit whole.
                            TitleRow(spacing: 6) {
                                EmojiTitle(t.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink).lineLimit(3)
                            } trailing: {
                                GuessChip(t.guess(today: session.today))
                            }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(MiraTheme.line))
                        .transition(.offset(y: 8).combined(with: .opacity))
                        .animation(MiraTheme.Motion.spring.delay(Double(i) * 0.15), value: things.count)
                    }
                }
            }
            // Wraps when large text makes two buttons wider than the sheet.
            FlowRow(spacing: 10) {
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
                        }
                    }
                    if checking {
                        Button(going == 1 ? "File 1 item" : "File \(going) items") { Typing.commit { file() } }
                            .buttonStyle(MiraButtonStyle(kind: .dark)).disabled(going == 0)
                    }
                    // Speech turned off: the button goes to Settings; no voice here: no button (UI 15).
                    if listener.denied {
                        #if os(iOS)
                        Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                            .buttonStyle(MiraButtonStyle(kind: .dark))
                        #endif
                    } else if !listener.unavailable {
                        Button(listener.text.isEmpty ? "Start listening" : "Say it again") { listener.start() }
                            .buttonStyle(MiraButtonStyle(kind: things.isEmpty && !checking ? .dark : .ghost))
                    }
                }
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(files ? .medium : .small)
        .sensoryFeedback(.start, trigger: listener.isListening)
        .onChange(of: listener.isListening) { readBack() }
        .onChange(of: listener.text) { readBack() }
        .onAppear { listener.start() }
        .onDisappear { listener.stop() }
    }

    private var heard: [CapturedThing] {
        let ctx = session.queries.parseContext(day: day)
        return VoiceSplitter.lines(listener.text).map { CapturedThing(parsed: RuleParser.parse($0, context: ctx)) }
    }

    /// Puts what was heard in rows once she stops. The last words can arrive a moment after that,
    /// so the rows follow them until she changes one.
    private func readBack() {
        guard files else { return }
        if listener.isListening || listener.text.isEmpty { rows = []; return }
        guard !rows.contains(where: \.touched) else { return }
        withAnimation(MiraTheme.Motion.spring) {
            rows = VoiceSplitter.lines(listener.text).map {
                ReviewLine(LineToFile(parsed: session.queries.readCaptured($0, on: day)), capturedOn: day)
            }
        }
    }

    private func file() {
        let (summary, undo) = session.commands.fileCaptured(rows.compactMap { $0.resolved() }, capturedOn: capturedOn, checked: true)
        session.show(Undo(summary.label, revert: undo.revert))
        dismiss()
        filed?()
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
    /// Speech Recognition is turned off for Mira in Settings.
    var denied = false
    /// No speech recogniser on this device or language.
    var unavailable = false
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
        SFSpeechRecognizer.requestAuthorization(Self.onAuthorization { [weak self] status in
            guard let self else { return }
            guard status == .authorized else {
                self.denied = status == .denied || status == .restricted
                self.problem = "Mira needs Speech Recognition on in Settings to hear you."
                return
            }
            self.begin()
        })
    }

    // Speech and the audio engine call these back off the main thread. Written inside this
    // @MainActor class, a closure is main-actor isolated and Swift 6 stops the app when one
    // runs anywhere else: tapping the mic crashed on a phone (build 13). So each is made here,
    // outside the actor, and hops to the main actor itself.

    /// The answer to the Speech Recognition ask, handed to `then` on the main actor.
    nonisolated static func onAuthorization(
        _ then: @escaping @MainActor @Sendable (SFSpeechRecognizerAuthorizationStatus) -> Void
    ) -> @Sendable (SFSpeechRecognizerAuthorizationStatus) -> Void {
        { status in Task { @MainActor in then(status) } }
    }

    /// The microphone's sound, fed to the request on the audio thread.
    nonisolated static func feeding(_ request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        { buffer, _ in request.append(buffer) }
    }

    /// What was heard so far and whether it's done, handed to `then` on the main actor.
    nonisolated static func onHeard(
        _ then: @escaping @MainActor @Sendable (_ said: String?, _ done: Bool) -> Void
    ) -> @Sendable (SFSpeechRecognitionResult?, (any Error)?) -> Void {
        { result, error in
            let said = result?.bestTranscription.formattedString
            let done = (result?.isFinal ?? false) || error != nil
            Task { @MainActor in then(said, done) }
        }
    }

    private func begin() {
        guard let recognizer, recognizer.isAvailable else {
            unavailable = recognizer == nil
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
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.feeding(request))
        engine.prepare()
        do { try engine.start() } catch {
            problem = "Mira can't hear a microphone here."
            input.removeTap(onBus: 0)
            return
        }
        isListening = true
        task = recognizer.recognitionTask(with: request, resultHandler: Self.onHeard { [weak self] said, done in
            guard let self else { return }
            if let said { self.text = said }
            if done { self.stop() }
        })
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
/// (a warm scan line passes over it), then lists what she found in the same rows as Parse, so each
/// can be put right first (question 5). File N items · Retake.
struct PhotoCaptureSheet: View {
    /// The day Add was opened on: a line with no day lands there.
    var capturedOn: LocalDay? = nil
    /// Called once the lines are filed, so the sheet that opened this one can close too.
    var filed: (() -> Void)? = nil
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var image: CGImage?
    @State private var reading = false
    @State private var rows: [ReviewLine] = []
    @State private var pick: PhotosPickerItem?
    @State private var camera = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
            if image == nil {
                Text("A page or a sticky note.").font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub).padding(.top, 4)
            }
            shot.frame(maxWidth: .infinity)
            if !rows.isEmpty {
                SheetRows(besides: 380, most: 420) {
                    ReviewRows(rows: $rows) { session.queries.readCaptured($0, on: day) }
                }
                .padding(.top, 10)
            }
            FlowRow(spacing: 10) {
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
                    let n = rows.filter(\.isGoing).count
                    if !rows.isEmpty {
                        Button(n == 1 ? "File 1 item" : "File \(n) items") { Typing.commit { file() } }
                            .buttonStyle(MiraButtonStyle(kind: .dark)).disabled(n == 0)
                    }
                    Button("Retake") { image = nil; rows = []; pick = nil }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                }
            }
            .padding(.top, 18)
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.medium)
        .sensoryFeedback(.success, trigger: rows.count)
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

    private var day: LocalDay { capturedOn ?? session.today }

    private var title: String {
        if image == nil { return "Photo of paper" }
        if reading { return "Reading your page…" }
        if rows.isEmpty { return "Mira couldn't read this one" }
        return rows.count == 1 ? "Mira found 1 thing" : "Mira found \(rows.count) things"
    }

    private var shot: some View {
        ZStack {
            LinearGradient(colors: [Color(miraHex: "#6B5A48"), Color(miraHex: "#4A3E33")], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFit().padding(10)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(["garden centre sat 11am", "ask sam re: budget", "bread recipe idea!"], id: \.self) { t in
                        Text(t).font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.handInk).ownWords()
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
        // Smaller once there are rows to check under it.
        .frame(width: rows.isEmpty ? 260 : 170, height: rows.isEmpty ? 200 : 120)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.top, 16)
        .accessibilityHidden(true)
    }

    private func read(_ data: Data) async {
        // Upright first: a portrait phone photo was read on its side (sweep 1).
        guard let cg = PlatformImage.cgImage(data) else { return }
        withAnimation(MiraTheme.Motion.ease) { image = cg; reading = true; rows = [] }
        let lines = (try? await TextRecognizer.lines(in: cg)) ?? []
        let found = lines.filter { $0.text.trimmingCharacters(in: .whitespaces).count > 1 }.map {
            ReviewLine(LineToFile(parsed: session.queries.readCaptured($0.text, on: day), legibility: $0.confidence), capturedOn: day)
        }
        withAnimation(MiraTheme.Motion.spring) { reading = false; rows = found }
    }

    private func file() {
        // Faint lines left as they are wait in Inbox to be typed out, as ink from the notebook does
        // (architect 11), and the toast says what went where (UI 10).
        let (summary, undo) = session.commands.fileCaptured(rows.compactMap { $0.resolved() }, capturedOn: capturedOn, checked: true)
        session.show(Undo(summary.label, revert: undo.revert))
        dismiss()
        filed?()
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
