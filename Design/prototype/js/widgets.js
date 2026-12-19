/* Mira prototype · Home Screen and Lock Screen widgets (iPhone, iPad).
   Every widget reads the live store, so a tap here shows up in the app and the reverse.
   Interactive bits (checks, rings, water, mood, pages, episodes, play) use the app's own actions,
   the way App Intents would. Tapping anywhere else deep-links into the app. */
(function (M) {
  'use strict';
  const U = M.ui, cx = M.cx, esc = M.esc, S = () => M.store.state;
  const V = M.view;

  /* ---------------------------------------------------------------- catalogue */
  // kind → name, one-line description, families it comes in, accent hue (tracker hues are the approved exception)
  const K = {
    today:     { name: 'Today', d: 'What you are doing today: next up, your list and habits.', f: ['s', 'm', 'l', 'xl'], hue: 'var(--acc)' },
    next:      { name: 'Up next', d: 'The next few things on your schedule.', f: ['s', 'm'], hue: 'var(--acc)' },
    tasks:     { name: 'List', d: 'Check things off without opening Mira.', f: ['m', 'l'], hue: 'var(--acc)' },
    habits:    { name: 'Habits', d: 'Tap a ring to log it.', f: ['s', 'm'], hue: 'var(--acc)' },
    mood:      { name: 'Mood', d: 'How you feel, logged in one tap.', f: ['s', 'm'], hue: '#C98A3A' },
    reading:   { name: 'Reading', d: 'Your book, your page, and +10 pages.', f: ['s', 'm'], hue: '#4FA87E' },
    watching:  { name: 'Watching', d: 'Your show and the next episode.', f: ['s', 'm'], hue: '#C2577A' },
    listening: { name: 'Listening', d: 'What is playing, with play and skip.', f: ['s', 'm'], hue: '#5B7FD6' },
    water:     { name: 'Water', d: 'Glasses today, with a + to log one.', f: ['s'], hue: '#4E8FDB' },
    steps:     { name: 'Steps', d: 'Steps toward your goal.', f: ['s', 'm'], hue: '#E06A9B' },
    sleep:     { name: 'Sleep', d: 'Last night, from Apple Health.', f: ['s'], hue: '#8776C9' },
    mindful:   { name: 'Mindful', d: 'Minutes today, +2 with a tap.', f: ['s'], hue: '#4C9E90' },
    countdown: { name: 'Countdown', d: 'Days until something you are waiting for.', f: ['s'], hue: 'var(--acc)' },
    project:   { name: 'Project', d: 'A focus project and its next step.', f: ['s', 'm'], hue: 'var(--acc)' },
    capture:   { name: 'Capture', d: 'Write, speak or snap something into Mira.', f: ['s', 'm'], hue: 'var(--acc)' }
  };
  const ORDER = ['today', 'mood', 'reading', 'watching', 'listening', 'water', 'steps', 'sleep', 'mindful', 'habits', 'next', 'tasks', 'countdown', 'project', 'capture'];
  const FAM = { s: 'Small', m: 'Medium', l: 'Large', xl: 'Extra large' };
  const LOCK = { circ: ['mood', 'steps', 'water', 'habits', 'reading', 'mindful', 'countdown'], rect: ['next', 'tasks', 'reading', 'watching', 'listening', 'habits'] };
  M.WIDGETS = K;

  /* ---------------------------------------------------------------- layouts (UI state; kept across reseeds) */
  let uid = 0; const w = (k, f, cfg) => ({ id: 'w' + (++uid), k, f, cfg: cfg || {} });
  V.home = V.home || {
    phone: [
      [w('today', 'l'), w('mood', 's'), w('water', 's')],
      [w('reading', 'm'), w('watching', 'm'), w('listening', 's'), w('steps', 's')],
      [w('habits', 'm'), w('project', 's', { id: 'p-club' }), w('capture', 's'), w('tasks', 'm', { list: 'today' })]
    ],
    padL: [
      [w('today', 'xl'), w('mood', 's'), w('water', 's'), w('reading', 'm'), w('listening', 'm'), w('steps', 's'), w('sleep', 's'), w('watching', 'm')],
      [w('tasks', 'l', { list: 'today' }), w('mood', 'm'), w('habits', 'm'), w('project', 'm', { id: 'p-club' }), w('capture', 'm'), w('next', 'm'), w('countdown', 's'), w('mindful', 's'), w('reading', 's'), w('watching', 's')]
    ],
    padP: [
      [w('today', 'xl'), w('mood', 's'), w('water', 's'), w('reading', 'm'), w('listening', 'm'), w('steps', 's'), w('sleep', 's'), w('watching', 'm'), w('countdown', 's'), w('mindful', 's')],
      [w('tasks', 'l', { list: 'today' }), w('habits', 'm'), w('project', 'm', { id: 'p-club' }), w('capture', 'm'), w('mood', 'm'), w('next', 'm'), w('steps', 'm'), w('today', 'm'), w('sleep', 's'), w('countdown', 's')]
    ]
  };
  V.lock = V.lock || { inline: 'next', slots: [{ k: 'mood', f: 'circ' }, { k: 'steps', f: 'circ' }, { k: 'water', f: 'circ' }, { k: 'habits', f: 'circ' }], under: [{ k: 'listening', f: 'rect' }, { k: 'reading', f: 'rect' }] };
  V.homePg = V.homePg || 0;
  const devKey = () => (V.device === 'phone' || V.device === 'padL' || V.device === 'padP' ? V.device : 'phone');
  const pages = () => V.home[devKey()];
  const CELLS = { s: 1, m: 2, l: 4, xl: 8 };
  const cap = () => (V.device === 'phone' ? 6 : V.device === 'padL' ? 18 : 20);
  const used = (pg) => pg.reduce((n, x) => n + CELLS[x.f], 0);

  /* ---------------------------------------------------------------- data helpers */
  const nowH = () => M.ctx().now % 24 + (M.ctx().now >= 24 ? 24 : 0);
  function upNext(n) {
    const t = M.ctx().now;
    return S().schedule.filter((x) => !x.band && !x.done && x.h + (x.d || 0.5) > t && x.kind !== 'habit').sort((a, b) => a.h - b.h).slice(0, n);
  }
  const openTasks = () => S().tasks;
  const item = (id) => U.findItem(S(), id);
  const fmt = (h) => M.fmtH(h % 24, true);
  const pct = (v, g) => Math.max(0, Math.min(1, g ? v / g : 0));
  const ring = (p, size, sw, hue, inner) => { const r = 18 - sw / 2, C = 2 * Math.PI * r; return `<svg class="wg-ring" width="${size}" height="${size}" viewBox="0 0 36 36" aria-hidden="true"><circle cx="18" cy="18" r="${r}" fill="none" stroke="${hue}" stroke-opacity=".18" stroke-width="${sw}"/><circle cx="18" cy="18" r="${r}" fill="none" stroke="${hue}" stroke-width="${sw}" stroke-linecap="round" stroke-dasharray="${(p * C).toFixed(2)} ${C.toFixed(2)}" transform="rotate(-90 18 18)"/>${inner || ''}</svg>`; };
  const lab = (k, extra) => `<span class="wg-k" style="color:${K[k].hue}">${extra || K[k].name}</span>`;
  const open = (route, o) => `data-action="wg.open" data-to="${route}"${o && o.sheet ? ` data-sheet-name="${o.sheet}"` : ''}${o && o.id ? ` data-id="${o.id}"` : ''}${o && o.kind ? ` data-kind="${o.kind}"` : ''}`;
  const listening = () => S().trackers.listening || { title: 'Slow Bloom', by: 'Mara Vale', track: 'Late Light', n: 3, of: 9, pos: 1.4, len: 3.8, playing: true, g: 'linear-gradient(150deg,#1F2B52,#5B7FD6 55%,#F0B38A)' };
  const art = (L, sz) => `<span class="wg-art" style="width:${sz}px;height:${sz}px;background:${L.g}"><span class="wg-art-sun"></span></span>`;

  /* ---------------------------------------------------------------- widget bodies, by kind and family */
  const B = {};
  B.today = (f, c) => {
    const s = S(), nx = upNext(f === 's' ? 1 : 3), ts = openTasks(), left = ts.filter((t) => !t.done).length, H = M.sel.habitsToday();
    const day = `<div class="wg-day"><span class="wg-dow">${esc(s.date.weekday)}</span><span class="num wg-date">${s.date.iso.slice(8).replace(/^0/, '')}</span></div>`;
    const nextRow = (x) => `<div class="wg-next" ${open('/calendar/day', { id: x.id })}><span class="wg-t">${fmt(x.h)}</span><span class="wg-nt">${esc(x.title)}</span></div>`;
    const taskRow = (t) => `<div class="${cx('wg-task', t.done && 'done')}">${U.check(t.done, { action: 'task.toggle', data: { id: t.id }, size: 18, flash: M.flashed('t:' + t.id) })}<span class="wg-tt" ${open('/today')}>${esc(t.title)}</span></div>`;
    if (f === 's') return `<div class="wg-col" ${open('/today')}>${day}${nx[0] ? `<span class="wg-lbl">Next</span><span class="wg-big1">${esc(nx[0].title)}</span><span class="wg-sub">${fmt(nx[0].h)}</span>` : `<span class="wg-big1">Nothing else timed</span>`}<span class="wg-foot">${left ? `${left} to do` : 'List cleared'}</span></div>`;
    if (f === 'm') return `<div class="wg-split"><div class="wg-col wg-left" ${open('/today')}>${day}<span class="wg-line">${esc(M.sel.miraLine ? M.sel.miraLine() : '')}</span></div><div class="wg-col wg-right">${nx[0] ? nextRow(nx[0]) : ''}${ts.filter((t) => !t.done).slice(0, 3).map(taskRow).join('') || '<span class="wg-sub">List cleared</span>'}</div></div>`;
    const habits = `<div class="wg-hrow">${H.list.slice(0, f === 'xl' ? 6 : 5).map((h) => { const p = U.habitProgress(h); return `<button class="${cx('wg-h', p.done && 'done')}" data-action="habit.log" data-id="${h.id}" aria-label="Log ${esc(h.title)}">${ring(p.done ? 1 : p.pct, f === 'xl' ? 34 : 30, 4, p.done ? 'var(--ink)' : 'var(--sub)', p.done ? '<path d="M12 18.5l4 4 8-8.5" fill="none" stroke="var(--ink)" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>' : '')}<span>${esc(h.title)}</span></button>`; }).join('')}</div>`;
    const head = `<div class="wg-head" ${open('/today')}>${day}<span class="wg-line">${esc(M.sel.miraLine ? M.sel.miraLine() : '')}</span></div>`;
    if (f === 'l') return `${head}<div class="wg-sec">${lab('today', 'Next')}${nx.slice(0, 2).map(nextRow).join('') || '<span class="wg-sub">Nothing else timed today</span>'}</div><div class="wg-sec wg-grow">${lab('today', `To do · ${left} left`)}${ts.slice(0, 4).map(taskRow).join('')}</div>${habits}`;
    // xl (iPad): schedule on the left, list and habits on the right
    const sched = upNext(5);
    return `<div class="wg-xl"><div class="wg-col">${head}<div class="wg-tl">${sched.map((x) => `<div class="wg-tl-r" ${open('/calendar/day')}><span class="wg-t">${fmt(x.h)}</span><span class="wg-tl-b"><span class="wg-nt">${esc(x.title)}</span>${x.sub ? `<span class="wg-sub">${esc(x.sub)}</span>` : ''}</span></div>`).join('') || '<span class="wg-sub">Nothing else timed today</span>'}</div></div><div class="wg-col"><div class="wg-sec wg-grow">${lab('today', `To do · ${left} left`)}${ts.slice(0, 6).map(taskRow).join('')}</div>${habits}</div></div>`;
  };
  B.next = (f) => {
    const nx = upNext(f === 's' ? 2 : 3);
    if (!nx.length) return `<div class="wg-col" ${open('/calendar/day')}>${lab('next')}<span class="wg-big1">Nothing else timed today</span></div>`;
    if (f === 's') return `<div class="wg-col" ${open('/calendar/day')}>${lab('next')}<span class="num wg-bign">${fmt(nx[0].h)}</span><span class="wg-big1">${esc(nx[0].title)}</span>${nx[1] ? `<span class="wg-foot">then ${esc(nx[1].title)} · ${fmt(nx[1].h)}</span>` : ''}</div>`;
    return `<div class="wg-col" ${open('/calendar/day')}>${lab('next')}<div class="wg-tl">${nx.map((x, i) => `<div class="${cx('wg-tl-r', i === 0 && 'first')}"><span class="wg-t">${fmt(x.h)}</span><span class="wg-tl-b"><span class="wg-nt">${esc(x.title)}</span>${x.sub ? `<span class="wg-sub">${esc(x.sub)}</span>` : ''}</span></div>`).join('')}</div></div>`;
  };
  B.tasks = (f, c) => {
    const list = c.list === 'anytime' ? S().anytime : S().tasks, act = c.list === 'anytime' ? 'anytime.toggle1' : 'task.toggle';
    const name = c.list === 'anytime' ? 'Anytime' : 'Today';
    const n = f === 'l' ? 8 : 4, left = list.filter((t) => !t.done).length;
    const rows = list.filter((t) => f === 'l' || !t.done).slice(0, n);
    const row = (t, ac) => `<div class="${cx('wg-task', t.done && 'done')}">${U.check(t.done, { action: ac, data: { id: t.id }, size: 18, flash: M.flashed('t:' + t.id) || M.flashed('a:' + t.id) })}<span class="wg-tt" ${open(ac === 'anytime.toggle1' ? '/vision/anytime' : '/today')}>${esc(t.title)}</span></div>`;
    const room = f === 'l' && c.list !== 'anytime' ? Math.max(0, 7 - rows.length) : 0;
    const more = room >= 2 ? `<div class="wg-sec">${lab('tasks', 'Anytime')}<div class="wg-list">${S().anytime.filter((t) => !t.done).slice(0, room - 1).map((t) => row(t, 'anytime.toggle1')).join('')}</div></div>` : '';
    return `<div class="wg-col">${lab('tasks', `${name} · ${left} left`)}<div class="wg-list">${rows.map((t) => row(t, act)).join('') || '<span class="wg-sub">All done</span>'}</div>${more}</div>`;
  };
  B.habits = (f) => {
    const H = M.sel.habitsToday(), list = H.list.slice(0, f === 's' ? 4 : 5);
    if (f === 's') return `<div class="wg-col">${lab('habits', `${H.done} of ${H.total}`)}<div class="wg-hgrid">${list.map((h) => { const p = U.habitProgress(h); return `<button class="${cx('wg-h', p.done && 'done')}" data-action="habit.log" data-id="${h.id}" aria-label="Log ${esc(h.title)}">${ring(p.done ? 1 : p.pct, 38, 4.5, p.done ? 'var(--ink)' : 'var(--sub)', `<text x="18" y="21.5" text-anchor="middle" font-size="9" font-family="Inter" font-weight="600" fill="var(--ink)">${esc(h.title.slice(0, 1).toUpperCase())}</text>`)}</button>`; }).join('')}</div></div>`;
    return `<div class="wg-col">${lab('habits', `Habits · ${H.done} of ${H.total} today`)}<div class="wg-hrow">${list.map((h) => { const p = U.habitProgress(h); return `<button class="${cx('wg-h', p.done && 'done')}" data-action="habit.log" data-id="${h.id}" aria-label="Log ${esc(h.title)}">${ring(p.done ? 1 : p.pct, 40, 4.5, p.done ? 'var(--ink)' : 'var(--sub)', p.done ? '<path d="M12 18.5l4 4 8-8.5" fill="none" stroke="var(--ink)" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>' : '')}<span>${esc(h.title)}</span></button>`; }).join('')}</div></div>`;
  };
  B.mood = (f) => {
    const m = M.MOODS.find((x) => x.id === S().trackers.mood) || M.MOODS[0], fl = M.flashed('mood');
    if (f === 's') return `<div class="wg-col wg-center" ${open('/today', { sheet: 'mood' })}>${lab('mood')}<span class="${cx('wg-face', fl && 'pop')}">${U.moodFace(m.id, 62)}</span><span class="ttl wg-mood">${esc(m.label)}</span></div>`;
    const ids = ['joyful', 'content', 'calm', 'tired', 'sad']; if (!ids.includes(m.id)) ids[2] = m.id;
    const faces = ids.map((id) => M.MOODS.find((x) => x.id === id)).filter(Boolean);
    return `<div class="wg-split"><div class="wg-col wg-center" ${open('/today', { sheet: 'mood' })}>${lab('mood')}<span class="${cx('wg-face', fl && 'pop')}">${U.moodFace(m.id, 64)}</span><span class="ttl wg-mood">${esc(m.label)}</span></div><div class="wg-col"><span class="wg-lbl">How are you now?</span><div class="wg-faces">${faces.map((x) => `<button class="${cx('wg-fb', x.id === m.id && 'on')}" data-action="wg.mood" data-id="${x.id}" aria-label="${esc(x.label)}">${U.moodFace(x.id, 28)}</button>`).join('')}</div></div></div>`;
  };
  B.reading = (f) => {
    const r = S().trackers.reading, it = item(r.item), p = pct(r.page, r.pages);
    const cover = `<span class="wg-cover" ${open('/library/collection', { id: 'books' })}>${U.cover(it, f === 's' ? 54 : 78, f === 's' ? 80 : 116, { title: false })}</span>`;
    const bar = `<span class="wg-bar"><span style="width:${(p * 100).toFixed(1)}%;background:${K.reading.hue}"></span></span>`;
    if (f === 's') return `<div class="wg-col">${lab('reading')}<div class="wg-row">${cover}<span class="wg-col wg-tight"><span class="num wg-bign">${Math.round(p * 100)}<small>%</small></span><span class="wg-sub">p. ${r.page}</span></span></div>${bar}<button class="wg-btn" style="--h:${K.reading.hue}" data-action="tracker.pages">+10 pages</button></div>`;
    return `<div class="wg-row wg-fill">${cover}<div class="wg-col wg-grow">${lab('reading')}<span class="ttl wg-title">${esc(it.title)}</span><span class="wg-sub">${esc(it.by)} · p. ${r.page} of ${r.pages}</span>${bar}<div class="wg-row wg-end"><span class="wg-sub">${r.page - r.startPage ? `${r.page - r.startPage} pages today` : `${r.yesterday} pages yesterday`}</span><button class="wg-btn" style="--h:${K.reading.hue}" data-action="tracker.pages">+10 pages</button></div></div></div>`;
  };
  B.watching = (f) => {
    const x = S().trackers.watching, it = item(x.item), fin = x.ep >= x.eps;
    const pips = `<span class="wg-pips">${Array.from({ length: x.eps }, (_, i) => `<i style="background:${i < x.ep ? K.watching.hue : 'color-mix(in srgb, ' + K.watching.hue + ' 22%, transparent)'}"></i>`).join('')}</span>`;
    const cover = `<span class="wg-cover" ${open('/library/collection', { id: 'shows' })}>${U.cover(it, f === 's' ? 54 : 78, f === 's' ? 80 : 116, { title: false })}</span>`;
    const btn = `<button class="wg-btn" style="--h:${K.watching.hue}" data-action="tracker.ep" ${fin ? 'disabled' : ''}>${fin ? 'Season done' : 'Watched it'}</button>`;
    if (f === 's') return `<div class="wg-col">${lab('watching')}<div class="wg-row">${cover}<span class="wg-col wg-tight"><span class="wg-lbl">${fin ? 'Finished' : 'Up next'}</span><span class="num wg-bign">${fin ? x.eps : x.ep + 1}<small>/${x.eps}</small></span></span></div>${pips}${btn}</div>`;
    return `<div class="wg-row wg-fill">${cover}<div class="wg-col wg-grow">${lab('watching')}<span class="ttl wg-title">${esc(it.title)}</span><span class="wg-sub">${fin ? 'Season finished' : `Up next · ep. ${x.ep + 1}, ${esc(x.next)} · ${x.len} min`}</span>${pips}<div class="wg-row wg-end">${btn}</div></div></div>`;
  };
  B.listening = (f) => {
    const L = listening(), p = pct(L.pos, L.len);
    const ctr = `<div class="wg-ctl"><button class="wg-ib" data-action="wg.listen" data-id="prev" aria-label="Previous">${ico('prev')}</button><button class="wg-ib wg-play" style="--h:${K.listening.hue}" data-action="wg.listen" data-id="play" aria-label="${L.playing ? 'Pause' : 'Play'}">${ico(L.playing ? 'pause' : 'play')}</button><button class="wg-ib" data-action="wg.listen" data-id="next" aria-label="Next">${ico('next')}</button></div>`;
    const bar = `<span class="wg-bar"><span style="width:${(p * 100).toFixed(1)}%;background:${K.listening.hue}"></span></span>`;
    if (f === 's') return `<div class="wg-col">${lab('listening')}<div class="wg-row">${art(L, 52)}<span class="wg-col wg-tight"><span class="wg-nt wg-ell">${esc(L.track)}</span><span class="wg-sub wg-ell">${esc(L.by)}</span></span></div>${ctr}</div>`;
    return `<div class="wg-row wg-fill">${art(L, 116)}<div class="wg-col wg-grow">${lab('listening')}<span class="ttl wg-title">${esc(L.track)}</span><span class="wg-sub">${esc(L.by)} · ${esc(L.title)}</span>${bar}<div class="wg-row wg-end"><span class="wg-sub">${L.n} of ${L.of}</span>${ctr}</div></div></div>`;
  };
  B.water = () => {
    const t = S().trackers, v = t.water, g = t.waterGoal, p = pct(v, g);
    return `<div class="wg-col">${lab('water')}<div class="wg-glass"><span class="wg-wfill" style="height:${(p * 100).toFixed(0)}%"></span></div><div class="wg-row wg-end"><span class="num wg-bign">${v}<small> of ${g}</small></span><button class="wg-plus" style="--h:${K.water.hue}" data-action="tracker.water" aria-label="Log a glass">${U.icon('plus', 16)}</button></div></div>`;
  };
  B.steps = (f) => {
    const t = S().trackers, v = t.steps, g = t.stepsGoal, p = pct(v, g);
    const big = `<span class="num wg-bign">${v.toLocaleString('en-US')}</span><span class="wg-sub">of ${(g / 1000).toFixed(0)}k${p >= 1 ? ' · goal met' : ''}</span>`;
    if (f === 's') return `<div class="wg-col" ${open('/today')}>${lab('steps')}<div class="wg-center wg-grow">${ring(p, 60, 5, K.steps.hue)}</div>${big}</div>`;
    const walk = S().schedule.find((x) => x.session);
    return `<div class="wg-row wg-fill" ${open('/today')}><div class="wg-center">${ring(p, 110, 4.5, K.steps.hue, `<text x="18" y="20.5" text-anchor="middle" font-size="7" font-family="Fraunces" fill="var(--ink)">${Math.round(p * 100)}%</text>`)}</div><div class="wg-col wg-grow">${lab('steps')}${big}${walk ? `<span class="wg-foot">${walk.done ? 'Walk done' : `Walk at ${fmt(walk.h)}`}</span>` : ''}</div></div>`;
  };
  B.sleep = () => { const sl = S().trackers.sleep; return `<div class="wg-col" ${open('/today')}>${lab('sleep')}<div class="wg-center wg-grow">${ring(sl.score / 100, 60, 5, K.sleep.hue, `<text x="18" y="21" text-anchor="middle" font-size="9" font-family="Fraunces" fill="var(--ink)">${sl.score}</text>`)}</div><span class="num wg-bign">${esc(sl.h)}</span><span class="wg-sub">goal ${esc(sl.goal)}</span></div>`; };
  B.mindful = () => { const t = S().trackers, v = t.mindful, g = t.mindfulGoal; return `<div class="wg-col">${lab('mindful')}<div class="wg-center wg-grow"><span class="${cx('wg-mind', v >= g && 'full')}"></span></div><div class="wg-row wg-end"><span class="num wg-bign">${v}<small> of ${g}m</small></span><button class="wg-plus" style="--h:${K.mindful.hue}" data-action="tracker.mindful" aria-label="Add 2 minutes">${U.icon('plus', 16)}</button></div></div>`; };
  B.countdown = () => { const c = S().trackers.countdown; return `<div class="wg-col" ${open('/calendar/month')}>${lab('countdown')}<span class="num wg-count">${c.n}</span><span class="wg-sub">days until ${esc(c.of)}</span></div>`; };
  B.project = (f, c) => {
    const ps = M.sel.projects({ focus: true }), p = (c.id && M.sel.project(c.id)) || ps[0]; if (!p) return `<div class="wg-col">${lab('project')}<span class="wg-sub">Pick a project</span></div>`;
    const prog = p.total ? p.done / p.total : 0, t = p.next && p.next.task;
    const step = t ? `<div class="wg-task">${U.check(false, { action: 'vp.task', data: { p: p.id, t: t.id }, size: 18 })}<span class="wg-tt">${esc(p.nextTitle)}</span></div>` : p.nextTitle ? `<span class="wg-nt">${esc(p.nextTitle)}</span>` : '';
    if (f === 's') return `<div class="wg-col" ${open('/vision/project', { id: p.id })}>${lab('project', 'Next step')}<span class="ttl wg-title">${esc(p.title)}</span>${p.deadline ? `<span class="wg-sub">${p.deadline.kind === 'hard' ? 'due' : 'aiming for'} ${esc(p.deadline.label)}</span>` : ''}<span class="wg-grow"></span>${step}<span class="wg-bar"><span style="width:${(prog * 100).toFixed(0)}%;background:var(--ink)"></span></span></div>`;
    const ms = (p.milestones || []).filter((m) => !m.done).slice(0, 2);
    return `<div class="wg-col" ${open('/vision/project', { id: p.id })}><div class="wg-row wg-end">${lab('project', 'Focus project')}<span class="wg-sub">${p.deadline ? `${p.deadline.kind === 'hard' ? 'due' : 'aiming for'} ${esc(p.deadline.label)}` : ''}</span></div><span class="ttl wg-title">${esc(p.title)}</span>${step}${ms.map((m) => `<span class="wg-sub wg-ms">${esc(m.t)}${m.date ? ` · ${esc(m.date)}` : ''}</span>`).join('')}<span class="wg-grow"></span><span class="wg-bar"><span style="width:${(prog * 100).toFixed(0)}%;background:var(--ink)"></span></span></div>`;
  };
  B.capture = (f) => {
    const n = M.sel.inboxWaiting().length;
    const b = (k, l, ic) => `<button class="wg-cap" ${open('/today', { sheet: k === 'write' ? 'add' : k === 'speak' ? 'capture-voice' : 'capture-photo' })}>${ic}<span>${l}</span></button>`;
    const pen = U.icon('pencil', 18), mic = U.icon('mic', 18), cam = U.icon('camera', 18);
    if (f === 's') return `<div class="wg-col"><button class="wg-capbig" ${open('/today', { sheet: 'add' })}>${U.orb(30, 'breathe')}<span class="ttl">Write it down</span></button><div class="wg-row">${b('speak', 'Speak', mic)}${b('photo', 'Snap', cam)}</div></div>`;
    return `<div class="wg-col"><div class="wg-row wg-end">${lab('capture', 'Mira')}${n ? `<span class="wg-sub" ${open('/inbox')}>${n} in Inbox</span>` : ''}</div><button class="wg-capbig" ${open('/today', { sheet: 'add' })}>${U.orb(30, 'breathe')}<span class="ttl">What's on your mind?</span></button><div class="wg-row">${b('write', 'Write', pen)}${b('speak', 'Speak', mic)}${b('photo', 'Snap', cam)}</div></div>`;
  };
  function ico(n) {
    const p = { play: 'M8 5.5v13l11-6.5z', pause: 'M7 5h3.5v14H7zM13.5 5H17v14h-3.5z', next: 'M6 5.5v13l9-6.5zM16 5h2.5v14H16z', prev: 'M18 5.5v13l-9-6.5zM5.5 5H8v14H5.5z' }[n];
    return `<svg width="16" height="16" viewBox="0 0 24 24" aria-hidden="true"><path d="${p}" fill="currentColor"/></svg>`;
  }

  /* ---------------------------------------------------------------- Lock Screen accessories (monochrome, tinted by the system) */
  const L = {};
  const gauge = (p, inner) => { const r = 23, C = 2 * Math.PI * r; return `<svg width="58" height="58" viewBox="0 0 58 58" aria-hidden="true"><circle cx="29" cy="29" r="28" class="lk-bg"/><circle cx="29" cy="29" r="${r}" fill="none" class="lk-track" stroke-width="5"/><circle cx="29" cy="29" r="${r}" fill="none" class="lk-fill" stroke-width="5" stroke-linecap="round" stroke-dasharray="${(p * C * 0.75).toFixed(2)} ${C.toFixed(2)}" transform="rotate(135 29 29)"/>${inner}</svg>`; };
  L.circ = {
    steps: () => { const t = S().trackers; return gauge(pct(t.steps, t.stepsGoal), `<text x="29" y="33" text-anchor="middle" class="lk-n">${(t.steps / 1000).toFixed(1)}k</text><text x="29" y="50" text-anchor="middle" class="lk-s">steps</text>`); },
    water: () => { const t = S().trackers; return gauge(pct(t.water, t.waterGoal), `<text x="29" y="33" text-anchor="middle" class="lk-n">${t.water}</text><text x="29" y="50" text-anchor="middle" class="lk-s">glasses</text>`); },
    habits: () => { const H = M.sel.habitsToday(); return gauge(pct(H.done, H.total), `<text x="29" y="33" text-anchor="middle" class="lk-n">${H.done}/${H.total}</text><text x="29" y="50" text-anchor="middle" class="lk-s">habits</text>`); },
    reading: () => { const r = S().trackers.reading; return gauge(pct(r.page, r.pages), `<text x="29" y="33" text-anchor="middle" class="lk-n">${Math.round(r.page / r.pages * 100)}%</text><text x="29" y="50" text-anchor="middle" class="lk-s">book</text>`); },
    mindful: () => { const t = S().trackers; return gauge(pct(t.mindful, t.mindfulGoal), `<text x="29" y="33" text-anchor="middle" class="lk-n">${t.mindful}m</text><text x="29" y="50" text-anchor="middle" class="lk-s">mindful</text>`); },
    countdown: () => { const c = S().trackers.countdown; return `<svg width="58" height="58" viewBox="0 0 58 58" aria-hidden="true"><circle cx="29" cy="29" r="28" class="lk-bg"/><text x="29" y="31" text-anchor="middle" class="lk-n lk-n2">${c.n}</text><text x="29" y="45" text-anchor="middle" class="lk-s">days</text></svg>`; },
    mood: () => { const m = M.MOODS.find((x) => x.id === S().trackers.mood) || M.MOODS[0]; return `<span class="lk-mood">${moodGlyph(m)}<span class="lk-s2">${esc(m.label)}</span></span>`; }
  };
  // a line-drawn face for the Lock Screen (accessories are drawn in one tint, so no gradient orb here)
  function moodGlyph(m) {
    const lo = /low|sad|tired|anx|stress|drain|over/i.test(m.id), hi = /joy|happy|hope|excit|grate|proud|content|calm|peace|good/i.test(m.id);
    const mouth = hi ? 'M20 34q9 8 18 0' : lo ? 'M20 38q9 -6 18 0' : 'M21 36h16';
    return `<svg width="58" height="58" viewBox="0 0 58 58" aria-hidden="true"><circle cx="29" cy="29" r="28" class="lk-bg"/><circle cx="22" cy="25" r="2.6" class="lk-ink"/><circle cx="36" cy="25" r="2.6" class="lk-ink"/><path d="${mouth}" fill="none" class="lk-line"/></svg>`;
  }
  L.rect = {
    next: () => { const n = upNext(2); return n.length ? `<span class="lk-r-k">${esc(fmt(n[0].h))}</span><span class="lk-r-t">${esc(n[0].title)}</span>${n[1] ? `<span class="lk-r-s">then ${esc(n[1].title)} · ${esc(fmt(n[1].h))}</span>` : ''}` : '<span class="lk-r-t">Nothing else timed</span>'; },
    tasks: () => { const ts = S().tasks.filter((t) => !t.done); return `<span class="lk-r-k">To do · ${ts.length} left</span>${ts.slice(0, 2).map((t) => `<span class="lk-r-s">○ ${esc(t.title)}</span>`).join('')}`; },
    reading: () => { const r = S().trackers.reading, it = item(r.item); return `<span class="lk-r-k">Reading · p. ${r.page}</span><span class="lk-r-t">${esc(it.title)}</span><span class="lk-bar"><span style="width:${(r.page / r.pages * 100).toFixed(0)}%"></span></span>`; },
    watching: () => { const x = S().trackers.watching, it = item(x.item); return `<span class="lk-r-k">Watching · ep. ${Math.min(x.eps, x.ep + 1)} of ${x.eps}</span><span class="lk-r-t">${esc(it.title)}</span><span class="lk-r-s">${x.ep >= x.eps ? 'Season finished' : esc(x.next)}</span>`; },
    listening: () => { const Ls = listening(); return `<span class="lk-r-k">${Ls.playing ? 'Listening' : 'Paused'}</span><span class="lk-r-t">${esc(Ls.track)}</span><span class="lk-r-s">${esc(Ls.by)}</span>`; },
    habits: () => { const H = M.sel.habitsToday(); return `<span class="lk-r-k">Habits · ${H.done} of ${H.total}</span><span class="lk-dots">${H.list.slice(0, 6).map((h) => `<i class="${U.habitProgress(h).done ? 'on' : ''}"></i>`).join('')}</span>`; }
  };
  const inlineText = () => { const n = upNext(1)[0]; return n ? `${fmt(n.h)} · ${n.title}` : 'Nothing else timed today'; };

  /* ---------------------------------------------------------------- surfaces */
  const fam = (x) => (V.device === 'phone' && x.f === 'xl' ? 'l' : x.f);
  function widget(x, o) {
    const f = fam(x);
    let body; try { body = B[x.k](f, x.cfg || {}); } catch (e) { console.error(e); body = `<span class="wg-sub">${esc(e.message)}</span>`; }
    const edit = V.homeEdit && !(o && o.preview);
    return `<div class="${cx('wg', 'wg-' + f, 'wg-k-' + x.k, edit && 'wiggle')}" data-wid="${x.id || ''}">${body}${edit ? `<button class="wg-del" data-action="wg.remove" data-id="${x.id}" aria-label="Remove ${esc(K[x.k].name)}">−</button><button class="wg-editbtn" data-sheet="widget-edit" data-id="${x.id}" aria-label="Edit widget"></button>` : ''}</div>`;
  }
  function dock() {
    return `<div class="hs-dock"><button class="hs-app hs-mira" ${open('/today')} aria-label="Mira">${U.orb(30)}</button><span class="hs-app hs-blank b1"></span><span class="hs-app hs-blank b2"></span><span class="hs-app hs-blank b3"></span></div>`;
  }
  function home(ctx, sb) {
    const P = pages(); V.homePg = Math.min(V.homePg, P.length - 1);
    const pg = P[V.homePg] || [];
    const dots = `<div class="hs-dots">${P.map((_, i) => `<button class="${i === V.homePg ? 'on' : ''}" data-action="wg.page" data-id="${i}" aria-label="Page ${i + 1}"></button>`).join('')}${V.homeEdit ? '' : ''}</div>`;
    const top = V.homeEdit ? `<div class="hs-edit"><button class="hs-eb" data-sheet="widget-gallery">${U.icon('plus', 15)} Add widget</button><button class="hs-eb hs-done" data-action="wg.editmode">Done</button></div>` : '';
    const pager = `<button class="hs-arrow l" data-action="wg.page" data-id="${V.homePg - 1}" ${V.homePg ? '' : 'disabled'} aria-label="Previous page">${U.icon('chevL', 16)}</button><button class="hs-arrow r" data-action="wg.page" data-id="${V.homePg + 1}" ${V.homePg < P.length - 1 ? '' : 'disabled'} aria-label="Next page">${U.icon('chevR', 16)}</button>`;
    return `<div class="hs hs-${V.device}">${sb}${top}<div class="hs-grid" data-pg="${V.homePg}">${pg.map((x) => widget(x)).join('')}${V.homeEdit && used(pg) < cap() ? `<button class="hs-slot" data-sheet="widget-gallery">${U.icon('plus', 20)}<span>Add widget</span></button>` : ''}</div>${pager}<span class="hs-sp"></span>${V.homeEdit ? '' : '<button class="hs-hint" data-action="wg.editmode">Edit Home Screen</button>'}${dots}${dock()}<span class="homebar"></span></div>`;
  }
  function lock(ctx, sb) {
    const s = S(), t = M.fmtH(ctx.now % 24).replace(/\s?[AP]M/i, '');
    const slot = (x, i) => `<button class="${cx('lk-w', 'lk-' + x.f)}" data-sheet="lock-edit" data-p-slot="${i}" aria-label="${esc(K[x.k].name)}">${L[x.f][x.k]()}</button>`;
    const nudge = (() => { const nx = upNext(1)[0]; if (!nx) return ''; return `<div class="lk-note"><span class="lk-note-h">${U.orb(16)}<b>Mira</b><span>now</span></span><span class="lk-note-t">${esc(nx.title)} at ${esc(fmt(nx.h))}</span><span class="lk-note-b">${esc(M.sel.miraLine ? M.sel.miraLine() : '')}</span><span class="lk-note-a"><button data-action="wg.nudge" data-id="done">Done</button><button data-action="wg.nudge" data-id="later">Later</button><button data-action="wg.nudge" data-id="tomorrow">Tomorrow</button></span></div>`; })();
    const under = (V.lock.under || []).map((x, i) => `<button class="lk-w lk-rect lk-under" data-sheet="lock-edit" data-p-under="${i}">${L.rect[x.k]()}</button>`).join('');
    return `<div class="lk lk-${V.device}">${sb}<div class="lk-top"><span class="lk-inline">${esc(s.date.weekday)} ${esc(s.date.iso.slice(8).replace(/^0/, ''))} · ${esc(inlineText())}</span><span class="lk-time">${esc(t)}</span><div class="lk-row">${V.lock.slots.map(slot).join('')}</div>${under ? `<div class="lk-row lk-row2">${under}</div>` : ''}</div><div class="lk-bottom">${nudge}<button class="lk-cust" data-sheet="lock-edit">Customize</button></div><span class="homebar"></span></div>`;
  }
  M.widgetSurface = (ctx, statusBar) => {
    const sb = statusBar(ctx, true);
    return V.surface === 'lock' ? lock(ctx, sb) : home(ctx, sb);
  };

  /* ---------------------------------------------------------------- actions */
  M.action('wg.open', (d) => {
    if (V.homeEdit) return;
    V.surface = 'app'; const params = d.to === '/vision/project' || d.to === '/library/collection' ? { id: d.id } : {};
    M.route(d.to, params);
    if (d.sheetName) setTimeout(() => M.sheet.open(d.sheetName, d.kind ? { kind: d.kind } : {}), 30);
  });
  M.action('wg.page', (d) => { const n = +d.id; if (n < 0 || n >= pages().length) return; V.homePg = n; M.render(false); });
  M.action('wg.editmode', () => { V.homeEdit = !V.homeEdit; M.render(false); });
  M.action('wg.remove', (d) => {
    if (M.view.sheet) M.sheet.close();
    const P = pages(); let at = null;
    P.forEach((pg, pi) => { const i = pg.findIndex((x) => x.id === d.id); if (i >= 0) at = [pi, i, pg[i]]; });
    if (!at) return; P[at[0]].splice(at[1], 1); M.render(false);
    M.toast(`${K[at[2].k].name} removed`, () => { P[at[0]].splice(at[1], 0, at[2]); M.render(false); });
  });
  M.action('wg.mood', (d) => { M.flash('mood'); M.store.set((s) => { s.trackers.mood = d.id; }); });
  M.action('wg.listen', (d) => {
    M.store.set((s) => {
      const Ls = s.trackers.listening = s.trackers.listening || listening();
      if (d.id === 'play') Ls.playing = !Ls.playing;
      else { const T = ['Late Light', 'Paper Boats', 'Glasshouse', 'Low Tide Radio', 'Orchard Road', 'Small Hours', 'Fern', 'Kitchen Dancing', 'Home by Nine']; Ls.n = Math.max(1, Math.min(Ls.of, Ls.n + (d.id === 'next' ? 1 : -1))); Ls.track = T[(Ls.n - 1) % T.length]; Ls.pos = 0; Ls.playing = true; }
    });
  });
  M.action('wg.nudge', (d) => {
    const nx = upNext(1)[0]; if (!nx) return;
    if (d.id === 'done') { M.store.set(() => { nx.done = true; }); M.toast(`${nx.title} · done`, () => M.store.set(() => { nx.done = false; })); }
    else if (d.id === 'later') M.toast(`Mira will remind you at ${fmt(Math.min(23.5, M.ctx().now % 24 + 1))}`);
    else { const i = S().schedule.indexOf(nx); M.store.set((s) => { s.schedule.splice(i, 1); M.placeOnDay && M.placeOnDay({ id: nx.id, title: nx.title, h: nx.h, d: nx.d }, '2026-12-18'); }); M.toast(`${nx.title} moved to tomorrow`, () => M.store.set((s) => { s.schedule.splice(i, 0, nx); const c = s.calTasks || []; const j = c.findIndex((x) => x.id === nx.id); if (j >= 0) c.splice(j, 1); })); }
  });
  M.action('wg.add', (d) => {
    const P = pages(); let pi = V.homePg;
    const x = w(d.k, d.f, d.k === 'project' ? { id: (M.sel.projects({ focus: true })[0] || {}).id } : d.k === 'tasks' ? { list: 'today' } : {});
    if (used(P[pi]) + CELLS[x.f] > cap()) { pi = P.findIndex((pg) => used(pg) + CELLS[x.f] <= cap()); if (pi < 0) { P.push([]); pi = P.length - 1; } }
    P[pi].push(x); V.homePg = pi; M.sheet.close(); M.render(false);
    M.toast(`${K[d.k].name} added`, () => { const i = P[pi].indexOf(x); if (i >= 0) P[pi].splice(i, 1); M.render(false); });
  });
  M.action('wg.gk', (d) => { V.wgK = d.id; V.wgF = K[d.id].f.includes(V.wgF) ? V.wgF : K[d.id].f[0]; M.renderSheet(); });
  M.action('wg.gf', (d) => { V.wgF = d.id; M.renderSheet(); });
  M.action('wg.cfg', (d) => { const x = find(d.wid); if (!x) return; if (d.key === 'k') { x.k = d.v; if (!K[x.k].f.includes(x.f)) x.f = K[x.k].f[0]; } else if (d.key === 'f') x.f = d.v; else x.cfg[d.key] = d.v; M.render(false); M.renderSheet(); });
  M.action('lk.set', (d) => {
    const lk = V.lock;
    if (d.zone === 'inline') lk.inline = d.k;
    else if (d.zone === 'under') { const i = lk.under.findIndex((x) => x.k === d.k); if (i >= 0) lk.under.splice(i, 1); else if (lk.under.length < 2) lk.under.push({ k: d.k, f: 'rect' }); else M.toast('Two wide widgets fit. Remove one first.'); }
    else { const i = lk.slots.findIndex((x) => x.k === d.k); if (i >= 0) lk.slots.splice(i, 1); else if (lk.slots.length < 4) lk.slots.push({ k: d.k, f: 'circ' }); else M.toast('Four round widgets fit. Remove one first.'); }
    M.render(false); M.renderSheet();
  });
  const find = (id) => { for (const pg of pages()) { const x = pg.find((y) => y.id === id); if (x) return x; } return null; };

  // long-press a widget (or right-click on Mac) to edit it, like iOS
  let lp = null;
  document.addEventListener('pointerdown', (e) => {
    const el = e.target.closest && e.target.closest('.hs .wg'); if (!el || V.homeEdit || e.target.closest('button')) return;
    lp = setTimeout(() => { lp = null; M.sheet.open('widget-edit', { id: el.dataset.wid }); }, 520);
  });
  ['pointerup', 'pointerleave', 'pointercancel', 'pointermove'].forEach((ev) => document.addEventListener(ev, (e) => { if (lp && (ev !== 'pointermove' || Math.abs(e.movementX) + Math.abs(e.movementY) > 6)) { clearTimeout(lp); lp = null; } }, true));
  document.addEventListener('contextmenu', (e) => { const el = e.target.closest && e.target.closest('.hs .wg'); if (!el) return; e.preventDefault(); M.sheet.open('widget-edit', { id: el.dataset.wid }); });

  /* ---------------------------------------------------------------- sheets */
  M.registerSheet('widget-gallery', {
    size: 'lg',
    init() { V.wgK = V.wgK || 'today'; V.wgF = K[V.wgK].f.includes(V.wgF) ? V.wgF : K[V.wgK].f[0]; },
    render(d, ctx) {
      const k = V.wgK, fams = K[k].f.filter((f) => !(ctx.isPhone && f === 'xl'));
      const f = fams.includes(V.wgF) ? V.wgF : fams[0];
      const prev = widget({ k, f, cfg: k === 'tasks' ? { list: 'today' } : {} }, { preview: true });
      return `<h2 class="ttl sheet-title">Add a widget</h2>
<div class="wgg"><div class="wgg-list">${ORDER.map((id) => `<button class="${cx('wgg-k', id === k && 'on')}" data-action="wg.gk" data-id="${id}"><span class="wgg-dot" style="background:${K[id].hue}"></span><span><b>${K[id].name}</b><span class="meta">${K[id].d}</span></span></button>`).join('')}</div>
<div class="wgg-pv"><div class="wgg-stage hs-${ctx.device === 'phone' ? 'phone' : 'padP'}"><div class="wgg-fit wgg-${f}">${prev}</div></div>${U.seg(fams.map((x) => ({ id: x, label: FAM[x] })), f, { action: 'wg.gf' })}<div class="sheet-acts">${U.btn('Add widget', { action: 'wg.add', data: { k, f }, kind: 'dark' })}</div></div></div>`;
    }
  });
  M.registerSheet('widget-edit', {
    size: 'md',
    render(d, ctx) {
      const x = find(d.id); if (!x) return `<h2 class="ttl sheet-title">Widget</h2><p class="meta">This widget was removed.</p>`;
      const opt = (key, v, l, on) => `<button class="${cx('chip', on && 'chip--on')}" data-action="wg.cfg" data-wid="${x.id}" data-key="${key}" data-v="${v}">${esc(l)}</button>`;
      const trackerKinds = ['mood', 'reading', 'watching', 'listening', 'water', 'steps', 'sleep', 'mindful', 'countdown'];
      const rows = [];
      if (trackerKinds.includes(x.k)) rows.push(`<div class="vf-f"><span class="k">Shows</span><div class="chips">${trackerKinds.map((k) => opt('k', k, K[k].name, k === x.k)).join('')}</div></div>`);
      if (x.k === 'tasks') rows.push(`<div class="vf-f"><span class="k">List</span><div class="chips">${opt('list', 'today', 'Today', x.cfg.list !== 'anytime')}${opt('list', 'anytime', 'Anytime', x.cfg.list === 'anytime')}</div></div>`);
      if (x.k === 'project') rows.push(`<div class="vf-f"><span class="k">Project</span><div class="chips">${M.sel.projects({}).filter((p) => p.status !== 'done').map((p) => opt('id', p.id, p.title, (x.cfg.id || '') === p.id)).join('')}</div></div>`);
      const fams = K[x.k].f.filter((f) => !(ctx.isPhone && f === 'xl'));
      if (fams.length > 1) rows.push(`<div class="vf-f"><span class="k">Size</span><div class="chips">${fams.map((f) => opt('f', f, FAM[f], f === x.f)).join('')}</div></div>`);
      return `<h2 class="ttl sheet-title">${esc(K[x.k].name)}</h2><p class="sheet-sub">${esc(K[x.k].d)}</p><div class="wge-pv hs-${ctx.device === 'phone' ? 'phone' : 'padP'}"><div class="wgg-fit wgg-${fam(x)}">${widget(x, { preview: true })}</div></div><div class="vform">${rows.join('')}</div><div class="sheet-acts"><button class="btn-danger" data-action="wg.remove" data-id="${x.id}">Remove widget</button>${U.btn('Done', { kind: 'dark', data: {}, action: 'wg.close' })}</div>`;
    }
  });
  M.action('wg.close', () => M.sheet.close());
  M.registerSheet('lock-edit', {
    size: 'md',
    render(d, ctx) {
      const lk = V.lock;
      const chip = (zone, k, on) => `<button class="${cx('chip', on && 'chip--on')}" data-action="lk.set" data-zone="${zone}" data-k="${k}">${esc(K[k].name)}</button>`;
      return `<h2 class="ttl sheet-title">Lock Screen widgets</h2><p class="sheet-sub">Up to four round widgets under the time and two wide ones below them.</p>
<div class="vform"><div class="vf-f"><span class="k">Above the time</span><div class="chips"><button class="${cx('chip', lk.inline === 'next' && 'chip--on')}" data-action="lk.set" data-zone="inline" data-k="next">Up next</button></div></div>
<div class="vf-f"><span class="k">Round · ${lk.slots.length} of 4</span><div class="chips">${LOCK.circ.map((k) => chip('circ', k, lk.slots.some((x) => x.k === k))).join('')}</div></div>
<div class="vf-f"><span class="k">Wide · ${lk.under.length} of 2</span><div class="chips">${LOCK.rect.map((k) => chip('under', k, lk.under.some((x) => x.k === k))).join('')}</div></div></div>
<div class="sheet-acts">${U.btn('Done', { action: 'wg.close', kind: 'dark' })}</div>`;
    }
  });
})(window.Mira);
