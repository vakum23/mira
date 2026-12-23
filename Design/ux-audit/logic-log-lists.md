# Logic over prototype: lists and search (build 13)

- Lists moved out of Calendar › Year › Lists into Library › Collections, under the collections, on every device. Calendar's Year view now offers Glance and Ahead; anyone who had it on Lists sees Glance.
- A list's lines can be ticked. Tapping the box ticks the line. Tapping the words changes them. Before, a list had no boxes at all.
- The list menu has "Clear ticked", which removes the ticked lines (a shopping list after the shop), and "Untick all", which keeps them (a packing list to use again). Both have Undo. While nothing is ticked they show greyed out, so the menu doesn't change shape.
- A list opens on its own page, like a collection does, instead of every list sitting open as a card on one long page.
- On Collections the + makes a list, and the new list opens so you can write its first lines. Holding the + offers "New list" and "New collection" first, then everything else as on every page.
- On an open list the + takes the cursor to the next line. It doesn't add a second way to write a line.
- A line keeps its tick when you change its words, move it or send it to Anytime. Deleting a line takes its tick with it.
- Lists can be dragged into a new order, or moved with Move up and Move down, the same as people and collections.
- Mira files keep ticks. A ticked line is written as `{"title": …, "done": true}`. Files from before keep their lines as written, and they come in unticked.
- A file line marked done now comes in ticked. Before, it came in as words with "✓ " in front.
- Search finds lists and each of their lines, routines and each of their steps, and trackers. A list opens at the line that matched, which is highlighted for a moment. A routine opens with its steps. A tracker opens its sheet on Today. Lists show under Collections in the results; routines and trackers show under Plans.
- When a search finds nothing and Trash has something in it, Search says how many things in Trash match and offers "Look in Trash". When Trash is empty it offers nothing, because there would be nothing to look at.
