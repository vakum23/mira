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
- Each item has a title, an image (from the source or your photo), a status (want, in progress,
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
  - Reaching the end (last page, last episode) asks once: "Mark as finished?" If yes, the
    item's status becomes done. Mira never nags and asks only at the end. Starting to track an
    item that's at "want" moves it to "in progress" quietly.
- The built-in trackers (mood, water, steps, sleep, mindful minutes) are trackers of these same
  kinds. They can be edited, removed and reordered like any other.

## Data model guidance
- Use a `Tracker` model with `kind` (dailyCheck / number / thing) and a small Codable config per
  kind, stored as data (CloudKit-safe, with defaults). Use `TrackerLog` entries (tracker, day,
  value, note) for history.
- Keep derived numbers (streaks, totals, progress) as queries, never stored.
- Use a `Collection` model with `source` (an enum: openLibrary, tmdb, … , photoList) and an
  `Item` model with sourceID, status, tags, notes, image ref and metadata.
- A thing tracker points at an `Item` by id.
- Use a new VersionedSchema, with a migration that turns the current fixed trackers and
  collections into the new models.
