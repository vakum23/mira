# Planner header (build 15): review notes for whoever builds it

Status: astrid said "I like this" and "Go for it" (Dec 24, 11:52 PM ET). Goes in build 15, after 14. Peace hasn't commented yet. Mock: https://claude.ai/artifact/9U55Eti69pfHeFdNsEsucx

## The header
- Same parts on both devices: greeting (never changes with the day), joined pencil/calendar switch, date title that opens a date picker, one Day/Week/Month/Year row, arrows pinned right.
- iPhone: date and arrows are the fixed top of the one card. iPad: date, row and arrows are one line above the existing cards.
- "Today" sits left of the arrows (iPad: left of the row) and never pushes anything.
- In Page, the row's place holds the page's tools. iPad keeps its pen tools there, full-width paper and no side rail, as now. Swipe is off in Page.
- iPhone bottom bar "5 to do | 4 habits" keeps its size and both halves on every day.

## Where things from today's headers went
- Mira's line: first line of the Mira pop-up. Weather and sunset: the date's second line (iPhone: temperature only).
- Agenda/Blocks/Journal, Spread/Blocks/List, Grid/Due and Calendars: in the date picker.
- Start the day / Close out: slim strip under the date on iPhone; iPad keeps its card.
- No home yet: "light left" countdown, page number and All pages (also in More).

## Architect's rules (file:line on main ce0b270; build 14 may move them)
- Header outside every ScrollView. No ViewThatFits, no animation, one-line title; test that arrows stay within 0.5pt over 14 taps in every view, at L and AX5, small and large phones.
- Day on iPhone: build on ScheduleCard (TodayCards:394), made day-aware. iPad: every day uses today's page (padL/padP), made day-aware, so the layout doesn't change when you step days. DayPage's Agenda and Journal stay as choices in the date picker.
- Share state and small parts between devices, with two arrangements. Leave Mac on its old headers.
- Links, Siri, widgets and notifications must set both view and day (RootView go(), MiraIntents:93, MiraApp:106, GlanceWidgets:68 and 130).
- Page arrows must not skip a day's second page or create blank pages (NotebookView:670, 688).
- Order: routing, day-aware schedule, iPhone shell + arrow test, lists, Mira pop-up, swipe, iPad header, test sweep.

## Not tested in the mock
Real VoiceOver, the largest accessibility text sizes, a real finger or Pencil.
