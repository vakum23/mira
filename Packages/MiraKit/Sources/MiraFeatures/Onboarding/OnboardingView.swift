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

/// First launch, drawn from the prototype (`system.js` onboarding): a warm glow that moves per
/// step, the wordmark, progress dashes and "Skip to Today". Welcome with Sign in with Apple →
/// Bring your calendar? → Apple Health? → (iPad) which hand → Coming from somewhere? → What do
/// you want to get done? (handwritten on iPad) → "I found N things." beside your first planner.
public struct OnboardingView: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var step = 0
    @State private var typed = ""
    @State private var sample = false
    @State private var reading = false
    @State private var unreadable = false
    @State private var found: [(group: Bucket, title: String)] = []
    @State private var calendarOn = false
    @State private var healthOn = false
    /// Asked and answered "no" (or nothing to read): the step says Continue instead of a
    /// button that would do nothing a second time.
    @State private var calendarAsked = false
    @State private var healthAsked = false
    /// What was read on "Show me", and what it was read from: Back then "Show me" again with
    /// the same words moves on instead of filing everything twice.
    @State private var lastRead: (input: String, undo: Undo)?
    @State private var health: [HealthMetric: Double] = [:]
    @State private var importing = false
    @State private var importSource: String?
    @State private var imported: Int?
    #if canImport(PencilKit) && os(iOS)
    @State private var canvas = PKCanvasView()
    #endif
    @Environment(\.horizontalSizeClass) private var sizeClass
    let finish: () -> Void

    public init(finish: @escaping () -> Void) {
        self.finish = finish
    }

    enum Step { case welcome, calendar, health, weather, pencil, importOffer, prompt, answer }
    enum Bucket: String, CaseIterable { case today = "Today", week = "This week", year = "This year", someday = "Someday" }

    private var steps: [Step] {
        var s: [Step] = [.welcome, .calendar, .health]
        if connections?.sky != nil { s.append(.weather) }
        if Device.isPad { s.append(.pencil) }
        return s + [.importOffer, .prompt, .answer]
    }

    private var current: Step { steps[min(step, steps.count - 1)] }
    private var phone: Bool { sizeClass == .compact && !Device.isMac }

    /// Where the warm glow sits for each step.
    private var glow: UnitPoint {
        [UnitPoint(x: 0.18, y: 0.22), .init(x: 0.78, y: 0.18), .init(x: 0.7, y: 0.72), .init(x: 0.24, y: 0.7),
         .init(x: 0.5, y: 0.2), .init(x: 0.82, y: 0.5), .init(x: 0.5, y: 0.6), .init(x: 0.3, y: 0.3)][step % 8]
    }

    public var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(spacing: 14) { stepBody }
                    .multilineTextAlignment(current == .answer ? .leading : .center)
                    .frame(maxWidth: current == .answer ? 980 : 560)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, phone ? 22 : 40)
                    .padding(.vertical, 10)
                    .id(step)
                    .transition(.asymmetric(insertion: .offset(y: 22).combined(with: .opacity), removal: .opacity))
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.center, for: .alignment)
            footer
        }
        .background {
            ZStack {
                MiraTheme.paper
                RadialGradient(colors: [Color(red: 244 / 255, green: 200 / 255, blue: 130 / 255).opacity(0.55), .clear],
                               center: glow, startRadius: 0, endRadius: 520)
                RadialGradient(colors: [Color(red: 200 / 255, green: 190 / 255, blue: 240 / 255).opacity(0.25), .clear],
                               center: UnitPoint(x: 0.8, y: 0.9), startRadius: 0, endRadius: 460)
            }
            .animation(.easeInOut(duration: 1), value: step)
            .ignoresSafeArea()
        }
        .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.8), value: step)
        .sensoryFeedback(.selection, trigger: step)
        // "Replay the welcome" with everything already connected says so from the start.
        .task {
            calendarOn = connections?.calendar.hasAccess ?? false
            await connections?.refreshHealth()
            healthOn = connections?.healthConnected == true
            if healthOn { health = await healthValues() }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .commaSeparatedText, .text]) { result in
            guard case .success(let url) = result else { importSource = nil; return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { imported = 0; return }
            let (count, undo) = session.commands.importLines(text, csv: url.pathExtension.lowercased() == "csv")
            session.show(undo)
            withAnimation(MiraTheme.Motion.spring) { imported = count }
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack(spacing: 14) {
            Group {
                if step > 0 {
                    Button { step -= 1 } label: {
                        HStack(spacing: 3) { LineIcon(.chevL, size: 15); Text("Back") }
                            .font(Font.custom("Inter", size: 13.5, relativeTo: .callout).weight(.medium))
                            .foregroundStyle(MiraTheme.sub)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("mira").font(Font.custom("Fraunces", size: 24, relativeTo: .title2).italic().weight(.medium))
                        .foregroundStyle(MiraTheme.ink)
                }
            }
            .frame(minWidth: 90, alignment: .leading)
            Spacer()
            HStack(spacing: 6) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule()
                        .fill(i < step ? MiraTheme.accent2 : i == step ? MiraTheme.accent : MiraTheme.line)
                        .frame(width: i == step ? (phone ? 28 : 40) : (phone ? 14 : 22), height: 4)
                }
            }
            .animation(MiraTheme.Motion.pop, value: step)
            .accessibilityElement()
            .accessibilityLabel("Step \(step + 1) of \(steps.count)")
            Spacer()
            Button(current == .answer ? "" : "Skip to Today", action: done)
                .font(Font.custom("Inter", size: phone ? 12 : 13, relativeTo: .callout).weight(.medium))
                .foregroundStyle(MiraTheme.accent)
                .buttonStyle(.plain)
                .fixedSize()
                .frame(minWidth: phone ? 0 : 90, alignment: .trailing)
                .opacity(current == .answer ? 0 : 1)
        }
        .padding(.horizontal, phone ? 20 : 32)
        .padding(.top, phone ? 14 : 22)
        .frame(minHeight: 60)
    }

    @ViewBuilder
    private var footer: some View {
        let buttons = Group {
            switch current {
            case .welcome:
                EmptyView()
            case .calendar:
                if !calendarOn && !calendarAsked { secondary("Not now") { next() } }
                primary(calendarOn || calendarAsked ? "Continue" : "Connect calendar") {
                    if calendarOn || calendarAsked { next() } else { Task { await connectCalendar() } }
                }
            case .health:
                if !healthOn && !healthAsked { secondary("Not now") { next() } }
                primary(healthOn || healthAsked ? "Continue" : "Allow Health") {
                    if healthOn || healthAsked { next() } else { Task { await connectHealth() } }
                }
            case .weather:
                let on = connections?.sky?.canRead == true
                if !on { secondary("Not now") { next() } }
                primary(on ? "Continue" : "Show the weather") {
                    if on { next() } else {
                        Task {
                            await connections?.connectSky()
                            next()
                        }
                    }
                }
            case .pencil:
                primary("Continue") { next() }
            case .importOffer:
                if imported == nil { secondary("Start fresh") { next() } }
                primary("Continue") { next() }
            case .prompt:
                primary(reading ? "Reading…" : "Show me", icon: .chevR) { Task { await readPrompt() } }
                    .disabled(reading)
            case .answer:
                primary("Open Today", icon: .chevR, action: done)
            }
        }
        Group {
            if phone {
                VStack(spacing: 10) { buttons }.padding(.horizontal, 22).padding(.bottom, 24)
            } else {
                HStack(spacing: 10) { buttons }.padding(.horizontal, 32).padding(.bottom, 34)
            }
        }
        .frame(minHeight: 76)
    }

    // MARK: Steps

    @ViewBuilder
    private var stepBody: some View {
        switch current {
        case .welcome:
            ZStack {
                Ripples(size: phone ? 92 : 112)
                Orb(size: phone ? 92 : 112)
            }
            .padding(.top, 40)
            .padding(.bottom, 64)
            kicker("Welcome")
            heading("Hello, I’m Mira.")
            lede("One calm place for your plans and pages.")
            AppleSignInButton(width: phone ? nil : 280) {
                Task { try? await Task.sleep(for: .seconds(0.6)); next() }
            }
            .frame(maxWidth: phone ? .infinity : nil)
            if session.preferences.appleUserID != nil {
                primary("Continue") { next() }.padding(.top, 4)
            } else {
                // Sign in can fail on a test device; she can still set up and sign in later in Settings.
                Button("Not now") { next() }.buttonStyle(MiraButtonStyle(kind: .link)).fixedSize()
            }
        case .calendar:
            kicker("Optional")
            heading("Bring your calendar?")
            MiniWeek(on: calendarOn, today: session.today, events: weekEvents)
                .padding(.top, 6)
            if calendarOn {
                HStack(spacing: 6) {
                    LineIcon(.check, size: 14)
                    Text(calendarNames)
                }
                .font(Font.custom("Inter", size: 13, relativeTo: .footnote))
                .foregroundStyle(MiraTheme.accentInk)
                .transition(.opacity)
            }
        case .health:
            kicker("Optional")
            heading("Apple Health?")
            lede("Steps, sleep and mindful minutes.")
            HStack(spacing: 28) {
                HealthRing(label: "Steps", value: healthOn ? health[.steps].map { $0.formatted(.number.precision(.fractionLength(0))) } : nil,
                           color: Color(miraHex: "#E06A9B"), progress: healthOn ? min(1, (health[.steps] ?? 0) / 15000) : 0, delay: 0)
                HealthRing(label: "Sleep", value: healthOn ? health[.sleepMinutes].map { "\(Int($0) / 60)h \(Int($0) % 60)m" } : nil,
                           color: Color(miraHex: "#8776C9"), progress: healthOn ? min(1, (health[.sleepMinutes] ?? 0) / 480) : 0, delay: 0.15)
                HealthRing(label: "Mindful", value: healthOn ? health[.mindfulMinutes].map { "\(Int($0)) min" } : nil,
                           color: Color(miraHex: "#4C9E90"), progress: healthOn ? min(1, (health[.mindfulMinutes] ?? 0) / 20) : 0, delay: 0.3)
            }
            .padding(.top, 8)
        case .weather:
            kicker("Optional")
            heading("The weather on Today?")
            lede("Mira uses your rough location for the weather and sunset. It stays on this device.")
        case .pencil:
            kicker("This iPad")
            heading("Which hand holds the Pencil?")
            HStack(spacing: 18) {
                HandChoice(hand: .left, isOn: session.preferences.handedness == .left) { session.preferences.handedness = .left }
                HandChoice(hand: .right, isOn: session.preferences.handedness == .right) { session.preferences.handedness = .right }
            }
            .padding(.top, 8)
        case .importOffer:
            kicker("Optional")
            heading("Coming from somewhere?")
            lede("Bring your lists with you.")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                // What the import really does: each line of a text or CSV export lands in Inbox
                // (it promised due dates, projects and labels, QA Dec 19).
                ForEach([("Nebula", "A text export"), ("Reminders", "A list shared as text"),
                         ("Things", "A text export"), ("Todoist", "A CSV export")], id: \.0) { name, sub in
                    ImportTile(name: name, sub: sub, isOn: importSource == name,
                               done: importSource == name ? imported : nil) {
                        importSource = name
                        imported = nil
                        importing = true
                    }
                }
            }
            .padding(.top, 4)
            if importSource != nil && imported == nil && !importing {
                PencilNote("Export a text or CSV file from \(importSource ?? "the app"), then pick it here.", size: 17)
            }
        case .prompt:
            heading("What do you want to get done?")
            prompt.padding(.top, 8)
            Button(Device.isPad ? "Write a sample for me" : "Use a sample") {
                withAnimation(MiraTheme.Motion.ease) { sample = true; typed = Self.sample }
            }
            .buttonStyle(MiraButtonStyle(kind: .link)).fixedSize()
            if unreadable {
                PencilNote(Device.isPad ? "I couldn't read that. Try writing a little larger." : "Write a few words and I'll sort them.", size: 18)
            }
        case .answer:
            answer
        }
    }

    // MARK: Prompt

    static let hints = ["today", "this week", "this year", "someday"]
    static let sample = "cat food for nebula today\nvenue shortlist this week\nfinish the of all the stars draft this year\nopen the social club by march\nlearn to dj someday\npuerto rico trip in january"

    @ViewBuilder
    private var prompt: some View {
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad {
            ZStack(alignment: .topLeading) {
                PaperBackground(lineHeight: 52)
                Rectangle().fill(MiraTheme.margin).frame(width: 1.5).padding(.leading, 44)
                if sample {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(typed.split(separator: "\n").enumerated()), id: \.offset) { i, line in
                            Text(line).font(MiraTheme.Fonts.hand(30)).foregroundStyle(Color.miraNavy)
                                .frame(height: 52, alignment: .bottomLeading)
                                .writeIn(delay: Double(i) * 0.35, duration: 0.9)
                        }
                    }
                    .padding(.leading, 60)
                    .padding(.top, 30)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Self.hints, id: \.self) { h in
                            Text(h).font(MiraTheme.Fonts.hand(26)).foregroundStyle(Color(red: 160 / 255, green: 140 / 255, blue: 120 / 255).opacity(0.32))
                                .frame(height: 52, alignment: .bottomLeading)
                        }
                    }
                    .padding(.leading, 58)
                    .padding(.top, 28)
                    .allowsHitTesting(false)
                    InkCanvas(canvas: canvas, ink: InkState(), drawing: nil, drawingPolicy: .anyInput) { _ in unreadable = false }
                }
            }
            .frame(height: max(300, sample ? CGFloat(typed.split(separator: "\n").count) * 52 + 56 : 0))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .miraCardShadow()
            .accessibilityLabel("Writing space")
        } else {
            typedPrompt
        }
        #else
        typedPrompt
        #endif
    }

    private var typedPrompt: some View {
        TextField(Self.hints.map { $0 + "…" }.joined(separator: "\n"), text: $typed, axis: .vertical)
            .lineLimit((phone ? 5 : 6)...10)
            .font(MiraTheme.Fonts.serif(18))
            .foregroundStyle(MiraTheme.ink)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(MiraTheme.line))
            .miraCardShadow()
    }

    // MARK: Answer

    private var answer: some View {
        let groups = Bucket.allCases.map { g in (g, found.filter { $0.group == g }.map(\.title)) }.filter { !$0.1.isEmpty }
        let todayFirst = found.first { $0.group == .today }?.title
        let layout = phone ? AnyLayout(VStackLayout(alignment: .leading, spacing: 28)) : AnyLayout(HStackLayout(alignment: .center, spacing: 40))
        return layout {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) { Orb(size: 22); Text("Mira") }
                    .font(Font.custom("Inter", size: 13, relativeTo: .footnote).weight(.semibold))
                    .foregroundStyle(MiraTheme.accentInk)
                Text(found.isEmpty ? "Your planner is ready." : "I found \(found.count) thing\(found.count == 1 ? "" : "s").")
                    .font(MiraTheme.Fonts.serifItalic(phone ? 32 : 46))
                    .foregroundStyle(MiraTheme.ink)
                LazyVGrid(columns: [GridItem(.flexible(), alignment: .topLeading), GridItem(.flexible(), alignment: .topLeading)],
                          alignment: .leading, spacing: 16) {
                    ForEach(Array(groups.enumerated()), id: \.offset) { gi, pair in
                        VStack(alignment: .leading, spacing: 6) {
                            kicker(pair.0.rawValue)
                            ForEach(Array(pair.1.enumerated()), id: \.offset) { i, t in
                                HStack(spacing: 8) {
                                    KindGlyph(pair.0 == .year ? .event : .task, size: 10).foregroundStyle(MiraTheme.sub)
                                    Text(t).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                                }
                                .rise(delay: 0.35 + Double(gi * 2 + i) * 0.12)
                            }
                        }
                    }
                }
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 12) {
                kicker("Your first planner")
                FirstPlanner(today: session.today, items: session.queries.items(on: session.today), firstTask: todayFirst)
                    .rise(delay: 0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Pieces

    private func kicker(_ s: String) -> some View {
        Text(s.uppercased()).font(Font.custom("Inter", size: 10.5, relativeTo: .caption2).weight(.bold))
            .tracking(1.5).foregroundStyle(MiraTheme.faint)
    }

    private func heading(_ s: String) -> some View {
        Text(s).font(MiraTheme.Fonts.serifItalic(phone ? 32 : 46)).foregroundStyle(MiraTheme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func lede(_ s: String) -> some View {
        Text(s).font(Font.custom("Inter", size: phone ? 14.5 : 15.5, relativeTo: .body)).foregroundStyle(MiraTheme.sub)
            .lineSpacing(4).frame(maxWidth: 460).fixedSize(horizontal: false, vertical: true)
    }

    private func primary(_ label: String, icon: MiraIcon? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(label)
                if let icon { LineIcon(icon, size: 15) }
            }
            .font(Font.custom("Inter", size: 15, relativeTo: .body).weight(.semibold))
            .foregroundStyle(MiraTheme.paper)
            .padding(.horizontal, 26)
            .frame(maxWidth: phone ? .infinity : nil, minHeight: 46)
            .background(MiraTheme.dark, in: Capsule())
        }
        .buttonStyle(PressScale())
        .keyboardShortcut(.defaultAction)
    }

    private func secondary(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Font.custom("Inter", size: 15, relativeTo: .body).weight(.semibold))
                .foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 26)
                .frame(maxWidth: phone ? .infinity : nil, minHeight: 46)
                .overlay(Capsule().strokeBorder(MiraTheme.line))
                .contentShape(Capsule())
        }
        .buttonStyle(PressScale())
    }

    // MARK: Data for the steps

    private var weekEvents: [CalendarEvent] {
        guard calendarOn, let c = connections?.calendar else { return [] }
        let start = session.today.adding(days: -session.today.weekday.rawValue)
        return c.events(from: start, through: start.adding(days: 6))
    }

    private var calendarNames: String {
        let names = connections?.calendar.calendars().map(\.title) ?? []
        return names.isEmpty ? "Calendar connected" : names.prefix(3).joined(separator: ", ")
    }

    private func connectCalendar() async {
        await connections?.connectCalendar()
        withAnimation(MiraTheme.Motion.ease) {
            calendarOn = connections?.calendar.hasAccess ?? false
            calendarAsked = true
        }
        if !calendarOn { next() }
    }

    private func healthValues() async -> [HealthMetric: Double] {
        var values: [HealthMetric: Double] = [:]
        for m in HealthMetric.allCases {
            if let v = await connections?.health.value(m, on: session.today) { values[m] = v }
        }
        return values
    }

    private func connectHealth() async {
        await connections?.connectHealth()
        health = await healthValues()
        // On only when Health really answered yes (not on a Mac, not after a no).
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2)) {
            healthOn = connections?.healthConnected == true
            healthAsked = true
        }
    }

    // MARK: Actions

    private func readPrompt() async {
        // Same words as last time (she went Back, then Show me): nothing new to read.
        var input = sample ? "sample" : typed
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad && !sample { input = "ink \(canvas.drawing.dataRepresentation().hashValue)" }
        #endif
        if let last = lastRead, last.input == input, !found.isEmpty { next(); return }
        // Different words: take back what the first read filed, then read again.
        if let last = lastRead { try? last.undo.revert(); session.changed(); lastRead = nil }
        reading = true
        defer { reading = false }
        let today = session.today
        // Nothing to read: say so before making a page (each empty try used to add one).
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad && !sample && canvas.drawing.strokes.isEmpty { unreadable = true; return }
        #endif
        if !(Device.isPad && !sample) && typedLines.isEmpty { unreadable = true; return }
        // Her first page: today's, or a fresh one when today's already holds writing. Every
        // step is kept in one Undo, so going Back and reading new words takes back the page
        // and its words too, not just what was filed (QA, Dec 19: a stray page was left).
        var steps: [Undo] = []
        var page = session.commands.page(for: today)
        if !(page.lines ?? []).isEmpty || !(page.typedText ?? "").isEmpty || page.drawing != nil {
            let (fresh, made) = session.commands.newPage(on: today, paper: session.preferences.paper.rawValue)
            page = fresh
            steps.append(made)
        }
        let before = Set((page.lines ?? []).map(\.id))
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad && !sample {
            // Add to whatever is already on today's page, so nothing written there is lost.
            var drawing = (page.drawing.flatMap { try? PKDrawing(data: $0) }) ?? PKDrawing()
            drawing.append(canvas.drawing)
            steps.append(session.commands.replaceDrawing(drawing.dataRepresentation(), on: page))
        } else {
            steps += appendTyped(to: page)
        }
        #else
        steps += appendTyped(to: page)
        #endif
        let (_, parsed) = await PageParser.parse(page, day: today, session: session)
        session.changed()
        session.show(parsed)
        lastRead = (input, Undo.combined(parsed.message, steps + [parsed]))
        let lines = (page.lines ?? []).filter { !before.contains($0.id) }.sorted { $0.order < $1.order }
        guard !lines.isEmpty else { unreadable = true; return }
        found = lines.map { line in
            let e = line.entry
            let source = line.text.replacingOccurrences(of: "✎ ", with: "")
            return (group(for: e?.day, source: source), Self.strip(e?.title ?? source))
        }
        next()
    }

    /// Typed lines (or the sample) go onto today's page, in her hand on iPad.
    private var typedLines: [String] {
        typed.split(whereSeparator: { $0 == "\n" || $0 == ";" })
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private func appendTyped(to page: Page) -> [Undo] {
        typedLines.prefix(10).map { session.commands.appendLine(Device.isPad ? "✎ " + $0 : $0, to: page) }
    }

    /// Her words first, as the prototype sorts them; then the day Mira read.
    private func group(for day: LocalDay?, source: String) -> Bucket {
        let lower = source.lowercased()
        func has(_ words: [String]) -> Bool { words.contains { lower.range(of: "\\b\($0)\\b", options: .regularExpression) != nil } }
        if has(["someday", "one day", "eventually"]) { return .someday }
        if has(["today", "tonight", "now"]) { return .today }
        if has(["this week", "this wk", "tomorrow", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]) { return .week }
        if has(["this year", "by march", "in january"]) { return .year }
        guard let day else {
            return has(["year", "finish", "launch", "open", "draft", "trip", "january", "february", "march", "april", "may", "june"]) ? .year : .someday
        }
        let gap = session.today.days(until: day)
        if gap <= 0 { return .today }
        if gap < 7 { return .week }
        if gap < 366 { return .year }
        return .someday
    }

    /// The sorting words come off the title, since the group already says them.
    static func strip(_ title: String) -> String {
        var t = title.replacingOccurrences(of: "\\b(today|tonight|this week|this wk|this year|someday|by march|in january)\\b",
                                           with: "", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        // A date Mira took off can leave its little word behind: "trip in".
        t = t.replacingOccurrences(of: "\\s+(in|by|on|at|for)$", with: "", options: [.regularExpression, .caseInsensitive])
        return t.isEmpty ? title : t
    }

    private func next() { if step < steps.count - 1 { step += 1 } }

    private func done() {
        Task { _ = await connections?.nudges?.scheduler.requestAccess() }
        session.preferences.finishedOnboarding = true
        finish()
        let first = session.preferences.name?.split(separator: " ").first.map(String.init)
        session.toasts.show(message: first.map { "Welcome, \($0)" } ?? "Welcome to Mira")
    }
}

// MARK: - Step art

/// Three rings rippling out from the welcome orb.
private struct Ripples: View {
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion || MiraTheme.Motion.still)) { t in
            let s = t.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let p = ((s + Double(i) * 1.2).truncatingRemainder(dividingBy: 3.6)) / 3.6
                    Circle().strokeBorder(Color(red: 232 / 255, green: 170 / 255, blue: 80 / 255).opacity(0.5 * (1 - p)), lineWidth: 1.5)
                        .frame(width: size * (1 + p * 0.5), height: size * (1 + p * 0.5))
                }
            }
        }
        .frame(width: size * 1.5, height: size * 1.5)
        .accessibilityHidden(true)
    }
}

/// The week that fills with events once the calendar is connected.
private struct MiniWeek: View {
    let on: Bool
    let today: LocalDay
    let events: [CalendarEvent]

    var body: some View {
        let start = today.adding(days: -today.weekday.rawValue)
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let day = start.adding(days: i)
                let isToday = day == today
                VStack(spacing: 4) {
                    Text(["M", "T", "W", "T", "F", "S", "S"][day.weekday.rawValue])
                        .font(Font.custom("Inter", size: 10, relativeTo: .caption2).weight(.bold)).foregroundStyle(MiraTheme.faint)
                    Text("\(day.day)").font(MiraTheme.Fonts.serif(20)).foregroundStyle(isToday ? MiraTheme.accent : MiraTheme.ink)
                    ForEach(Array(events.filter { $0.day == day }.prefix(3).enumerated()), id: \.offset) { k, e in
                        Text(e.title)
                            .font(Font.custom("Inter", size: 9.5, relativeTo: .caption2).weight(.medium))
                            .foregroundStyle(MiraTheme.accentInk)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                            .padding(.horizontal, 3).padding(.vertical, 3)
                            .frame(maxWidth: .infinity)
                            .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 6))
                            .opacity(on ? 1 : 0)
                            .offset(y: on ? 0 : -10)
                            .animation(MiraTheme.Motion.pop.delay(0.1 + Double(i) * 0.07 + Double(k) * 0.1), value: on)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 124)
                .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay { if isToday { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(MiraTheme.accent, lineWidth: 1.5) } }
                .miraCardShadow()
            }
        }
    }
}

private struct HealthRing: View {
    let label: String
    let value: String?
    let color: Color
    let progress: Double
    let delay: Double
    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(color.opacity(0.18), lineWidth: 7)
                Circle().trim(from: 0, to: progress)
                    .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2).delay(delay), value: progress)
            }
            .frame(width: 60, height: 60)
            .padding(7)
            Text(value ?? "—").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
            Text(label).font(Font.custom("Inter", size: 11.5, relativeTo: .caption)).foregroundStyle(MiraTheme.sub)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct HandChoice: View {
    let hand: Preferences.Handedness
    let isOn: Bool
    let action: () -> Void
    @State private var drawn: CGFloat = 0

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack(alignment: hand == .right ? .topLeading : .topTrailing) {
                    PaperBackground(lineHeight: 24)
                    VStack(spacing: 5) {
                        ForEach(["#2E3A5A", "#D18A26", "#C2577A"], id: \.self) { Circle().fill(Color(miraHex: $0)).frame(width: 12, height: 12) }
                    }
                    .padding(6)
                    .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 12))
                    .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.4), radius: 6, y: 4)
                    .padding(10)
                    Scribble().trim(from: 0, to: drawn)
                        .stroke(Color.miraNavy, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 120, height: 30)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .offset(y: 15)
                }
                .frame(width: 220, height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay { if isOn { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(MiraTheme.accent, lineWidth: 2.5) } }
                .miraCardShadow()
                Text(hand == .left ? "Left hand" : "Right hand")
                    .font(MiraTheme.Fonts.serifItalic(17))
                    .foregroundStyle(isOn ? MiraTheme.ink : MiraTheme.sub)
            }
        }
        .buttonStyle(PressScale())
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
        .onChange(of: isOn, initial: true) { _, on in
            drawn = 0
            if on { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.4).delay(0.2)) { drawn = 1 } }
        }
    }
}

private struct Scribble: Shape {
    func path(in r: CGRect) -> Path {
        let s = r.width / 120
        var p = Path()
        p.move(to: CGPoint(x: 4 * s, y: 20 * s))
        let pts: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (14, 6, 22, 6, 24, 18), (26, 30, 34, 26, 40, 14), (46, 2, 50, 4, 56, 18),
            (62, 32, 70, 24, 76, 12), (82, 0, 90, 8, 96, 20)]
        for q in pts {
            p.addCurve(to: CGPoint(x: q.4 * s, y: q.5 * s), control1: CGPoint(x: q.0 * s, y: q.1 * s), control2: CGPoint(x: q.2 * s, y: q.3 * s))
        }
        p.addLine(to: CGPoint(x: 112 * s, y: 14 * s))
        return p
    }
}

private struct ImportTile: View {
    let name: String
    let sub: String
    let isOn: Bool
    let done: Int?
    let action: () -> Void
    @State private var fill: CGFloat = 0

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name + (done != nil && done! > 0 ? " ✓" : "")).font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
                Text(done.map { $0 == 0 ? "No lines in that file" : "\($0) \($0 == 1 ? "line" : "lines") · waiting in Inbox" } ?? sub)
                    .font(Font.custom("Inter", size: 12.5, relativeTo: .footnote)).foregroundStyle(MiraTheme.sub)
                if isOn {
                    GeometryReader { g in
                        Capsule().fill(MiraTheme.line)
                            .overlay(alignment: .leading) { Capsule().fill(MiraTheme.accent).frame(width: g.size.width * (done != nil ? 1 : fill)) }
                    }
                    .frame(height: 4)
                    .padding(.top, 6)
                    .onAppear { withAnimation(.easeInOut(duration: 1.2)) { fill = 0.6 } }
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay { if isOn { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MiraTheme.accent, lineWidth: 2) } }
            .miraCardShadow()
        }
        .buttonStyle(PressScale())
    }
}

/// "Your first planner": today's page with its times, a now line and the first thing she wrote.
private struct FirstPlanner: View {
    let today: LocalDay
    let items: [DayItem]
    let firstTask: String?

    var body: some View {
        let timed = items.filter { $0.startMinute != nil }.sorted { ($0.startMinute ?? 0) < ($1.startMinute ?? 0) }.prefix(4)
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(today.date().formatted(.dateTime.weekday(.wide))).font(MiraTheme.Fonts.serifItalic(24)).foregroundStyle(MiraTheme.ink)
                Text(today.date().formatted(.dateTime.month(.abbreviated).day())).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
            }
            .padding(.leading, -54)
            .padding(.bottom, 8)
            ForEach(Array(timed.enumerated()), id: \.offset) { i, item in
                HStack(spacing: 10) {
                    Text(Labels.time(minute: item.startMinute ?? 0).replacingOccurrences(of: " AM", with: "").replacingOccurrences(of: " PM", with: ""))
                        .font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.medium))
                        .foregroundStyle(MiraTheme.faint)
                        .frame(width: 44, alignment: .leading)
                        .padding(.leading, -56)
                    Text(item.title).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                }
                .frame(height: 34)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
                .rise(delay: 1 + Double(i) * 0.12)
            }
            if timed.isEmpty {
                PencilNote("Nothing timed yet. Your day starts here.", size: 18).frame(height: 34)
            }
            if let firstTask {
                HStack(spacing: 8) {
                    KindGlyph(.task, size: 10).foregroundStyle(MiraTheme.sub)
                    Text(firstTask).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 10))
                .padding(.top, 10)
                .pop(on: true)
            }
        }
        .padding(EdgeInsets(top: 16, leading: 72, bottom: 18, trailing: 18))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .leading) {
            Rectangle().fill(MiraTheme.margin).frame(width: 1.5).padding(.leading, 60)
        }
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.25), radius: 20, y: 14)
    }
}
