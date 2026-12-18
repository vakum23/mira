# Working on Mira

- Read README.md for the layout and the rules. The hand-off doc's "Product rules that must
  not regress" and the Acceptance checklist are the definition of done.
- All data changes go through `MiraDomain/Commands.swift` and return an `Undo`. Never
  mutate models from a view.
- Never cache a derived number (count, streak, progress) on a screen; add a query.
- New stored properties need a default or must be optional (CloudKit). Schema changes need
  a new `VersionedSchema` and a migration stage.
- Views use `MiraTheme` colours and fonts only. No system date, select or number
  controls in sheets; use the shared pickers. Times are picked with the shared `MiraTimePicker`
  (Apple's time wheel, themed), per astrid on Dec 18.
- Copy: sentence case, plain words, no internal words ("entry", "kind") in the UI, and
  show nothing for an empty field.
- Edit `project.yml`, not the generated Xcode project.
- MiraCore tests run anywhere with `swift test` on a package holding only MiraCore; the
  rest needs Xcode on a Mac.
