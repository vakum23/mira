# Ask Mira and Search: designer and UI review

Reviewer: designer and UI expert together. Sources: `Packages/MiraKit/Sources/MiraFeatures/Ask/AskView.swift`,
`MiraFeatures/Search/SearchView.swift`, `MiraDomain/Ask.swift`, `MiraDomain/SearchQueries.swift`, against
`Design/prototype/js/pages/system.js` (ask, search), `css/pages/system.css` and the `*-mid-_ask.png` /
`*-mid-_search.png` shots in `Design/prototype-shots/audit/`.
Already-tracked open items left out on purpose: `ask.act` (the confirm sheet before Mira acts), `log.undo` /
`log.redo` (Redo in the log). `sr.filter` is still open in behaviours.md; Search 1 below covers it in more detail.

## Ask Mira

1. [High] A cited item looks different in Ask, in Search and in the place where it lives
   Where: AskView.swift:299-305 (SourceCard marks), :318-326 (sub line); SearchView.swift:260-269 (docMark), :288-297 (what); prototype system.js:265-268 `cite()`
   Now: In Ask a project is a filled dot, a note is a book icon, a person is a line icon, and every task **and event** is a rounded square (default case). In Search a project is a hollow ring and a note is three lines. The sub lines also differ: Ask says "project", "person", "today"; Search says "Project", "Person", "Task". Events are never drawn as the ● event mark that Today and Calendar use.
   Should: Use one shared mark for each kind, with the prototype's `U.glyph` rules: ● for events and projects, ▢ for tasks, ≡ for notes, a monogram for a person, a cover for a collection item. Use one sub-line helper so Ask and Search say the same thing, with the prototype's detail ("3 of 12 · Mar 31", "note · Dec 16", "birthday Jan 9"). Sources: prototype `cite()`, and the brief's rule that one item looks the same everywhere.
   Tag: FIX
   Done: ✓ 2bd4618

2. [High] A tapped note opens the item editor, not the note page in the Library
   Where: AskView.swift:189 (`.entry` → EditorSheet for notes too); same in SearchView.swift:301 and :155 (Latest); LibraryView.swift:22 has a `.note(Entry)` detail page; MiraSession.swift:35-39 `Opening` has no `.note`
   Now: Tapping a note card in Ask, or a note result or Latest row in Search, opens the task/event editor sheet.
   Should: It should open the note's own page in Library › Notes, where notes live (prototype `data-route="/library/note"`, system.js:265, :427). Add `Opening.note(UUID)`.
   Tag: FIX
   Done: ✓ 2bd4618

3. [High] The answer appears before the thinking dots, and the dots come after it
   Where: AskView.swift:170-181 (turn appended with the full answer, then `thinking = true`), :112-114 (dots below the turns)
   Now: The rules answer shows straight away. Then the breathing orb and dots appear under it while the on-device model rewords the answer, and the text swaps in place. When there is no model or the answer has more than one fact, no dots show at all.
   Should: Show the question rising in, then the orb with dots about 1 s, then the answer writing in (`.write`), the FROM cards rising at 0.5 s and the footer at 0.7 s (prototype `ask()` system.js:312-317, `msg()` :273-275). Rewording should happen while the dots show, not after the answer is visible.
   Tag: FIX
   Done: ✓ 2bd4618

4. [Medium] After "Do it" the turn has no Undo and sends you to another tab
   Where: AskView.swift:247-248
   Now: The turn reads "Done. You can undo it from What Mira did." On iPhone and iPad landscape, What Mira did is a separate tab, so undoing takes a tab switch.
   Should: Add a new Mira line ("Done. 3 moved to Friday…") with an inline ghost **Undo** that turns into pencil "undone" (prototype `moved`/`reminded` answers and `msg()` footer, system.js:258-259, :275). The toast's Undo stays as well.
   Tag: FIX
   Done: ✓ 2bd4618

5. [Medium] When Ask finds nothing, there is no way on to Search
   Where: Ask.swift:186 ("I couldn't find anything about that."); AskView TurnView has no Search button
   Now: The turn ends with no next step.
   Should: Show a ghost "Search instead" button with the search icon that opens Search with the question filled in (prototype `none` answer + `a.search`, system.js:262, :275). This mirrors Search's "Ask Mira instead".
   Tag: FIX
   Done: ✓ 2bd4618

6. [Medium] An answer lists up to 8 things but shows only 4 cards
   Where: AskView.swift:240 (`citations.prefix(4)`); Ask.swift:97 (8 for a day), :145 (6 for Inbox), :128 (6 for deadlines)
   Now: "8 things today" shows 4 FROM cards, and the other items can't be opened from the answer.
   Should: Show every item the text names, or end with a "+N more" chip that opens them (e.g. in Search). Rule: no item named in the answer is a dead end.
   Tag: FIX
   Done: ✓ 2bd4618

7. [Medium] What Mira did lists rows out of time order, with no day heading and no "See all"
   Where: AskView.swift:344-359
   Now: Ask's changes come first, then filings, so a 7:02 AM change can sit above a 2:04 PM filing. There's no "TODAY" day heading. When the list is cut to 5 (iPad portrait) or 6 (Mac), the rest is hidden and there's no link to it.
   Should: Merge the two lists and sort them newest first. Add the small-caps day heading (`sy-log-day`) and a "See all N" link that opens the full log (prototype `logList()` system.js:284-287; padP-mid-_ask.png shows "TODAY" and "See all 8").
   Tag: FIX
   Done: ✓ 2bd4618

8. [Medium] Ask's What Mira did and Inbox's Mira did disagree, and the tab count is wrong
   Where: AskView.swift:337 (filings from the last 24 h, no why), :366 (one line); InboxView.swift:446, :459 (7 days, with the why line); AskView.swift:47, :56 (count = `actionLog` only)
   Now: The same filings show over a different time window and without the reason. "What Mira did · 2" counts only Ask's changes, while the card under it also lists filings.
   Should: Use one query and one row for both places: what changed, why, and an Undo (Design/feedback/smarter-mira.md §1). The count should be the number of rows the tab shows that can still be undone (prototype system.js:302).
   Tag: FIX
   Done (part): ✓ 2bd4618 (count is the undoable rows; merged, sorted, why line). Not done: Inbox still reads its own 7-day list

9. [Medium] The iPhone layout doesn't match: big title, card wrapper, composer not docked
   Where: AskView.swift:51 (34 pt "Ask Mira" on every device), :100-133 (conversation in a card with the composer inside the scroll); prototype system.js:294-298, system.css:751-756; phone-mid-_ask.png
   Now: On iPhone the page shows a large "Ask Mira" title, then the tabs, then a white card holding the thread, chips and field. All of it scrolls.
   Should: On iPhone show the tabs only, with no title. The thread sits on the paper with no card, and the chips and composer dock at the bottom above the tab bar (`sy-ask-dock`). iPad and Mac keep the title and the card.
   Tag: FIX
   Done: ✓ 2bd4618

10. [Medium] The layout is chosen by width, so a 13-inch iPad in portrait gets the landscape layout
    Where: AskView.swift:28-32 (`width >= 900` → tabs); SearchView.swift:33 (same rule)
    Now: An iPad Pro 13" in portrait (1032 pt) gets Ask's tabs and Search's two columns. The prototype's iPad portrait stacks the conversation over the log (padP-mid-_ask.png) and puts Search in one column (padP-mid-_search.png).
    Should: Decide by device and orientation, as Today does for padP and padL, not by a 900 pt width.
    Tag: FIX
    Done: ✓ 2bd4618

11. [Medium] Plan my day and Mira noticed don't connect to Ask
    Where: Ask.swift:81 ("my day" → plain list of today); PlanMyDayCard.swift:49 (`session.perform`, not `performFromAsk`); NoticedLine.swift (Today only)
    Now: Asking "plan my day" lists today's items but never makes the Plan my day offer that Today does on the same overfull day. Moves accepted in Plan my day don't show in What Mira did. A "Mira noticed" line never shows in Ask or the log.
    Should: Decide whether Ask answers "plan my day" with the same card, and whether Plan my day moves and the day's noticed line appear in What Mira did. The prototype doesn't cover this; it's new flow from smarter-mira.md.
    Tag: ASK-ASTRID
    Held for astrid

12. [Low] "Not now" erases Mira's answer
    Where: AskView.swift:257
    Now: The answer text is replaced with "Okay, I left it." and the proposed change disappears, while the FROM cards stay.
    Should: Keep the answer and drop only the action row, as "Not now" in the prototype just closes the confirm (system.js:336-338). Optionally add a pencil "left it" note.
    Tag: FIX
    Done: ✓ 2bd4618

13. [Low] The send button does nothing when the field is empty
    Where: AskView.swift:145-148 (and :165 guard)
    Now: Tapping the dark arrow with an empty field does nothing, with no feedback.
    Should: Dim and disable it until there's text, or shake the field, which is the app's rule for empty input (behaviours.md: "rejects empty input with a shake"). Rule: no button does nothing.
    Tag: FIX
    Done: ✓ 2bd4618

14. [Low] Hand-made card and shadow colours instead of the theme's
    Where: AskView.swift:131-132 (own background and `Color(red: 0.35…)` shadow), :153; SearchView.swift:92
    Now: The conversation card and the field use one-off brown shadows that don't come from MiraTheme. They stay brown in dark mode and don't match `Card`'s `miraCardShadow()` (Theme.swift:145).
    Should: Use `Card` / `miraCardShadow()` and a themed field shadow token. Rule: MiraTheme colours only.
    Tag: FIX
    Done: ✓ 2bd4618

15. [Low] VoiceOver reads a turn as loose pieces
    Where: AskView.swift:224-263
    Now: The question bubble, the answer, each FROM card and the time are separate elements with no speaker, so VoiceOver reads "what's left…", "Social club is…", "2:20 PM" with no "You" or "Mira". Source cards read only their title and sub, with no hint that they open something.
    Should: Give the bubble the label "You asked: …" and the answer "Mira: …". Each card should read its title, where it lives, and have an "Opens …" hint.
    Tag: FIX
    Done: ✓ 2bd4618

## Search

1. [High] Results are one flat list, not grouped like the prototype
   Where: SearchView.swift:195-237; prototype `group()` and `/search` render, system.js:403-439
   Now: All matches sit in one card, up to 60 rows, under multi-select chips ("Tasks and events", "Notes", "People", "Collections", "Projects") with no counts and no "All". There's no "N results for 'q'" line.
   Should: Group results in cards by kind (Items, Handwriting, Notes, People, Collections, Dates), each with a count and "+N more", 3 per group on iPhone and 4 elsewhere. Add a single-choice filter All/Items/Handwriting/Notes/People/Collections/Dates with counts, hiding zero chips, and the grey sub line "12 results for 'venue'" on iPad and Mac. (behaviours.md `sr.filter` is still open; this lists the full gap.)
   Tag: FIX
   Done: ✓ 2bd4618

2. [High] Handwriting matches can't be tapped and don't say which page
   Where: SearchView.swift:177-193 (`pagesCard` rows are plain `Text`)
   Now: Matching lines show in Caveat but do nothing when tapped. There's no date, no "your page" label and no note of what each line became.
   Should: Each line is a button that opens that page in the Notebook, with the pencil label "Tue, Dec 15 · your page · *task · social club*" (prototype `sy-sr-ink`, system.js:406). The notebook overview's handwriting search opens the page with the words highlighted (all-gaps.md F1), so do the same here.
   Tag: FIX
   Done: ✓ 2bd4618

3. [High] Notes open in the item editor, not their Library page
   Where: SearchView.swift:301 (results), :155 (Latest)
   Now / Should: Same as Ask 2. A note opens its page in Library › Notes (prototype `data-route="/library/note"`).
   Tag: FIX
   Done: ✓ 2bd4618

4. [Medium] Habits can't be found
   Where: SearchQueries.swift:17-39 (`searchDocs` covers entries, people, collections, items and projects; habits are a separate model in MiraModel/Planning.swift)
   Now: Searching "walk" or "water" finds nothing for the habit.
   Should: Habits appear under Items as "habit · daily" and open the habit (prototype `searchPools`, system.js:380).
   Tag: FIX
   Done: ✓ 2bd4618

5. [Medium] A book or place opens its collection, not the item
   Where: SearchView.swift:305-307; AskView.swift:193-195; `Opening` has no item case
   Now: Tapping "The Loft on 9th" or a book opens the Library on the whole collection, and you have to find the item again.
   Should: Open the item's own sheet over its collection (prototype `data-sheet="collection-item"`, system.js:385, :265).
   Tag: FIX
   Done: ✓ 2bd4618

6. [Medium] Jump to › This week lands on the Day view
   Where: SearchView.swift:123-125 (`openPlace(.calendar)` only); CalendarView.swift:14 (`period = .day`)
   Now: The row says "Dec 14 to 20" but opens Calendar on today's Day view.
   Should: Open Calendar on Week (prototype route `/calendar/week`, system.js:425). Add an opening for the period.
   Tag: FIX
   Done: ✓ 2bd4618

7. [Medium] The empty page on iPhone shows four cards, not two
   Where: SearchView.swift:44-46
   Now: On iPhone the empty page shows Recent, Jump to, Latest and From your pages.
   Should: On iPhone show Recent and Jump to only. Latest and From your pages are for iPad and Mac (prototype system.js:431; phone-mid-_search.png). See Ask 10 for the 13" iPad portrait column rule.
   Tag: FIX
   Done: ✓ 2bd4618

8. [Medium] The search word isn't marked in results, and people and collections look like task rows
   Where: SearchView.swift:216-236 (highlight only in `pagesCard`, :271-277)
   Now: Result titles don't show the matched word. People are a line icon with "Person". Books and places are a book icon with "in Books". Note bodies aren't shown.
   Should: Mark the match with the highlighter (`hl()`, system.js:96) in titles and note bodies. People get a monogram, their about line and birthday. Collection items get their cover. Notes show a body snippet (prototype `group()`, system.js:407-410).
   Tag: FIX
   Done: ✓ 2bd4618

9. [Medium] An event shows as a task square in results but a dot in Latest
   Where: SearchView.swift:263 (`case .item: kindMark(.task)`), compare :157 and :254 (Latest uses the real kind)
   Now: The same event shows a ● in Latest and a ▢ in results. Projects are a hollow ring here and a filled dot in Ask.
   Should: Draw the mark from the entry's real kind, using the one shared mark set (Ask 1).
   Tag: FIX
   Done: ✓ 2bd4618

10. [Low] The "Nothing for 'q'" state is styled differently from the prototype
    Where: SearchView.swift:207-213
    Now: Caveat pencil text with a small soft "Ask Mira instead" button.
    Should: An italic serif H2 "Nothing for 'q'" with a dark "Ask Mira instead" button (prototype `sy-none`, system.js:433).
    Tag: FIX
    Done: ✓ 2bd4618

11. [Low] The keyboard opens every time Search opens on iPhone and iPad
    Where: SearchView.swift:59-63
    Now: The field is focused after 200 ms on every device, so the keyboard covers Jump to and Recent on iPhone.
    Should: Autofocus only on the Mac, for ⌘K (prototype `ctx.isMac ? 'autofocus' : ''`, system.js:421).
    Tag: FIX
    Done: ✓ 2bd4618

12. [Low] The "Ask Mira" button keeps its words on iPhone
    Where: SearchView.swift:82
    Now: Orb plus "Ask Mira" on every device, which squeezes the field on a small iPhone.
    Should: On iPhone show the orb only, with "Ask Mira" as its VoiceOver label (system.css:184-185; phone-mid-_search.png).
    Tag: FIX
    Done: ✓ 2bd4618

13. [Low] The clear button is a tiny bare glyph
    Where: SearchView.swift:74-76
    Now: A 12 pt × with no frame or background, well under a 44 pt touch target.
    Should: A 28 pt round paper-2 button with the × (prototype `.sy-sclear`, system.css:180), and a 44 pt hit area.
    Tag: FIX
    Done: ✓ 2bd4618

14. [Low] Results stop at 60 without saying so
    Where: SearchView.swift:217
    Now: Matches past 60 are dropped with no sign that there are more.
    Should: Show "+N more" per group (Search 1), or a "Showing 60 of N" line.
    Tag: FIX
    Done: ✓ 2bd4618

15. [Low] The "‹ Today" back link is grey and uses a raw font
    Where: RootView.swift:285-292 (shared by Search, Inbox, Settings)
    Now: The link is `MiraTheme.sub` grey in `Font.custom("Inter", 13.5)`.
    Should: Accent colour, Inter 14 medium, through a MiraTheme font (prototype `.ph-back` in components.css:427 uses `var(--acc)`; padP/phone search shots show the amber "‹ Today"). Rule: MiraTheme fonts only.
    Tag: FIX
    Done: ✓ 2bd4618
# Ask Mira and Search: software architect review

Lens: structural consistency. Do answers come from the same Queries the screens use? Do all writes go through Commands with an Undo? Is the search index right? Model fallback, the Claude key, main-thread work, tests.

Already reported elsewhere, so not repeated here:
- Siri/Ask `.add` parsing and filing paths (inbox-architect 2, 3, 7, 9, 13)
- Milestone "reached" and "next step" disagreeing between Vision and `deadlines()`/`nextTask` (vision-architect 1, 4). Ask's due and project answers inherit this.
- "What's on a day" being built several ways (today-architect 1). Ask is one more of those ways (see Ask 6).

## Ask Mira

1. [High] "I did gym" / "mark gym done" un-ticks a repeating task that is already done today, and Siri does the same
   Where: Packages/MiraKit/Sources/MiraDomain/Ask.swift:201-204 and :217-223 (`findOpen` checks `e.status == .open`, the series status), :233 (`toggleDone`); MiraDomain/Commands.swift:104-117; App/Shared/MiraIntents.swift:75-76 (`!e.isDone` on the series, then `toggleDone`)
   Now: a repeating entry's own status is always `.open`. Done-ness lives on today's Occurrence. So `findOpen` offers "Mark “Gym” done" even when today's gym is already ticked. "Do it" then calls `toggleDone`, which flips the occurrence back to open, and the toast says "Not done". `MarkDoneIntent` has the same check and the same toggle, so a widget or Siri "mark done" can un-tick it too.
   Should: "mark done" sets done and never toggles. Check today's occurrence status (the `DayItem` from `items(on:)`, as Today does) and not `Entry.status`. Add a `markDone(_:on:)` command, or make the Ask and intent paths skip the call when today's item is already done.
   Tag: FIX
   Done: ✓ 2bd4618

2. [High] "Move gym to Friday" moves the whole repeating series, with no question
   Where: MiraDomain/Ask.swift:206-212, :228-230 (`commands.move(e, to: .day(day))`, which defaults to `scope: .everyTime`, Commands.swift:133)
   Now: for a repeating entry, Ask changes the series start day, so every future occurrence moves. Every other move path either moves only that day (TodayView.swift:427, TodayCards.swift:251, NudgeCoordinator.swift:97, Rituals.swift:57) or asks "This day only / every time" (MiraDesign/ItemEditor.swift:91). The confirm card says "Move “Gym” to Friday" with no scope.
   Should: the same rule as Today. A repeating item moves this occurrence only: `scope: .thisDayOnly, from:` the occurrence day that `findOpen` matched. Or the confirm card offers the editor's two choices.
   Tag: FIX
   Done: ✓ 2bd4618

3. [High] The "Your own Claude key" switch controls nothing: Ask, parsing and Plan my day never use it
   Where: MiraServices/Claude.swift:240-246 (`ClaudeAccount.run(…enabled:)` has no callers in Sources or App); MiraFeatures/Ask/AskView.swift:173-181 and :377-398 (only `FoundationModels`); MiraFeatures/Settings/SettingsView.swift:1230 (the card's promise), :238 ("On device · …"), :586 ("Answers are worked out on this device. Nothing goes to a server.")
   Now: you can save a key, test it and turn it On. Nothing reads `preferences.claudeKeyOn`, so the switch changes nothing (rule: no button does nothing). The card says that "the text Mira works with for Ask, reading unclear lines and Plan my day is sent to Anthropic". Privacy is fine today: nothing is sent except the Test key call. But the privacy copy and the code have no link. Once the key is wired in, the AI summary (:238) and the "Always" card (:586) will still say "on device / nothing goes to a server".
   Should: follow Design/feedback/smarter-mira.md. When `claudeKeyOn` is set, Ask calls `ClaudeAccount.run(effort: .medium)` with only the facts that `AskEngine` built, keeps the "What Ask may read" filters, and falls back to the rules and on-device answer for any `onDevice` result. Actions still go through the confirm card. Settings › AI summary and the "Always" lines read `claudeKeyOn`. Until that is built, hide the On/Off switch or label it "coming".
   Tag: FIX
   Done: ✓ 2bd4618

4. [Medium] Ask's changes go into a separate log that lives only in memory, while "What Mira did" also reads a stored log
   Where: MiraDesign/MiraSession.swift:52 and :75-80 (`actionLog`, an in-memory array); MiraFeatures/Ask/AskView.swift:337 (`miraDid(since: 1 day ago)`) and :344-359 (merges the two lists); MiraDomain/Learning.swift:15 (`miraDid`, a 7-day default, stored `MiraAction`); App/Shared/MiraIntents.swift:23 (Siri add: `_ =`, Undo dropped); MiraFeatures/Today/PlanMyDayCard.swift:49 (`session.perform`, not logged)
   Now: when the app relaunches, every Ask change and its Undo is gone from What Mira did, while page filings stay. Changes made by Siri and Plan my day never appear. The card uses a 1-day window and the query defaults to 7 days. The two lists are concatenated, not sorted by time. Settings says "Every change Mira makes is listed, with Undo" (SettingsView.swift:589), which isn't true.
   Should: one log. Ask, Siri and Plan my day record a `MiraAction` (a new kind value, so no schema change), as filings already do. What Mira did reads only `miraDid`, and Take back/Undo goes through Commands.
   Tag: FIX
   Not done: Ask changes still live in an in-memory log beside the stored MiraAction log (Siri add is now recorded); one persisted log needs a take-back path for each Ask change

5. [Medium] The toast's Undo and What Mira did's Undo are two separate handles on one Undo, so a change can be reverted twice
   Where: MiraDesign/MiraSession.swift:79 (`toasts.show(tracked(undo))`), :83-87 (`undoLogged`), :136-141; MiraFeatures/Ask/AskView.swift:248
   Now: if you tap Undo on the toast, the log row stays "Undo" and isn't marked undone. Tapping it later reverts again. That rewrites the entry's status, day or occurrence to the old snapshot, on top of any change you made since. For "add", the second revert targets something already deleted. The turn keeps saying "Done. You can undo it from What Mira did." after an undo.
   Should: one Undo with an "undone" flag that both handles share. Mark the log row undone when the toast's Undo runs. The prototype does this: `log.undo` marks the row and offers Redo, system.js:322-323.
   Tag: FIX
   Done: ✓ 2bd4618

6. [Medium] "What's left today?" counts differently from Today: no Apple Calendar events, and an event under way disappears
   Where: MiraDomain/Ask.swift:88-100; compare MiraFeatures/Today/TodayCards.swift:127 (`calendarEvents`, which the Schedule adds) and MiraDomain/Queries.swift:78-82 (`taskCount`)
   Now: Ask reads only `items(on:)`. Events from her calendars, which fill the Today Schedule, are never mentioned. "Nothing left today." can show while Today has three device events left. The filter `startMinute >= minute` drops an event that started at 2:00 and runs until 3:00 when it's 2:20. Today shows that event as "now". The lead "5 things today" counts tasks and events together, which no other screen does.
   Should: Ask reads the same "day" query that today-architect 1 asks for: Mira items, plus device events with hidden calendars removed, with "left" meaning end > now. Ask lives in MiraDomain, so AskView passes the Connections events in, the way Today gets them.
   Tag: FIX
   Done: ✓ 2bd4618

7. [Medium] "How are my habits going?" calls a habit that isn't due today "not yet today"
   Where: MiraDomain/Ask.swift:148-154 (`habits().filter { !$0.isPaused }`); compare MiraDomain/Queries.swift:201-207 (`habitsDue(on:)`, which Today and the widgets use)
   Now: a Tuesday/Thursday habit is listed on a Wednesday as "not yet today". Today doesn't show it at all.
   Should: use `habitsDue(on: today)` for the "today" part. Habits not due can show only their streak, or be left out.
   Tag: FIX
   Done: ✓ 2bd4618

8. [Medium] Siri "Add to Mira" reuses Ask's add, but it doesn't reload the widgets and drops the Undo
   Where: App/Shared/MiraIntents.swift:20-25; compare :78, :124, :179, :210 (each other intent calls `WidgetCenter.shared.reloadAllTimelines()`)
   Now: something added by Siri for today doesn't show in the Today widget until the timeline's next refresh. The Undo is thrown away (`_ =`), so the change can't be taken back anywhere (see 4). There's no Ask question intent. "Tell Mira" (:253) is a phrase for Add, not for asking.
   Should: reload the timelines and record the action like the other intents. Whether Siri should be able to ask Mira questions is astrid's call.
   Tag: FIX (reload, log); ASK-ASTRID (an "Ask Mira" question intent)
   Done (reload, log): ✓ 2bd4618. "Ask Mira" question intent: Held for astrid

9. [Low] Turning off Notes in "What Ask may read" still lets Ask list Inbox notes
   Where: MiraDomain/Ask.swift:140-145 (`inbox()` lists every Inbox entry, notes included; `doc(entry:)` gives them `.note`); the Settings copy is at MiraDesign/Preferences.swift:43 ("Off means the model never sees them") and SettingsView.swift:582
   Now: `readsNotes` is checked only in `searchAnswer` (:186). The Inbox answer and its FROM cards include note entries, and the model is given their titles as facts (AskView.swift:176).
   Should: apply the read filters once, where AskEngine collects data (or in a filtered Queries view), so every answer obeys them.
   Tag: FIX
   Done: ✓ 2bd4618

10. [Low] "Do it" does nothing if the item was deleted after the answer, and the error type is wrong
    Where: MiraDomain/Ask.swift:229, :232 (`throw DomainError.emptyTitle`); MiraFeatures/Ask/AskView.swift:253 (`try?` swallows it)
    Now: tapping it gives no toast and no message, and the card stays.
    Should: throw a not-found error and reply in the turn ("That's gone now"), as other screens handle a missing target.
    Tag: FIX
    Done: ✓ 2bd4618

11. [Low] On-device rewording is switched off by Proactivity "Quiet", which Settings describes as "Reminders only"
    Where: MiraFeatures/Ask/AskView.swift:173; MiraFeatures/Settings/SettingsView.swift:1027-1029
    Now: the Ask model's behaviour is tied to a nudges setting, and nothing says so.
    Should: either explain it in the Quiet copy or give it its own AI setting.
    Tag: ASK-ASTRID
    Held for astrid

12. [Low] On the Mac the key isn't held to "this device only", and Settings reads the Keychain on every redraw
    Where: MiraServices/Claude.swift:26-31, :46 (no `kSecUseDataProtectionKeychain`); :197, :200 (`hasKey` and `keyEnding` each call `SecItemCopyMatching`), read in the view body at SettingsView.swift:1228-1233
    Now: on macOS the legacy keychain ignores `kSecAttrAccessible…ThisDeviceOnly`. Each Settings render makes two synchronous Keychain reads on the main thread. Otherwise the key handling meets the spec: Keychain only, not synchronizable, never logged, only the last 4 characters shown, off by default (`useClaudeKey` is nil → off), removed by "Remove key" and by Erase all.
    Should: set `kSecUseDataProtectionKeychain: true`, and cache `hasKey`/`keyEnding` in `ClaudeAccount`, updating them on save and remove.
    Tag: FIX
    Done: ✓ 2bd4618

13. [Low] No tests for the Ask paths that go wrong
    Where: Packages/MiraKit/Tests/MiraDomainTests/LibraryAndAskTests.swift:103-139, :269-275
    Now: tested: today's list, a project answer, moving a one-off task, add, and the read filters. Not tested: marking or moving a repeating task (1, 2), the habits answer (7), the Inbox answer with Notes off (9), the action log and Undo (4, 5), and the intents. `KeychainSecret` is never tested (only `MemorySecret`).
    Should: add a domain test for each of 1, 2, 7 and 9, and one for "undo from the toast, then from the log".
    Tag: FIX
    Done: ✓ 2bd4618

## Search

1. [Medium] Things you let go still show up in Search, in Ask's "Here's what I found" and in Latest
   Where: MiraDomain/SearchQueries.swift:19 (only `deletedAt == nil`); MiraDomain/Filing.swift:335-339 (`latest`, the same); compare MiraDomain/Queries.swift:47 and :54-58, where every screen drops `.letGo`
   Now: a task that was let go from Today, Vision or Inbox (Commands.swift:192-204 sets `status = .letGo` and keeps the row) is gone from every list but is still found by Search. Ask also cites it. Tapping it opens the editor as if it were open.
   Should: the index skips `.letGo` entries (or marks them as let go), using the same rule as `items(on:)`. Same for `latest`.
   Tag: FIX
   Done: ✓ 2bd4618

2. [Medium] What Search covers differs from the prototype: no habits, handwriting isn't a result type, and there are no dates
   Where: MiraDomain/SearchQueries.swift:17-38; MiraCore/Search.swift:69-71 (`SearchKind`: item, note, person, collection, project); prototype Design/prototype/js/pages/system.js:373-393 (filters All · Items (habits included) · Handwriting · Notes · People · Collections · Dates)
   Now: habits can't be found at all. Handwriting is matched by a separate query (`pageLines`), shown in a separate "From your pages" card, capped at 3 lines, and it has no filter chip. Birthdays, deadlines and calendar days aren't searchable as "Dates".
   Should: add habits (and handwriting lines) to `searchDocs` with their own `SearchKind`, so the filters, ranking and Ask's `searchAnswer` all see them. A "Dates" group would add a type the app doesn't have yet.
   Tag: FIX (habits, handwriting as a kind); ASK-ASTRID (Dates)
   Done (habits, handwriting as a kind): ✓ 2bd4618. Dates: Held for astrid

3. [Medium] Handwriting matches by a different rule from everything else: "art" finds "start" again, and date words don't narrow it
   Where: MiraDomain/Filing.swift:343-347 (`text.lowercased().contains(q)` on the whole query); compare MiraCore/Search.swift:117-123 (word starts, every word, date phrases); the QA fix is qa-log.md:73-74
   Now: the Dec 19 QA fixes apply only to `Search.run`. On the same screen, "art" shows "start" in From your pages but not in the results, "venue friday" finds no lines, and "call mom" won't match "mom, call".
   Should: run page lines through `Search.run` as docs (this follows from 2), so one matcher serves both.
   Tag: FIX
   Done: ✓ 2bd4618, f0a45d2

4. [Medium] Search rebuilds the whole index from the store on every keystroke and redraw, on the main thread
   Where: MiraFeatures/Search/SearchView.swift:197 (`session.queries.search` in the view body), :223 and :288-297 (`what()` fetches its target again for each of up to 60 rows); MiraDomain/SearchQueries.swift:17-38, :63 (fetches every Entry, Person, collection item and Project on each call); MiraDomain/Ask.swift:185, :218 (Ask calls it the same way)
   Now: every typed letter and every `session.revision` bump reloads and scans the whole store, then makes up to 60 more fetches. Library's own search was built for collections of thousands (LibraryCommands.swift:42-46: "The store does the text match"). Global Search walks `items(in:)` for every collection in memory.
   Should: build the docs once per `session.revision` (a cached index in Queries, or `@State` with a debounce like the prototype's 160 ms, system.js:441). Carry the target kind/label in `SearchDoc` so rows don't fetch again. Do the scoring off the main actor.
   Tag: FIX
   Done: ✓ 2bd4618

5. [Low] `target(of:)` ignores `deletedAt`, so an older Ask answer or a stale row opens something in Trash
   Where: MiraDomain/SearchQueries.swift:46-55; compare MiraDomain/Nudges.swift:55 and :60 (`entry(id:)`/`project(id:)` filter `deletedAt == nil`)
   Now: citations stay in the Ask turns. If you delete the item and then tap its card, the editor opens on the trashed entry, or Vision/Library is asked to open a deleted project or person.
   Should: filter `deletedAt == nil` in `target(of:)`, the same as the other lookups. A missing target then does nothing visible, so show "That's gone now".
   Tag: FIX
   Done: ✓ 2bd4618

6. [Low] No tests for what goes into the index
   Where: Packages/MiraKit/Tests/MiraCoreTests/SearchTests.swift (`Search.run` only); MiraDomainTests/LibraryAndAskTests.swift:96 (one positive test)
   Now: no test checks that deleted or let-go entries, deleted collection items, or items in a deleted collection stay out. Nothing tests `pageLines` or `target(of:)` on a deleted thing.
   Should: add domain tests for each exclusion and for handwriting matching (3).
   Tag: FIX
   Done: ✓ 2bd4618

Checked and fine:
- Ask's actions only run after the confirm card, and they go through `Commands` (move, toggleDone, add), each returning an Undo.
- Due, birthday, Inbox and project answers use the same Queries as their screens (`deadlines`, `people(today:)`, `inbox()`, `progress`/`nextTask`).
- The model only rewords one-fact answers, the facts are added back word for word, and it falls back to the rules' text when FoundationModels is missing.
- The Claude client keeps the network off the main thread (async URLSession), never logs the key, and is covered by stub-protocol tests: request, refusal, 401, 429/529, offline, and "off sends nothing".
- Deleted people, collections and items are kept out of the index.
