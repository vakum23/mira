# astrid's iPad review, Dec 18 2026 (agreed scope)

Screenshots from the iPad are in this folder. The prototype still wins on look and behaviour;
where this list adds something the prototype doesn't have, design it in the prototype's style.
Tick items off as they land.

## Notebook
- [x] Pinch to zoom the page, plus a GoodNotes-style zoom box (a magnified writing strip that
      writes into the page at small size and advances along the line).
- [x] Erasing ink that was already parsed removes Mira's margin note for that line (the saved
      item may stay).
- [x] Pen picker matches the prototype: no separate Fountain/Brush category, no big white space.
- [x] Custom colours: a colour wheel plus hex entry (GoodNotes style).
- [x] Text tool with a selectable font.
- [x] Paper templates chosen in the notebook, with previews, as in the prototype.

## Parsing
- [x] Before anything is filed: an editable review sheet of everything Mira read ("Here's what I
      found, edit as you please"), then "Add to Mira".
- [x] Group writing by meaning, not by line: one thought written across two lines is one item.
      Use stroke layout (indent, gaps, bullets, line spacing) plus the on-device model to decide
      what continues and what starts a new thing, the way a person reading the page would.

## Fixes
- [x] Calendar truncation in iPad portrait.
- [x] Deleted / Undo toast truncation in iPad portrait.
- [x] Notes in Library are text only (astrid, later the same day): no Handwriting toggle, no
      Pencil canvas; to write by hand you use the Notebook. The note editor is a full-page text
      notepad like Apple Notes, with a real design.
- [x] New person: birthday is a plain date picker (shared MiraTheme picker), not day chips.

## Product
- [x] No paid tier: remove every "free plan" or plan wording.
- [x] "Make it yours" accent must visibly change the app's accent everywhere.
- [x] Replace work hours with awake hours ("When are you usually awake?"), any range, including
      overnight such as 10 PM to 4 AM. Schedule, free time and nudges follow it.
- [x] The user can change their name (Settings), used in greetings and the monogram.
- [x] No Spotify anywhere.

## Trackers and collections, modelled on Nebula's "new card"
- [x] Trackers are user-made: "New tracker" asks what kind. Built as agreed in
      [collections-and-trackers.md](collections-and-trackers.md): a daily check, a number, or a
      thing; "a few words" and "a place" were folded into those when we agreed the kinds.
  - **A thing:** books, shows and films, anime, manga, podcasts, Apple Music, video games,
    recipes, art, any link.
  - **A daily check:** faces (the 15 mood faces), 1–5 scale, yes or no, or a number from Apple Health.
  - **A number:** progress towards a goal, a running total, days since, or days until. It can be
    entered by hand, or come from Apple Health or the calendar.
  - **A few words.**
  - **A place.**
- [x] The existing Reading and Watching trackers can be edited, and every tracker can be removed or reordered.
- [x] Collections: either a plain list (a name and items), or a "thing" collection linked to any
      supported source, not only books. Sources:
  - Books: Open Library.
  - Films and shows: TMDB, or a keyless alternative.
  - Anime and manga: Jikan / AniList.
  - Podcasts: the iTunes Search API.
  - Apple Music: MusicKit or iTunes Search.
  - Games: a keyless source where one exists.
  - Recipes and art: link previews.
  - Any link: Open Graph.
