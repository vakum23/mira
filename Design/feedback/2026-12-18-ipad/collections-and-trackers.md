# Collections and trackers (agreed with astrid, Dec 18 2026)

The **collection** is a list of things: what you have or want. The **tracker** measures something
over time: how much or how often. A tracker can point at an item in a collection, but it never
replaces it. The library stays the single list.

## Collections
- New collection: you type what you're tracking ("Books", "Films", "Rocks"). Mira matches the
  name to a supported source and offers **only the matching one**. For example, books offers
  Open Library, never anime. Sources are the ones Nebula uses, minus Spotify.
- When nothing matches, it becomes a **photo list**: each item is your own photo with its name
  underneath (a rock collection, say).
- Adding to a sourced collection: type a name, search the source, tap a result. Mira fills in
  the title, cover and details.
- Each item has a title, an image (from the source or your photo), a status (want, in progress, (superseded Dec 18: tags, see the decision below)
  done), tags and notes, plus source metadata: total pages, episodes or runtime when the source
  knows it.

## Trackers (new tracker = Nebula's "new card")
- **Daily check:**
  - faces (the 15 mood faces)
  - a 1–5 scale
  - yes or no
  - an Apple Health value, chosen from a list of what Health actually has
- **Number:**
  - Kinds: progress toward a goal, a running total, days since, or days until.
  - Value from: you type it in; Apple Health (picked from the list); or the calendar, as a
    count of events whose title contains a phrase (such as "date night") over a chosen
    period (this week, this month, this year).
- **Thing:**
  - Mira first asks: "Track something from your collection?" and shows the matching
    collection's items. Name the tracker as you like.
  - The unit follows the item type:
    - book: pages read today
    - show, anime: episodes watched
    - film: watched, minutes optional
    - game: played today
    - podcast: episodes
    - manga: chapters
    - other: done today
  - Tracking a thing that isn't in a collection quietly adds it to the matching collection.
  - Reaching the end (last page, last episode) asks once: "Mark as finished?" If yes, Mira
    adds the collection's finish tag and takes off its start tag. Mira never nags and asks only
    at the end. Starting to track an item quietly adds the start tag.
- The built-in trackers (mood, water, steps, sleep, mindful minutes) are trackers of these same
  kinds. They can be edited, removed and reordered like any other.

## Data model guidance
- Use a `Tracker` model with `kind` (dailyCheck / number / thing) and a small Codable config per
  kind, stored as data (CloudKit-safe, with defaults). Use `TrackerLog` entries (tracker, day,
  value, note) for history.
- Keep derived numbers (streaks, totals, progress) as queries, never stored.
- Use a `Collection` model with `source` (an enum: openLibrary, tmdb, … , photoList) and an
  `Item` model with sourceID, tags, notes, image ref and metadata.
- A thing tracker points at an `Item` by id.
- Use a new VersionedSchema, with a migration that turns the current fixed trackers and
  collections into the new models.


## Decision, Dec 18: tags, not statuses (astrid, on the decision card "Tags, with smart tags")
- Collection items carry her own tags, several at once (a book can be To be read and Want to
  buy). There is no separate statuses setup and no status anywhere in the UI.
- A collection has its list of tags. In New and Edit collection: "Tags", with the help line
  "What would you tag these with? Like To be read, Reading, Completed, Want to buy, Gave away."
  Tags are chips added one at a time (type, then return or Add), tap to rename (renames on
  every item), × to remove (comes off every item), hold for Move left / Move right. Suggestions
  for the collection's type add with a tap. A new collection starts with a small set (books:
  To be read, Reading, Completed).
- Smart tags, both optional, guessed from the names until she picks: "When you start tracking
  one, tag it" and "When you finish one, tag it". Starting a tracker adds the start tag;
  "Mark as finished?" yes adds the finish tag and takes off the start tag. Unset: Mira adds
  nothing. All through Commands, each with Undo.
- The collection page filters by tapping a tag (counts come from a query). An item's sheet
  picks from the collection's tags or adds a new one; no comma fields anywhere.
- Schema version 3: each collection's old statuses became its tags in plain words ("in
  progress" in Books is "Reading"), start and finish were guessed, and each item got its old
  status as a tag.
