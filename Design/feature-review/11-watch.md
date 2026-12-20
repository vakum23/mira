# Watch app and complications: designer, UI and architecture review

Scope: App/MiraWatch/MiraWatchApp.swift, App/MiraWatchWidgets/MiraComplications.swift, App/Shared/SharedStore.swift,
project.yml / Config, and the MiraKit code they call. Prototype: Design/prototype/js/pages/system.js:886-918 (`wStack`,
`face`, which replaces js/pages/watch.js), css/pages.css:91-169, css/pages/system.css:540-562, 740-789; shot
/mnt/project-files/prototype-audit/shots/watch-mid-_today.png.

Not repeated here because they're already filed: the Watch rebuilding habitsDue without weekStart (today-architect 7),
the Watch's In focus meaning (vision-architect), the task count on the complication (today-architect 6), amount habits
adding 1 on the Watch (today-architect 8), Watch voice capture always filed as "Couldn't file" (inbox-architect 12) and
the missing "from Watch" source (inbox-designer). Still open in Design/audit/behaviours.md, but only listed there:
Tomorrow on the Watch nudge (:457) and Watch voice parsing (:527). Findings D1 and D4 below go further than those entries.

## Design

D1. [Medium] The nudge card isn't the prototype's nudge
   Where: App/MiraWatch/MiraWatchApp.swift:132-147; prototype system.js:904-905, system.css:540-545
   Now: It's a plain grey WCard. The header "Mira · 5:30 PM" is grey 12 pt system text in sentence case, the body is
   amber Caveat, and the actions are two system `.bordered` buttons (✓ and Later). There's no › (Tomorrow). After a tap
   the card just disappears.
   Should: Use the prototype's look. The card has an amber gradient (#3A2A12 → #1C1A18) with a 1 px amber inner line. The
   header is the amber small-caps kicker with the orb, "◉ MIRA · 5:30 PM". The body is in the sub sans style ("closes
   your steps"). Three equal round buttons: ✓ amber with dark ink, then Later and › on 14% white. After a tap the card
   says "Logged", "Back at 3:20 PM" or "Moved to tomorrow" for about 2 s, then goes. Source: prototype.
   Tag: FIX
   Done: ✓ 20b0c49

D2. [Medium] The Watch has its own hard-coded palette and fonts, not MiraTheme
   Where: MiraWatchApp.swift:52-65 (`WatchInk`), :116, :135, :181, :229, :295, :323, :333, :339, :360;
   MiraComplications.swift:86, 93, 97, 100, 119, 154, 166
   Now: The colours are RGB literals copied by hand, and they've drifted from the prototype's watch tokens:
   card 1F1D1B vs #1E1C1B, sub B5AEA4 vs #B9B0A4, ring track white 12% vs #3A3430. The complication repeats `amber` in a
   second file. The accent ignores the accent the user picked in Settings > Themes (Palette.swift has six). The kickers
   and small text are `.system` (SF, expanded width) where the prototype uses Inter (`--sans`, 700 10 px, .12em).
   Should: Add watch tokens (or the Ink dark set) to MiraTheme. Take the accent from Palette, and use
   MiraTheme.Fonts.inter / serif / hand. Source: rule "Views use MiraTheme colours and fonts only"; prototype
   pages.css:141 (`.dev-watch` tokens), :93 (kicker).
   Tag: FIX
   Done: ✓ 20b0c49

D3. [Low] The Next steps project line uses the wrong type
   Where: MiraWatchApp.swift:250; prototype system.js:913 (`w-s sy-w-proj`), pages.css:97
   Now: The project name under a next step is Fraunces 13 in sub.
   Should: Sans 11.5 px #B9B0A4, the same `w-s` style as the other small lines on the Watch. The shot shows "social club"
   in serif, so the shot and the CSS disagree. The CSS class is the source of truth. Source: prototype.
   Tag: FIX
   Done: ✓ 20b0c49

D4. [Medium] Voice capture has no "Mira heard" step
   Where: MiraWatchApp.swift:320-334; prototype pages/watch.js:15 → sheets/edit-capture.js:169-190, pages.css:151-158
   Now: Dictation goes straight into the Inbox as one raw line. All you see is "In your Inbox" under the mic.
   Should: The prototype opens the voice sheet on the Watch: orb with rings, waveform, "Listening…", then "Mira heard"
   with parsed rows (glyph, title, chip, pencil note) and "File 2 items" / "Say it again". Its toast reads "Filed: 1 task
   updated, 1 event on Friday". Parsing is already tracked (behaviours.md:527); the review screen and the toast are the
   look. Source: prototype.
   Tag: ASK-ASTRID (a new flow on the Watch)
   Held for astrid

D5. [Low] The mood sheet has no title and no current mood
   Where: MiraWatchApp.swift:350-367; compare the phone sheet MiraFeatures/Today/TrackersGrid.swift:576-597; prototype
   pages.css:109 (`.dev-watch .sheet-title` 18 px)
   Now: A bare 3-column grid of faces. It has no "How are you feeling?" title, nothing marks today's mood, and nothing
   confirms the pick.
   Should: Match the phone's mood sheet: title, the current mood highlighted (`accentSoft`, semibold label) and a
   "Mood logged · Calm" confirmation. Source: other screen (phone) and prototype.
   Tag: FIX
   Done: ✓ 20b0c49

D6. [Low] Empty and all-done copy differs from the prototype
   Where: MiraWatchApp.swift:216, :184-187
   Now: The To do card says "Nothing today" only when there are no tasks at all. When every task is done, it shows just
   "To do · 0" and "6 done". "Nothing else today" is Fraunces 15.
   Should: Say "All done" whenever nothing is open (system.js:910). "Nothing else today" uses the sans `w-s` style
   (pages.css:97). Source: prototype.
   Tag: FIX
   Done: ✓ 20b0c49

D7. [Low] Different "left" and "in" wording on the complication and in the app
   Where: MiraComplications.swift:95 (`Labels.duration` → "40m left"), :97 ("NEXT · 4:00 PM"); MiraWatchApp.swift:168
   ("40 min left")
   Now: The same event reads "40 min left" in the app and "40m left" on the watch face. On the face, the next item puts
   its time in the kicker. The prototype face shows "2:00 design review" (system.js:891).
   Should: Use one formatter for "left" (prototype `fmtDur`: "40 min", "1h 15m"). Put the time before the title, as on
   the prototype face. Source: prototype core.js:21, system.js:891.
   Tag: FIX
   Done: ✓ 20b0c49

D8. [Low] The capture hint reads "Tap" where the prototype says "Hold"
   Where: MiraWatchApp.swift:333; prototype system.js:911
   Now: "Tap to add by voice". This is right for TextFieldLink, but it differs from the spec's "Hold to add by voice".
   Should: Keep the tap and change the prototype copy, or build hold-to-talk. This is astrid's call.
   Tag: ASK-ASTRID
   Held for astrid

## UI

U1. [High] The screen never updates while it's open
   Where: MiraWatchApp.swift:35-49 (`revision` changes only in `run`/`refresh`), :72, :98 (`.onAppear`, which fires once)
   Now: Everything is read from Queries inside `body`, and `body` reruns only when `revision` changes. Nothing changes it
   as time passes. Nothing changes it when the app comes back from the background (no `scenePhase`; `onAppear` doesn't
   fire again on wrist raise). Nothing changes it when iCloud brings in a change from the phone. So "40 min left", the
   progress bar, Now → Next, the nudge's 30-minute window, and even "today" after midnight stay as they were at launch.
   Should: Wrap the stack in a `TimelineView(.everyMinute)` (or a minute tick). Call `refresh()` on `scenePhase ==
   .active` and on the store's remote-change notification. Source: rule "Never cache a derived number on a screen"
   (here the whole screen is a cached snapshot); prototype re-renders from live state.
   Tag: FIX
   Done: ✓ 20b0c49

U2. [High] Watch actions have no confirmation and no undo
   Where: MiraWatchApp.swift:44-47 (`_ = try? change(commands)`); :218, :245, :280, :328, :355
   Now: Every command's Undo is thrown away, and errors are swallowed. A tap on a to-do or a next step makes it vanish
   from the card (only open rows are listed), and "1 done" can't be tapped. A tap on a habit ring logs or un-logs it.
   The only feedback is a haptic, and there's no way to take a stray tap back on the wrist.
   Should: Show the Undo's message as the Watch toast (prototype components.css:236 styles `.dev-watch .m-toast`).
   Whether the Watch toast gets an Undo button (the prototype hides it, :237) or "N done" opens a list you can untick is
   astrid's call. Source: CLAUDE.md "All data changes … return an Undo"; prototype toast on the Watch.
   Tag: FIX (toast) / ASK-ASTRID (undo affordance)
   Toast: Done: ✓ 20b0c49. Undo affordance: Held for astrid (the Undo is kept, strongly, while the toast shows).

U3. [Medium] Habit rings for Health or other non-manual habits do nothing when tapped
   Where: MiraWatchApp.swift:280 (`if h.source == .manual { … }` inside a Button)
   Now: A Health habit's ring is a button with a press state. It does nothing, and VoiceOver still calls it a button.
   (Today's version of this is in today-ui; this is the Watch copy.)
   Should: Make it a non-button for read-only habits, or give it a response ("From Apple Health"). Source: rule "No
   button does nothing".
   Tag: FIX
   Done: ✓ 20b0c49

U4. [Medium] A second capture gets no confirmation
   Where: MiraWatchApp.swift:312, :329-333, :349
   Now: `saved` becomes true on the first capture and never goes back. From then on the hint always reads "In your
   Inbox", and `.sensoryFeedback(.success, trigger: saved)` never fires again, so the second and later captures give no
   haptic and no change on screen. An empty dictation looks the same as a saved one.
   Should: Trigger on a counter (or reset `saved` after ~2 s). Show "In your Inbox" briefly, then go back to the hint.
   Source: prototype (toast then back to the capture card).
   Tag: FIX
   Done: ✓ 20b0c49

U5. [Medium] The same task can show twice, in To do and in Next steps
   Where: MiraWatchApp.swift:240 (no de-duplication); prototype system.js:912 (`onList` filter)
   Now: If a focus project's next task is also on today, it's a row in To do and again in Next steps. Ticking it in one
   card removes it from both.
   Should: Leave out any focus project whose next step is already on the To do list, as the prototype does. Source:
   prototype.
   Tag: FIX
   Done: ✓ 20b0c49

U6. [Medium] Watch nudge: "Later" is forgotten and there's no Tomorrow
   Where: MiraWatchApp.swift:69 (`@State later`), :144; MiraServices/Notifications.swift:10-12 (`.later` = "remind again
   in an hour", `.tomorrow`)
   Now: "Later" only hides the card in view state. It comes back the next time the view is rebuilt or the app launches,
   and nothing reminds again in an hour. › (Tomorrow) is missing (behaviours.md:457).
   Should: Later and Tomorrow do what the notification buttons do: snooze an hour, or `move` to tomorrow through
   Commands. Show the confirmation line from D1. Source: prototype system.js:905, 918; other screen (notification
   actions).
   Tag: FIX
   Done: ✓ 20b0c49

U7. [Medium] The Capture complication doesn't open the mic
   Where: MiraComplications.swift:168, :172 ("Open Mira to add something by voice"); MiraWatchApp.swift:92-95 (comment
   "opens straight onto the mic")
   Now: `mira://capture` only scrolls the stack to the Capture card. You still have to tap the orb to start dictating.
   The other three complications have no `widgetURL`, so they open at the top. Habit rings, for example, doesn't open at
   Habits, even though the stack already has the ids "todo" and "habits".
   Should: Capture opens dictation straight away (present the text input on open). Habit rings and Tasks left deep-link
   to their cards. Source: the code's own comment and description; prototype face (each complication is its card).
   Tag: FIX
   Done in part: ✓ 20b0c49. Habit rings and Tasks left now open their cards. Not done: Capture opening dictation by itself, because watchOS has no API to present text input in code (TextFieldLink needs a tap).

U8. [Medium] Some complication families are drawn with the wrong layout
   Where: MiraComplications.swift:91-109 (`.accessoryInline` gets the 2-3 line VStack), :116-127 (circular capacity Gauge
   offered for `.accessoryCorner`), :150-156 and :164-167 (AccessoryWidgetBackground circle in `.accessoryCorner`)
   Now: Inline is one line of text, so "Now and next" inline shows only the "NOW" kicker. The corner family needs a
   small centre view and a `.widgetLabel` (gauge or text) along the curve. The full circular gauge and the round
   backgrounds are drawn into it unchanged.
   Should: Switch on `widgetFamily` the way TasksLeftView already does for inline. Inline: "Now · design review · 40 min
   left" / "4:00 PM sprint planning". Corner: the icon or number plus a `widgetLabel` gauge. Source: rule "Check every
   size" (behaviours.md); TasksLeftView shows the pattern.
   Tag: FIX
   Done: ✓ 20b0c49

U9. [Low] Large text: kickers and small labels don't scale
   Where: MiraWatchApp.swift:64, :135, :181, :229, :295 (`.system(size:)`), :360; MiraComplications.swift:93, 119, 154
   Now: Fraunces and Caveat (`.custom(_:size:)`) grow with the Watch's text size, but every kicker, the "1 done" line,
   the habit labels (fixed 11 pt, `lineLimit(1)`) and the time line don't. At the largest sizes the hierarchy flips.
   Should: Use MiraTheme.Fonts (all `relativeTo:`) throughout. Check the habit grid at XXL. Source: rule "check … large
   text".
   Tag: FIX
   Done: ✓ 20b0c49

## Architecture

A1. [High] How data reaches the Watch: iCloud only, with no push, no phone link and no fallback
   Where: MiraWatchApp.swift:10 ("syncs the same store through iCloud on its own, so there is no phone link");
   project.yml:172-208 (no WKBackgroundModes, compare iPhone :63-64 `remote-notification`); Config/Mira.xcconfig:14
   (`MIRA_WATCH_ENTITLEMENTS =` empty); Config/Local.xcconfig.example (watch uses MiraWidgets.entitlements, which has no
   `aps-environment`, compare App/Mira/MiraSync.entitlements)
   Now: The Watch's only data path is NSPersistentCloudKitContainer. With no `aps-environment` and no remote-notification
   background mode, the Watch gets no CloudKit pushes. It imports only while the app is running, so a task ticked on the
   phone reaches the watch face only after the Watch app is next opened. With the default config (sync off) the Watch
   has its own empty store forever, and nothing says so. There's no WatchConnectivity, so "iPhone nearby" doesn't help.
   Should: Pick one documented path. Either (a) CloudKit with push on the Watch (`aps-environment` in its own
   entitlements file plus the background mode) and a background refresh that also reloads complications, or (b)
   WatchConnectivity from the phone (`updateApplicationContext` with the snapshot, `transferUserInfo` for Watch writes)
   as the fast path, with CloudKit behind it. Write the choice in README. Source: the brief's architecture lens; parity
   with the phone's entitlements.
   Tag: FIX
   Done: ✓ 20b0c49 (CloudKit with push: App/MiraWatch/MiraWatch.entitlements with aps-environment, WKBackgroundModes remote-notification, registers for remote notifications, README says so). Needs the account owner to turn on Push Notifications for the Watch app's App ID.

A2. [High] Complications are never asked to refresh
   Where: MiraWatchApp.swift (no WidgetCenter anywhere in App/MiraWatch); MiraComplications.swift:55-58 (`.after(now +
   2h)`); compare App/Mira/MiraApp.swift:150-152 and App/Shared/MiraIntents.swift:78 (the phone reloads after every
   change)
   Now: Tick a task or log a habit on the Watch, and Tasks left and Habit rings on the face stay wrong for up to two
   hours. Changes that arrive from the phone don't reload them either.
   Should: Call `WidgetCenter.shared.reloadAllTimelines()` after every `run` and after a remote import, as the phone app
   does in `replan()`. Source: other screen (phone app and intents).
   Tag: FIX
   Done: ✓ 20b0c49

A3. [High] "Now and next" is a fourth copy of the logic, and it disagrees with Today
   Where: MiraWatchApp.swift:158-162 and MiraComplications.swift:70-72 (copied twice); compare
   MiraFeatures/Today/TodayCards.swift:371-387 and App/MiraWidgets/WidgetReader.swift:39
   Now: The Watch reads only Mira entries, so:
   (a) Calendar events the user imported never show as Now or Next. Today merges `calendarEvents` with the `cal-` ids.
   (b) Blocks of 4 h or more ("work from home, 9 to 5") count as Now all day. Today skips them as the work band, and so
   does the prototype (`!x.band`).
   (c) An item with no length lasts 60 min on the Watch, 30 on Today, and 60 for events / 0 for tasks in the Home Screen
   widget.
   (d) Routines with a time are left out.
   The same moment can be "Now: design review" on Today and "Next: …" on the wrist.
   Should: Add one `Queries.nowAndNext(on:minute:events:)` (or a DaySchedule query) that Today's schedule, the iPhone
   widget, the Watch and the complication all call. Calendar events come in as an input (EventKit is available on
   watchOS, or the phone sends them as in A1). Source: rule "never cache/derive a number on a screen; add a query";
   prototype `wStack` uses the same `schedule` as Today.
   Tag: FIX
   Waits for the Calendar day-timeline query

A4. [Medium] The Watch nudge plans with default settings and its own time window
   Where: MiraWatchApp.swift:127-130 (`settings: .standard`, `minuteNow: minute - 1`, `$0.minute <= minute + 30`);
   compare MiraServices/NudgeCoordinator.swift:58-70 (`NudgePreferences.load()`, rituals, noticed, alreadyShownToday)
   Now: If the user has turned reminders off, set quiet hours, or changed the lead time in Settings > Nudges, the Watch
   still shows the card. It also uses its own "30 minutes ahead" rule, so the card can show up before the notification.
   Should: Read the planned nudges from the same planner call (a shared `NudgeCoordinator.plan()`-style function in
   MiraDomain that takes the saved settings) and show the one that is due. Source: other screen (Settings > Nudges is
   the one switch for nudges).
   Tag: FIX
   Done: ✓ 20b0c49

A5. [Medium] The Watch doesn't use the Undo and errors are hidden
   Where: MiraWatchApp.swift:44-47
   Now: `_ = try? change(commands)`. Writes do go through Commands (good). But the Undo is thrown away, and a thrown
   error (for example `DomainError.emptyTitle`, or a save failing on a store that opened read-only) looks like success.
   Then "In your Inbox" shows for nothing.
   Should: `run` returns or keeps the Undo for U2, and reports errors the way MiraSession.perform does on the phone.
   Source: CLAUDE.md (every change returns an Undo, so the shell can offer it).
   Tag: FIX
   Done: ✓ 20b0c49

A6. [Medium] Store problems are ignored on the Watch, and two processes mirror one store
   Where: App/Shared/SharedStore.swift:22-31 (the extension path also opens with CloudKit, falling back to local or
   preview); MiraWatchApp.swift:34 (never reads `SharedStore.opening.problem`); compare App/Mira/MiraApp.swift:76
   (`session.storeProblem`)
   Now: (a) If the Watch store had to be recovered or sync is off, the phone shows a banner. The Watch shows an empty
   or stale stack with no explanation. (b) The complication extension opens the same app-group store with CloudKit
   mirroring turned on, so the Watch app and the extension both run a mirroring process. Apple's guidance is one
   mirroring process per store. The usual pattern is for extensions to open the store with `cloudKitDatabase: .none`.
   Should: Show the phone's "Sync is off" or "Started fresh" line on the Watch. Open the store without CloudKit in
   extensions, on the phone as well. Source: other screen (phone's store-problem banner).
   Tag: FIX
   Done: ✓ 20b0c49

A7. [Medium] The complication timeline freezes "today" and the counts for two hours
   Where: MiraComplications.swift:57, :63-69
   Now: All 8 entries are built at the same moment. `commands.today()` and the task and habit counts are read once and
   copied into entries up to two hours ahead, so a timeline built at 11 PM still shows yesterday's tasks and habits
   after midnight. "Left" only changes every 15 minutes ("40m left" for 15 min).
   Should: Compute the day from each entry's `date`, and end the timeline at midnight (`.after(min(now+2h,
   midnight))`). Show "left" with `Text(endDate, style: .timer)`/`.relative` so it counts down by itself. Source: A2;
   prototype "40 min left" is live.
   Tag: FIX
   Done: ✓ 20b0c49

A8. [Low] The current mood comes from an unordered relationship, not the shared query
   Where: MiraWatchApp.swift:317 (`t.logs?.last { … }`); compare MiraModel/Library.swift:96-98 (`latest(on:)`, by
   createdAt), used by TrackersGrid.swift:142 and :576
   Now: SwiftData to-many relationships have no order, so after two mood logs today the Watch can show the older mood.
   The phone shows the newer one.
   Should: Use `tracker.latest(on: today)`. Source: other screen (Today's mood tile).
   Tag: FIX
   Done: ✓ 20b0c49

A9. [Low] Every card runs queries in `body` on every render
   Where: MiraWatchApp.swift:127 (`nudgeInputs` fetches `items(on:)` for every day of `NudgePlanner.horizonDays`, just to
   find one reminder today), :158, :211 (`items(on: today)` fetched twice more), :240 (`nextTask` for every project),
   :269-270
   Now: One render does several full fetches and a multi-day expansion of repeating entries. That costs battery and
   time on the Watch, and it will get worse once U1 adds a minute tick.
   Should: Have WatchModel build one snapshot per refresh (the same struct the complication needs, see A3) and let the
   cards read it. Source: architecture lens (Watch performance); WidgetReader on the phone already works like this.
   Tag: FIX
   Done: ✓ 20b0c49

A10. [Low] The debug sample sets focus without going through Commands
   Where: MiraWatchApp.swift:391, :395 (`club.isFocus = true`)
   Now: This is a direct model write, DEBUG only. Commands already has `setFocus` (MiraDomain/WeeklyReset.swift:61-64).
   Should: Use `setFocus`, so the sample matches what a user's action does (toast and any side effects). Source:
   CLAUDE.md "All data changes go through Commands".
   Tag: FIX
   Done: ✓ 20b0c49
