# Nebula, screen by screen (Dec 18)

I captured these from a copy of Nebula built in the iPad simulator (iPad Pro 11-inch). The original
folder at ~/Documents/nebula was only read, never changed. Every flow ran on test data in the
simulator; nothing touched astrid's real Nebula.

They are here so we can borrow what works, not copy the look: Mira keeps its own theme, words and
controls. I skipped the Bookshelf, as asked.

Folders:

| Folder | What it shows |
|---|---|
| `notes-write-forward/` | Vault: a new typed note, then the Write-forward "Start writing" page |
| `add-a-card/` | Where cards live (Currently) and the first "New card" sheet |
| `reading/` | A Reading card: Books, "A Wrinkle in Time", then logging pages |
| `watching/` | A Watching card: a show, then swapping it for a film |
| `daily-check/` | An "Energy" 1 to 5 check, and the Apple Health choices |
| `number/` | Days until, from Apple Health, from your calendar |
| `item-removed/` | What the card does when its book is deleted |
| `long-collection-search/` | The only search Nebula has over many items (Vault) |

---

## 1. Vault notes and the Write-forward page (`notes-write-forward/`)

**Steps**

1. `01-vault-empty`: Vault with nothing in it. Journal and People shortcuts at the top, a search
   field, an "All" filter, a sort menu and a filter button.
2. `02-add-menu`: the + button gives New list, New note, New handwriting and Add a book.
3. `03-new-note-empty`: a typed note opens full page. Top bar: back, "Add area", link, search in
   note. A big "Untitled" title with a mic button beside it. One slim format bar: Aa (text styles),
   B I U S, text colour, bullets, numbers, checklist, outdent, indent. The body says "Start writing...".
4. `04-typing-with-toolbars`: once you type, "Done" appears and a second bar sits above the keyboard:
   link, four alignments, list, quote, callout, code, divider, pen (drawing), image, undo, redo. Each
   line gets a small drag handle so you can move it.
5. `05-text-styles-menu`: Aa opens Title, Subtitle, Heading, Subheading, Body (ticked) and Caption.
   Each name is drawn in its own style.
6. `06-colour-and-highlight`: one popover, two rows: 9 text colours and 6 highlights plus "none".
7. `07-checklist-line`: the checklist button turns the current line into a tick box. (My typing
   landed mid-line in the sim, so the text is messy. That was me, not Nebula.)
8. `08-write-forward-setting-on`: Settings › Write-forward: "Nebula opens a page to write on, and new
   notes and journals are handwritten."
9. `09-vault-with-note-and-menu-write-forward`: with it on, the + menu loses "New handwriting" (new
   notes are handwritten now) and the sidebar gains "Write with Nebula". The note card shows a NOTE
   label, the title, two lines of preview and "No area · 1m ago".
10. `10-start-writing-page-empty`: the Start writing page. A full-screen dotted page with the sidebar
    hidden. Top: back, "Untitled", Pages, Add area, Done and "Sort with Nebula" (greyed while empty).
    A floating tool bar: pen, highlighter, eraser, lasso, Aa (text), image, sticker, undo, redo,
    three colours, three sizes and a gear. Centred: "Start writing", with a line under it saying to
    jot anything, then tap Sort with Nebula to file it.
11. `11-text-tool-selected`: with Aa picked, the three sizes become three letter sizes. Tapping the
    page didn't make a text box in the sim.
12. `12-page-settings-menu`: the gear offers Choose a page…, Plain, Lines, Dots (ticked) and Apple
    Pencil only.
13. `13-choose-a-page`: page templates (Daily plan, Top 3, Weekly plan, a week list, a month, a
    meeting page). Each says what Nebula files from it, e.g. Meeting: "When → the event · Who → the
    event's notes · your action items → tasks with dates".

**What is done well, as ideas for Mira's Library text notes** (typed only, per astrid)

- **The page is the note.** No card, no sheet: a new note opens full screen with the cursor already
  in the body. The title is just the first big line, with "Untitled" until you type.
- **Two bars, never more.** A slim format bar sits under the title all the time. A second bar
  appears only while the keyboard is up, holding the "insert" things (quote, callout, code,
  divider, image). Mira could ship just the first bar plus a short insert row.
- **Text styles by name, shown in their own style.** Title / Heading / Body / Caption is easier
  than a size number. We'd use MiraTheme fonts for each.
- **Colour as a small popover with two short rows** (text and highlight), not a colour wheel.
  For Mira: the 6 to 8 theme accents and a "none".
- **Checklist is one tap on the current line.** That fits Mira: a ticked line in a note could later
  be offered as a task.
- **Line handles** let you drag a paragraph up or down without cut and paste. Nice, but not first.
- **"Search in note"** sits in the top bar. Long notes need it.
- **Page templates say what happens to their parts** ("your action items → tasks with dates").
  For typed notes this could become a few starter notes (Meeting, Trip, Recipe) whose headings Mira
  knows how to file.
- **Leave out:** the pen, the lasso and Write-forward. Mira's Library notes are typed only, and
  handwriting stays in the Notebook.

**Rough edges** (noted, not ideas): the image button froze the app once in the sim; taps on the
canvas register late; the bottom bar has 15 buttons, which is a lot to scan.

---

## 2. Adding a card (`add-a-card/`)

1. `01-currently`: cards live on "Currently", opened from your picture on Today. Built-in tiles
   (Reading, Watching, Listening, Moment, Counting down, the season word) sit beside your own.
2. `02-arrange`: "Customize" puts the grid in Arrange mode: drag to move, tap for name and
   colour, a corner handle to resize, "–" to hide, "+ Card" to add.
3. `03-new-card-sheet`: "New card". First line: "Name it — Playing, Energy, Saving for Ja…". Then
   "What kind of card?" with five plain choices, each with one line of help:
   - A thing (a book, show, game, recipe or song, with its picture; kept in Past when you move on)
   - A daily check (one tap a day; fills the calendar in Past)
   - A number (save toward a goal, keep a running total, or count days since or until)
   - A few words (a mantra, an intention)
   - A place

**Done well:** the name comes first and drives the rest. The kind list is short, and the help
lines use examples ("Playing, Energy, Saving for Japan") instead of rules.

---

## 3. Reading: Books, "A Wrinkle in Time", log progress (`reading/`)

1. `01-named-reading-a-thing`: typed "Reading". The icon changed to 📖 by itself. Picked "A thing".
2. `02-look-up-from-books-suggested`: Next opens "Look up from", with **Books already ticked
   and tagged SUGGESTED** because of the name. Other sources: Shows & films, Anime & manga, Podcasts
   & audiobooks, Spotify, Apple Music, Video games, Recipes, Art, Any link.
3. `03-book-editor-empty`: Add makes the card at once and opens its editor: "Search books…",
   then Title, Author, Note (hint "e.g. pg 240 / 416"), Choose a picture, "Book info from Open
   Library", Card settings.
4. `04-search-results`: searching "A Wrinkle in Time" lists covers with title and author and a + on
   each row.
5. `05-book-filled-in`: + fills Title, Author and the cover, and adds "Finished this one" with the
   hint "Moves it to Past and clears the card for the next one. Picking a different one from search
   does this too."
6. `06-progress-in-the-note-field`: I typed "pg 40 / 256" in Note.
7. `07-card-on-currently-page-40-of-256`: Nebula **read the note** and the card shows "Page 40
   of 256" with a progress bar.
8. `08-tap-card-book-detail`: tapping the card opens the book: cover, author, "Whenever", "Your
   paper book", a big "Log where I stopped" button, Book settings, Pause, Delete book.
9. `09-log-where-i-stopped`: "Where did you stop? Tap the number to type it." A big number with −
   and +, quick +10 / +20 / +50, a bar, "Page 40 of 256", "Today: 40 → 40", and "I finished the book".
10. `10-pages-today-feedback`: after +20 it says "✓ 20 pages today".
11. `11-saved-history-and-card-updated`: Save adds "Friday, December 18 · Pages 40 → 60" under
    December, and the card now says Page 60 of 256.

**Barcode:** there is a "Scan a book's barcode" button beside the search, but only on a device with
a camera (`BookBarcodeScanner.isAvailable` is false in the simulator), so it isn't in the shots. It
uses Apple's live text scanner for EAN-13/EAN-8/UPC-E and looks the ISBN up in Open Library. Worth
copying for Mira's book collections: one tap from the search field.

**Done well:**

- The name picks the source (Reading → Books, Watching → Shows & films) and marks it SUGGESTED, so
  most people just tap Add.
- Search, pick, done: one row fills the title, author and cover.
- Logging is "where did you stop", not "how many did you read". Mira should ask the same way for
  pages and episodes, with the quick +10/+20/+50 and "N pages today" as the reward.
- Each log shows up as a dated line under the card ("Pages 40 → 60").

---

## 4. Watching: a show, then a film (`watching/`)

1. `01-look-up-from-shows-suggested`: name "Watching" → Shows & films is SUGGESTED.
2. `02-show-editor-empty`: Title, Subtitle, Note (hint "e.g. S3 · E4"), picture, "Show info from
   TMDB".
3. `03-search-mixes-tv-and-films`: "Severance" lists the TV show and films together; each row says
   "TV · 2022" or "Film · 2006".
4. `04-show-filled-in`: picking the show fills Title "Severance" and Subtitle "TV · 2022".
5. `05-film-picked-replaces-the-show`: searching "Arrival" and picking the film **replaced**
   Severance on the card. The help line says that moves the old one to Past.
6. `06-film-card-on-currently`: the card shows the poster, "Arrival", "Film · 2016".

**Done well:** one search for shows and films, with the type and year on each row. A card holds one
thing at a time, and switching keeps the history. Mira's plan (films count as watched, minutes
optional) matches this; for shows we'd add the S·E stepper rather than a free note.

**Rough edge:** episode progress is only a free-text note ("S3 · E4"); unlike books, nothing reads
it.

---

## 5. A daily check (`daily-check/`)

1. `01-named-energy-icon-guessed`: typed "Energy", the icon became ⚡, picked "A daily check".
2. `02-answer-with-scale-suggested`: "Answer with": Faces, **A 1–5 scale (SUGGESTED)**, Yes or no,
   A number, From Apple Health. With the scale: "The ends of the scale": 1 means "Running on
   empty", 5 means "Buzzing" (pre-filled examples you can change). Two switches: Ask in Start your
   day (off), Ask in End your day (on).
3. `03-from-apple-health-options`: From Apple Health lists what it reads (Sleep, Steps, Mindful
   minutes, Cycle…), each with an emoji and one line.
4. `04-card-sheet-week-and-month`: Add opens the card: a week row of empty dots, five big buttons
   1 to 5, then "This month" with a December grid and "0 days logged".
5. `05-tapped-4`: tapping 4 fills today's dot, colours today in the month, and the header says
   "Today · 4 of 5" and "Average 4 · 1 day logged".

**Done well:** labelled ends instead of bare numbers, the rituals switches right there, and one tap
logs today with the week and month updating in place. This is close to what astrid asked for
(faces, 1 to 5, yes or no, number, Health).

---

## 6. A number: days until, Apple Health, calendar count (`number/`)

1. `01-track-as-days-until-suggested`: named "Lisbon trip" → "Track as" with **Days until
   SUGGESTED**. Choices: Progress toward a goal, A running total, Days since, Days until, From Apple
   Health, From your calendar. Under it: "You'll pick the date on the card."
2. `02-from-your-calendar-options`: From your calendar: "Count events called… Contains" (hint
   "Climbing, Piano, Date night"), "Counts this month's events from your calendars and Nebula whose
   title has this word."
3. `03-from-apple-health-options`: the same Health list as the daily check.
4. `04-days-until-card-sheet`: the Days until card asks again "What — a wedding, a trip, a fight…"
   and a Date.
5. `05-system-date-popover`: the date is Apple's own calendar popover.
6. `06-cards-energy-and-countdown-13-days`: the countdown tile shows "13" but still says "Set a
   countdown", because I left "What" empty even though the card is named "Lisbon trip".
7. `07-date-nights-defaults-to-goal`: "Date nights" did **not** suggest the calendar; it fell back
   to "Progress toward a goal" with Goal / Starting at / Unit.
8. `08-calendar-count-card-empty-word-shows-quotes`: my typing missed the Contains field, and the
   card says: No events with “” in their title this month yet.

**Done well:** one list of "track as" choices with an example on each, a suggestion from the name,
and calendar counting by a word, exactly the "date night" idea astrid described.

**Rough edges, for Mira to avoid:**

- The countdown asks for "What" twice (card name, then the field) and shows "Set a countdown" when
  the second is empty. Mira should use the card's name.
- A calendar card with no word should not show “”; it should ask for the word.
- The name guess missed "Date nights"; a word like "nights", "gym" or "lessons" should suggest the
  calendar.
- The date uses the system popover; Mira uses its own date picker.

---

## 7. What the card does when its item is removed (`item-removed/`)

Nebula's Reading card is tied to a Bookshelf book (the book holds the card's id). I deleted the book
from the card's detail.

1. `01-delete-book-keep-my-pages`: "Delete book". "A Wrinkle in Time goes to Trash. You can bring it
   back from there." A switch, **Keep my pages** (on): "What you wrote stays in Past and search".
2. `02-card-keeps-its-copy-no-progress`: the card **stays**, still showing the cover, "A Wrinkle in
   Time" and "Madeleine L'Engle". Only the page bar is gone.
3. `03-card-falls-back-to-its-editor-stale-note`: tapping it now opens the plain card editor, not
   the book. The Note still says "Pg 40 / 256", although I had logged up to page 60.

**How it keeps its own copy** (from `UserCard.swift` and `BookCurrently.swift`): the card stores its
own title, subtitle, note, link, picture URL and a small copy of the picture. The link lives on the
book, never on the card. So when the book goes, nothing on the card breaks; it simply has no book to
show progress from. History rows (`UserCardEntry`) also copy the title and picture, so Past still
shows them.

**For Mira:** our tracker already points at a collection item. Copy Nebula's safety net: keep the
item's name and picture on the tracker too. If the item is deleted, the tracker keeps showing
them, keeps its logs, and offers "Pick another from <collection>". Unlike Nebula, it should keep
the last progress ("page 60 of 256") rather than an old note.

---

## 8. Searching a long list (`long-collection-search/`)

Nebula has no search inside a single list or collection, apart from the Bookshelf, which I skipped.
What it has:

- `01-vault-search-matches-inside-text`: the Vault search field matches a note's title **and its
  text**, and a list's title **and every item in it**, then shows the matching cards. ("train"
  found the "Trip ideas" note by its body.) It filters everything in memory, which is fine for a
  few hundred, not for thousands.
- Inside a note there's "Search in note" in the top bar.
- The card editors search the outside source (Open Library, TMDB), not your own items.

**For Mira** (this is on my sweep list): a search field at the top of a collection that filters by
title, creator and tags as you type, using a fetch with a predicate and a limit, so it stays
quick at 5,000 items. Keep the tag chips beside it so search and tags combine.
