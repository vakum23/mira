# Nebula import (Settings › Data): designer + UI review

Spec: the approved mock /mnt/project-files/nebula-import/mock/index.html (rendered with Playwright: phone, iPad, dark;
views Data, Review, All in) and Design/nebula-import/importer-spec.md (same as the /mnt copy).
Code: Packages/MiraKit/Sources/MiraFeatures/Settings/NebulaImportSheet.swift (NIS below),
MiraFeatures/Settings/SettingsView.swift (DataSettings), MiraCore/NebulaBackup.swift (NebulaGroup copy),
MiraDomain/NebulaImport.swift. Design/compare/nebula-import/pad-review.png and pad-all-in.png were used as
evidence of the current build. No real backup was opened or quoted. Paths below are relative to the repo root.

1. [High] The Review screen does not follow the mock's layout, and iPad never gets the two columns
   Where: NIS:89-119, NIS:121-136; SettingsView.swift:1078 (`.sheet`); Design/compare/nebula-import/pad-review.png;
   mock `review()`
   Now: The review is a modal sheet. It shows plain SwitchRows: Inter body text, no icon tile, no white card.
   The two-column layout depends on `sizeClass == .regular`, but a form sheet on iPad is compact, so
   pad-review.png shows one long column with no Import button in view. The extras do not sit beside the
   button. There is no ghost Cancel under Import, only a small Cancel in the header.
   Should: Follow the mock (the spec says "iPad and Mac: two-column grid, with the extras beside the button").
   Each group is a row inside a white card, with an icon tile, a Fraunces title "Areas · 8" and a small
   subtitle. Two columns on iPad and Mac. Under the grid, "Left out unless you want them" sits on the left;
   the Inbox note, a full-width "Import N things" and a ghost "Cancel" sit on the right. The mock pushes this
   as a page in Data with "‹ Data", not as a modal; if the sheet stays, the column choice must use the
   sheet's real width, not the size class.
   Tag: FIX
   Done: ✓ 0bdf50b

2. [High] "All in." does not match the mock: no lead line, no Inbox row, small buttons, the wrong row content
   Where: NIS:61, NIS:147-188; pad-all-in.png; mock `done()`
   Now: "All in." is the sheet's header title, next to a Done button, with no lead line. Each row shows the
   Nebula group label ("Goals as projects"), its generic destination and a bare number. There is no Inbox row.
   "Sort the N in Inbox" and "Undo the import" are small pills.
   Should: Follow the mock. "All in." in 46pt italic Fraunces, then "Your Nebula is now in Mira. You have N
   things to sort." Each row is named for where things landed (Vision, Projects, Tasks, Calendar…), with a
   count sentence ("21 projects, 74 milestones"; "488 in projects, 10 in areas, 38 on their day or Anytime").
   Two columns on iPad and Mac. Add an Inbox row with the leftovers' names and their count, then full-width
   dark "Sort the N in Inbox" and ghost "Undo the import" (mock, and spec step 5).
   Tag: FIX
   Done: ✓ 0bdf50b

3. [High] Undo is only on the sheet and goes around the toast, so it is lost once the sheet closes
   Where: NIS:174-181, NIS:34 (Done); compare SettingsView.swift:1137 (`session.show(undo)` for "Import a list")
   and MiraSession.swift:124
   Now: The import's Undo is kept in sheet state. If you tap Done, swipe the sheet away or tap "Sort the N in
   Inbox", that Undo is gone, with no toast and no other way to undo the import. The Undo button calls
   `try? undo.revert()` directly, so a failed revert still shows "Import undone".
   "Import a list" on the same page hands its Undo to `session.show`, which shows the toast.
   Should: Every command's Undo is offered by the toast (README "One write path"; the other importer does
   this). Call `session.show(undo)` when the import finishes, and keep the button on the summary too. If
   the revert throws, do not say it worked. The mock's toast reads "Import undone. Mira is back to how it was."
   Tag: FIX
   Done: ✓ 0bdf50b

4. [Medium] Rows with nothing to import show as greyed "· 0" rows
   Where: NIS:122-128; pad-review.png (Events · 0, Routines · 0, Lists · 0…)
   Now: Every group always shows. A group with 0 things is a dimmed, disabled switch at 50% opacity.
   Should: Show nothing for an empty field (CLAUDE.md copy rule). The mock lists only groups that have
   something. Hide groups whose count is 0.
   Tag: FIX
   Done: ✓ 0bdf50b

5. [Medium] Importing the same backup twice: the review cannot say "already in", and the empty button says "Import 0 things"
   Where: NIS:139-142, NIS:163-165; NebulaImport.swift:37-56 (counts drop what is already in)
   Now: On a second import every count is 0, so the review is all dimmed rows and a disabled
   "Import 0 things". The only "already in" copy, "Everything in this backup is already in Mira.", is on the
   summary. You cannot reach the summary when nothing is chosen, so that copy never shows.
   Should: When a group is 0 because it was brought in before, say so on the review (for example one line,
   "Already in Mira from your last import"). Move the dead line onto the review. When the count is 0, the
   button reads "Turn something on to import" (mock). Spec step 6 is about no doubles, and the user should
   be able to see that it worked.
   Tag: FIX
   Done: ✓ 0bdf50b

6. [Medium] The Data page entry does not match the mock
   Where: SettingsView.swift:1070-1074 (and 1053-1091 for the page); mock `data()`
   Now: "Import from Nebula" is a SettingsCard with a long paragraph and a small "Choose file" pill. It sits
   between the Export and Sample cards, apart from "Import a list".
   Should: Follow the mock. A card with the Export / Import from Nebula / Import a list rows, then the
   "Import from Nebula" section: a dashed "Choose your Nebula backup" box ("In Nebula's Settings, make a
   backup and save the file. Then pick it here."), an amber note "Nothing in Mira changes until you tap
   Import on the next screen.", and a full-width dark "Choose file". The spec says the importer sits
   "beside Export and 'Import a list'", so it should not have Sample between them.
   Tag: FIX
   Done: ✓ 0bdf50b

7. [Medium] Group subtitles are generic places, not the mock's counts and reassurances
   Where: NebulaBackup.swift:226-244 (`destination`), used at NIS:124 and NIS:155; mock arrays `G`, `X`, `SUM`
   Now: Every row's subtitle comes from one fixed string, such as "Vision › Areas", "Habits, with their
   history" or "History, marked done". The extras are labelled "Old chats" with "Library notes", where the
   mock says "Old chats with Nebula" with "Mira starts fresh".
   Should: The mock's subtitles carry the numbers that matter: "With their 74 milestones", "With 303 done
   days, so streaks carry over", "With their 60 steps", "6 handwritten go to Notebook", "With how often to
   check in", "History, for your stats". Build these from the backup (milestone count, done days, step
   count, handwritten notes), and use the mock's labels for the two extras.
   Tag: FIX
   Done: ✓ 0bdf50b

8. [Medium] The Review header has the wrong title, and the lead line and backup date are missing
   Where: NIS:56-63, NIS:93-94
   Now: The titles are "Here's what's coming over", "Filing it all" and "Import from Nebula" (while reading).
   The review's lead line is "Everything files straight into its place. Inbox only gets what Mira has no
   home for yet." The backup's date is not shown anywhere.
   Should: Use the mock's titles: "From Nebula" (reading and review), "Importing" (importing) and "All in."
   (done). Use the lead line "Backup from Dec 18, 10:34 PM. Here's where it all goes.", which tells the user
   which backup they picked. The backup has no date field (NebulaBackup.swift:50 has only `version`), so use
   the file's modified date.
   Tag: FIX
   Done: ✓ 0bdf50b

9. [Medium] The Inbox leftovers look different and depend on the Trackers switch
   Where: NIS:86, NIS:107-112
   Now: The leftovers show only while Trackers is on, under an uppercase "Waits in Inbox" kicker, as bare
   serif names in the left column.
   Should: Show the mock's amber note (accentSoft and accentInk): "N things go to Inbox for you: … Mira has
   no home for those yet." Put it beside the Import button on iPad and Mac, and above it on iPhone. The
   leftovers are made under the Trackers group (NebulaImport.swift:129), so their row should say that.
   Better, give them their own line so turning Trackers off doesn't make the Inbox items vanish without a
   word.
   Tag: FIX
   Done: ✓ 0bdf50b

10. [Medium] A wrong file is a dead end, and a picker failure does nothing
   Where: NIS:43-45 (failed phase), NIS:33-36; SettingsView.swift:1075-1077
   Now: An unreadable or wrong .json gives a grey line of text. The only button is "Cancel", so the user
   has to close the sheet, find the card again and choose again. If the file picker itself fails
   (`.failure`), it is ignored, and the tap does nothing. Any .json is accepted, so a Mira export also
   decodes "leniently", because every field is optional (NebulaBackup.swift:3). It can reach the review
   with every count at 0, not the failed state.
   Should: The failed state gets a "Choose another file" button that opens the picker again, and the picker
   failure shows the same message (Design/audit/behaviours.md: every state handled; brief: no button does
   nothing). Treat a file with `version` missing, or no `nebulaBackup`, as "not a Nebula backup" with its
   own wording, not as an empty review.
   Tag: FIX
   Done: ✓ 0bdf50b

11. [Medium] A huge file hangs the screen and the progress is fake
   Where: NIS:192-210 (`Data(contentsOf:)` at :196 runs on the main actor), NIS:212-225
   Now: The whole file is read on the main actor, so a large backup freezes the sheet. The "reading"
   bar jumps to 0.3, then 0.7, then 1, whatever happens. While importing, the steps run on the main
   actor and yield only every 40 steps. Each `fetch` in NebulaImport.swift:186-189 loads every record of
   that type, so a large backup makes the bar stall and the UI stutter. There is no size check and no
   message for a file too big to read.
   Should: Read off the main actor, and drive the bar from real stages, as the mock does: "Finding your areas
   and goals", then "Matching tasks to projects". Keep the "x of N filed" bar moving smoothly. Say
   something if the file is far too large.
   Tag: FIX
   Done: ✓ 0bdf50b

12. [Low] No Cancel mid-import, and nothing tells the user why the sheet can't be closed
   Where: NIS:33 (Cancel hidden while importing), NIS:52 (`interactiveDismissDisabled`), NIS:219-225
   Now: Once Import is tapped there is no way out, and a swipe does nothing. That matches the mock, which
   has no cancel while importing, but the sheet gives no hint. If the app is closed mid-import, the steps
   already run are kept, with no summary and no Undo. `finish()` and its save only run at the end, and
   `try? context.save()` hides a failed save. The user sees "All in." even when nothing was saved.
   Should: Either add "Stop" (keep what's filed and show the summary with its Undo), or add a short line,
   "This takes a moment; you can undo it after". On a failed save, show a failure state, not "All in."
   Adding Stop changes the mock, so it goes to astrid.
   Tag: ASK-ASTRID
   Held for astrid

13. [Low] On Mac the mock has the import inline in the Settings detail pane, but the app uses a sheet
   Where: SettingsView.swift:1078; mock Mac view (`.mwrap` with the Settings sidebar and the flow in the
   right pane)
   Now: On every device the flow opens as `.sheet` over Data. That sheet has no Mac sizing (NIS sets no
   frame), so on Mac it is only as big as its content.
   Should: Run the flow in the Data pane, with "‹ Data" back links, as the mock does on all three devices.
   If the sheet stays on Mac, give it a size that fits the two-column grid.
   Tag: FIX
   Done: ✓ 0bdf50b (sheet sized for the Mac; not inline in the detail pane)

14. [Low] Collections is an 11th row that the mock doesn't have, and it makes the columns uneven
   Where: NebulaBackup.swift:201 (`collections`), NIS:97-98 (`prefix(5)` / `dropFirst(5)` → 5 and 6 rows)
   Now: After check 1, lists of things and books became their own "Collections" row. The mock and the spec
   have 10 rows, with books under Trackers ("8 trackers, 4 books in Reading"). The split puts 5 rows on
   the left and 6 on the right.
   Should: Keep Collections (astrid's model from check 1), but split the columns evenly or flow them in a
   real grid, and update the mock/spec so the two agree. This changes the approved mock's rows, so it goes
   to astrid.
   Tag: ASK-ASTRID
   Held for astrid

15. [Low] Small differences in the progress bar and in Settings
   Where: NIS:67-73; SettingsView.swift:253-255
   Now: The bar is 6pt tall on a `line` track. The Settings › Data row always says "Export, import and
   Trash".
   Should: Mock `.bar2` is 8pt with radius 4 on the `paper2` track. After an import, the mock's Data row
   reads "Nebula imported just now". Make that a Query from the last import, not a cached value.
   Tag: FIX
   Done: ✓ 0bdf50b
# Nebula import: software architect review (Dec 19)

Lens: structural consistency. I traced every finding in the source. The Swift was read, not built.
Library-architect finding 1 is left out: list items and books written to the old `status` field with
empty tags, the hand-made "Reading" shelf, bare cover URLs, and the test that checks `status`. No real
backup was opened. Only the synthetic fixture in NebulaImportTests.swift was read.
CloudKit: the importer adds no stored property and changes no schema, so it breaks no CloudKit rule.
The parse runs in `Task.detached` (NebulaImportSheet.swift:199).

1. [High] An import that stops partway leaves its records saved but no map, so the next import makes doubles of everything
   Where: Packages/MiraKit/Sources/MiraDomain/NebulaImport.swift:425 (`commands.addCollection` → LibraryCommands.swift:229 `commitLibrary()` saves the context in the middle of the run), :143-144 (`finish` is the only planned save, `try?`); MiraFeatures/Settings/NebulaImportSheet.swift:219-228 (the map goes to UserDefaults only after every step and `finish`); App/Shared/SharedStore.swift:37 (the app works on `mainContext`, which autosaves)
   Now: the first "Collections" step saves every area, project, task, event, habit, routine, person and list inserted before it. SwiftData's autosave can save the rest at any point. The Nebula id → Mira id map is written to UserDefaults only at :228. If the app is killed, crashes or is sent to the background and evicted during "x of N filed", the records stay in the store and in CloudKit, but no map exists. "Choose file" again then imports every one of them a second time. The Undo also exists only in the sheet's memory, so nothing can take that half-import back. `finish` ignores a failed save (`try? context.save()`), still says "All in." and still saves the map.
   Should: make the import one unit. Either keep its inserts unsaved until `finish` (stop calling `addCollection` mid-run, see finding 3) and write the map in the same step as the save, or write the map after each batch of 40 together with a save. A failed save should show the `.failed` phase with the counts so far, not "All in.". Spec step 6: "Importing the same backup twice makes no doubles." Add a test that runs half the steps, saves, drops the importer, and imports again with the map that was persisted.
   Tag: FIX
   Done: ✓ dfd234e, 0bdf50b

2. [High] "No doubles" only works on one device: the map is device-local UserDefaults, and the view writes it
   Where: MiraFeatures/Settings/NebulaImportSheet.swift:25-26, :203, :228 (`UserDefaults.standard`, read and written by the view); NebulaImport.swift:14-16 (doc comment: "kept by the app on the device (no schema change)"); compare MiraDesign/Preferences.swift:56 (`sampleIDs`, the app's existing record of ids it made, kept in Preferences)
   Now: the imported records sync through CloudKit to her iPad and Mac, but the map does not. Importing the same backup on a second device makes a second copy of all ~1,700 records. Reinstalling the app has the same result. The map is also the view's own storage: MiraFeatures loads it, hands it to the domain, and saves it back. No domain or test code ever sees the key.
   Should: keep the Nebula id with the data, as spec step 6 offers ("store the Nebula `id` on each record"). That means one optional `importedFrom: String?` (or a small `ImportRecord` model mapping Nebula id → Mira id) in a new `VersionedSchema` with a migration stage, per CLAUDE.md. `alreadyIn` then reads it with one query. Until that lands, at least move load and save of the map into MiraDomain (next to `NebulaImporter`) so it can be tested. The schema change needs a call on which form to use, so the tag is ASK-ASTRID. The move is a FIX.
   Tag: ASK-ASTRID
   Done: ✓ dfd234e, 0bdf50b (nebulaID on each record, synced)

3. [High] The importer builds models directly instead of through Commands, and the copies have drifted
   Where: NebulaImport.swift:219 (Area, `sortOrder = order + 100`) against Commands.swift:347-356 (`addArea`: max + 1); :239-244 (Project: no `deadlineKind`) against Commands.swift:336 (`deadlineKind = .soft` whenever there is a deadline); :341-344 (Habit: `sortOrder` stays 0) against Vision.swift:80 (max + 1); :367 (Routine: no `sortOrder`) against Vision.swift:34; :500-504 (Tracker: a line-for-line copy of TrackerCommands.swift:63-67); :408-409 (MasterList, a copy of Lists.swift:29-30); :384 (Person) against LibraryCommands.swift:177; :425 is the one place that does call a command (`addCollection`), so it saves partway (finding 1) and its Undo is thrown away
   Now: all 47 imported habits get `sortOrder` 0, so they sort ahead of her own habits and tie with each other (Queries.swift:194). Imported areas sit at 100–107 while new ones go to max + 1. Imported projects have a deadline but no kind, which no other path produces. Every fix to a command (for example library-architect finding 1 on collections) has to be made again in the importer.
   Should: split each `add…` command into a part that inserts without saving and the part that saves and returns the Undo. For example, `Commands.make(habit:…)` inserts and sets the fields, and `addHabit` calls it, then saves and returns its Undo. Have the importer call the inserting part, collect what it made, and save once in `finish`. (CLAUDE.md: "All data changes go through MiraDomain/Commands.swift".)
   Tag: FIX
   Done: ✓ 0bdf50b

4. [Medium] Only some types are matched against what she already has: people, habits, projects and routines come in twice
   Where: NebulaImport.swift:213 (areas matched by name), :401 (lists by name), :423 (collections by name), :493 (trackers by name) against :372-386 (person), :331-354 (habit), :228-247 (project), :356-370 (routine), none of which check; Tests/MiraDomainTests/NebulaImportTests.swift:75 (comment: "the sample world already has a Zoya"), and the test at :138 imports into that world without checking that a second Zoya is made
   Now: someone who already added Zoya, a "Stretch" habit or a "Morning" routine in Mira gets a second one. Two people with the same name are both tagged by every `people.filter { p.people.contains($0.name) }` (library-architect finding 7). Two "Stretch" habits both show on Today. Within one feature, four types merge by name and four don't.
   Should: one rule for every named type. Match by key (`Self.key`) on people, habits and routines the way areas and lists are matched, and map the Nebula id to the existing record. For projects, match within the same area. Add a test that imports into the preview world and expects one Zoya.
   Tag: FIX
   Done: ✓ 0bdf50b

5. [Medium] The Undo lasts only while the sheet is open, and there is no "remove imported" path
   Where: MiraFeatures/Settings/NebulaImportSheet.swift:174-182 (the only Undo button; `try? undo.revert()` and then "Import undone" whatever the result), :34 ("Done" dismisses and the Undo is dropped); MiraDesign/MiraSession.swift:96-100, :116-119 (`perform`/`show`, the app's way to surface an Undo as a toast); compare SettingsView.swift:1061-1067 and Today/SampleCard.swift:37 ("Clear sample things", which removes exactly the ids the welcome made)
   Now: one tap on "Done", or a swipe down once the import has finished, and ~1,700 records can't be taken back together. Every other bulk change in the app goes through `session.perform` or `session.show`, which shows the Undo as a toast. If `revert` throws, the sheet still says "Import undone".
   Should: send the finished import through `session.show(undo)` as well, so the toast carries it after the sheet closes, and report a failed revert. The brief's lens asks for "one Undo, or a clear 'remove imported' path". The sample feature already has that path, so a "Remove what came from Nebula" row on the Import card, using the map from finding 2, would match it. That row is a new flow, so it goes to astrid first.
   Tag: ASK-ASTRID
   Held for astrid ("remove imported"). The Undo now also rides the toast: ✓ 0bdf50b

6. [Medium] The import does all its work on the main thread, and re-reading a backup runs thousands of fetches there
   Where: NebulaImportSheet.swift:196 (`Data(contentsOf:)` runs on the main actor; only the decode is detached), :219-225 (every step runs on the main actor, with a yield every 40); NebulaImport.swift:37-56 → :165-184 (`counts()` calls `alreadyIn` for every id, and each call can run up to 12 `fetchCount` queries), :186-189 (`fetch` loads every row of a type and then searches it, once per goal, milestone and habit), :401, :409, :423, :493, :504 (`Queries(context).masterLists()`, `collections()` and `trackers()` are fetched again for every list and card)
   Now: on a second import of a 707-task backup, the "Reading" phase runs about 1,700 × up to 12 fetches on the main thread before the review appears. Each habit step inserts hundreds of logs between yields. The file read blocks the main thread for large backups.
   Should: read the file inside the detached task along with the decode. Load the map's targets once with a single fetch per type into a `Set<UUID>`, and do the same for the name lookups (areas, lists, collections, trackers, and the types from finding 4). Yield by inserted records, not by steps. If the importer moves to its own `ModelContext` (a `@ModelActor`), it can run off the main thread and save once.
   Tag: FIX
   Done: ✓ 0bdf50b (read and decode off the main thread, one fetch per type; filing still on the main actor, in yielding steps)

7. [Medium] Spec fields that have no field in Mira are dropped without a word, or put into free text
   Where: Design/nebula-import/importer-spec.md table ("Area (vision = northStar)", "Person with check-in rhythm", milestones `notes`, habits `notes`, routines `recurrenceRule`/`area`, lists `area`, tasks `priority`); NebulaImport.swift:219 (northStar not read), :379 (cadence written into `about` as "Check in every 14 days."), :254 (milestone notes), :331-345 (habit notes), :367 (routine rule); MiraModel/Planning.swift:7-19 (Area has no vision field), Library.swift:125-135 (Person has no cadence field)
   Now: each area's north star, the vision the spec names, is lost. The check-in rhythm becomes a sentence that Ask, Ahead and the person page can't read as a rhythm. Habit and milestone notes, and a routine's days, are lost. The review still reads "Vision › Areas" as though the vision came across.
   Should: decide per field. North star and check-in rhythm need model fields (an optional property and a new VersionedSchema), which is a product call. For the rest, either the review says what is left behind ("Not brought over: habit notes, milestone notes, routine days"), or the spec drops them. Either way, the importer and the spec need to agree.
   Tag: ASK-ASTRID
   Held for astrid

8. [Low] The review counts and the import follow two copies of the same rules, and they already differ
   Where: MiraCore/NebulaBackup.swift:269-272 (open/done rule; tracker key is `name ?? title` trimmed of `.whitespaces`), :294-299 (`inboxLeftovers`) against NebulaImport.swift:42-43, :102 (the open/done rule twice more), :54, :130 (`key(name ?? title)`, which trims newlines too), :489 (`clean(name).isEmpty ? title : name`), :58-63 (a second `inboxLeftovers`)
   Now: a card whose name is "" and whose title is "Steps" gets no count in the review (the key is "") but becomes a tracker counted in the summary (:489). Notes and tasks with empty titles are counted in the review and then skipped (:232, :264, :621). So "x of N filed" never reaches N, and the code covers that by forcing `filed = total` (Sheet :227). The open/done test is written four times.
   Should: one set of group rules in MiraCore (`NebulaBackup.group(of: task)`, `trackerKey(card)`, `isImportable(note)`), used by both `counts` and `steps`. Then the number the review promises is the number filed.
   Tag: FIX
   Done: ✓ 0bdf50b

9. [Low] Merging into a tracker she already has ignores whether the two are set up the same way
   Where: NebulaImport.swift:493-497 (matched by name only, then every Nebula entry is added as a `TrackerLog` at :508-516)
   Now: if her Mira "Mood" is a yes/no tracker and Nebula's is faces (1–5), the face values go in as numbers on a yes/no tracker. If both have a log on the same day, that day gets two logs. The list merge does avoid duplicate lines (:403).
   Should: merge only when `trackerSetup(c)` has the same mode and check as the existing tracker, and otherwise make a new tracker. Skip a log whose day she already has, the way the list merge does.
   Tag: FIX
   Done: ✓ 0bdf50b

10. [Medium] The tests don't cover what the spec and this review depend on
    Where: Tests/MiraDomainTests/NebulaImportTests.swift:155-169 (the Undo test counts six types only: Entry, Project, Area, Habit, Tracker, Page); :138-153 (re-import uses `first.map` in memory, never the persisted map); :94-136 (`trackerSetup` is tested only for thing, faces and until; the "since" card that check-1 says becomes a tracker, health, scale and words are not tested); fixture :13-18 (dates are built with `Calendar.current`, so time zone is never tested)
    Now: nothing tests that Undo removes the collections, items, people, routines, logs and occurrences it made, or puts a merged list's lines back. Nothing tests a partial import (finding 1), an import into a store that already has a Zoya (finding 4), or a merge into an existing tracker or collection. Nothing tests that an all-day event or birthday at local midnight in a different time zone lands on its own day (`LocalDay(date)` and `minute` use `Calendar.current`, NebulaImport.swift:198-203).
    Should: extend the Undo test to every model type in `MiraSchemaCurrent.models`, and run it on a store with a same-named list and tracker. Add tests for a partial import plus re-import, for the existing-person match, for each `trackerSetup` source, and for one fixture date read with a fixed non-local `TimeZone`.
    Tag: FIX
    Done: ✓ 0bdf50b
