# Making Mira smarter (approved by astrid, Dec 18 2026)

Source plan: the Claude Doc "Making Mira smarter: a background orchestrator". The parts we
build come after the current iPad review list, unless one fits naturally alongside it.

## Build first (on-device, free)
1. **Smarter filing and linking.**
   - Read the whole page at once, not line by line.
   - Link lines to the people, projects and collections they mention.
   - Add book and film titles to the right collection ("started Piranesi" goes to Reading),
     using the collections and trackers model.
   - Learn from corrections, so the same kind of line files right next time. Store the
     corrections as data and use them as rules or examples.
   - Same gate as today: sure means do it, unsure means a suggestion chip.
   - Every action is listed in a "Mira did" list in Inbox, with what changed, why, and an
     Undo on each.
2. **"Mira noticed."**
   - At most one line a day, in Today and optionally as a notification.
   - Never in quiet hours, and each kind can be turned off in Settings.
   - Rules find the pattern from trackers, calendar and completions. The model only writes
     the sentence, and every number in it comes from Mira's data.
   - Background work is best effort: prepare the line ahead of time.
3. **Plan my day.**
   - Compare open tasks with the free time between events (inside awake hours) and with how
     much you usually finish.
   - Only when the day is too full, offer your top 3 and what could move later in the week.
   - Nothing moves without approval, and the moves go through Commands with one Undo.

## Bring your own Anthropic API key (optional)
- Settings > AI > "Use your own Claude key". It's off by default.
- Paste the key into a secure field. Store it in the **Keychain** (not synced, not in
  SwiftData, never logged). Never ship a key in the app or the repo.
- Explain clearly before it's turned on: "When this is on, the text Mira works with for these
  features is sent to Anthropic using your key, and Anthropic bills your account." Respect the
  existing AI privacy flags per kind of data.
- Offer a "Test key" button and a "Remove key" button.
- When on, it powers:
  - Ask Mira: multi-step questions across the user's data, with proposed actions still shown
    as confirm cards and nothing applied without a tap.
  - The parsing fallback for lines the rules and the on-device model are unsure of, and the
    "group by meaning" pass on a page.
  - Noticed and Plan my day sentences.
- When it's off, or there's no network or an error, everything falls back to on-device
  quietly. Every number still comes from Mira's data.
- API: no official Swift SDK exists, so use raw HTTP with URLSession.
  - `POST https://api.anthropic.com/v1/messages`.
  - Headers: `x-api-key`, `anthropic-version: 2026-10-21`, `content-type: application/json`,
    and `anthropic-beta: server-side-fallback-2026-07-01` with `"fallbacks": "default"`.
  - Model `claude-opus-5-5`. Leave `thinking` out, since adaptive is the default.
    `output_config.effort` is `low` for parsing and grouping and `medium` for Ask Mira. Use
    `output_config.format` = `{type: "json_schema", schema: …}` for structured results.
  - No assistant prefill.
  - Check `stop_reason`: on `refusal`, fall back to on-device. Handle 401 (bad key: show it in
    Settings), 429 and 529 (retry once later, then on-device), and network errors quietly.
  - `max_tokens` around 4000 for these short jobs.
- Unit tests: request building (headers, body), response parsing, refusal and error fallbacks.
  Use a URLProtocol stub and make no real calls in tests.

## Later
Follow-ups, overnight Inbox tidy, then Ask Mira that can act, weekly review and share-sheet
import once Apple's Private Cloud Compute entitlement is approved. That entitlement is
astrid's step: join the Small Business Program, then apply.
