/* Mira prototype · Today. Mira side (Studio + alive Stationery schedule) and Planner side (her page with Mira's marks). */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx;
  M.view.todayHalf = M.view.todayHalf || 'mira';
  M.view.todayTab = M.view.todayTab || 'day';
  M.view.marks = M.view.marks !== false;

  const greet = (ph) => { const h = M.now(); return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening'; };
  function header(ctx, o) {
    const s = ctx.state;
    const sw = ctx.isMac ? `<div class="th-switch">${half(ctx)}</div>` : '';
    return `<header class="today-h ${o && o.cls || ''}"><div class="th-l"><div class="kicker th-k"><span>${s.date.label.toUpperCase()} · ${ctx.timeLabel}</span><button class="th-tmr" data-route="/calendar/day" data-p-date="2026-12-18">Fri ›</button></div><h1 class="ttl th-hello">${greet(ctx.phase)}, ${s.user.name}</h1><p class="th-line">${U.orb(13)}<span>${esc(M.sel.miraLine())}</span></p></div>${o && o.sky === false ? '' : `<div class="th-r">${sw}${U.skyChip(ctx)}</div>`}</header>`;
  }
  function schedCard(ctx, o) {
    const c = M.sel.counts.today(), nE = c.events, nT = c.tasks;
    return `<section class="card sched-card">${U.head('Schedule', `${nE} events · ${nT} tasks`, U.btn('', { sheet: 'add', kind: 'link', icon: 'plus', title: 'Add to schedule', data: { kind: 'event' } }))}${U.schedule(ctx, o)}</section>`;
  }
  const half = (ctx) => U.seg([{ id: 'planner', label: 'Planner', icon: 'pencil' }, { id: 'mira', label: 'Mira', orb: true }], M.view.todayHalf, { action: 'today.half', cls: ctx.isPhone ? 'seg-sm' : '' });
  const trkCard = (ctx, cols, cls) => `<section class="card trk-card ${cls || ''}">${U.head('Trackers', '', U.btn('Edit', { sheet: 'tracker-library', kind: 'link' }))}${U.trackers(ctx, { cols })}</section>`;

  /* The schedule stretches to the height of the columns beside it (Mac, iPad landscape): the hour height grows, never below the minimum. */
  /* Mac / iPad landscape: balance the two sides.
     1) hours are capped (Mac 64, iPad 60) — never stretched into blank paper
     2) if the side column is still taller than the schedule at the cap, Trackers move to a full-width row under both columns
     3) then hours stretch within the cap to close the remaining gap; in the evening the morning folds into "Earlier…"
     Measured after render; converges in at most a few passes. */
  const fitKey = (ctx) => ctx.device + ':' + ctx.phase + ':' + Math.floor(ctx.now) + ':' + (M.view.theme || '') + ':' + (ctx.state.ritual.closed ? 1 : 0);
  const FIT0 = { hpx: 0, trkRow: false, fromLeft: false, foldBefore: null, fitted: false, n: 0 };
  const fitOf = (ctx) => Object.assign({}, FIT0, (M.view.schFit || {})[fitKey(ctx)]);
  const setFit = (ctx, f) => { M.view.schFit = Object.assign({}, M.view.schFit, { [fitKey(ctx)]: f }); M.rerender(); };
  function fitSchedule(el, ctx) {
    if (!(ctx.isMac || ctx.isPadL) || M.view.todayHalf === 'planner') return;
    const card = el.querySelector('.col-s .sched-card'), sch = card && card.querySelector('.sch'); if (!sch) return;
    const f = fitOf(ctx); if (f.n > 6) return;
    const others = [...el.querySelectorAll('.today-grid > .col:not(.col-s)')].map((c) => c.getBoundingClientRect().bottom); if (!others.length) return;
    const min = ctx.isMac ? 46 : 44, cap = ctx.isMac ? 64 : 60;
    const below = [...card.parentElement.children].filter((c) => c !== card).reduce((a, c) => a + c.getBoundingClientRect().height + 18, 0);
    const r = sch.getBoundingClientRect(), avail = Math.max(...others) - 22 - r.top - below;
    const fullSpan = 16;
    if (!f.trkRow && el.querySelector('.today-grid .trk-card') && avail > fullSpan * cap + 40) return setFit(ctx, Object.assign(f, { trkRow: true, n: f.n + 1 }));
    // still a big gap with trackers already out: the page card moves under the schedule
    if (f.trkRow && !f.fromLeft && avail > fullSpan * cap + 120) return setFit(ctx, Object.assign(f, { fromLeft: true, n: f.n + 1 }));
    let span = fullSpan, fold = null;
    if (ctx.phase === 'pm') { span = M.clamp(Math.ceil(avail / cap), 23 - Math.min(16, Math.floor(ctx.now) - 1), fullSpan); fold = span < fullSpan ? 23 - span : null; }
    const hpx = Math.round(M.clamp(avail / span, min, cap) * 10) / 10;
    if (!f.fitted || Math.abs(hpx - (f.hpx || min)) > 0.6 || fold !== f.foldBefore) setFit(ctx, Object.assign(f, { hpx, foldBefore: fold, fitted: true, n: f.n + 1 }));
  }

  /* ---------------------------------------------------------------- Mira side */
  function miraSide(ctx) {
    const d = ctx.device;
    const f = fitOf(ctx), side = ctx.isMac ? 46 : 44;
    const so = { hpx: f.hpx || side, marginW: 120 };
    if (ctx.phase === 'pm') { const fb = f.fitted ? f.foldBefore : Math.max(7, Math.floor(ctx.now) - 5); if (fb != null) so.foldBefore = fb; }
    const trkRow = `<section class="card trk-card trk-row">${U.head('Trackers', '', U.btn('Edit', { sheet: 'tracker-library', kind: 'link' }))}${U.trackers(ctx, { cols: ctx.isMac ? 4 : 3 })}</section>`;
    if (d === 'mac') {
      if (f.trkRow) return header(ctx) + `<div class="today-grid g-mac2"><div class="col col-s">${schedCard(ctx, so)}${f.fromLeft ? U.fromPage(ctx) : ''}</div><div class="col col-m">${U.ritual(ctx)}${U.tasksCard(ctx)}${U.habitsCard(ctx, { cols: 1 })}${f.fromLeft ? '' : U.fromPage(ctx)}</div></div>${trkRow}`;
      return header(ctx) + `<div class="today-grid g-mac"><div class="col col-s">${schedCard(ctx, so)}</div><div class="col col-m">${U.ritual(ctx)}${U.tasksCard(ctx)}${U.habitsCard(ctx, { cols: 1 })}</div><div class="col col-t">${trkCard(ctx, 2)}${U.fromPage(ctx)}</div></div>`;
    }
    if (d === 'padL') {
      if (f.trkRow) return header(ctx) + `<div class="today-grid g-padl"><div class="col col-s">${schedCard(ctx, so)}${f.fromLeft ? U.fromPage(ctx) : ''}</div><div class="col col-m">${U.ritual(ctx)}${U.tasksCard(ctx)}${U.habitsCard(ctx, { cols: 1 })}${f.fromLeft ? '' : U.fromPage(ctx)}</div></div>${trkRow.replace('trk-row', 'trk-row trk-wide')}`;
      return header(ctx) + `<div class="today-grid g-padl"><div class="col col-s">${schedCard(ctx, so)}</div><div class="col col-m">${U.ritual(ctx)}${U.tasksCard(ctx)}${U.habitsCard(ctx, { cols: 1 })}${trkCard(ctx, 2)}${U.fromPage(ctx)}</div></div>`;
    }
    if (d === 'padP') return header(ctx) + `<div class="col g-padp-top">${U.ritual(ctx)}${schedCard(ctx, Object.assign({ hpx: 46, marginW: 150 }, ctx.phase === 'pm' ? { foldBefore: Math.max(7, Math.floor(ctx.now) - 5) } : {}))}</div><div class="today-grid g-padp"><div class="col">${U.tasksCard(ctx)}</div><div class="col">${U.habitsCard(ctx, { cols: 1 })}${U.fromPage(ctx, { max: 3 })}</div></div>${trkCard(ctx, 3, 'trk-wide')}`;
    // phone: named sections, no long scroll
    const tab = M.view.todayTab, r = ctx.state.ritual;
    const tabs = U.tabs([['day', 'Day'], ['todo', 'To do'], ['habits', 'Habits']], tab, { action: 'today.tab' });
    let body = '';
    if (tab === 'day') {
      const top = (ctx.phase === 'am' && !r.started && !r.dismissedStart) || ctx.phase === 'pm' ? U.ritual(ctx) : '';
      body = top + `<section class="card sched-card sched-phone">${U.schedule(ctx, { hpx: 52, gutter: 44, fold: true, compact: true, inlineNotes: true })}</section>`;
    } else if (tab === 'todo') {
      body = (ctx.phase !== 'pm' && (r.started || r.dismissedStart) ? U.intentLine(ctx) : '') + U.tasksCard(ctx) + U.fromPage(ctx, { max: 3 });
    } else {
      body = U.habitsCard(ctx, { cols: 1 }) + `<div class="ph-trk">${U.trackers(ctx, { cols: 2 })}</div>`;
    }
    return header(ctx, { cls: 'th-phone' }) + `<div class="ph-tabs">${tabs}</div><div class="ph-sec" data-key="${tab}">${body}</div>`;
  }

  /* ---------------------------------------------------------------- Planner side */
  function plannerSide(ctx) {
    const s = ctx.state, pg = s.pages[0], parsed = !!pg.parsed, marks = M.view.marks && parsed;
    const lines = ctx.phase === 'am' && !parsed ? pg.lines.slice(0, 5) : pg.lines;
    const lineH = ctx.isPhone ? 46 : 56;
    // the margin column exists only when Mira has marks to show; otherwise the page gets the full width
    const marginW = !marks || ctx.isPhone ? 0 : ctx.isPadP ? 210 : 260;
    const pageNo = M.view.plPage || 1;
    const marksBtn = parsed ? `<button class="btn btn-soft btn-sm ${M.view.marks ? '' : 'on'}" data-action="planner.marks">${U.icon('pencil', 13)}<span>${M.view.marks ? 'Hide Mira\u2019s marks' : 'Show Mira\u2019s marks'}</span></button>` : `<button class="btn btn-soft btn-sm" data-action="notebook.parse">${U.orb(12)}<span>File this page</span></button>`;
    const pager = `<span class="pl-pager"><button class="pl-arr sm" data-action="planner.page" data-d="-1" aria-label="Previous page" ${pageNo === 1 ? 'disabled' : ''}>‹</button><span>${pageNo} / 2</span><button class="pl-arr sm" data-action="planner.page" data-d="1" aria-label="Next page" ${pageNo === 2 ? 'disabled' : ''}>›</button></span>`;
    const bar = `<div class="pl-bar"><div class="pl-date"><button class="pl-arr" data-action="planner.prev" aria-label="Previous day">${U.icon('chevL', 16)}</button><h2 class="ttl">${ctx.isPhone ? s.date.short : 'Thursday, December 17'}</h2><button class="pl-arr" data-action="planner.next" aria-label="Next day">${U.icon('chevR', 16)}</button></div><div class="pl-tools">${pager}${marksBtn}</div></div>`;
    let ruleN = 0; const rule = (inner, extra) => { ruleN++; const hole = !ctx.isPhone && ruleN % 3 === 2 ? '<i class="pl-hole"></i>' : ''; return `<div class="pl-line ${extra || ''}" style="height:${lineH}px">${hole}${inner}</div>`; };
    const mcol = (html) => (marginW ? `<div class="pl-mark" style="width:${marginW}px">${html || ''}</div>` : '');
    let body = '';
    if (pageNo === 2) {
      body += rule(`<div class="pl-ink"><span class="pl-hand pl-date-h">page 2</span></div>${mcol()}`, 'pl-head');
      ['ch 7: the protector lies —', 'she knows about the second star', 'end on the observatory door'].forEach((t) => { body += rule(`<div class="pl-ink"><span class="pl-hand">${esc(t)}</span></div>${mcol()}`); });
    } else {
      body += rule(`<div class="pl-ink"><span class="pl-hand pl-date-h">${s.date.short}</span><span class="pl-hand pl-sub">· ${esc(pg.head)}</span></div>${mcol()}`, 'pl-head');
      lines.forEach((l, i) => {
        const d = ctx.fresh ? `animation-delay:${0.15 + i * 0.12}s` : '';
        const tag = marks ? `<span class="pl-to">→ ${esc(l.to.replace(/ · (social club|of all the stars|ideas)$/i, ''))}</span>` : '';
        const chk = marks && l.done ? `<span class="pl-chk">${U.icon('check', 14)}</span>` : '';
        body += rule(`<div class="pl-ink ${ctx.fresh ? 'write' : ''}" style="${d}" ${l.item ? `data-sheet="item" data-id="${l.item}"` : ''}><span class="${cx('pl-hand', marks && 'hl')}">${esc(l.t)}</span>${chk}${tag}</div>${mcol(marks && l.mark ? `<span class="pencil ${ctx.fresh ? 'write' : ''}" style="${ctx.fresh ? `animation-delay:${0.9 + i * 0.15}s` : ''}">${esc(l.mark)}</span>` : '')}`);
        // narrow screens: Mira's pencil gets its own (second) rule under the line, never squeezed beside it
        if (ctx.isPhone && marks && l.mark) body += rule(`<div class="pl-ink pl-ink-2"><span class="pencil ${ctx.fresh ? 'write' : ''}">${esc(l.mark)}</span></div>`, 'pl-line-2');
      });
    }
    const minRules = ctx.isPhone ? 12 : 12; while (ruleN < minRules) body += rule(`<div class="pl-ink"></div>${mcol()}`);
    const stamp = parsed && pageNo === 1 && M.view.marks ? `<div class="pl-stamp">${U.pencil(`${lines.length} things filed · ${pg.parsed.toLowerCase()}`)}</div>` : '';
    return `<div class="planner">${bar}<div class="paper ${marks ? '' : 'nomarks'} ${ctx.isPhone ? 'paper-phone' : ''}">${body}${stamp}</div></div>`;
  }

  /* The Notebook (iPad's home): her dated page. A fuller notebook with Pencil tools can replace this. */
  M.register('/notebook', { title: 'Notebook', center: (ctx) => (ctx.isPhone ? U.seg([{ id: 'planner', label: 'Planner', icon: 'pencil' }, { id: 'mira', label: 'Mira', orb: true }], 'planner', { action: 'nb.back', cls: 'seg-sm' }) : ''), render: (ctx) => plannerSide(ctx) });
  M.action('nb.back', (d) => { if (d.id === 'mira') { M.view.todayHalf = 'mira'; M.route('/today'); } });
  M.register('/today', {
    title: 'Today',
    center: (ctx) => (ctx.isPhone ? half(ctx) : ''),
    mount(el, ctx) { requestAnimationFrame(() => fitSchedule(el, ctx)); },
    render(ctx) { return M.view.todayHalf === 'planner' && !ctx.isPad ? plannerSide(ctx) : miraSide(ctx); } // iPad: the Notebook switch is the planner side; Mira mode is always Mira Today
  });

  /* ---------------------------------------------------------------- actions */
  const S = () => M.store.state;
  const top = () => { const sc = document.querySelector('.m-scroll'); if (sc) sc.scrollTop = 0; };
  M.action('today.half', (d) => { if (M.ctx().isPad && d.id === 'planner') { M.route('/notebook'); return; } M.view.todayHalf = d.id; M.view.fresh = true; M.render(false); top(); });
  M.action('today.planner', () => { if (M.ctx().isPad) { M.view.lastMira = '/today'; M.route('/notebook'); return; } M.view.todayHalf = 'planner'; M.view.fresh = true; M.render(false); top(); });
  M.action('today.tab', (d) => { M.view.todayTab = d.id; M.view.fresh = true; M.render(false); top(); });
  M.action('planner.marks', () => { M.view.marks = !M.view.marks; M.store.set({}); });
  M.action('planner.page', (d) => { M.view.plPage = M.clamp((M.view.plPage || 1) + (+d.d), 1, 2); M.view.fresh = true; M.render(false); });
  M.action('planner.prev', () => M.route('/calendar/day', { date: '2026-12-16' }));
  M.action('planner.next', () => M.route('/calendar/day', { date: '2026-12-18' }));
  M.action('notebook.parse', () => {
    const pg = S().pages[0]; if (pg.parsed) { M.toast('Already filed'); return; }
    pg.parsed = M.fmtH(M.now() % 24, true); M.view.fresh = true; M.render(false);
    M.toast(`Filed ${pg.lines.length} things`);
  });

  M.action('task.toggle', (d) => {
    const t = S().tasks.find((x) => x.id === d.id) || S().anytime.find((x) => x.id === d.id); if (!t) return;
    const was = t.done; M.flash('t:' + t.id);
    M.store.set(() => { t.done = !was; t.doneAt = M.fmtH(M.now() % 24); });
    if (!was && S().tasks.every((x) => x.done)) { M.flash('daydone'); M.rerender(); }
    else if (!was && (M.ctx().isPhone || M.ctx().isWatch)) M.toast('Done', () => M.store.set(() => { t.done = false; }));
  });
  M.action('sched.toggle', (d) => {
    const x = S().schedule.find((i) => i.id === d.id); if (!x) return; M.flash('s:' + x.id);
    M.store.set(() => { x.done = !x.done; });
    if (x.done) M.toast(`${x.title} · done`, () => M.store.set(() => { x.done = false; }));
  });
  M.action('session.toggle', (d) => {
    const x = S().schedule.find((i) => i.id === d.id); if (!x) return; M.flash('s:' + x.id); M.flash('steps'); M.flash('h:' + x.session);
    const add = x.adds || 0;
    M.store.set((s) => { x.done = !x.done; s.trackers.steps = Math.max(0, s.trackers.steps + (x.done ? add : -add)); });
    if (x.done) M.toast(`Walk logged · +${add.toLocaleString()} steps`, () => M.act('session.toggle', d));
  });
  M.action('sched.unfold', () => { M.view.unfold = !M.view.unfold; M.store.set({}); });
  M.action('habit.log', (d) => {
    const hb = S().habits.find((x) => x.id === d.id); if (!hb) return;
    if (hb.auto) { M.sheet.open('habit', { id: hb.id }); return; }
    M.flash('h:' + hb.id);
    M.store.set(() => { hb.doneToday = !hb.doneToday; });
  });
  M.action('tracker.water', () => { M.store.set((s) => { s.trackers.water = Math.min(12, s.trackers.water + 1); }); if (S().trackers.water === S().trackers.waterGoal) M.toast('8 glasses. Water done for today.'); });
  M.action('tracker.steps', () => { M.flash('steps'); M.store.set((s) => { s.trackers.steps += 1500; }); });
  M.action('tracker.pages', () => { M.flash('h:h-reading'); M.store.set((s) => { s.trackers.reading.page = Math.min(s.trackers.reading.pages, s.trackers.reading.page + 10); }); });
  M.action('tracker.ep', () => { M.store.set((s) => { const w = s.trackers.watching; if (w.ep < w.eps) { w.ep++; w.next = ['The Lantern Keeper', 'Low Water', 'The Long Night', 'Harbor Lights'][w.ep % 4]; } }); });
  M.action('tracker.mindful', () => { M.store.set((s) => { s.trackers.mindful = Math.min(s.trackers.mindfulGoal, s.trackers.mindful + 2); }); });
  M.action('mood.set', (d) => { M.flash('mood'); M.store.set((s) => { s.trackers.mood = d.id; }); M.sheet.close(); M.toast('Mood logged · ' + (M.MOODS.find((m) => m.id === d.id) || {}).label); });
  M.action('anytime.toggle', () => { M.view.anyOpen = !M.view.anyOpen; M.store.set({}); });
  M.action('anytime.toggle1', (d) => { const a = S().anytime.find((x) => x.id === d.id); M.flash('a:' + d.id); M.store.set(() => { a.done = !a.done; }); });
  M.action('anytime.today', (d) => {
    const s = S(), i = s.anytime.findIndex((x) => x.id === d.id); if (i < 0) return; const a = s.anytime[i];
    M.store.set(() => { s.anytime.splice(i, 1); s.tasks.push({ id: a.id, title: a.title, chip: 'today', done: false }); });
    M.toast('Moved to today', () => M.store.set(() => { s.tasks = s.tasks.filter((t) => t.id !== a.id); s.anytime.splice(i, 0, a); }));
  });
  M.action('task.tomorrow', (d) => {
    const s = S(); const sx = s.schedule.find((x) => x.id === d.id && x.kind === 'task');
    if (sx) { let un; M.store.set(() => { sx.movedTo = 'Fri'; (s.moved = s.moved || []).push({ id: sx.id, title: sx.title, iso: '2026-12-18' }); un = M.placeOnDay(sx, '2026-12-18'); }); M.toast(`${sx.title} · moved to Fri`, () => M.store.set(() => { un(); delete sx.movedTo; s.moved = s.moved.filter((m) => m.id !== sx.id); })); return; }
    const i = s.tasks.findIndex((x) => x.id === d.id); if (i < 0) return; const t = s.tasks[i];
    let un; M.store.set(() => { s.tasks.splice(i, 1); s.moved = s.moved || []; s.moved.push({ id: t.id, title: t.title, iso: '2026-12-18' }); un = M.placeOnDay(t, '2026-12-18'); }); M.toast(`${t.title} · moved to Fri`, () => M.store.set(() => { un(); s.tasks.splice(i, 0, t); s.moved = s.moved.filter((m) => m.id !== t.id); }));
  });
  M.action('task.letgo', (d) => {
    const sx = S().schedule.find((x) => x.id === d.id && x.kind === 'task'); if (sx) { const s = S(), j = s.schedule.indexOf(sx); M.store.set(() => { s.schedule.splice(j, 1); }); M.toast(`Let go of ${sx.title}`, () => M.store.set(() => { s.schedule.splice(j, 0, sx); })); return; }
    const s = S(), i = s.tasks.findIndex((x) => x.id === d.id); if (i < 0) return; const t = s.tasks[i];
    M.store.set(() => { s.tasks.splice(i, 1); }); M.toast(`Let go of ${t.title}`, () => M.store.set(() => { s.tasks.splice(i, 0, t); }));
  });
  M.action('ritual.start', (d) => { M.store.set((s) => { s.ritual.started = true; s.ritual.startedAt = M.fmtH(M.now() % 24); s.ritual.intention = (d.intention || '').trim(); }); M.toast('Day started'); });
  M.action('ritual.dismissStart', () => { M.store.set((s) => { s.ritual.dismissedStart = true; }); M.toast('Start the day dismissed', () => M.store.set((s) => { s.ritual.dismissedStart = false; })); });
  M.action('ritual.close', (d) => { M.store.set((s) => {
    s.ritual.closed = true; s.ritual.closeNote = (d.note || '').trim();
    // what is still open rolls to tomorrow, and the record says so
    s.moved = s.moved || [];
    const open = s.tasks.filter((t) => !t.done), openS = s.schedule.filter((x) => x.kind === 'task' && !x.done && !x.movedTo);
    s.preClose = { tasks: s.tasks.slice(), moved: s.moved.slice() };
    s.closeUndo = [];
    open.forEach((t) => { s.moved.push({ id: t.id, title: t.title, iso: '2026-12-18' }); s.closeUndo.push(M.placeOnDay(t, '2026-12-18')); });
    openS.forEach((x) => { x.movedTo = 'Fri'; s.moved.push({ id: x.id, title: x.title, iso: '2026-12-18' }); s.closeUndo.push(M.placeOnDay(x, '2026-12-18')); });
    s.tasks = s.tasks.filter((t) => t.done);
    s.closedMoved = open.concat(openS).map((t) => ({ id: t.id, title: t.title }));
  }); const n = (M.store.state.closedMoved || []).length; M.toast(n ? `Day closed · ${n} moved to Fri` : 'Day closed', () => M.act('ritual.reopen')); });
  M.action('ritual.reopen', () => M.store.set((s) => { s.ritual.closed = false; (s.closeUndo || []).forEach((f) => f()); s.closeUndo = []; if (s.preClose) { s.tasks = s.preClose.tasks; s.moved = s.preClose.moved; s.preClose = null; } s.schedule.forEach((x) => { delete x.movedTo; }); s.closedMoved = []; }));
  M.action('suggest.add', (d) => {
    const s = S(), g = s.suggestions.find((x) => x.id === d.id); if (!g) return;
    M.store.set(() => { s.suggestions = s.suggestions.filter((x) => x !== g); s.schedule.push({ id: 's-' + g.id, h: g.h, d: g.d, title: g.title, sub: 'from Mira', kind: 'task' }); });
    M.toast('Added at ' + M.fmtH(g.h, true), () => M.store.set(() => { s.schedule = s.schedule.filter((x) => x.id !== 's-' + g.id); s.suggestions.push(g); }));
  });
  M.action('suggest.dismiss', (d) => { const s = S(); const g = s.suggestions.find((x) => x.id === d.id); M.store.set(() => { s.suggestions = s.suggestions.filter((x) => x.id !== d.id); }); M.toast('Dismissed', () => M.store.set(() => s.suggestions.push(g))); });
})(window.Mira);
