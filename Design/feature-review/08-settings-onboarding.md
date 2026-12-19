# Settings and welcome: designer review (visual consistency)

Paths are under `Packages/MiraKit/Sources/` unless they start with `Design/`.
Prototype CSS is under `Design/prototype/css/`, and its JS is under `Design/prototype/js/`.
I checked the copy for paid-tier, "Mira Free", "Upgrade" and Spotify text: none of it is in Settings or the welcome. The only Spotify mention is the Nebula importer's source matching in MiraCore, which never reaches the UI.

1. [High] On/off rows and other setting rows use different fonts, sometimes in the same card
   Where: MiraFeatures/Settings/SettingsView.swift:652-653 (SwitchRow: title `Fonts.body`, Inter 15; detail `Fonts.callout`, Inter 13) and 384-385 (settingRow: title `serif(16)`, detail `inter(11.5)`). Mixed cards: Planner "Your day" 711-716, "Your week" 726-736 (where "Reset on" is a third hand-made serif 16 label); AI privacy 581-583 ("Tasks and events" is serif, "Notes" and "People" are Inter); Notebook 769-778. CalendarSwitchList.swift:29 inherits the SwitchRow look. Prototype: pages/system.css:289-290 (`.sy-row-t` serif 400 16, `.sy-row-s` 12px sub). Every row, with or without a toggle, is built with `row()` (system.js:91).
   Now: A toggle row's title is in sans 15 with a 13 pt detail line. A row with a time, a segment or a button has a serif 16 title with an 11.5 pt detail line. Both kinds sit one above the other in the same card. The list rows (151-152) are a third mix.
   Should: Use one row style for every Settings row: serif 16 title, 12 pt sub line (prototype). SwitchRow should share settingRow's text stack. The switch track should also match `.sy-tg` (system.css:296-298): off is a warm grey (dark: #4A433D), and the knob is white with a soft shadow. Right now the knob is `MiraTheme.card` (660), so on the dark themes it is a dark knob on a dark `chip` track and hard to see.
   Tag: FIX
   Done: ✓ 7ef2798

2. [High] Dark mode: Mira's handwriting and the Health rings use light-only hex colours
   Where: MiraFeatures/Settings/SettingsView.swift:756 ("wfh, yoga" paper previews), 780 ("water the plants!!"); MiraFeatures/Onboarding/OnboardingView.swift:334 (iPad sample handwriting), 779 (HandChoice scribble), 279-283 (Health rings `#E06A9B`, `#8776C9`, `#4C9E90`), 344 (hint ink rgb 160,140,120). `Color.miraNavy` is a fixed #2E3A5A (MiraDesign/ProtoKit.swift:502). Prototype: system.css:22-23 (`.sy-ink` #2E3A5A, dark #B9C7EA). scripts/make_colors.py:35-39 already has `trackerSteps/Sleep/Mindful` with dark values.
   Now: On Ink, Forest, Plum and Midnight, the handwriting in Settings › Notebook and in the welcome's sample is dark navy on a dark card. The Health rings keep their light colours.
   Should: Make a hand-ink token with the prototype's dark value and use it in these places. Use `MiraTheme.Tracker.steps/sleep/mindful` for the rings. Source: the rule that views use MiraTheme colours only; prototype dark theme.
   Tag: FIX
   Done: ✓ 7ef2798, ebcacab

3. [Medium] The welcome builds its text with raw fonts and its buttons by hand, not with MiraTheme fonts and MiraButtonStyle
   Where: MiraFeatures/Onboarding/OnboardingView.swift:114, 119, 137, 388, 429, 439, 449, 462, 708, 712, 754, 837 (`Font.custom("Inter"/"Fraunces", …)`); 443-470 (`primary`/`secondary`: hand-made capsules, `MiraTheme.paper` text on `MiraTheme.dark`); MiraFeatures/Settings/CalendarSwitchList.swift:24. Compare MiraDesign/Toast.swift:215-230 (MiraButtonStyle `.dark` uses `onDark`, `.ghost` for outline).
   Now: The welcome has its own type sizes and its own primary and secondary buttons. Its primary button puts `paper` text on `dark`, while every other dark button in the app uses `onDark`. The two only look the same where those tokens happen to match.
   Should: Use `MiraTheme.Fonts.inter/serif/serifItalic` and `MiraButtonStyle(kind: .dark)` / `.ghost`, with full width on iPhone, so the welcome's buttons match the Settings and sheet buttons on every theme. Source: CLAUDE.md ("Views use MiraTheme colours and fonts only"); prototype uses the same `.btn-dark` / `.btn-ghost` (system.js:214-215).
   Tag: FIX
   Done: ✓ ebcacab

4. [Medium] "Back" and "Skip to Today" are styled three different ways
   Where: MiraFeatures/Onboarding/OnboardingView.swift:113-115 (Back: `sub`, Inter medium 13.5), 136-138 (Skip to Today: `MiraTheme.accent`); MiraFeatures/Settings/SettingsView.swift:188-189 (‹ Settings: `accentInk`, semibold 13.5). Prototype: system.css:32 (`.sy-back` is shared by both screens: `--acc`, 600 13px) and 428 (`.sy-ob-x` Skip: `--sub`, weight 500). The approved mock Design/compare/welcome/name-calendars/pad-calendars-portrait-2-work-on.png shows a grey Back and an accent Skip.
   Now: The welcome's Back is grey, Settings' back is accent ink, and Skip is the plain accent colour. The same back link looks different on the two screens.
   Should: Use one back-link style for both screens, the prototype's `.sy-back`. For Skip, follow either the prototype (grey) or the approved mock (accent), but pick one. The mock and the prototype disagree on Skip, so astrid decides.
   Tag: ASK-ASTRID (Skip colour); FIX (one shared back-link style)
   Done: ✓ ebcacab (one back-link style). Skip colour: held for astrid

5. [Medium] The AI row and page say "On device" even when your own Claude key is on
   Where: MiraFeatures/Settings/SettingsView.swift:238 (summary is always "On device · …"), 988-1000 ("Where Mira thinks" draws a single selected radio for On device whatever the key does), 1229-1244 (the key card). Prototype: system.js:500 (`AI_L`: "On device" / "Your own key") and 532 (one radio group: On device or Your own API key, with the key action inside the chosen option).
   Now: With a saved key turned on, the list says "On device · Helpful" and the page still shows On device as the chosen option above a separate key card that says "on".
   Should: The summary should say "Your own key · Helpful" when `claudeKeyOn && hasKey`. The "Where Mira thinks" card should show the real choice, either as the prototype's two-option radio or by dropping the fake radio. Source: prototype; the rule that the screen shows the real state.
   Tag: FIX
   Done: ✓ 7ef2798 (the list line). The "Where Mira thinks" card is on the AI page, left to the AI work

6. [Medium] The Claude key's on/off is a segment, but every other on/off in Settings is a switch
   Where: MiraFeatures/Settings/SettingsView.swift:1242-1245 (`MiraSegment` Off | On), compared with SwitchRow everywhere else (582-583, 711-712, 730, 778, 846-905). The card meta also says "on/off" (1229).
   Now: This is the only yes/no setting drawn as a two-chip segment.
   Should: Make it a SwitchRow ("Use this key", with the key ending as the detail). Source: consistency with the rest of Settings; the prototype uses `.sy-tg` for every on/off (system.js:83).
   Tag: FIX
   Not done: the Claude key control is on the AI page, which the AI work owns (its key switch)

7. [Medium] Connections summary is wrong and the Calendars card has no count
   Where: MiraFeatures/Settings/SettingsView.swift:248-250 ("Calendars on · covers from Open Library"), 929-938 (Calendars card has no meta). Prototype: system.js:504 ("4 calendars · Health on") and 562 (Calendars card meta "N shown").
   Now: After the welcome, every calendar starts off (OnboardingView.swift:500-502), but the list still says "Calendars on" because it checks permission and not which calendars are shown. Health is not mentioned, although the page has a Health card with an "on/off" meta.
   Should: The summary should say "N calendars · Health on/off" (or "Calendars off" when there is no access), read from a query. The Calendars card meta should say "N shown". Source: prototype; CLAUDE.md (derived numbers come from a query).
   Tag: FIX
   Done: ✓ dfd2ab2

8. [Medium] Action buttons in Settings use different weights, and two labels disagree
   Where: MiraFeatures/Settings/SettingsView.swift:1059 "Make the file", 1066-1067 "Clear sample things", 1073 "Choose file", 1090 "Choose a file", 936 (via ConnectButtons.swift:61), 956, 971, 1272 are all `.dark`. 364-365 "Replay", 595, 952, 1247 are `.soft`. 1103 "Restore" is `.ghost`. Prototype: system.js:578-583 (Import, Export, Make PDF, Back up and Restore are all `btn-soft btn-sm`; dark is kept for the one main action on a card).
   Now: The Data page stacks four dark buttons, one per card. Restore is a ghost button, where the prototype uses soft. The two import cards say "Choose file" and "Choose a file". The sample is cleared with "Clear sample" on Today (MiraFeatures/Today/SampleCard.swift:20) and "Clear sample things" in Settings.
   Should: Pick a rule and use it everywhere. Following the prototype: row actions such as Import, Export, Restore, Replay and Test are soft small, and dark is for connecting something. Use the same label for the same action ("Choose a file" on both import cards, "Clear sample" in both places). Source: prototype; consistency within the app.
   Tag: FIX
   Done: ✓ 0bdf50b, 9c1bfb1

9. [Medium] Help text under the card titles comes in four sizes and two colours
   Where: MiraFeatures/Settings/SettingsView.swift: `Fonts.callout` (Inter 13, sub) at 899, 935, 941, 964, 977, 1054, 1064, 1071, 1088, 1123, 1230; `inter(12.5)` sub at 719, 826, 853, 895, 993; `inter(13)` sub at 616; `inter(12)` faint at 948, 966. ConnectButtons.swift:74 uses `inter(12.5)`. Prototype: system.css:30 (`.sy-help` 12.5px sub, line-height 1.45).
   Now: Cards on the same page explain themselves in different sizes. On Connections, for example, one card uses 13 sub and the next uses 12 faint.
   Should: Make one `SettingsHelp` text style (12.5 sub) for explanation lines, and a quieter one only where the prototype has one. Source: prototype.
   Tag: FIX
   Done: ✓ 7ef2798 (AI and privacy pages left to the AI work)

10. [Low] A chosen theme or paper is marked with an ink outline, not the prototype's accent ring and tick
    Where: MiraFeatures/Settings/SettingsView.swift:546 (theme swatch: ink 2 pt, no tick), 759 (Notebook paper: ink 2 pt). OnboardingView.swift:787 (HandChoice: accent 2.5 pt). Prototype: system.css:309 and 316 (`.sy-theme.on`: 2.5px `--acc` ring plus a round accent badge with a white check), 333 (`.sy-paper.on`: 2.5px `--acc`). The ink double ring is kept for the accent dots and paper tones (772, 775), and the app does that correctly.
    Now: Big picture choices in Settings use an ink outline, while the same kind of choice in the welcome uses an accent outline.
    Should: Theme and paper cards should use a 2.5 pt accent ring, and themes should also get the check badge. That also shows the new accent at the moment you pick a theme. Source: prototype; the welcome's HandChoice.
    Tag: FIX
    Done: ✓ 7ef2798

11. [Low] Health "steps · sleep · mindful" chips are black, not accent
    Where: MiraFeatures/Settings/SettingsView.swift:946 (`Chip(kind: .on)`, an ink fill per MiraDesign/Components.swift:150-159). Prototype: system.js:562 (`chip chip-acc`) and system.css:354-356 (pop in one after another). The approved mock pad-calendars-landscape-4-settings.png shows them black.
    Now: Three solid black pills sit in an otherwise quiet card, and they appear without the staggered pop.
    Should: Use accent-soft chips with accent ink (the prototype's `chip-acc`) and the staggered pop. Source: prototype; the rule that colour means state, so connected is accent, not ink.
    Tag: FIX
    Done: ✓ 7ef2798

12. [Low] Fixed colours in Settings chrome that skip the theme
    Where: MiraFeatures/Settings/SettingsView.swift:128 and 350 (sync dot `Color(red: 0.36, green: 0.66, blue: 0.42)`, 6 pt, static; prototype system.css:243 is 8 pt #6BB37E with a slow pulse), 300 (SettingsCard has its own brown shadow instead of `miraCardShadow()`, which the welcome uses), 460-463 (the accent preview builds a "today" chip and a "Start" button by hand, with `.white` text, instead of `Chip(kind: .due)` and `MiraButtonStyle(kind: .accent, small: true)`; the prototype preview uses the real `chip--due` and `btn-acc`, system.js:526).
    Now: Settings cards cast a different shadow from the rest of the app's cards. The accent preview can drift from the real chip and button it is meant to preview.
    Should: Add a "synced" token (light and dark), use the shared card shadow, and build the preview from the real components. Source: CLAUDE.md (MiraTheme colours only); prototype.
    Tag: FIX
    Done: ✓ 7ef2798

13. [Low] Same connection, different words in the welcome and in Settings
    Where: MiraFeatures/Onboarding/OnboardingView.swift:166 "Connect calendar", 172 "Allow Health"; MiraFeatures/Settings/ConnectButtons.swift:61 "Connect calendars", MiraFeatures/Settings/SettingsView.swift:956 "Connect Health". The weather says "Show the weather" in both (178, 971).
    Now: The welcome asks you to "Allow Health", and Settings offers "Connect Health" for the same permission. "Connect calendar" is singular in one place and plural in the other.
    Should: Use one wording per connection in both places. The prototype welcome uses "Connect calendar" / "Allow Health" (system.js:214), so either Settings follows it or astrid picks the plural. Source: consistency.
    Tag: FIX
    Done: ✓ 7ef2798, ebcacab

14. [Low] Daily maximum stepper doesn't match the prototype
    Where: MiraFeatures/Settings/SettingsView.swift:833-841 ("Up to" in serif 17, filled `chip` circles with semibold Inter 16 "−"/"+", number serif 24). Prototype: system.css:666-671 (`.sy-ink-b`: 24 pt outlined circle with a line ring, serif 20 "−"/"+" in `--sub`, number 26).
    Now: These are the only filled −/+ circles in Settings, next to 16 pt row titles. The "Up to" text is 17 pt, which matches nothing else.
    Should: Use outlined serif −/+ as in the prototype, with the words at row size (serif 16). Source: prototype.
    Tag: FIX
    Done: ✓ 0bdf50b
# Settings and onboarding: UI expert review (interaction and states)

Lens: connect buttons in every permission state, toggles that show the real state, time pickers, going
back, skipping, relaunching mid-welcome, Delete everything, theme switch, rotation, Dynamic Type,
VoiceOver, and buttons that do nothing. Paths are under `Packages/MiraKit/Sources/` unless they start
with `Design/`. I checked every finding in the source. Items already ticked in `Design/audit/*` are
left out.

1. [High] Connecting calendars anywhere except the welcome brings every calendar in switched on
   Where: MiraFeatures/Settings/ConnectButtons.swift:18 (`Connect calendars` → `connections.connectCalendar()`); MiraServices/Connections.swift:59-62; `startCalendarsOff` is only called from MiraFeatures/Onboarding/OnboardingView.swift:501-503; MiraDomain/Lists.swift:106-122
   Now: suppose someone taps "Not now" on the welcome's calendar step, then later taps "Connect calendars" in Settings › Connections, on the Calendar page or in its sheet (all three use ConnectCalendarButton). No CalendarLink rows exist, so every device calendar is shown at once on Today, Calendar and in tracker counts. The same happens when access is granted in iOS Settings, and when a calendar is added in iOS after the welcome. That calendar has no link, so it shows as switched on.
   Should: every calendar Mira hasn't seen yet starts switched off, whichever button granted access (rule: "user picks which calendars to import (all start off)"; the comment at Lists.swift:106 says the same). Fix: move the `startCalendarsOff` call into `Connections.connectCalendar` (or the hidden-ids query), and run it on every refresh for calendar ids that have no link yet.
   Tag: FIX
   Done: ✓ dfd234e

2. [High] Delete everything switches every calendar back on
   Where: MiraDomain/DataTransfer.swift:145-152 (`wipe` every model in MiraSchemaCurrent, CalendarLink included); MiraFeatures/Settings/SettingsView.swift:1147-1157
   Now: Delete everything removes the CalendarLink rows. Calendar access is still granted, so each calendar has no link and counts as shown. Right after "Everything deleted", Today and Calendar fill with events from calendars she had switched off. The welcome isn't shown again (`finishedOnboarding = true`, line 1151), so she has no chance to choose again.
   Should: after a delete, every calendar is off until she switches it on (rule: all start off; "a calendar switched off vanishes everywhere"). Fixing finding 1 by marking unseen calendars off fixes this too. Or run `startCalendarsOff` straight after `deleteEverything()`.
   Tag: FIX
   Done: ✓ dfd234e

3. [High] Running the sample a second time leaves the first sample behind for good
   Where: MiraFeatures/Onboarding/OnboardingView.swift:577 (`sampleIDs = sample ? <new ids> : nil`), :537-539 (`lastRead` is @State, so it is lost on relaunch and on Replay); "Replay" button SettingsView.swift:364
   Now: the clean-up through `lastRead` only works within one run of the welcome. Two cases go wrong:
   (a) she uses the sample, then the app is closed or killed before "Open Today", or she later taps Settings › Account › Replay the welcome;
   (b) she then types her own words (`sampleIDs` becomes nil) or uses the sample again (`sampleIDs` is overwritten with only the new ids).
   Either way the first sample's tasks, page lines and projects stay as if they were her own. The Today SampleCard (SampleCard.swift:14), the "sample" tag and Settings › Data › Sample (SettingsView.swift:1062) no longer know about them, so "Clear sample" can't remove them.
   Should: sample ids are added to what is already stored, never replaced (`sampleIDs = (old ?? []) + new`). Only the clear flow empties them. The rule's clear-sample flow (welcome button, review link, Today card with Undo, Settings › Data) has to keep working after a relaunch and after Replay.
   Tag: FIX
   Done: ✓ 24008c0

4. [High] On the Mac, "Allow Health" and "Connect Health" do nothing, and the "off in Settings" help points to iOS
   Where: OnboardingView.swift:51 (`.health` step on every device), :170-174, :519-527; SettingsView.swift:955-957 (`Connect Health`); MiraServices/Health.swift:128,152-153 (`isHealthDataAvailable()` is false on macOS, so `requestAccess` returns false at once); ConnectButtons.swift:16, :33-38 (`OffInSettings`: the "Open Settings" button is iOS only, and the text says "Settings › Mira › Calendars")
   Now: the Mac welcome shows "Apple Health?" with an "Allow Health" button. Tapping it shows no prompt and turns into "Continue" beside empty rings. Settings › Connections on the Mac shows "Connect Health" forever, and tapping it does nothing. On the Mac, a refused calendar or location shows iPhone directions ("Settings › Mira › Calendars") and no button.
   Should: no button does nothing (BRIEF), and the Mac is checked wherever the feature exists. Leave out the Health step and the Connect Health button on the Mac, or replace them with a line saying Health is read on iPhone and iPad. On the Mac, OffInSettings should name System Settings › Privacy & Security › Calendars / Location Services and open that pane.
   Tag: FIX
   Done: ✓ dfd2ab2

5. [Medium] The welcome's calendar and weather steps ignore "already refused", unlike Settings
   Where: OnboardingView.swift:165-168 + :497-509 (calendar), :175-185 (weather); compare ConnectButtons.swift:16-17 and SettingsView.swift:965-973
   Now: after Replay the welcome, or a relaunch mid-welcome, a calendar that was refused before still shows "Connect calendar". iOS no longer asks, `calendarOn` stays false, and `connectCalendar` quietly moves to the next step (line 508), so it looks like the button skipped the step. "Show the weather" always moves on, whatever the answer (line 182). If location was refused, Back then shows "Not now" / "Show the weather" again, and the second tap does nothing but move on. Settings handles the same states with `wasRefused` and "Open Settings".
   Should: one rule for every connect button: once refused, say where to turn it on (OffInSettings) and offer Continue. Source: behaviours.md "Connected / not connected / denied"; prototype-callouts.md #33 ("Show the real answer, with how to turn it on later"); the shared ConnectCalendarButton comment ("so the three never disagree").
   Tag: FIX
   Done: ✓ ebcacab

6. [Medium] The Connections summary and card don't say how many calendars are shown
   Where: SettingsView.swift:248-250 (`"Calendars on"` from `hasAccess`); :929-933 (Calendars card has no meta); prototype system.js:504 (`N calendars · Health on/off`) and :554 (`N shown` on the Calendars card)
   Now: right after the welcome, every calendar is off (as the rules want), but the Settings list says "Calendars on · covers from Open Library". The Calendars card shows no count. The list line doesn't say whether Health is on, although the Connections page does.
   Should: as in the prototype, "N calendars · Health on/off" in the list and "N shown" on the card. Count them with the hidden-calendars query (CLAUDE.md: derived numbers come from a query).
   Tag: FIX
   Done: ✓ dfd2ab2

7. [Medium] Start and close-out are set in two places, with two different close-out times and different names
   Where: SettingsView.swift:711-716 (Planner › Your day: "Start the day", "Close out the night", "Close-out card shows from" → `closeFrom`); :879-896 (Notifications › Start and close: "Start your day", "Close out the day", its own "At" → `closeOutMinute`)
   Now: the close-out has two separate times, one for the Today card and one for the nudge, so they can disagree, for example card from 5 PM and nudge at 9 PM. The same ritual has three names: "Close out the night" / "Close out the day" / "close out". Start likewise: "Start the day" / "Start your day".
   Should: as in the prototype (system.js:542-543 Planner owns "Start the day at …" and "Close out at …"; Notifications only turns "Ritual prompts" on and off, :550), there is one start time and one close-out time, set in Planner, with the same name everywhere. Notifications keeps only whether to nudge.
   Tag: FIX
   Held for astrid (goes with architect 8)

8. [Medium] The Delete everything sheet re-opens already armed, clips at large text, and differs from the prototype
   Where: SettingsView.swift:1139-1166; prototype system.js:762-770
   Now: if she types "delete" and swipes the sheet down, `confirmText` is kept (it is only cleared by the two buttons), so the next open shows "delete" and a live red button. The sheet is fixed at `.presentationDetents([.height(260)])` with no ScrollView. With large text, the title, note, field and two buttons don't fit and the buttons fall off the bottom. It also lacks the prototype's "Export a copy first" row and the counts ("This removes 412 items, 63 notebook pages…"), and "Keep my data" is ghost, not the prototype's dark button.
   Should: clear `confirmText` on dismiss (`onDismiss`). Size to content or use `.medium` with a scroll view, so it works at every Dynamic Type size (BRIEF: check large text). Add the Export row and the live counts from a query, as in the prototype.
   Tag: FIX
   Done: ✓ 9c1bfb1

9. [Medium] Signing in from Settings quietly replaces the name she chose, and the name field doesn't update
   Where: Onboarding/AppleSignIn.swift:36-38 (always sets `name = givenName`); used in Settings at SettingsView.swift:357; NameField `text` is loaded only `.onAppear` (:323)
   Now: she sets her name to "Vee" in Settings › Account, then taps Sign in with Apple on the same page. The header and monogram switch to Apple's given name, but the "Your name" field still shows "Vee". If she types in the field again, her old text wins back. Two parts of one page disagree about her name.
   Should: Sign in with Apple fills the name only when none is set (rule: "user can change their name"; in the welcome, sign-in comes before the name step, so this only bites in Settings). NameField should follow `session.preferences.name` when it changes outside the field.
   Tag: FIX
   Done: ✓ ebcacab

10. [Medium] The custom accent picker is wider than an iPhone
    Where: SettingsView.swift:427-437 (`.frame(width: 400)` inside a popover that becomes a sheet on compact via `.presentationCompactAdaptation(.sheet)`)
    Now: on iPhone (375-430 pt wide), the "Your accent" sheet's content is 400 pt wide, so the colour wheel and its edges are cut off.
    Should: width capped by the container (`.frame(maxWidth: 400)`), as in the other settings sheets. BRIEF: check iPhone.
    Tag: FIX
    Done: ✓ ebcacab

11. [Medium] Delete everything leaves her nameless, and nothing asks her name again
    Where: SettingsView.swift:1150-1152 (fresh Preferences, `finishedOnboarding = true`)
    Now: after Delete everything, the name is gone (greetings and monogram fall back to "You"/blank), and the welcome, the one place that asks for the name, is skipped on purpose.
    Should: the rule says onboarding asks the name. Either keep the welcome's name step after a delete (show only that step) or keep the name. Both change the flow, so ask astrid first.
    Tag: ASK-ASTRID
    Held for astrid

12. [Low] The welcome's mini week always starts on Monday
    Where: OnboardingView.swift:476 and :701 (`today.adding(days: -today.weekday.rawValue)`; `Weekday.monday` is 0, MiraCore/LocalDay.swift:145), :707 (fixed "M T W T F S S")
    Now: on "Bring your calendar?", the week runs Monday to Sunday even when the week starts on Sunday or Saturday. Replay the welcome is the case where she has already chosen one.
    Should: start the week from `session.preferences.weekStart`, like every other week in the app (qa-log.md:111 / sweep #5 made week start consistent elsewhere).
    Tag: FIX
    Done: ✓ ebcacab

13. [Low] An invisible "Skip to Today" stays tappable and is read by VoiceOver
    Where: OnboardingView.swift:136-143
    Now: on the name step the button is see-through and disabled, but VoiceOver still reads "Skip to Today, dimmed". On the last step it has an empty label, opacity 0, and is not disabled. An invisible top-right area finishes the welcome, and VoiceOver lands on an unlabelled button.
    Should: leave the control out (or add `.accessibilityHidden(true)` and `.allowsHitTesting(false)`) whenever it is hidden. Source: BRIEF ("no button does nothing"; VoiceOver).
    Tag: FIX
    Done: ✓ ebcacab

14. [Low] Some tap targets are 28 pt, below the 44 pt the app uses elsewhere
    Where: SampleCard.swift:22-24 (× hide, 28×28); SettingsView.swift:834-838 (daily maximum −/+, 28×28); :557-566 and :416-422 (accent dots, 28×28)
    Now: the Today sample card's ×, the nudge −/+ and the accent dots can be tapped only in a 28 pt circle. SwitchRow (SettingsView.swift:664) and the welcome buttons (`minHeight: 46`) use 44 pt or more.
    Should: a 44 pt hit area (`.contentShape` / `.frame(minWidth: 44, minHeight: 44)`) around the same drawings, matching SwitchRow.
    Tag: FIX
    Done: ✓ 0bdf50b, ebcacab
# Settings and onboarding: software architect review (Dec 19)

Lens: structural consistency. I traced each finding in the source. I read the Swift but did not build it.
Not repeated here: the Claude key switch and the Keychain read (ask-search-architect 3 and 12), the Watch dropping weekStart
(today-architect 7), "Hide for today" stored three ways (today-architect 15), and paper spellings (notebook-architect 6).

1. [High] Widgets never see the user's settings: the app saves preferences to one place and the widgets read another
   Where: MiraDesign/MiraSession.swift:16-21 (`preferences.save()` uses the default `.standard`), MiraDesign/Preferences.swift:102-111 (`load`/`save` default to `UserDefaults.standard`) and :5 (the doc comment says "the App Group's when there is one, so widgets can read them"), App/MiraWidgets/WidgetReader.swift:17 (reads `UserDefaults(suiteName: MiraAppGroup)`), MiraServices/NudgeCoordinator.swift:11-34 (also `.standard`)
   Now: when the App Group is set (sync builds), the widget reads an App Group suite that nothing ever writes. Every widget gets `Preferences()`: the week always starts on Monday, so habit weeks, the Month widget's first column, tracker weeks and "Mira noticed" differ from the app when she picked Sunday or Saturday. The theme, accent and paper tone are always Studio/Ink, whatever she chose. Changing a setting also never reloads the widget timelines (`reloadAllTimelines` is only in MiraApp.swift:152 and the intents).
   Should: have one `Preferences.defaults` resolver (the App Group suite when `MiraAppGroup` is set, `.standard` otherwise) that is the default for `Preferences.load/save` and `NudgePreferences`. Move the existing `.standard` value over once. Reload widget timelines when `weekStart` or `themeKey` changes. The rule is one source of truth per setting, and the Preferences doc comment already says this is how it works. Add a test that a value saved by the session is the one `WidgetReader` would load.
   Tag: FIX
   Done: ✓ 0bdf50b

2. [High] "Clear sample" can move her own things to Trash: the sample is tagged by diffing every id before and after an async parse
   Where: Onboarding/OnboardingView.swift:552-577 (`liveBefore` is taken at :552, `page(for: today)` at :553 inserts today's page with no Undo (MiraDomain/Filing.swift:376-381), `await PageParser.parse` at :572, then the diff at :577), MiraDomain/Sample.swift:6-33, 36-58; Root/RootView.swift:149 (the welcome shows on any device whose local `finishedOnboarding` is false)
   Now: (a) On a fresh install, today's page doesn't exist yet. `page(for:)` creates it after the "before" snapshot, so today's page counts as sample. Clear sample then moves her whole page for today to Trash, with anything she wrote on it after the welcome. Going Back in the welcome doesn't remove that page either, because it isn't in the combined Undo. (b) Anything that becomes live during the `await` also counts as sample: a CloudKit import, a Watch capture or a Siri add. The welcome runs on every new device (finding 4), which is exactly when iCloud is pulling down her existing data, so her real tasks and projects can be tagged as sample and cleared. The tests (Tests/MiraDomainTests/SampleClearTests.swift:22-33) use `newPage`, not the `page(for:)` path the welcome ships, and nothing else writes during them.
   Should: tag what the sample made from the parse itself. PageParser/Filing already know each record they insert, so return their ids, or use the parse's combined Undo's targets, rather than a global before/after diff. Don't count the page as sample when it is today's page. Test the shipping path: `page(for:)`, with a record inserted by another context mid-parse.
   Tag: FIX
   Done: ✓ 24008c0

3. [High] "All calendars start off" holds only in the welcome; connecting from Settings or the Calendar turns every calendar on
   Where: Onboarding/OnboardingView.swift:497-503 (only here calls `startCalendarsOff`), Settings/ConnectButtons.swift:20 and MiraServices/Connections.swift:59-62 (`connectCalendar()` doesn't), MiraDomain/Lists.swift:15-18 (a deny-list: `CalendarLink.isHidden == true`), MiraDomain/DataTransfer.swift:219-221 (Delete everything wipes `CalendarLink`)
   Now: when she skips the calendar step and later taps "Connect calendars" in Settings › Connections or on the Calendar, every calendar shows at once. The choice is stored as "hidden" rows, so any calendar Mira hasn't seen is on: a calendar added later in iOS, the same calendars on a second device (EventKit identifiers are per device, while CalendarLink syncs), and every calendar after Delete everything (access stays granted, the links are gone). Tests/MiraDomainTests/HiddenCalendarTests.swift:44 covers only the welcome path.
   Should: astrid's rule (Dec 19): she picks which calendars come in, and all start off. Put the "new calendars start off" step in `Connections.connectCalendar()` so the three entry points share it. Better, store an allow-list (`isShown`) so an unknown calendar is off by default. Match links across devices by calendar title and account as well as id. Test the Settings path and a calendar Mira hasn't seen.
   Tag: FIX
   Done: ✓ dfd234e

4. [High] Every preference is device-only, but the app says or assumes otherwise
   Where: Settings/SettingsView.swift:345 ("Sign in to keep your name on your other devices."), Onboarding/AppleSignIn.swift:29-37 (the name comes from `credential.fullName`), MiraDesign/Preferences.swift:102-111 (UserDefaults only, no `NSUbiquitousKeyValueStore` anywhere, and no KVS entitlement in App/*/*.entitlements)
   Now: name, finishedOnboarding, sampleIDs, weekStart, awake hours, rituals, closeFrom, the weekly reset's done/dismissed week and the theme all live in one device's UserDefaults. Signing in on a second device doesn't bring the name back: Apple returns `fullName` only on the first authorisation, and nothing syncs it. A new iPad or the Mac shows the welcome again (finding 2 has what that does to the sample) and starts on Monday weeks with 7 AM to 11 PM awake hours. The data those settings shape does sync, so a habit's "this week" and the weekly reset differ between her devices. Delete everything resets preferences only on the device where she tapped it.
   Should: give settings that describe her, not the device, one synced home (KVS, or a small synced settings record through Commands): name, weekStart, awake hours, rituals, closeFrom, reset day and week, theme, finishedOnboarding and sampleIDs. Keep handedness and pageFlow per device. Until that exists, the account line must not promise the name on other devices. Which settings follow her is a product call.
   Tag: ASK-ASTRID (which settings sync); the copy at :345 is FIX
   Held for astrid (which settings sync). Copy at :345: ✓ 7ef2798

5. [Medium] Export is still not a backup, and Mira can't read its own export
   Where: MiraDomain/DataTransfer.swift:8-102 (MiraExport), Settings/SettingsView.swift:1054 ("A readable copy of everything"), Tests/MiraDomainTests/LibraryAndAskTests.swift:150-162; soundness audit item 6 is ticked as fixed
   Now: the export has no Areas, no Occurrences (which days a repeating task was done, moved or let go), no Routines, no DayRecords (mood, sleep, intentions, started and closed days), no HabitLog amounts (only the days with a value above 0), no milestone dates or done state, no project area or focus, no collection photos, and no CalendarLink, FilingRule or MiraAction. Links are by title, so two projects with the same name merge, and lists already merge at :91 (`uniquingKeysWith`). Nothing in the codebase decodes `MiraExport` except one test, so an export can't be brought back after Delete everything. The test only checks that arrays aren't empty.
   Should: the audit offered two options: make it a backup or call it a summary. Either export every model in `MiraSchemaCurrent.models` with ids, add `importBackup` as a Command, and test export → delete everything → import equality, or rename it "Export a summary" and change the copy at :1054.
   Tag: FIX
   Done: ✓ 9c1bfb1 (renamed "Export a summary"; no backup import)

6. [Medium] Delete everything leaves device-only state behind and keeps Undos that point at deleted records
   Where: Settings/SettingsView.swift:1147-1158; MiraServices/NudgeCoordinator.swift:9 (`mira.nudgeSettings`), Settings/NebulaImportSheet.swift:26 (`mira.nebulaImportMap`), Today/PlanMyDayCard.swift:16, Today/NoticedLine.swift:12, Calendar/CalendarView.swift:25 (`@AppStorage` keys), MiraDesign/MiraSession.swift:52 (`actionLog`)
   Now: the card says "with your name, settings and Claude key". Preferences and the key are reset. Nudge settings (quiet hours copied from the old awake hours, daily maximum, Mira noticed kinds, remindersOnly), the dismiss keys and the Nebula map stay. The in-memory `actionLog` and any visible toast keep Undos that write to records `deleteEverything` just destroyed, so "What Mira did › Undo" acts on records that no longer exist.
   Should: one `resetDeviceState()` next to `deleteEverything()` that clears every Mira key (preferably all under one prefix or suite), resets `NudgePreferences`, empties `actionLog` and dismisses the toast. Test that after Delete everything every Mira defaults key is gone.
   Tag: FIX
   Done: ✓ 9c1bfb1

7. [Medium] Proactivity and awake hours are copied into nudge settings by the view, so they drift apart
   Where: Settings/SettingsView.swift:689-706 (awake hours are written into `NudgeSettings.quietStart/End`), :1003-1014 (proactivity is written into `NudgeSettings.remindersOnly`), compared with MiraServices/NudgeCoordinator.swift:25-31 (name, awakeStart and the rituals are read from Preferences at plan time)
   Now: the planner reads some preference-backed values live and gets others from copies made in a view. The copies only happen when the setting changes in Settings. After Delete everything, proactivity is Helpful but `remindersOnly` stays true. Awake hours set before this code existed, or set on a device whose nudge store was never written, never reach quiet hours.
   Should: one source per value. The planner derives `remindersOnly` from `Preferences.proactivity` at plan time, the way it already reads the rituals. Quiet hours default to the awake hours, and only an explicit override is stored in `NudgeSettings`. No view writes one store to keep another in step.
   Tag: FIX
   Done: ✓ 0bdf50b

8. [Medium] Start and Close out have two switches and two times on two Settings pages
   Where: Settings/SettingsView.swift:711-715 (Planner: "Start the day", "Close out the night", closeFrom with default 5 PM, in Preferences), :880-892 (Nudges: "Start your day", "Close out the day", closeOutMinute with default 9 PM, in NudgeSettings); MiraCore/NudgePlanner.swift:285, 290 (both switches must be on)
   Now: turning the ritual off in Planner silently stops the notification, but the Nudges page still shows its switch on. Turning the notification off keeps the card. The close-out card shows from 5 PM while its notification comes at 9 PM, and the two pages use different names for the same thing ("night" and "day").
   Should: one setting per ritual, kept in one store. The Nudges row should read as "also notify me", shown and disabled when the ritual is off on Planner, with one name used on both pages. Whether the card and the notification share one time is a product call.
   Tag: ASK-ASTRID
   Held for astrid

9. [Medium] Apple Health shows "connected" after a No, and on a Mac "Connect Health" does nothing
   Where: MiraServices/Health.swift:169-173 (`statusForAuthorizationRequest == .unnecessary`), Settings/SettingsView.swift:939-958, Onboarding/OnboardingView.swift:519-526 (comment: "On only when Health really answered yes (not on a Mac, not after a no)")
   Now: `.unnecessary` means she was asked, not that she allowed it. HealthKit never tells an app that read access was declined. After she taps Don't Allow, Settings says "connected" with steps, sleep and mindful ticked, and the welcome shows its rings filling. On a Mac, `isAvailable` is false, yet the Health card still offers "Connect Health". `requestAccess` returns false and nothing happens (rule: no button does nothing).
   Should: keep the state honest. "Asked" goes with the copy "Mira reads what Health shares", and a metric counts as connected only once it has returned a value. Hide the Health card and the welcome step where `health.isAvailable` is false, so the Mac drops them. Fix the comment.
   Tag: FIX
   Done: ✓ dfd2ab2

10. [Medium] The welcome's "sample" flag survives editing on iPhone and Mac
    Where: Onboarding/OnboardingView.swift:306-308 (the sample fills the editable `typed` field), :365 (`TextField` bound to `typed`), :533 (`input = sample ? "sample" : typed`), :537 (same input means "nothing new to read"), :577
    Now: she taps "Use a sample" and rewrites the lines into her own. `sample` stays true, so: (a) her own lines are recorded in `sampleIDs` and go to Trash with Clear sample; (b) after Back then Show me, the read is skipped because `input` is still "sample", and the answer lists the old lines instead of what she typed.
    Should: set `sample = false` as soon as `typed != Self.sample`, and key `lastRead` on the actual text. The iPad canvas path already keys on the drawing.
    Tag: FIX
    Done: ✓ 24008c0

11. [Medium] The Nebula import can bring in everything twice, and its Undo lives only in the sheet
    Where: MiraDomain/NebulaImport.swift:13-15 (the dedupe map is "kept by the app on the device"), Settings/NebulaImportSheet.swift:203, 228 (`UserDefaults.standard`), :175-181 ("Undo the import", with no `session.show`)
    Now: import a backup on the iPhone, then import the same file on the iPad or Mac, and every area, project, task, habit and person is made again: that device's map is empty and the records synced to it. The import's Undo is a button in the sheet. Once the sheet closes there is no toast and no entry in What Mira did, unlike every other import (`importLines` goes through `session.show`, SettingsView.swift:1136-1137).
    Should: store the Nebula id on the record it became. An optional `sourceID` needs a new VersionedSchema and a migration stage per CLAUDE.md. Dedupe against that rather than per-device defaults. Hand the import's Undo to `session.show` like the list import does.
    Tag: FIX
    Done: ✓ 0bdf50b

12. [Low] Preferences are decoded three ways, and one new non-optional field would reset all of them
    Where: MiraDesign/Preferences.swift:102-107 (synthesized `Decodable`, so `try?` returns `Preferences()` on any missing key), MiraServices/NudgeCoordinator.swift:18-31 (two more decoders of the literal key "mira.preferences")
    Now: the convention that new fields must be optional "so older preferences decode" is enforced only by comments. Synthesized decoding ignores property defaults, so one non-optional field added later fails the whole decode. Name, theme and `finishedOnboarding` would all reset, and the welcome would come back. The planner keeps its own copy of the key and the field names.
    Should: a hand-written `init(from:)` using `decodeIfPresent` with defaults, a test that decodes a minimal old blob, and one `Preferences.load` that the planner reads from.
    Tag: FIX
    Done: ✓ 0bdf50b

13. [Low] Test builds' "Sample day" writes into her real preferences
    Where: App/Mira/MiraApp.swift:64-69 (sets `finishedOnboarding` and `name = "Sam"` on the session, whose didSet saves to the same `mira.preferences` key); Settings/SettingsView.swift:1197 ("Your own planner is kept as it is")
    Now: turn the sample day on and back off, and her real preferences are left with the name "Sam" (if she had none), and the welcome state follows the launch flags rather than her own.
    Should: the preview world uses its own UserDefaults suite (or a session that doesn't save), as it already does for the store.
    Tag: FIX
    Done: ✓ 0bdf50b

14. [Low] No tests for the paths that ship
    Where: Packages/MiraKit/Tests
    Now: these have no test: the welcome's sample tagging through `page(for:)` (finding 2), calendars starting off when connected from Settings (3), where preferences are saved compared with where widgets read them (1), Delete everything clearing device state (6), an export round trip (5), and decoding old preferences (12). The rules sit in views (OnboardingView, DataSettings), so they can't be tested as they are.
    Should: move the welcome's read-and-tag step and the Delete-everything sequence into MiraDomain or MiraSession methods and test them there.
    Tag: FIX
    Done: ✓ dfd234e, 0bdf50b, 24008c0, 9c1bfb1 (no export round trip: export is now a summary)
