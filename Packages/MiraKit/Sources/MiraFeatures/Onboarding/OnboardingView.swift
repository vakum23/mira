import SwiftUI
import UniformTypeIdentifiers
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

/// First launch: welcome, calendars, Health, nudges, (iPad) Pencil and handedness, an import
/// offer, then the first prompt and Mira's answer. On iPad the first prompt is handwritten; on
/// iPhone and Mac it's typed. Every step can be skipped and asked for again later in Settings.
public struct OnboardingView: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var step = 0
    @State private var first = ""
    @State private var reading = false
    @State private var unreadable = false
    @State private var found: [FoundLine] = []
    @State private var summary: FileSummary?
    @State private var importing = false
    @State private var imported: Int?
    #if canImport(PencilKit) && os(iOS)
    @State private var canvas = PKCanvasView()
    #endif
    let finish: () -> Void

    public init(finish: @escaping () -> Void) {
        self.finish = finish
    }

    private var steps: [Step] {
        var s: [Step] = [.welcome, .calendar, .health, .nudges]
        if Device.isPad { s.append(.pencil) }
        s += [.importOffer, .first, .answer]
        return s
    }

    enum Step { case welcome, calendar, health, nudges, pencil, importOffer, first, answer }

    struct FoundLine: Identifiable {
        let id = UUID()
        let text: String
        let mark: String
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Orb(size: 64)
            switch steps[min(step, steps.count - 1)] {
            case .welcome:
                title("Hello, I'm Mira.")
                text(Device.isPad
                     ? "Write freely with your Pencil. Tap Parse, and I'll file each line into tasks, events, habits and notes. No forms."
                     : "Write freely. Tap Parse, and I'll file each line into tasks, events, habits and notes. No forms.")
                primary("Begin") { next() }
            case .calendar:
                title("Your calendars")
                text("I can show your calendar events beside your plans. I read them where they are and never copy them.")
                primary("Connect calendars") { Task { await connections?.connectCalendar(); next() } }
                secondary("Not now") { next() }
            case .health:
                title("Health")
                text("Steps, sleep and mindful minutes can fill in your trackers and habits on their own.")
                primary("Connect Health") { Task { await connections?.connectHealth(); next() } }
                secondary("Not now") { next() }
            case .nudges:
                title("Nudges")
                text("A few gentle reminders a day, never in quiet hours. You choose which kinds in Settings.")
                primary("Allow nudges") { Task { _ = await connections?.nudges?.scheduler.requestAccess(); next() } }
                secondary("Not now") { next() }
            case .pencil:
                title("Write with Pencil")
                text("The notebook is yours to write in with Apple Pencil. Your finger scrolls; the Pencil writes.")
                ChoiceRow(title: "I write with my", options: [(.right, "Right hand"), (.left, "Left hand")],
                          selection: session.pref(\.handedness))
                primary("Continue") { next() }
            case .importOffer:
                title("Bring your lists")
                text("Export a list from Nebula, Reminders, Things or Todoist as a text or CSV file, and I'll read each line. They wait in Inbox for you to check.")
                if let imported {
                    Text(imported == 0 ? "I didn't find any lines in that file." : "Got \(imported). They're in your Inbox.")
                        .font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.accentInk)
                    primary("Continue") { next() }
                } else {
                    primary("Choose a file") { importing = true }
                    secondary("Not now") { next() }
                }
            case .first:
                title("What do you want to get done?")
                firstPrompt
            case .answer:
                answer
            }
            Spacer()
            HStack(spacing: 6) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule().fill(i == step ? MiraTheme.accent : MiraTheme.chip).frame(width: i == step ? 18 : 6, height: 6)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(32)
        .frame(maxWidth: Device.isPad ? 640 : 520, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MiraTheme.paper.ignoresSafeArea())
        .animation(MiraTheme.Motion.spring, value: step)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .commaSeparatedText, .text]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { imported = 0; return }
            let (count, undo) = session.commands.importLines(text)
            session.show(undo)
            imported = count
        }
    }

    // MARK: First prompt

    @ViewBuilder
    private var firstPrompt: some View {
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad {
            text("Write it here with your Pencil, one thing to a line. Like \"call the vet friday at 10am\".")
            ZStack(alignment: .topLeading) {
                PaperBackground()
                InkCanvas(canvas: canvas, ink: InkState(), drawing: nil, drawingPolicy: .anyInput) { _ in unreadable = false }
            }
            .frame(height: 280)
            .clipShape(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius).stroke(MiraTheme.line))
            .accessibilityLabel("Writing space")
            if unreadable {
                Text("I couldn't read that. Try writing a little larger.")
                    .font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.accentInk)
            }
            HStack(spacing: 10) {
                primary(reading ? "Reading…" : "Parse") { Task { await parseInk() } }
                    .disabled(reading)
                secondary("Clear") { canvas.drawing = PKDrawing(); unreadable = false }
                Spacer()
                secondary("Skip", action: done)
            }
        } else {
            typedPrompt
        }
        #else
        typedPrompt
        #endif
    }

    @ViewBuilder
    private var typedPrompt: some View {
        text("Write one thing, like \"call the vet friday at 10am\".")
        PlainField(placeholder: "One thing", text: $first, submit: { Task { await parseTyped() } })
        if unreadable {
            Text("Write a few words and I'll file them.")
                .font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.accentInk)
        }
        HStack(spacing: 10) {
            primary(reading ? "Reading…" : "Add it") { Task { await parseTyped() } }
                .disabled(reading)
            Spacer()
            secondary("Skip", action: done)
        }
    }

    // MARK: Mira's answer

    @ViewBuilder
    private var answer: some View {
        title(found.isEmpty ? "Your planner is ready" : "Here's what I found")
        if found.isEmpty {
            text("Everything I filed is waiting in your Inbox.")
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(found) { line in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(line.text).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                        if !line.mark.isEmpty { PencilMark(text: PencilMark.label(line.mark)) }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            if let summary {
                text(summary.inInbox > 0
                     ? "\(summary.label). I put what I wasn't sure about in your Inbox, so you can check it."
                     : "It's on your planner, with today's page saved in your notebook.")
            }
        }
        primary(Device.isPad ? "Open my notebook" : "Open my planner", action: done)
    }

    // MARK: Actions

    #if canImport(PencilKit) && os(iOS)
    private func parseInk() async {
        guard !canvas.drawing.strokes.isEmpty else { unreadable = true; return }
        reading = true
        defer { reading = false }
        let today = session.today
        let page = session.commands.page(for: today)
        // Add to whatever is already on today's page, so nothing written there is lost.
        var drawing = (page.drawing.flatMap { try? PKDrawing(data: $0) }) ?? PKDrawing()
        drawing.append(canvas.drawing)
        session.commands.setDrawing(drawing.dataRepresentation(), on: page)
        await fileFirst(page: page, day: today)
    }
    #endif

    private func parseTyped() async {
        let text = first.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { unreadable = true; return }
        reading = true
        defer { reading = false }
        let today = session.today
        let page = session.commands.page(for: today)
        _ = session.commands.appendLine(text, to: page)
        await fileFirst(page: page, day: today)
    }

    private func fileFirst(page: Page, day: LocalDay) async {
        let before = Set((page.lines ?? []).map(\.id))
        let (result, undo) = await PageParser.parse(page, day: day, session: session)
        session.changed()
        session.show(undo)
        let lines = (page.lines ?? []).filter { !before.contains($0.id) }.sorted { $0.order < $1.order }
        guard !lines.isEmpty else { unreadable = true; return }
        found = lines.map { FoundLine(text: $0.text, mark: $0.mark) }
        summary = result
        next()
    }

    private func title(_ s: String) -> some View {
        Text(s).font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
    }

    private func text(_ s: String) -> some View {
        Text(s).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
    }

    private func primary(_ label: String, action: @escaping () -> Void) -> some View {
        Button(label, action: action).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
    }

    private func secondary(_ label: String, action: @escaping () -> Void) -> some View {
        Button(label, action: action).buttonStyle(MiraButtonStyle(kind: .ghost))
    }

    private func next() { step += 1 }

    private func done() {
        session.preferences.finishedOnboarding = true
        finish()
    }
}
