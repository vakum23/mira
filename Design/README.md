# Design reference

`prototype/` is astrid's clickable prototype, copied from the prototype artifact. **It is the spec
for look, layout, copy, emoji, animation, haptics and behaviour on every device.** The app's job
is to match it and plug in the real logic.

Open any screen directly; the hash picks device, time of day and page:

    open "Design/prototype/index.html#d=padL&t=mid&p=/notebook"

- `d`: `padL` (iPad landscape), `padP` (iPad portrait), `phone`, `mac`, `watch`
- `t`: `am`, `mid`, `pm`
- `p`: `/notebook`, `/onboarding`, `/today`, `/calendar/day|week|month|year`, `/ask`,
  `/vision/projects|habits|anytime`, `/library/notebook|notes|collections|people`, `/inbox`,
  `/search`, `/settings`
- `th=dark` for dark theme

`prototype-shots/ipad/` holds reference screenshots of every iPad page in both orientations,
made with `node Design/tools/shoot-prototype.js <out dir>` (Playwright). Compare the app's
simulator screenshots against these screen by screen.
