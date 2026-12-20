# Mac app (MiraMac): designer, UI and architect review (Dec 19)

Scope: project.yml (MiraMac, MiraMacUITests), App/Mira/MiraApp.swift (`#if os(macOS)`), App/MiraMac,
App/MiraMacUITests, RootView's Mac shell (`MacTitleBar`), and every `os(macOS)` / `canImport(AppKit)` /
`Device.isMac` branch under Packages/MiraKit/Sources. Prototype: js/shell.js:53-57 (mac branch),
css/shell.css:69-86 and 115-122, js/core.js:159 and 192-201, shots `mac-*.png`.
Package paths below are relative to Packages/MiraKit/Sources/.

Already sent, so not repeated here: Mac handwriting never drawn (notebook-architect 3); Health step and
Connect Health do nothing on Mac (settings-ui 4, settings-architect 9); layouts rebuild and close sheets when
the window crosses 900 pt (today-ui 1, inbox-ui 9); Calendar ←/→ keys, Calendar drag and drop, and the
Calendar refusal text written for iPhone (calendar-ui 7, 13, 15; settings-ui 4 for `OffInSettings` on Calendars/Location); Search autofocus only on Mac (ask-search 11);
Nebula duplicates across devices (settings-architect 11); per-device preferences (settings-architect 4).

## Design

1. [Medium] The "‹ Today" back link shows on the Mac, but the prototype shows it only on touch devices
   Where: MiraFeatures/Root/RootView.swift:285-299 (`content`: back link whenever the place is Inbox, Search
   or Settings, on every device; Mac inset 36). Prototype components.js:80 (`noBar && ctx.touch`),
   core.js:169 (`touch: d !== 'mac'`); shot mac-mid-_settings.png (no back link; the title bar shows where you are).
   Now: Inbox, Search and Settings on the Mac open with a grey "‹ Today" above the page title.
   Should: no back link on the Mac. The title bar's raised word, the ringed Inbox button and the ringed monogram
   already show where you are, and Esc can stay as a menu command. Source: prototype.
   Tag: FIX
   Done: ✓ e7580c3

2. [Medium] Today on the Mac has no Planner | Mira switch
   Where: MiraFeatures/Today/TodayView.swift:214-266 (`TodayHeader`: kicker, greeting, Mira line, sky chip;
   nothing else). Prototype today.js:12 (`ctx.isMac ? <div class="th-switch">half()</div>`), :17; shot
   mac-mid-_today.png (the "✎ Planner | ◉ Mira" segment at the top right, above the sky chip).
   Now: the Mac's Today header has the sky chip only. iPhone has the switch in its top bar (RootView.swift:217-224)
   and iPad has it in the middle of its bar. The Mac has none.
   Should: put the shared `MiraSegment` (Planner, pencil icon | Mira, orb) above the sky chip on the Mac. Planner
   opens the notebook, as the iPhone switch does (`$0 ? go(.notebook) : go(.today)`). Source: prototype; other screens.
   Tag: FIX
   Done: ✓ e7580c3

3. [Medium] No hover states anywhere on the Mac
   Where: MiraFeatures/Root/RootView.swift:530-553 (title-bar words: only `on` / off), MiraDesign/ProtoKit.swift
   `MiraButtonStyle` (pressed state only). The only `.onHover` in the package is MiraFeatures/Notebook/NotebookView.swift:1965.
   Prototype: shell.css:75 (`.mw:hover` ink text on a 4% wash), components.css:30-35 (ghost, soft and link buttons),
   :89 (habit rows), :121 (tracker tiles lift), :283 (search rows), schedule.css:36 and :42 (blocks lift, titles
   highlight), calendar.css:12, 16, 68, 166, and calendar.css:130 (`.cpr-row:hover .btn`: row buttons appear on hover on the Mac only).
   Now: on the Mac nothing reacts to the pointer. The places in the title bar, buttons, rows, tiles and schedule
   blocks stay as they are until you click.
   Should: add the prototype's hover states. Put a shared `.miraHover(kind)` modifier in MiraDesign and use it in
   `MiraButtonStyle`, the title-bar words, list rows, tracker tiles and schedule blocks. Use MiraTheme colours (paper2
   and line) so dark mode follows. Source: prototype.
   Tag: FIX
   Done: ✓ e7580c3 (shared `.miraHover` in MiraDesign: buttons, title-bar words, search rows, Today task rows, tracker tiles, Today's schedule blocks. Calendar's blocks and rows not done: Calendar is being changed by another engineer, so its hovers wait for that to land)

4. [Medium] The welcome is a small sheet over the app on the Mac; the prototype fills the window
   Where: MiraFeatures/Root/RootView.swift:151-155 (`.sheet(isPresented: $onboarding)` on non-iOS);
   MiraFeatures/Onboarding/OnboardingView.swift:67-95 (no frame for the Mac; the ScrollView and the
   `maxWidth: .infinity` don't give the sheet a size). Shot mac-mid-_onboarding.png (wordmark top left, progress
   dashes centred, "Skip to Today" top right, warm glow across the whole 1440×900 window, no app chrome).
   Now: a macOS sheet takes its size from its content, so the welcome sits inside a content-sized sheet over the
   Today shell, the title bar and the sample-day badge. The glow is clipped to the sheet.
   Should: on the Mac, show OnboardingView in place of the shell, filling the window (RootView swaps
   `MacTitleBar + content` for the welcome while `onboarding` is true). Source: prototype.
   Tag: FIX
   Done: ✓ e7580c3

5. [Medium] The Mac time picker is an unthemed system stepper that moves one minute at a time
   Where: MiraDesign/Pickers.swift:336-337 (`.datePickerStyle(.stepperField)` on macOS, without the paper2 well
   the wheel gets at :344-348), :373-378 (`fiveMinuteSteps` is iOS only, so the Mac picks any minute).
   Now: the editor, Move to, rituals and Settings show a bare AppKit hh:mm stepper on the Mac. It isn't on paper2, it
   isn't sized like the iPad wheel, and it lands on minutes like 9:07. The same picker comments say "Every time wheel
   in Mira is this one", with fives.
   Should: give the Mac branch the same paper2 well and width as the wheel. Round to 5 minutes in the `date` setter on
   every platform, not through UIDatePicker appearance, so the Mac follows the same steps. Source: CLAUDE.md (shared
   `MiraTimePicker`, themed); the picker's own contract.
   Tag: FIX
   Done: ✓ e7580c3

6. [Low] Page padding is 28 pt on the Mac; the prototype uses 22/36, and the back link already uses 36
   Where: MiraFeatures/Today/TodayView.swift:60-62, Settings/SettingsView.swift:105, Inbox/InboxView.swift:75,
   Library/LibraryView.swift:104, Search/SearchView.swift:53, Ask/AskView.swift:73, Vision/VisionView.swift:82,
   Calendar/CalendarView.swift:105 (all 28 off compact) against Root/RootView.swift:297 and
   Calendar/CalendarView.swift:111 (36 on the Mac). Prototype shell.css:85 (`.dev-mac .m-page { padding: 22px 36px 40px }`).
   Now: page content starts at 28 pt, the Calendar tray and the back link at 36, so the edges in one window don't line up.
   Should: one Mac page inset of 36 horizontal, 22 top and 40 bottom, from a MiraTheme metric used by every place. Source: prototype.
   Tag: FIX
   Done: ✓ e7580c3

7. [Low] The window opens at 1280×820; the prototype's Mac is 1440×900
   Where: App/Mira/MiraApp.swift:128 (`.defaultSize(width: 1280, height: 820)`). Prototype core.js:159
   (`mac: { w: 1440, h: 900 }`); every mac-*.png is 1440 wide.
   Now: the Today columns, the Trackers' two columns and the calendar week's 184 pt columns (calendar.js:473) are
   designed for 1440. At 1280 the middle column is about 160 pt narrower than the shots.
   Should: default to 1440×900, clamped to the screen's visible frame. Source: prototype.
   Tag: FIX
   Done: ✓ e7580c3

8. [Low] The "Sample day" badge floats 96 pt above the bottom of the Mac window
   Where: MiraFeatures/Root/RootView.swift:131-142 (`.padding(.bottom, 96)`, sized to clear the iPhone/iPad word bar).
   Now: on the Mac, where there is no bottom bar, the badge hangs in the page about 100 pt up and sits over cards.
   Should: on the Mac, sit at the bottom edge, or move into the title bar beside the wordmark. Source: consistency
   with the other shells, where it sits just above the bar.
   Tag: FIX
   Done: ✓ e7580c3

9. [Low] Anytime on the Mac uses a "Plan" link where the prototype has a "Plan it" button
   Where: MiraFeatures/Vision/HabitsAndAnytime.swift:882 (`Button("Plan")`, link style, on every device).
   Prototype vision.js:989 (touch: a › chevron; Mac: `btn btn-sm btn-soft va-plan` "Plan it", "Close" while open).
   Now: on the Mac the row ends in a small accent link, not the soft pill. The wording is also different ("Plan" against "Plan it").
   Should: show a soft small "Plan it" button on the Mac (and the chevron on touch devices, if the Vision reviewers
   haven't already raised it). Source: prototype.
   Tag: FIX
   Done: ✓ e7580c3

## UI

10. [High] ⌘Z doesn't undo anything Mira did; Undo lives only in a 4-second toast
    Where: App/Mira/MiraApp.swift:131-144 (no undo command); MiraDesign/Toast.swift:44-49 (`performUndo`, reached only
    from the toast's button); no `UndoManager` registration anywhere in MiraDomain or MiraFeatures (the only use is
    the notebook's PencilKit canvas, NotebookView.swift:547-565, iOS only).
    Now: tick, move, let go, delete, file and parse all return an `Undo`, but on the Mac Edit › Undo is greyed out or
    undoes typing in the last field. Once the toast fades (4.2 s), the change can't be undone.
    Should: when `session.perform` / `session.show(undo)` runs, also register the Undo with the window's
    `UndoManager` (from `@Environment(\.undoManager)`), named with the toast's message ("Undo Moved to Friday"), so
    ⌘Z and ⇧⌘Z work and the toast's Undo and ⌘Z share one stack. Text fields keep their own undo while they have focus.
    Source: the one-write-path rule (every command returns an Undo that the user can reach); Mac convention.
    Tag: FIX
    Done: ✓ e7580c3 (Mira's Undo has no redo, so ⇧⌘Z stays greyed out after a Mira undo rather than doing anything)

11. [High] The window has no minimum size, so the title bar clips and the places disagree on narrow widths
    Where: App/Mira/MiraApp.swift:127-130 (no `.windowResizability(.contentMinSize)` and no min frame);
    MiraFeatures/Root/RootView.swift:527-612 (`MacTitleBar`: 84 pt for the traffic lights, the wordmark, six words, a fixed
    200 pt search field, Inbox, Add and the monogram, which is about 1,050 pt with `Spacer(minLength: 0)`).
    Layout rules: Calendar/CalendarView.swift:50-57 and CalendarPages.swift:56-68 (Mac layout always, three columns),
    Notebook/NotebookView.swift:60-61 (Mac always), Today/TodayView.swift:36 (iPad portrait under 900),
    Ask/AskView.swift:30 (stacked under 900), Inbox/InboxView.swift:32 and :56 (under 900, but a fixed 380 pt side column on the Mac).
    Now: drag the window narrow and the title bar words and buttons squeeze and truncate. Today and Ask switch to a
    stacked layout under 900 pt, while Calendar keeps three columns (a 540 pt card plus a 380 pt column) and the week
    keeps its wide columns.
    Should: set a minimum window size that fits the title bar (about 1,060×680). Use one width rule for every place
    (see finding 22). Below a set width, collapse the search field to an icon, as the iPad tools pill does. Source:
    rule "check … Mac where the feature exists"; consistency between places.
    Tag: FIX
    Done: ✓ e7580c3

12. [Medium] ⌘K and "Ask or search" open the Search page; the prototype opens a search sheet over the page you're on
    Where: MiraFeatures/Root/RootView.swift:562-575 and App/Mira/MiraApp.swift:140 (both call `go(.search)`). Prototype
    shell.js:56 (`mac-search … data-sheet="search"`), core.js:198 (⌘K → `M.sheet.open('search')`),
    core-sheets.js:129-135 (the sheet: "Search everything, or ask Mira…" field, an `esc` key hint on the Mac only,
    Recent, results, and an "Ask Mira '…'" row).
    Now: ⌘K leaves the page for the Search place and adds a "‹ Today" link. Esc goes back, but the page you were on is
    rebuilt (scroll position and open cards are lost).
    Should: a quick search sheet over the current page, with Esc to close, as in the prototype. The full Search place stays
    for the iPad rail and for "See all". This adds a second way into search, so astrid should see it first.
    Source: prototype.
    Tag: ASK-ASTRID
    Held for astrid

13. [Medium] Export as PDF is missing from the notebook's More sheet on the Mac
    Where: MiraFeatures/Notebook/NotebookView.swift:1743-1747 (`#if os(iOS)` around the ShareLink);
    Notebook/NotebookExtras.swift:167-211 (`PagePDF` uses UIGraphicsPDFRenderer, UIImage and UIFont, so it can't build for the Mac).
    Prototype library.js:563 and :572 (More › Export as PDF, on every device).
    Now: the Mac's More sheet goes from "All pages and search" straight to "Delete page". There's no way to export a page.
    Should: build the PDF with CoreGraphics and CoreText (or SwiftUI `ImageRenderer.render` into a PDF context), which work
    on both platforms. Include the ink through `PKDrawing.image`, which exists on macOS. Show the row on every device.
    Source: prototype.
    Tag: FIX
    Done: ✓ e7580c3

14. [Medium] Settings › Notifications gives Mac users iOS directions with no button
    Where: MiraFeatures/Settings/SettingsView.swift:852 ("To turn them off, use Settings › Mira › Notifications."),
    :855 ("Turn them on in Settings › Mira › Notifications."); Settings/ConnectButtons.swift:34-39 ("Open Settings" is
    iOS only, so the Mac gets the text alone).
    Now: on the Mac the path doesn't exist, and nothing opens the right pane. settings-ui 4 covers the Calendars and
    Location text in `OffInSettings`. These two Notifications lines are separate strings that it doesn't cover, and line 852 doesn't use `OffInSettings` at all.
    Should: on the Mac say "System Settings › Notifications › Mira", with a button that opens
    `x-apple.systempreferences:com.apple.Notifications-Settings.extension`. Route both lines through `OffInSettings`
    so the device-specific path is written once. Source: rule "no button does nothing" and the
    copy rule (plain, correct words).
    Tag: FIX
    Done: ✓ e7580c3

15. [Medium] No drag and drop on the Mac outside the calendar (already reported)
    Where: no `.draggable`, `.dropDestination` or `onDrag` anywhere in Packages/MiraKit/Sources. Prototype vision.js:204-215
    (drag a project row onto an area, "Mac and iPad"), :987 and :1025-1029 (Anytime rows are `draggable` on the Mac and
    drop onto the week strip's days), :577-581 (reorder areas in the Areas sheet).
    Now: on the Mac these are tap-only (Plan…, Move to, the area picker in the editor). Nothing can be dragged.
    Should: drag and drop for these three, each going through Commands with an Undo toast. Keep the tap paths for
    VoiceOver and for iPhone. Source: prototype.
    Tag: FIX
    Done: ✓ e7580c3 (there is no Areas sheet, so areas reorder by dragging one area card's name onto another on Vision › Areas)

16. [Low] ⌘3 opens Ask Mira; in the prototype ⌘1–⌘4 are Today, Calendar, Vision, Library
    Where: App/Mira/MiraApp.swift:135-138 (numbers follow `Place.bar`, so ⌘3 Ask, ⌘4 Vision, ⌘5 Library);
    RootView.swift:174-176 (iPad, the same). Prototype core.js:199-201 (`['/notebook','/today','/calendar/day',
    '/vision/projects','/library/notebook']`, Mac only); Design/audit/all-gaps.md I.1.
    Now: the numbers don't match the prototype. The menu also calls the place "Ask Mira" while the title bar says "Mira".
    Should: either follow the prototype (Mira reached with ⌘K or a click, no number) or keep the bar order. It's a small
    behaviour change, so ask astrid. Use one title for the place in the menu and in the bar.
    Tag: ASK-ASTRID
    Held for astrid

17. [Low] Handedness in Settings › Notebook does nothing on the Mac (or iPhone)
    Where: MiraFeatures/Settings/SettingsView.swift:773-775 (the Left | Right segment on every device) and :245 (the
    summary says "right hand"); Notebook/NotebookView.swift:1196 (`leftHanded` only when `Device.isPad`).
    Prototype mac-mid-_settings.png (the Notebook row reads "… · right hand" on the Mac).
    Now: the segment changes and the summary updates, but nothing on the Mac moves.
    Should: either show the row only on iPad (and leave "· right hand" out of the summary elsewhere), or give it a meaning
    on the Mac. The prototype shows it on the Mac, so ask astrid. Source: rule "no button does nothing".
    Tag: ASK-ASTRID
    Held for astrid

18. [Low] Toasts don't stay longer when VoiceOver is on, on the Mac
    Where: MiraDesign/Toast.swift:29-31 (`UIAccessibility.isVoiceOverRunning` behind `#if os(iOS)`).
    Now: on the Mac with VoiceOver, Undo disappears after 4.2 s. iOS doubles it to 8.4 s.
    Should: on macOS check `NSWorkspace.shared.isVoiceOverEnabled` and use the same 8.4 s. Source: the toast's own
    rule (comment at Toast.swift:22-23); consistency across devices.
    Tag: FIX
    Done: ✓ e7580c3

## Architecture

19. [Medium] Menu commands reach the window through a global NotificationCenter broadcast, so they're never disabled
    and can act on nothing or under a sheet
    Where: App/Mira/MiraApp.swift:131-143 (Go menu → `Place.open`), MiraFeatures/Root/RootView.swift:35-37 and
    :156-158 (`Place.openNotification` received by every RootView), MiraApp.swift:94 (`.miraFocusRitual` posted after
    a 600 ms sleep), :132 (`CommandGroup(replacing: .newItem) {}` removes File › New Window).
    Now: (a) close the window with the red button and the app keeps running. Every Go item is still enabled and does
    nothing, and File has no way to bring the window back; only the Dock icon does. (b) With the editor or Move to
    open, ⌘1–⌘5 change the page under the sheet. (c) If a second window ever exists (a tab, or a later
    "New window"), every window follows every command.
    Should: publish the window's actions with `.focusedSceneValue` (go(_:), add(), undo) and read them in the Commands
    with `@FocusedValue`. A menu item then disables itself when there is no key window or a sheet is up, and acts on the
    key window only. Keep a File › "New window" (or `Window` scene with `openWindow`) so a closed window can come back
    from the menu. NotificationCenter then stays for intents and notification actions only.
    Tag: FIX
    Done: ✓ e7580c3 (the Mac is one `Window` scene: closed, it comes back from the Window menu or the Dock)

20. [Medium] The Mac target doesn't register mira:// links, and has no widgets, yet carries widget plumbing
    Where: project.yml:150-163 (MiraMac info: no `CFBundleURLTypes`) against :55-59 (Mira declares the `mira` scheme);
    project.yml:91-93 (MiraWidgets is iOS only); App/Mira/MiraApp.swift:152 (`WidgetCenter.shared.reloadAllTimelines()`
    on every change); App/MiraMac/MiraMacSync.entitlements (the App Group, with nothing on the Mac to share it with);
    MiraFeatures/Root/RootView.swift:159-160 (`.onOpenURL`, dead on the Mac).
    Now: `mira://today` (from Shortcuts, links in notes, or an iPhone widget on the Mac desktop) doesn't open the Mac app.
    The Mac reloads widget timelines that don't exist. `OpenTodayIntent` runs with `openAppWhenRun` and has no way to
    land on Today.
    Should: declare the `mira` scheme for MiraMac in project.yml. Decide whether the Mac gets the widget extension
    (the shared WidgetKit code already builds against MiraDesign). If not, drop the reload and the App Group from the Mac
    entitlements, so they don't look required. The widget question is a product call, so ask astrid.
    Tag: FIX (URL scheme); ASK-ASTRID (Mac widgets)
    Done: ✓ e7580c3 (URL scheme). Mac widgets, the widget reload and the App Group: held for astrid

21. [Medium] The Mac UI tests are stale and can't pass against the current title bar
    Where: App/MiraMacUITests/MacWalkthroughTests.swift:23-31 ("rail"; looks up `label BEGINSWITH "Mira"` and
    `"Search"`), :34-41 (⌘2 takes a screenshot but asserts nothing). The title-bar buttons are labelled "Ask Mira"
    (RootView.swift:552) and "Ask or search" (:575). project.yml:306-312 (the MiraMac scheme's Test runs only these UI
    tests, with no package tests).
    Now: the walkthrough was written for the old 150 pt rail. Two of its eight lookups can't match the title bar, so it
    fails, or clicks some other button whose label starts with the word. Nothing covers the welcome, sheets, the Go menu,
    ⌘N, Esc or resizing on the Mac.
    Should: look buttons up by accessibility identifiers set on the title bar (for example `mac.place.ask`,
    `mac.search`), assert the place after each click and after ⌘0–⌘5, and add a welcome run (`-MiraShowWelcome YES`)
    and a narrow-window run. Add MiraCoreTests, MiraParseTests and MiraDomainTests to the MiraMac scheme too, since the
    Mac build compiles its own branches of them. Source: README (⌘U runs the package tests and the walkthrough); this review's lens.
    Tag: FIX
    Done: ✓ e7580c3 (built, not run here)

22. [Medium] Mac branching is done three different ways, and the rules disagree
    Where: compile time: Calendar/CalendarView.swift:51-53 (`#if os(macOS) return .mac`), MiraDesign/ProtoKit.swift:315,
    Pickers.swift:336. Run time: `Device.isMac` in Today/TodayView.swift:36, Ask/AskView.swift:30,
    Notebook/NotebookView.swift:61, Inbox/InboxView.swift:56, Onboarding/OnboardingView.swift:59, Today/TodayCards.swift:147,
    Today/TrackersGrid.swift:587. Size class: Settings, Library, Search, Vision (`sizeClass == .compact ? 16 : 28`).
    `Device` itself lives in MiraFeatures/Root/RootView.swift:45-61, so MiraDesign can't use it and has its own `#if`.
    Now: every place picks its own layout from its own width and its own threshold (880, 900, or none). The result
    is finding 11 (Calendar never narrows, Today does), finding 6 (one padding on the Mac, another in the back link), and
    resize bugs already reported for Today and Inbox.
    Should: compute one `MiraLayout` (mac, padL, padP, phone) once in RootView from the window's width and the device,
    pass it down in the environment, and have every place, plus MiraDesign's sheet and picker, read it. Move `Device`
    (or the environment key) into MiraDesign. Keep `#if` only for APIs that don't exist on a platform. Source: the layer
    rule (Features → Design) and this review's "scattered vs isolated" lens.
    Tag: FIX
    Done: ✓ e7580c3 (the iPad notebook keeps its own page-width rule, since it sits outside the shared page area)

23. [Low] Image and pasteboard code is copied for each platform in four places
    Where: Library/CollectionsAndPeople.swift:37-41 (cover data → Image), Library/CollectionSheets.swift:610-630
    (photo → Image, and `shrink`), Root/CaptureSheets.swift:394-408 (photo → CGImage), Library/LibraryView.swift:790-796
    (copy text). On the Mac, `shrink` re-encodes without resizing (already noted in library-architect 3).
    Now: each screen has its own UIImage/NSImage switch, and they've drifted: orientation fix and scale 1 on iOS only, no
    resize on the Mac.
    Should: one small `PlatformImage` helper in MiraDesign (data → Image, data → upright CGImage, shrink to a long side
    using CGImageSource thumbnails, which are the same on both platforms) and one `Clipboard.copy(_:)`. Source: README
    rule "one … of each" (one editor, one set of pickers).
    Tag: FIX
    Done: ✓ e7580c3

24. [Low] The list of places and their shortcuts is defined three times
    Where: App/Mira/MiraApp.swift:133-143 (Go menu: Notebook ⌘0, `Place.bar` ⌘1–5, Search ⌘K, Inbox ⇧⌘I, Settings ⌘,),
    MiraFeatures/Root/RootView.swift:167-180 (iPad: hidden buttons with ⌘K, ⌘0, ⌘N, ⌘1–5, but no ⇧⌘I or ⌘,),
    :530 and :604 (Mac title bar: `[Place.notebook] + Place.bar`, ⌘N on the Add button rather than in the menu,
    because File's New item is emptied at MiraApp.swift:132).
    Now: the iPad has ⌘N but no ⇧⌘I or ⌘,. The Mac has ⌘N only while the title bar is on screen (the welcome sheet
    hides it), and it doesn't appear in any menu. The menu title and the bar title for the place differ ("Ask Mira" against "Mira").
    Should: one table on `Place` (title, menu title, key, modifiers), read by the Mac Commands (with File › New item…
    ⌘N), the iPad's key commands and the title bar. Source: consistency.
    Tag: FIX
    Done: ✓ e7580c3 (the menu still says "Ask Mira" where the bar says "Mira": that naming is #16, held for astrid)
