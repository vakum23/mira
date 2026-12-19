# QA log

astrid, Dec 19: "QA everything and try every use case and make sure things work; if they don't, fix
them; if you've already done this, let me know and don't do them again."

One line per use case: what was tried, on which screen size, the result, and the fix commit. A
use case listed here is done: don't run it again unless its code changes.

## Today and trackers (done: build 202612181810)

| Use case | Where | Result | Fix |
|---|---|---|---|
| Swap the film on a tracker, then "Watched it" | iPad sim, UI test | works | 55402df |
| Swap the game, "Played today", then "I finished it" | iPad sim, UI test | works | 55402df |
| Reading tracker: log pages, swap the book, remove the book | iPad sim, UI tests | works | 49e5e66 |
| New countdown from the trackers list, pick a date, see the tile | iPad sim, UI test | works; tile says "29 days to go" | 75ebc1c |
| Long titles on the schedule, portrait and landscape | iPad sim, UI test + shots | no overlap, nothing over the margin | 75ebc1c |
| Log an amount habit twice | unit test | adds up | 75ebc1c |
| Habits due today on Today, Close out, Vision | unit test | same count | 75ebc1c |
| Carry a task to today, undo, move back | unit test | chip only while carried | (this batch) |
| Change the accent quickly | iPad sim, UI test | no crash | earlier |

## Settings, connections and Calendar

| Use case | Where | Result | Fix |
|---|---|---|---|
| Open every Settings page, scroll top to bottom, nothing past the edge | iPhone sim, SettingsQATests | passes after the reset days moved under their label | this batch |
| Weekly reset: reach every day, tap the day already picked | iPhone sim + code | all reachable; same day no longer reopens a finished reset | this batch |
| Proactivity: Quiet, Helpful, Hands-on | iPhone sim + unit test | Quiet sends reminders only; Hands-on says what it does | this batch |
| Notifications: real state (not asked / on / off) | iPhone sim | shows the real state; no "Asked" | this batch |
| Calendar refused: Connect does nothing | code (needs a real "no") | now says where to turn it on, with Open Settings | this batch |
| Access changed in iOS Settings, events added in Apple Calendar | code | Mira reads again when it comes back and when Calendar changes | this batch |
| Welcome with calendar/Health already on, and after a "no" | iPad sim, UI test | says Continue; Health "on" only when it really is | this batch |
| Welcome: Back, then Show me again | code | no double filing | this batch |
| iPhone month + adds to that day | iPhone sim, UI test | works | a6f24b3 |
| Settings › Connections on iPhone: "‹ Today" and "‹ Settings" stacked | iPhone sim shot | open: two back links, confusing | next |

## Rotation and the bigger Schedule (done: build 202612181901, 95633fa)

| Use case | Checked on | Result | Fix |
|---|---|---|---|
| Turn the iPad with the Notebook open, and back again | her photos, hang report | page cut off, then frozen; fixed (width from the screen) | 95633fa |
| Today on iPad Air 11" (her model), portrait | Air sim, UI test | schedule full width, hours at least 56 pt | 95633fa |
| Today landscape (13" sim, same layout) | sim, UI test | schedule two thirds wide, From your page fills the column | 95633fa |
| Rotate both ways on a live simulator | not yet | the sim won't turn without a permission card for Simulator | open |

## Library, Notebook, Inbox and Ask

| Use case | Checked on | Result | Fix |
|---|---|---|---|
| Photo of a portrait page in Capture | code | read sideways; now drawn upright first | this batch |
| Type in a note, pause, Undo | code | toast at every pause, Undo didn't stick; now saves quietly | this batch |
| Change a note's topic, then Undo | code | typing wrote the old topic back; topic now only changes from its menu | this batch |
| Erase ink, Parse | unit test | did nothing, "not parsed" forever; now marks the page read | this batch |
| Parse from the Library's page grid | code | filed without the review; now shows "Here's what I found" | this batch |
| Tap a person, project, collection or book card in Ask or Search | iPad sim, UI test | did nothing / only opened the tab; now opens it | this batch |
| A book in Ask's cards | code | said "collection"; now "in Books" | this batch |
| Collection Now strip after a swap; games and films | code | old pages, made-up 300, "ep." for games; now the Today tile's numbers and words | this batch |
| Add to a collection: type, then delete back to one letter | code | spinner never stopped; fixed | this batch |
| Inbox with only erased lines | code | "All sorted" above them; now counts them | this batch |
| Inbox: As and Project chips, then Pick a day… | unit test | chips were dropped; now kept | this batch |
| Add "water the plants every monday" | unit test | became a daily habit; now Mondays | this batch |
| Add an event with no time | code | toast said "tap to set the time" but can't be tapped; words changed | this batch |
| Person page: notebook lines; "Al" in "also" | iPad sim, UI test | rows didn't open; part-word matches; both fixed | this batch |
| A collection with one book | code | "1 books"; now "1 book" | this batch |
| Add by link that can't be read | code | name went red, no word; now says why | this batch |
| Notebook Undo/Redo on a fresh page | iPad sim, UI test | always on; now off until there's ink to undo | this batch |

## Search, Vision, welcome and the iPhone shell

| Use case | Checked on | Result | Fix |
|---|---|---|---|
| Search "ch 7", "jan", a person named June, half-typed "sa" | unit test | read as dates, results lost; now only real date phrases narrow | this batch |
| Search "art" | unit test | found "start" and "party"; now word starts only | this batch |
| Search › Jump to People / Collections | code | landed on the Notebook tab; now opens that tab | this batch |
| Search result subtitles | code | "Tasks and events" under each; now "Task", "Event", "in Books" | this batch |
| Project next step after a milestone is marked reached | code | showed a hidden task; skipped now | this batch |
| Tap a milestone reached by its tasks | code | did nothing, menu said "Mark reached"; now not offered | this batch |
| Archive a habit from its page | code | stayed on the page; now goes back | this batch |
| 3-times-a-week habit met by Thursday | code | "4 left this week"; now counts what's left of 3 | this batch |
| Plurals: 1 day, 1 step, 1 task, 1 week met, 1 line | code | fixed | this batch |
| Projects filtered to Paused with none | code | "No projects yet."; now "No paused projects." | this batch |
| Open a project from Search with a habit open | code | back link went to the habit; fixed | this batch |
| Habit "On days" with none ticked | code | saved as every day; Save off with a note | this batch |
| Amount goal stepping to 10,000 | code | 1 at a time; now 1/5/50/500 | this batch |
| Project links | code | looked tappable, weren't; web links open | this batch |
| Remove a routine step while typing in it | code | could crash; guarded | this batch |
| Welcome import tiles; text with commas; CSV header | code | promised dates/labels, cut text at commas; honest now | this batch |
| Welcome: Back, new words, Show me | code | left a stray page; one Undo takes it all back | this batch |
| iPhone Settings page back links | iPhone sim, UI test | "‹ Today" stacked on "‹ Settings"; one now | this batch |
| Notebook through 10 turns, writing and zoomed (13" sim, width swaps across 900 pt) | iPad sim, UI test | refits every time, Parse visible, no freeze | this batch |

Not done here: project area, "done means" and links can't be set in the app yet; the prototype doesn't draw those sheets, so it's call-out 39.

Done since: a finished project keeps the day it was finished (schema V5). Audit item 3 first: V1 to V4 now point at frozen copies of the eight planning, people and notebook models, so their checksums stay as shipped. Checked by writing a store with the previous build's code and opening it with this one: the done project gets its old "finished" day and every link comes through.
| Turn the iPad with a habit on a calendar day or the Habits page | iPad Air sim, real rotation | **Mira crashed** (week pips measured off the main thread); fixed, all four "fits" spots | this batch |
| Settings › AI › Your own Claude key: paste, wrong text, Test, Remove | iPad Air sim | new card; key only in this device's Keychain | this batch |
| Plan my day with 10 tasks late in the day; a day with room | unit tests | offers top 3 + moves to lighter days; one Undo; nothing on a day that fits | this batch |

## Dec 19: astrid's two rules, and the project sheet

**Dropdowns, not chips, for lists that grow.** Chips stay only for small fixed sets (kinds, styles, periods, weekdays). Now a themed dropdown (`MiraDropdown`: search from 8 choices, "None", "New …"):
- New / Edit project: Area (with "New area…"); also new: "Done means" and Links (call-out 39).
- Item editor: Project, Milestone, Area; People (on it as chips to take off, "Add a person" dropdown).
- Notebook line pop-over: Project (it showed only the first 4 as chips).
- Collection item: "Move to" collection; tags (on it as chips to take off, "Add a tag" with "New tag…").
- New / Edit collection: "tag it" when started / finished.
- Collection page: the tag filter.
Kept as is: the weekly reset's Anytime suggestions (one-tap moves, not a choice).

**Dates are "None" or a date.** The shared day picker lost its Today / Tomorrow / weekday chips: "None" (where a sheet allows no day) and one date field that opens the month. So every sheet using it changed: item editor When and Deadline, Move to, New / Edit project Deadline, milestones, tracker "Days until" and start dates, Settings dates, the calendar sheets. The notebook line pop-over's When row (Today / Tomorrow / Anytime chips) now uses it too. Kept: one-tap "Tomorrow" actions on Today's close-out and the item menu, and the weekday chips that choose repeat days or the reset day (not dates).

**Welcome:** the "Coming from somewhere?" step is gone; importing lives in Settings › Data (the Nebula importer lands there next). Settings › Data no longer calls a text file "an export from Nebula".
