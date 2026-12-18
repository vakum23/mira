# Things in the prototype that may not work as they should

astrid (2026-12-18): "the prototype isn't perfect; keep a list of anything that doesn't work
as it should, and I'll review it." Add an item whenever the sweep finds one. Until astrid
decides, the app keeps the prototype's behaviour, unless the prototype is plainly a
mock-up shortcut (fixed data, fake toasts).

For each item give: where it is (route + action), what the prototype does, why it seems
wrong, and what Mira could do instead.

| # | Where | Prototype does | Why it seems off | Suggestion | astrid's call |
|---|-------|----------------|------------------|------------|---------------|
| 1 | Today › trackers (`tracker.steps`, `tracker.pages`, `tracker.ep`, `tracker.mindful`) | Adds 1,500 steps, 10 pages, an episode or 2 minutes with no toast and no Undo | A stray tap can't be taken back (there is no minus) | Mira keeps a quiet "Logged" toast with Undo for these. Water matches the prototype (quiet until the goal) | |
| 2 | Today › tasks (`task.toggle`) vs schedule (`sched.toggle`) | Ticking a task toasts "Done" on iPhone only; ticking a schedule line toasts "<title> · done" everywhere | Two rules for the same tick | Mira copies both as they are for now; one rule would be simpler | |
| 3 | Calendar (`cal.dayTab`, `cal.weekTab`, `cal.monthTab`, `cal.q`, `jump.m`, `move.m/h/pick/th/tm/ap/dur`), Library (`nb.ovm`, `cl.page`, `nb.toolS`) | Handlers exist but nothing triggers them | They inflate the sweep and confuse the audit | Delete them from the prototype; I've marked them n/a | |
| 4 | Calendar › Calendars sheet (`cal.rename`, `cal.newCal`) | Renames device calendars and adds new ones | Mira only reads Apple Calendar and never copies or edits it | Leave out of Mira, or mark as future | |
| 5 | Calendar › weekly reset (`reset.open` "Let go") | Deletes the task | Everywhere else Let go keeps it with a let-go status | Match the app's Let go | |
| 6 | Calendar › lists (`ml.new`, `ml.rename`) | Creates a list with no name and accepts an empty title | Nameless lists can't be told apart | Mira asks for a name (kept) | |
| 7 | Calendar › lists (`ml.edit`) | Emptying a line deletes it, silently apart from the toast | Hidden behaviour | Mira refuses an empty line; Delete is its own action | |
| 8 | Calendar › lists (`ml.anytime`) | Lowercases the line it sends to Anytime | "Ember Year" becomes "ember year" | Keep her casing (Mira does) | |
| 9 | Calendar › day view (`cal.toNotebook`) | Toast "Older pages open in the Notebook on iPad", even on iPad | Mock-up copy | Mira opens the Notebook | |
| 10 | Calendar › tasks (`cal.task`) | Only a tick on a past day toasts ("Checked off"); the late time is fixed to Dec 17 | Inconsistent | One rule for ticks (see 2) | |
| 11 | Library › contacts (`pp.import`) | Saves the first name only, but filters the picker on full names | The same contact can be imported twice | Store the full name | |
| 12 | Notebook (`nb.undoLine`, `nb.del` with items) | Only removes tasks | A line that became an event, note or habit stays filed | Remove whatever the line made (Mira does) | |
| 13 | Notebook settings (`nb.def`) | A switch that can't be turned off | Confusing control | A "Use for new pages" button | |
| 14 | Notebook settings ("First-week review") | Off by default, named as if temporary | Mira calls it "Check before adding" and has it on | Pick one name and default | |
| 15 | Notes (`nt.new`) | Stores "write here…" as the note's first line | Cards show it as content | Use a placeholder (Mira does) | |
| 16 | Notes (`nt.addTopic`) | Leaves an empty "New topic" behind if you don't rename it | Litter | Only add a topic once it has a name (Mira does) | |
| 17 | Notes (`nt.rename`) | Renaming to an existing topic merges the two silently | Surprising | Say so, or refuse | |
| 18 | Notes / collections (`nt.pin`, `cl.rate`, `cl.made`) | No Undo or no feedback, unlike every other change | Inconsistent | Mira gives Undo | |
| 19 | behaviours.md itself | A few rows are misattributed by the script (`ml.add` "Line removed", `nb.addInk` "Nothing new to parse", `cl.untag` shake, `cl.delCol` "Added to") | Misleading checklist | Corrected in the notes under those rows | |
