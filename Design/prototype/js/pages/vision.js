/* Mira prototype · Vision: Projects (list + page), Habits & routines (widgets + detail + run), Anytime.
   Sheets: project-edit, project-new, milestone-suggest, habit-edit, routine-edit, routine-run, tracker-library, vision-day.
   Owned by the vision builder. Colour only means time or state; habit rings use one ink. */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx;
  const S = () => M.store.state;
  const TODAY = new Date(2026, 11, 17);
  const daysTo = (iso) => { const [y, m, d] = iso.split('-').map(Number); return Math.round((new Date(y, m - 1, d) - TODAY) / 864e5); };
  const DOW = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const dowOf = (d) => (d - 14 + 70) % 7; // December 2026, Mon = 0
  const rnd = (seed) => { let x = seed; return () => { x = (x * 9301 + 49297) % 233280; return x / 233280; }; };

  /* ================================================================ data */
  const T = (t, done, o) => Object.assign({ id: 'vt-' + M.uid(), t, done: !!done }, o || {});
  const base = M.seed;
  M.seed = (phase) => {
    const s = base(phase), am = phase === 'am', pm = phase === 'pm';
    const P = (id) => s.projects.find((p) => p.id === id);
    Object.assign(P('p-club'), {
      why: 'A place for interest-based meetups instead of partying. Somewhere I would actually want to go on a Thursday.',
      doneMeans: 'The first event happens at a booked venue, with 20 founding members signed up.',
      venues: [
        { id: 'c-loft', name: 'The Loft on 9th', where: 'Oakland', cap: 'up to 60', note: 'Thursdays open, warm light, near BART', state: 'visited' },
        { id: 'c-garden', name: 'Garden Room', where: 'San Francisco', cap: 'up to 40', note: 'courtyard, dates open from February', state: 'visited', fav: true },
        { id: 'c-hall', name: 'Mercer Hall', where: 'Berkeley', cap: 'up to 120', note: 'big for a first event, weekdays only', state: 'visit Mon 6 PM' }
      ],
      onePager: { title: 'The social club, on one page', lines: [['What', 'Small meetups built around an interest: books, supper, music. No loud parties.'], ['Who', 'People in the Bay who want friends past college and work.'], ['First three', 'Book swap night · supper club · DJ basics'], ['How it runs', 'Monthly, 20 to 40 people, one host per night.']], date: 'written Dec 9' },
      typed: '',
      links: [['Venue notes', 'notes · 3 venues'], ['Interest form draft', 'forms · draft'], ['Mood board', 'photos · 14']],
      linked: [{ k: 'event', t: 'Mercer Hall visit', w: 'Mon Dec 21 · 6 PM' }, { k: 'event', t: 'co-host call with zoya', w: 'Tue Dec 22 · 7 PM' }, { k: 'session', t: 'club planning block', w: 'Sundays · 2 PM, 1 hour' }],
      sprint: { on: true, start: 'Dec 7', day: 11, len: 30, checkin: true, checks: [1, 2, 3, 5, 6, 7, 9, 10], today: false },
      log: [['Dec 16', 'zoya might co-host'], ['Dec 15', 'saved 3 venues in Library'], ['Dec 12', 'visited Garden Room'], ['Dec 10', 'visited The Loft on 9th'], ['Dec 9', 'one-pager written'], ['Dec 7', 'started a 30-day sprint'], ['Dec 1', 'project made from your page: "start my social club by march"']]
    });
    Object.assign(P('p-stars'), {
      why: 'I keep saying I am writing a book. I want to hold the whole draft in my hands.',
      doneMeans: 'A complete first draft, 24 chapters, read through once start to finish.',
      typed: '', links: [['World bible', 'notes · 31 pages'], ['Map of the observatory', 'photo of paper'], ['Playlist for act two', 'Spotify']],
      linked: [{ k: 'session', t: 'draft ch 7', w: 'tonight · 8 PM, 1 hour' }, { k: 'session', t: 'writing night', w: 'Sat Dec 19 · 7 PM' }],
      sprint: { on: false }, log: [['Dec 16', 'ch 6 done · 2,400 words'], ['Dec 14', 'ch 7 beats written'], ['Dec 2', 'ch 5 done'], ['Nov 20', 'act one outlined'], ['Oct 3', 'project started']]
    });
    Object.assign(P('p-pvl'), { why: 'romance draft, slow and steady', doneMeans: '', typed: '', links: [], linked: [], sprint: { on: false }, log: [['Nov 2', 'paused · Of All the Stars first'], ['Sep 14', 'chapters 1 to 3']] });
    Object.assign(P('p-pr'), { doneMeans: 'Packed, booked, and on the plane on Jan 12.', linked: [{ k: 'event', t: 'flight to SJU', w: 'Tue Jan 12 · 7:40 AM' }], sprint: { on: false }, log: [['Dec 3', 'flights booked']] });
    Object.assign(P('p-mira'), { doneMeans: 'A prototype I can play with on every device.', typed: '', links: [], linked: [{ k: 'event', t: 'design review', w: 'today · 2 PM' }], sprint: { on: false }, log: [['Dec 17', 'Studio schedule approved']] });
    s.projects.push(
      { id: 'p-dj', title: 'learn to DJ', why: '', doneMeans: '', typed: '', links: [], linked: [], sprint: { on: false }, log: [['Nov 7', 'added from your 2027 list']] },
      { id: 'p-cards', title: 'holiday cards', why: 'one real card to everyone who mattered this year', doneMeans: '24 cards in the mail', typed: '', links: [], linked: [], sprint: { on: false }, log: [['Dec 10', 'all 24 posted'], ['Nov 28', 'started']] }
    );

    /* habits: the shared model owns rhythm and history; Vision only adds sessions, past months and done times */
    const H = (id) => s.habits.find((h) => h.id === id);
    const X = (id, o) => { const h = H(id); if (h) Object.assign(h, o); };
    X('h-vitamins', { doneAt: '7:04', prev: [['Nov', 28, 30], ['Oct', 29, 31], ['Sep', 27, 30]] });
    X('h-spanish', { doneAt: '8:40', prev: [['Nov', 30, 30], ['Oct', 24, 31], ['Sep', 26, 30]] });
    X('h-bible', { doneAt: '7:30', prev: [['Nov', 12, 13], ['Oct', 11, 13], ['Sep', 12, 13]] });
    X('h-steps', { sessions: [{ id: 's-walk', t: 'walk', w: '5:30 PM', adds: 6000 }], prev: [['Nov', 21, 30], ['Oct', 19, 31], ['Sep', 23, 30]] });
    X('h-reading', { prev: [['Nov', 24, 30], ['Oct', 22, 31], ['Sep', 25, 30]] });
    M.vprev = { 'h-muay': [['Nov', 12, 13], ['Oct', 11, 13], ['Sep', 10, 13]], 'h-dj': [['Nov', 4, 4], ['Oct', 3, 4], ['Sep', 4, 4]] };
    s.habitsShelf = [
      { id: 'h-journal', title: 'journal before bed', rhythm: 'every day', state: 'paused', since: 'Nov 30', note: '41 days kept' },
      { id: 'h-phone', title: 'phone off at 10', rhythm: '5 times a week', state: 'archived', since: 'Oct 12', note: '9 weeks met' }
    ];
    s.routines.forEach((r) => { r.when = r.id === 'r-morning' ? 'morning' : 'night'; });
    const r1 = s.routines.find((r) => r.id === 'r-morning'); if (r1) r1.hist = 14;
    const r2 = s.routines.find((r) => r.id === 'r-night'); if (r2) { r2.hist = 11; r2.steps[3].habit = 'h-reading'; }

    /* anytime: Mira's guesses */
    const G = { 'buy flight to bwi': { area: null, when: 'before Jan 9' }, 'confirm puerto rico airbnb': { project: 'p-pr' }, 'practice djing': { project: 'p-dj' }, 'gift for mom': { person: 'mom', when: 'mom\u2019s birthday Jan 9' }, 'book muay thai fight night': { area: null }, 'thank-you card for kemi': { project: 'p-cards' }, 'return library book': { quick: true }, 'restock sunscreen': { project: 'p-pr' }, 'back up phone photos': { quick: true }, 'renew renters insurance': { when: 'renews Jan 31' } };
    s.anytime.forEach((a, i) => { const g = G[a.title] || {}; a.guess = g; a.added = 12 - i; });
    s.planned = [];
    return s;
  };

  /* ---------------- areas: [{id, name, order, archived}], projects carry areaId; p.area mirrors the name for other pages */
  M.SECTION_PARENT['/vision/area'] = '/vision/projects';
  const AREA_OF = { 'p-stars': 'ar-writing', 'p-pvl': 'ar-writing', 'p-club': 'ar-community', 'p-pr': 'ar-life', 'p-mira': 'ar-building', 'p-dj': 'ar-building' };
  const syncAreas = (s) => {
    const live = (s.areaList || []).filter((a) => !a.archived).sort((a, b) => a.order - b.order);
    s.areas = live.map((a) => a.name);
    s.projects.forEach((p) => { const a = (s.areaList || []).find((x) => x.id === p.areaId); p.area = a && !a.archived ? a.name : null; });
  };
  M.vAreaSync = syncAreas;
  /* venue subtasks point at their Places item; a visited venue is "Been" (status 'finished') in Library */
  const placeItem = (s, id) => { for (const c of s.collections || []) { const x = c.items.find((i) => i.id === id); if (x) return x; } return null; };
  const linkPlaces = (s) => {
    const items = (s.collections || []).flatMap((c) => c.items);
    (s.projects || []).forEach((p) => (p.milestones || []).forEach((m) => (m.tasks || []).forEach((t) => (t.subs || []).forEach((st) => {
      const hit = items.find((i) => st.t.toLowerCase().replace(/^visit /, '').startsWith(i.title.toLowerCase()));
      if (!hit) return; st.place = hit.id; if (st.done) hit.status = 'finished';
    }))));
  };
  const baseModel = M.applyModel;
  if (baseModel && !baseModel.vAreas) {
    M.applyModel = function (s, phase) {
      const out = baseModel.apply(this, arguments) || s;
      out.areaList = [{ id: 'ar-writing', name: 'Writing', order: 0 }, { id: 'ar-community', name: 'Community', order: 1 }, { id: 'ar-life', name: 'Life', order: 2 }, { id: 'ar-building', name: 'Building', order: 3 }];
      out.projects.forEach((p) => { if (p.areaId === undefined) p.areaId = AREA_OF[p.id] || null; });
      const AT = { 'renew renters insurance': 'ar-life', 'buy flight to bwi': 'ar-life', 'gift for mom': 'ar-life', 'book muay thai fight night': 'ar-life', 'repot the monstera': 'ar-life', 'practice djing': 'ar-building', 'thank-you card for kemi': 'ar-community' };
      (out.anytime || []).forEach((a) => { if (AT[a.title]) a.areaId = AT[a.title]; });
      const NT = { 'n-3': 'ar-life', 'n-1': 'ar-community' };
      (out.notes || []).forEach((n) => { if (NT[n.id]) n.areaId = NT[n.id]; });
      syncAreas(out);
      linkPlaces(out);
      return out;
    };
    M.applyModel.vAreas = true;
  }

  /* ================================================================ shared helpers */
  const allTasks = (p) => (p.milestones || []).flatMap((m) => m.tasks || []);
  const refOf = (t) => t.ref && M.store.find(t.ref);
  const tTitle = (t) => { const r = refOf(t); return (r && r.title) || t.t; };
  const tDone = (t) => M.sel.taskDone(t);
  const prog = (p) => { const c = M.sel.project(p); return { d: c.done, n: c.total, pct: c.pct }; };
  const msDone = (m) => (m.tasks && m.tasks.length ? m.tasks.every(tDone) : !!m.done);
  /* next step from the shared selector; the task returned is the store's own object so ticking it mutates the source */
  const nextOf = (p) => { const n = M.sel.project(p).next; if (!n) return null; const m = (p.milestones || []).find((x) => x.id === n.milestone.id); return { t: m.tasks.find((x) => x.id === n.task.id), m }; };
  const sync = () => {}; // counts are live getters in the shared model
  const proj = (id) => S().projects.find((p) => p.id === id);
  const areasLive = () => (S().areaList || []).filter((a) => !a.archived).sort((a, b) => a.order - b.order);
  const areaById = (id) => (S().areaList || []).find((a) => a.id === id);
  const areaOfP = (p) => { const a = areaById(p.areaId); return a && !a.archived ? a : null; };
  const setArea = (p, id) => { p.areaId = id || null; syncAreas(S()); };
  const areaLabel = (a) => (a ? a[0].toUpperCase() + a.slice(1) : '');
  const STL = (st) => st[0].toUpperCase() + st.slice(1);
  const fresh = (ctx, cls) => (ctx.fresh ? cls : '');
  const delay = (ctx, i, step, start) => (ctx.fresh ? `animation-delay:${((start || 0) + i * (step || 0.06)).toFixed(2)}s` : '');

  /** ring(pct, size, {sw, done, glow, flash, center}) — one ink, fills on arrival, ticks itself when complete */
  const ring = (pct, size, o) => {
    o = o || {}; const sw = o.sw || 7, r = 50 - sw / 2 - 1, C = 2 * Math.PI * r, p = Math.max(0, Math.min(1, pct));
    return `<span class="${cx('vr', o.done && 'done', o.glow && 'glow', o.cls)}" style="width:${size}px;height:${size}px"><svg width="${size}" height="${size}" viewBox="0 0 100 100" aria-hidden="true"><circle cx="50" cy="50" r="${r}" class="vr-track" stroke-width="${sw}"/><circle cx="50" cy="50" r="${r}" class="${cx('vr-fill', o.grow && 'grow')}" stroke-width="${sw}" style="opacity:${p > 0 ? 1 : 0}" stroke-dasharray="${(p * C).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 50 50)"/>${o.done && !o.center ? `<path d="M34 51l11 11L67 39" class="${cx('vr-tick', o.flash && 'draw')}" pathLength="24"/>` : ''}</svg>${o.center ? `<span class="vr-c">${o.center}</span>` : ''}</span>`;
  };
  const bar = (pct, ctx, cls) => `<span class="${cx('vbar', cls)}"><i class="${fresh(ctx, 'grow')}" style="width:${(Math.min(1, pct) * 100).toFixed(1)}%"></i></span>`;
  const vActive = (ctx) => (ctx.path === '/vision/area' || (ctx.path === '/vision/projects' && M.view.vpView === 'areas') ? 'areas' : M.sectionOf(ctx.path));
  const vtabs = (ctx, o) => (ctx.isPhone ? U.phoneTabs(ctx, [['/vision/projects', 'Projects'], ['areas', 'Areas'], ['/vision/habits', 'Habits'], ['/vision/anytime', 'Anytime']], vActive(ctx), { action: 'vn.tab' }) : U.pageHead(ctx, o || {}));
  const placeTabs = () => vtabs(M.ctx(), {});
  /** vhead(ctx, cls, tools) — the shared page head; Mac puts the page tools in its right cluster, other devices get a tools row */
  const vhead = (ctx, cls, tools) => (ctx.isMac ? vtabs(ctx, { actions: `<div class="${cls} in-head">${tools}</div>` }) : vtabs(ctx, {}) + `<div class="${cls}">${tools}</div>`);
  const deadlineText = (p, short) => {
    if (!p.deadline) return '';
    if (p.status === 'done') return 'finished ' + p.deadline;
    const n = p.due ? daysTo(p.due) : null;
    if (p.deadlineKind === 'hard') return `${p.deadline}${short ? '' : ' · hard'}${n != null ? ` · ${n} days` : ''}`;
    return `by ${p.deadline}${short ? '' : ' · soft'}`;
  };
  const dl = (p, short) => p.deadline ? `<span class="${cx('vdl', p.deadlineKind === 'hard' && 'hard')}">${p.deadlineKind === 'hard' ? '<i class="vdl-dot"></i>' : '<i class="vdl-soft"></i>'}${esc(deadlineText(p, short))}</span>` : '';
  const pacing = (p) => {
    if (p.status !== 'active' || !p.due) return '';
    const g = prog(p), left = g.n - g.d, wk = daysTo(p.due) / 7; if (left <= 0 || wk <= 0) return '';
    const per = left / wk;
    return per >= 1 ? `${Math.round(per)} a week keeps pace` : `one every ${(1 / per).toFixed(1).replace('.0', '')} weeks keeps pace`;
  };

  /* ================================================================ Projects list */
  M.view.vpFilter = M.view.vpFilter || 'all';
  const STATUSES = ['active', 'paused', 'someday', 'done'];
  function focusCard(p, ctx, i) {
    const g = prog(p), n = nextOf(p), refT = n && n.t;
    const nxt = refT ? `<div class="vf-next"><span class="k">Next</span>${U.check(tDone(refT), { action: 'vp.task', data: { p: p.id, t: refT.id }, size: 20, flash: M.flashed('vt:' + refT.id) })}<span class="vf-nt">${esc(tTitle(refT))}</span></div>` : '';
    const soon = p.deadlineKind === 'hard' && p.due && daysTo(p.due) < 30;
    return `<article class="${cx('vf', fresh(ctx, 'rise'))}" style="${delay(ctx, i, 0.08)}" data-route="/vision/project" data-p-id="${p.id}">
<div class="vf-top">${ring(g.pct, ctx.isPhone ? 54 : 66, { sw: 6, grow: ctx.fresh, center: `<span class="num">${Math.round(g.pct * 100)}<small>%</small></span>` })}<div class="vf-h">${p.area ? `<span class="k">${esc(areaLabel(p.area))}</span>` : ''}<h3 class="ttl vf-t">${esc(p.title)}</h3>${dl(p)}</div></div>
${p.why && !ctx.isPhone ? `<p class="vf-why">${esc(p.why)}</p>` : ''}${nxt}</article>`;
  }
  function indexRow(p, ctx, i, num) {
    const g = prog(p);
    const isDone = p.status === 'done';
    return `<button class="${cx('vi-row', isDone && 'isdone', fresh(ctx, 'rise'))}" style="${delay(ctx, i, 0.04, 0.1)}" data-route="/vision/project" data-p-id="${p.id}" data-pid="${p.id}" ${ctx.touch ? '' : 'draggable="true"'}>
<span class="vi-b"><span class="vi-l1"><span class="vi-t">${esc(p.title)}</span>${(ctx.isPhone && p.status !== 'active' && !isDone) || p.deadline ? '<span class="vi-dots"></span>' : '<span class="vi-sp"></span>'}<span class="vi-d">${ctx.isPhone && p.status !== 'active' && !isDone ? `<em>${p.status}</em>` : p.deadline ? esc(deadlineText(p, true)) : ''}${p.deadlineKind === 'hard' && p.status !== 'done' ? '<i class="vdl-dot"></i>' : ''}</span></span>
${isDone ? '' : `<span class="vi-l2">${p.status !== 'active' ? U.chip(STL(p.status)) : ''}<span class="vi-next">${p.next ? '→ ' + esc(p.next) : ''}</span><span class="vi-pc">${g.n ? `${g.d} of ${g.n}` : ''}</span></span>${g.n ? bar(g.pct, ctx, 'vi-bar') : ''}`}</span></button>`;
  }
  function projectsPage(ctx) {
    const s = ctx.state, f = M.view.vpFilter, q = (M.view.vpQ || '').toLowerCase();
    const list = s.projects.filter((p) => !p.archived && (f === 'all' || p.status === f) && (!q || p.title.toLowerCase().includes(q)));
    const focus = list.filter((p) => p.focus && p.status === 'active');
    const rest = list.filter((p) => !focus.includes(p));
    const cnt = (st) => s.projects.filter((p) => st === 'all' || p.status === st).length;
    const opts = [{ id: 'all', label: ctx.isPhone ? 'All' : `All <em>${cnt('all')}</em>` }].concat(STATUSES.map((st) => ({ id: st, label: ctx.isPhone ? st[0].toUpperCase() + st.slice(1) : `${st[0].toUpperCase() + st.slice(1)} <em>${cnt(st)}</em>` })));
    const view = ctx.isPhone ? (M.view.vpView || 'focus') : M.view.vpView || 'focus';
    const viewSeg = ctx.isPhone ? '' : U.seg([{ id: 'focus', label: 'Focus' }, { id: 'areas', label: 'Areas' }], view, { action: 'vp.view', cls: 'vp-view' });
    const findNew = `<label class="vp-search">${U.icon('search', 15)}<input placeholder="Find a project" value="${esc(M.view.vpQ || '')}" data-input="vp.q"/></label>${U.btn('', { sheet: 'project-new', kind: 'dark', icon: 'plus', title: 'New project', cls: 'vp-new icon' })}`;
    const tools = ctx.isPad ? vtabs(ctx, { actions: `<div class="vp-tools in-head">${findNew}</div>` }) + `<div class="vp-tools">${viewSeg}${view === 'areas' ? '' : U.seg(opts, f, { action: 'vp.filter', cls: 'vp-filter' })}</div>` : vhead(ctx, 'vp-tools', `${viewSeg}${view === 'areas' ? '' : U.seg(opts, f, { action: 'vp.filter', cls: cx('vp-filter', ctx.isPhone && 'seg-sm') })}${ctx.isPhone ? '' : `<label class="vp-search">${U.icon('search', 15)}<input placeholder="Find a project" value="${esc(M.view.vpQ || '')}" data-input="vp.q"/></label>`}${ctx.isPhone && view === 'areas' ? '' : U.btn(ctx.isPhone || ctx.isPadP ? '' : 'New project', { sheet: 'project-new', kind: 'dark', icon: 'plus', title: 'New project', cls: cx('vp-new', (ctx.isPhone || ctx.isPadP) && 'icon') })}`);
    if (view === 'areas') return tools + areasView(ctx, s.projects.filter((p) => !p.archived && (!q || p.title.toLowerCase().includes(q)))) + (!list.length ? `<div class="vp-empty">${U.pencil('nothing ' + f + ' right now', { size: 22 })}</div>` : '');
    const order = areasLive().map((a) => a.name);
    const groups = []; const seen = {};
    rest.forEach((p) => { const k = p.status === 'done' ? '\u0001done' : p.area || ''; if (!seen[k]) { seen[k] = []; groups.push(k); } seen[k].push(p); });
    const rank = (k) => (k === '\u0001done' ? 1e4 : k === '' ? 1e3 : order.indexOf(k));
    groups.sort((a, b) => rank(a) - rank(b));
    let num = focus.length;
    const index = ctx.isPhone ? `<section class="vi-grp">${rest.map((p, i) => indexRow(p, ctx, i, ++num)).join('')}</section>` : groups.map((k) => `<section class="${cx('vi-grp', !k && 'loose')}">${k ? `<h4 class="vi-gh"><span class="ttl">${k === '\u0001done' ? 'Done' : esc(areaLabel(k))}</span><span class="meta">${seen[k].length}</span></h4>` : ''}${seen[k].map((p, i) => indexRow(p, ctx, i, ++num)).join('')}</section>`).join('');
    const empty = !list.length ? `<div class="vp-empty">${U.pencil('nothing ' + f + ' right now', { size: 22 })}</div>` : '';
    const focusHtml = focus.length ? `<div class="vp-sec"><h2 class="ttl vp-h">In focus</h2><span class="meta">${focus.length}</span></div><div class="vf-grid">${focus.map((p, i) => focusCard(p, ctx, i)).join('')}</div>` : '';
    const idx = rest.length ? `<div class="vp-sec"><h2 class="ttl vp-h">${focus.length ? 'Everything else' : 'Projects'}</h2></div><div class="vi-paper">${index}</div>` : '';
    return tools + focusHtml + idx + empty;
  }
  function areasView(ctx, list) {
    let num = 0;
    const sec = (a, ps, i) => `<section class="${cx('var-sec', !a && 'loose')}" data-area="${a ? a.id : ''}">${a ? `<header class="var-h"><button class="ttl var-n" data-route="/vision/area" data-p-id="${a.id}">${esc(a.name)}</button><span class="meta">${ps.length}</span><span class="var-r">${U.btn('', { route: '/vision/area', data: { pId: a.id }, kind: 'link', icon: 'chevR', title: 'Open ' + a.name })}</span></header>` : '<hr class="var-hr"/>'}${ps.map((p, k) => indexRow(p, ctx, i * 3 + k, ++num)).join('')}${a && !ps.length ? `<button class="vprompt sm" data-action="np.inArea" data-id="${a.id}">${U.icon('plus', 12)}<span>add a project to ${esc(a.name)}</span></button>` : ''}</section>`;
    const out = areasLive().map((a, i) => sec(a, list.filter((p) => p.areaId === a.id && areaOfP(p) && p.status !== 'done'), i)).join('');
    const done = list.filter((p) => p.status === 'done'), loose = list.filter((p) => !areaOfP(p) && p.status !== 'done');
    const doneSec = done.length ? `<section class="var-sec var-done"><header class="var-h"><span class="ttl var-n">Done</span><span class="meta">${done.length}</span></header>${done.map((p, k) => indexRow(p, ctx, k, 0)).join('')}</section>` : '';
    return `<div class="vi-paper var">${out}${loose.length ? sec(null, loose, 4) : ''}${doneSec}<div class="var-add"><button class="var-new" data-sheet="area-edit" data-add="1">${U.icon('plus', 15)}<span>New area</span></button>${U.btn('Edit areas', { sheet: 'area-edit', kind: 'link' })}</div></div>`;
  }
  /* drag a project row onto an area (Mac and iPad) */
  const dndAreas = (el) => {
    if (el.dataset.vArDnd) return; el.dataset.vArDnd = 1;
    el.addEventListener('dragstart', (e) => { const r = e.target.closest && e.target.closest('[data-pid]'); if (!r) return; e.dataTransfer.setData('text/plain', 'p:' + r.dataset.pid); r.classList.add('dragging'); });
    el.addEventListener('dragend', (e) => { el.querySelectorAll('.dragging,.over').forEach((x) => x.classList.remove('dragging', 'over')); });
    el.addEventListener('dragover', (e) => { const sct = e.target.closest('[data-area]'); if (!sct) return; e.preventDefault(); el.querySelectorAll('[data-area].over').forEach((x) => x !== sct && x.classList.remove('over')); sct.classList.add('over'); });
    el.addEventListener('drop', (e) => {
      const sct = e.target.closest('[data-area]'); if (!sct) return; e.preventDefault(); sct.classList.remove('over');
      const v = e.dataTransfer.getData('text/plain'); if (!v.startsWith('p:')) return; const p = proj(v.slice(2)); if (!p) return;
      const was = p.areaId, to = sct.dataset.area || null; if (was === to) return;
      M.store.set(() => setArea(p, to)); const a = areaById(to);
      M.toast(a ? `${p.title} moved to ${a.name}` : `${p.title} moved out of ${(areaById(was) || {}).name}`, () => M.store.set(() => setArea(p, was)));
    });
  };
  M.register('/vision/projects', {
    title: 'Projects', ownTabs: true, render: projectsPage, mount: dndAreas,
    watch(ctx) {
      const f = ctx.state.projects.filter((p) => p.focus && p.status === 'active');
      return `<div class="w-stack">${f.map((p) => { const n = nextOf(p); return `<section class="w-card"><span class="w-k">${esc(p.title)}</span>${n ? `<div class="w-task ${tDone(n.t) ? 'done' : ''}">${U.check(tDone(n.t), { action: 'vp.task', data: { p: p.id, t: n.t.id }, size: 22 })}<span>${esc(tTitle(n.t))}</span></div>` : '<span class="w-s">all done</span>'}<span class="w-s">${esc(deadlineText(p, true))}</span></section>`; }).join('')}</div>`;
    }
  });

  /* ================================================================ Project page */
  M.view.vpTab = M.view.vpTab || 'plan';
  const prompt = (txt, field, p) => `<button class="vprompt" data-sheet="project-edit" data-id="${p.id}" data-focus="${field}">${U.icon('plus', 13)}<span>${txt}</span></button>`;
  function msBlock(p, ctx) {
    if (!(p.milestones || []).length) return `<div class="vms-empty">${prompt('break it down into milestones', 'ms', p)}<button class="vmira" data-sheet="milestone-suggest" data-id="${p.id}">${U.orb(14, 'breathe')}<span>Mira can suggest milestones</span></button></div>`;
    const cur = (p.milestones.find((m) => !msDone(m)) || {}).id;
    return `<ol class="vms">${p.milestones.map((m, mi) => {
      const md = msDone(m), dn = (m.tasks || []).filter(tDone).length, fl = M.flashed('ms:' + m.id), op = (M.view.vmOpen || {})[m.id];
      const foldable = md || (ctx.isPhone && m.id !== cur), folded = foldable && !op && !fl;
      return `<li data-ms="${m.id}" class="${cx('vm', md && 'done', folded && 'folded', m.id === cur && 'cur', fl && 'justdone', m.fresh && 'vn-in')}"><div class="vm-h" ${foldable ? `data-action="vp.msOpen" data-id="${m.id}"` : ''}><span class="vm-node">${md ? U.icon('check', 12) : ''}</span><span class="vm-t">${esc(m.t)}</span>${m.due ? `<span class="vm-due">${fmtISO(m.due)}</span>` : ''}<button type="button" class="vm-ed" data-sheet="milestone-edit" data-p="${p.id}" data-id="${m.id}" aria-label="Edit ${esc(m.t)}">${U.icon('pencil', 12)}</button><span class="vm-c">${(m.tasks || []).length ? `${dn} of ${m.tasks.length}` : ''}${foldable ? ` <span class="vm-chev ${op ? 'up' : ''}">${U.icon('chev', 12)}</span>` : ''}</span></div>
<div class="vm-tasks">${(m.tasks || []).map((t) => { const d = tDone(t), r = refOf(t); return `<div class="${cx('vt', d && 'done')}">${U.check(d, { action: 'vp.task', data: { p: p.id, t: t.id }, size: 19, flash: M.flashed('vt:' + t.id) })}<span class="vt-b"><span class="vt-t" data-sheet="edit" data-id="${t.ref && M.store.find(t.ref) ? t.ref : t.id}">${esc(tTitle(t))}</span>${d && r && r.doneAt ? U.doneAt(r.doneAt) : r && r.h ? `<span class="vt-m">${M.fmtH(r.h, true)} today</span>` : r && 'chip' in r ? `<span class="vt-m">on Today</span>` : ''}${t.subs ? `<span class="vt-subs">${t.subs.map((st, si) => `<button class="${cx('vs', st.done && 'done')}" data-action="vp.sub" data-p="${p.id}" data-t="${t.id}" data-i="${si}"><span class="vs-box">${st.done ? '<svg viewBox="0 0 12 12"><path d="M2.5 6.4l2.2 2.2L9.6 3.4" pathLength="24" class="vs-tick"/></svg>' : ''}</span>${esc(st.t)}</button>`).join('')}</span>` : ''}</span></div>`; }).join('')}
<form class="vt-add" data-submit="vp.addTask" ><input type="hidden" name="p" value="${p.id}"/><input type="hidden" name="m" value="${m.id}"/><input name="t" placeholder="add a task" autocomplete="off"/></form></div></li>`;
    }).join('')}</ol>`;
  }
  function headBlock(p, ctx) {
    const g = prog(p), fl = M.flashed('vp:' + p.id);
    const open = M.view.stOpen === p.id;
    const status = `<span class="vh-stw"><button class="vh-stb" data-action="vp.stOpen" data-id="${p.id}" aria-expanded="${open}">${STL(p.status)}${U.icon('chev', 12)}</button>${open ? `<span class="vh-menu">${STATUSES.map((st) => `<button class="${cx('vh-mi', p.status === st && 'on')}" data-action="vp.status" data-id="${p.id}" data-s="${st}">${STL(st)}${p.status === st ? U.icon('check', 13) : ''}</button>`).join('')}</span>` : ''}</span>`;
    const back = ctx.isPhone ? '' : `<button class="vback" data-route="/vision/projects">${U.icon('chevL', 14)}Projects</button>`;
    return `<header class="vh">${back}<div class="vh-row"><div class="vh-l">${areaOfP(p) ? `<button class="k vh-area" data-route="/vision/area" data-p-id="${p.areaId}">${esc(areaOfP(p).name)}</button>` : ''}<h1 class="ttl vh-t ${fresh(ctx, 'write')}">${esc(p.title)}</h1>
<div class="vh-meta">${status}${p.deadline ? `<button class="vh-dl" data-sheet="project-edit" data-id="${p.id}">${dl(p, ctx.isPhone)}</button>` : prompt('add a deadline', 'due', p)}<button class="${cx('vh-focus', p.focus && 'on')}" data-action="vp.focus" data-id="${p.id}"><span class="vh-fdot"></span>${ctx.isPhone ? 'Focus' : 'In focus'}</button>${U.btn(ctx.isPhone ? '' : 'Edit', { sheet: 'project-edit', data: { id: p.id }, kind: 'ghost', size: 'sm', icon: 'pencil', title: 'Edit' })}</div></div>
<div class="vh-ring">${ring(g.pct, ctx.isPhone ? 64 : 112, { sw: 6, grow: ctx.fresh, glow: p.focus, cls: fl ? 'bump' : '', center: `<span class="num">${Math.round(g.pct * 100)}<small>%</small></span><span class="vr-s">${g.n ? `${g.d} of ${g.n} tasks` : ''}</span>` })}</div></div></header>`;
  }
  function whyBlock(p) {
    return `<section class="card vcard vwhy"><div class="vwhy-c"><span class="k">Why</span>${p.why ? `<p class="vq">${esc(p.why)}</p>` : prompt('add a why', 'why', p)}</div><div class="vwhy-c"><span class="k">Done means</span>${p.doneMeans ? `<p class="vq">${esc(p.doneMeans)}</p>` : prompt('what does done look like?', 'doneMeans', p)}</div></section>`;
  }
  function nextBlock(p, ctx) {
    const n = nextOf(p), pc = pacing(p);
    if (!n) return p.status === 'done' ? '' : `<section class="card vcard vnext">${U.head('Next step')}${prompt('add a next step', 'ms', p)}</section>`;
    const pc0 = '';
    return `<section class="card vcard vnext ${p.focus ? 'lit' : ''}"><span class="k">Next step</span><div class="vnext-r">${U.check(tDone(n.t), { action: 'vp.task', data: { p: p.id, t: n.t.id }, size: 26, flash: M.flashed('vt:' + n.t.id) })}<span class="vnext-t">${esc(tTitle(n.t))}</span></div><a class="vnext-in" href="#ms-${n.m.id}" data-action="vp.toMs" data-id="${n.m.id}">${esc(n.m.t)}</a></section>`;
  }
  function sprintBlock(p, ctx) {
    const sp = p.sprint || {};
    if (!sp.on) return p.status === 'active' ? `<section class="card vcard vsprint off">${U.head('Sprint')}<div class="sheet-acts">${U.btn('Start a 30-day sprint', { action: 'vp.sprint', data: { id: p.id }, kind: 'soft' })}</div></section>` : '';
    const pct = sp.day / sp.len, ticks = sp.checks.map((d) => `<i style="left:${((d - 0.5) / sp.len * 100).toFixed(2)}%"></i>`).join('') + (sp.today ? `<i class="t" style="left:${((sp.day - 0.5) / sp.len * 100).toFixed(2)}%"></i>` : '');
    return `<section class="card vcard vsprint">${U.head('Sprint', `day ${sp.day} of ${sp.len} · since ${sp.start}`, U.btn('End', { action: 'vp.sprintEndAsk', data: { id: p.id }, kind: 'danger' }))}
<div class="vsp-track"><span class="vsp-fill ${fresh(ctx, 'grow')}" style="width:${(pct * 100).toFixed(1)}%"></span><span class="vsp-ticks">${ticks}</span><span class="vsp-now" style="left:${(pct * 100).toFixed(1)}%"></span></div><div class="vsp-lab"><span>${sp.start}</span><span>${sp.checks.length + (sp.today ? 1 : 0)} check-ins</span><span>Jan 5</span></div>
${sp.checkin ? `<div class="vsp-ci ${sp.today ? 'done' : ''}">${U.check(sp.today, { action: 'vp.checkin', data: { id: p.id }, size: 22, flash: M.flashed('ci:' + p.id) })}<span>${sp.today ? 'Checked in today' : 'Today\u2019s check-in: did the club move forward?'}</span></div>` : ''}</section>`;
  }
  function venuesBlock(p, ctx) {
    if (!p.venues) return '';
    return `<section class="card vcard vven">${U.head('Venue shortlist', `${p.venues.length} venues`, U.btn('In Library', { route: '/library/collections', kind: 'link' }))}<div class="vven-g">${p.venues.map((v, i) => { return `<div class="${cx('vv', v.fav && 'fav', fresh(ctx, 'rise'))}" style="${delay(ctx, i, 0.08, 0.2)}"><span class="vv-stamp"><b>${esc(v.where)}</b></span><span class="vv-b"><span class="vv-t">${esc(v.name)}</span><span class="vv-s">${esc(v.cap)} · ${esc(v.note)}</span><span class="vv-r">${U.chip(v.state, { kind: v.state === 'visited' ? 'neutral' : 'due' })}<button class="${cx('vv-fav', v.fav && 'on')}" data-action="vp.venue" data-p="${p.id}" data-id="${v.id}">${v.fav ? 'first choice' : 'make first choice'}</button></span></span></div>`; }).join('')}</div></section>`;
  }
  function onePager(p, ctx) {
    if (!p.onePager) return '';
    const o = p.onePager, fold = ctx && ctx.isPhone && !M.view.voneOpen;
    return `<section class="vone"><header class="vone-h"><span class="ttl">${esc(o.title)}</span><span class="meta">${esc(o.date)}</span></header>${(fold ? o.lines.slice(0, 1) : o.lines).map(([k, v]) => `<div class="vone-l"><span class="k">${k}</span><span>${esc(v)}</span></div>`).join('')}${ctx && ctx.isPhone ? `<button class="more" data-action="vp.one">${fold ? 'Read all ' + o.lines.length : 'Show less'}</button>` : ''}</section>`;
  }
  function notesBlock(p, ctx) {
    const ns = ctx.state.notes.filter((n) => n.project === p.id);
    return `<section class="card vcard vnotes">${U.head('Notes', ns.length ? `${ns.length} filed` : '')}${ns.slice(0, ctx.isPhone ? 2 : 9).map((n) => `<button class="vnote" data-route="/library/note" data-p-id="${n.id}"><span class="vnote-t">${esc(n.title)}</span><span class="vnote-x">${esc(n.text)}</span><span class="meta">${n.topic} · ${n.date}</span></button>`).join('')}
${ctx.isPhone && ns.length > 2 ? `<button class="more" data-route="/library/notes">+${ns.length - 2} more in Notes</button>` : ''}<textarea class="vtype hand" rows="${ctx.isPhone ? 3 : 3}" placeholder="type or write anything about ${esc(p.title)}…" data-input="vp.typed" data-id="${p.id}">${esc(p.typed || '')}</textarea></section>`;
  }
  function linksBlock(p, part) {
    const ls = p.links || [], lk = p.linked || [];
    if (part === 'files') return `<section class="card vcard vlinks">${U.head('Links and files')}<div class="vlinks-f">${ls.map(([t, w]) => `<button class="vlink" data-action="vp.link">${U.icon('book', 13)}<span>${esc(t)}</span><em>${esc(w)}</em></button>`).join('')}<button class="vprompt sm" data-action="vp.link">${U.icon('plus', 12)}<span>add a link or file</span></button></div></section>`;
    if (part === 'linked') return `<section class="card vcard vlinks">${U.head('Events and sessions')}${lk.length ? lk.map((x) => `<div class="vlk"><span class="vlk-g">${U.glyph(x.k === 'session' ? 'habit' : 'event', 11)}</span><span class="vlk-t">${esc(x.t)}</span><span class="meta">${esc(x.w)}</span></div>`).join('') : ''}</section>`;
    return `<section class="card vcard vlinks">${U.head('Linked')}${lk.length ? lk.map((x) => `<div class="vlk"><span class="vlk-g">${U.glyph(x.k === 'session' ? 'habit' : 'event', 11)}</span><span class="vlk-t">${esc(x.t)}</span><span class="meta">${esc(x.w)}</span></div>`).join('') : ''}
<div class="vlinks-f"><span class="k">Links and files</span>${ls.length ? ls.map(([t, w]) => `<button class="vlink" data-action="vp.link">${U.icon('book', 13)}<span>${esc(t)}</span><em>${esc(w)}</em></button>`).join('') : ''}<button class="vprompt sm" data-action="vp.link">${U.icon('plus', 12)}<span>add a link or file</span></button></div></section>`;
  }
  function logBlock(p, ctx) {
    return `<section class="card vcard vlog">${U.head('Log', 'what got done')}<ol class="vlog-l">${(p.log || []).slice(0, ctx.isPhone ? 4 : 7).map(([d, t], i) => `<li class="${cx(i === 0 && p.justLogged && 'new')}"><span class="vlog-d">${d}</span><span class="vlog-t">${esc(t)}</span></li>`).join('')}</ol>${(p.log || []).length > 7 ? `<button class="more">+${p.log.length - 7} more</button>` : ''}</section>`;
  }
  function msCard(p, ctx) {
    return `<section class="card vcard vmsc">${U.head('Milestones', (p.milestones || []).length ? `${p.milestones.filter(msDone).length} of ${p.milestones.length} reached` : '', (p.milestones || []).length ? `<button class="vmira sm" data-sheet="milestone-suggest" data-id="${p.id}">${U.orb(12)}<span>Suggest more</span></button>` : '')}${msBlock(p, ctx)}</section>`;
  }
  function projectPage(ctx) {
    const p = proj(ctx.params.id) || proj('p-club');
    const head = headBlock(p, ctx);
    if (ctx.isPhone) {
      const tab = M.view.vpTab;
      const tabs = `<div class="vph-tabs">${U.seg([{ id: 'plan', label: 'Plan' }, { id: 'about', label: 'About' }, { id: 'notes', label: 'Notes' }, { id: 'activity', label: 'Activity' }], tab, { action: 'vp.tab', cls: 'seg-sm' })}</div>`;
      const body = tab === 'plan' ? nextBlock(p, ctx) + msCard(p, ctx) : tab === 'about' ? whyBlock(p) + onePager(p, ctx) + linksBlock(p, 'files') : tab === 'notes' ? notesBlock(p, ctx) + venuesBlock(p, ctx) : sprintBlock(p, ctx) + linksBlock(p, 'linked') + logBlock(p, ctx);
      return placeTabs() + head + tabs + `<div class="vstack" data-key="${tab}">${body}</div>`;
    }
    if (ctx.isPadP) return placeTabs() + head + `<div class="vp-grid g1">${whyBlock(p)}<div class="vp-two">${nextBlock(p, ctx)}${sprintBlock(p, ctx) || linksBlock(p)}</div>${msCard(p, ctx)}${venuesBlock(p, ctx)}<div class="vp-two">${onePager(p, ctx) || notesBlock(p, ctx)}${p.onePager ? notesBlock(p, ctx) : linksBlock(p)}</div>${p.sprint && p.sprint.on ? linksBlock(p) : ''}${logBlock(p, ctx)}</div>`;
    return placeTabs() + head + `<div class="vp-grid"><div class="vcol">${whyBlock(p)}${msCard(p, ctx)}${venuesBlock(p, ctx)}${onePager(p, ctx)}</div><div class="vcol">${nextBlock(p, ctx)}${sprintBlock(p, ctx)}${notesBlock(p, ctx)}${linksBlock(p)}${logBlock(p, ctx)}</div></div>`;
  }
  M.register('/vision/project', {
    title: 'Project', ownTabs: true, render: projectPage,
    watch(ctx) { const p = proj(ctx.params.id) || proj('p-club'), n = nextOf(p); return `<div class="w-stack"><section class="w-card"><span class="w-k">Next step</span>${n ? `<b class="w-t">${esc(tTitle(n.t))}</b><span class="w-s">${esc(p.title)}</span><div class="w-task">${U.check(tDone(n.t), { action: 'vp.task', data: { p: p.id, t: n.t.id }, size: 26 })}<span>Done</span></div>` : '<b class="w-t">All done</b>'}</section></div>`; }
  });

  /* ---------------- project actions */
  M.action('vp.view', (d) => { M.view.vpView = d.id; M.view.fresh = true; M.render(false); });
  M.action('vn.tab', (d) => { if (d.id === 'areas') { M.view.vpView = 'areas'; M.route('/vision/projects', {}); M.view.fresh = true; M.render(false); return; } if (d.id === '/vision/projects') M.view.vpView = 'focus'; M.route(d.id, {}); });
  M.action('vp.filter', (d) => { M.view.vpFilter = d.id; M.view.fresh = true; M.render(false); });
  M.action('vp.tab', (d) => { M.view.vpTab = d.id; M.view.fresh = true; M.render(false); const sc = document.querySelector('.m-scroll'); if (sc) sc.scrollTop = 0; });
  const grow = (t) => { t.style.height = 'auto'; t.style.height = t.scrollHeight + 2 + 'px'; };
  document.addEventListener('input', (e) => { if (e.target.matches('.vform textarea')) grow(e.target); });
  new MutationObserver(() => document.querySelectorAll('.vform textarea:not([data-g])').forEach((t) => { t.dataset.g = 1; grow(t); })).observe(document.body, { childList: true, subtree: true });
  document.addEventListener('input', (e) => {
    const el = e.target.closest('[data-input]'); if (!el) return;
    const k = el.dataset.input;
    if (k === 'vp.q') { M.view.vpQ = el.value; const pos = el.selectionStart; M.rerender(); requestAnimationFrame(() => { const i = document.querySelector('[data-input="vp.q"]'); if (i) { i.focus(); i.setSelectionRange(pos, pos); } }); }
    if (k === 'vp.typed') { const p = proj(el.dataset.id); if (p) p.typed = el.value; }
    if (k === 're.step') { const r = M.view.re; if (r) r.steps[+el.dataset.i].t = el.value; }
    if (k === 'vw.words') { S().vwWords = el.value; }
  });
  M.action('vp.task', (d) => {
    const p = proj(d.p); if (!p) return; const t = allTasks(p).find((x) => x.id === d.t); if (!t) return;
    const m = p.milestones.find((mm) => mm.tasks.includes(t)), wasMs = msDone(m), before = prog(p).pct;
    M.flash('vt:' + t.id); M.flash('vp:' + p.id);
    M.store.set(() => {
      const r = refOf(t);
      if (r) { r.done = !r.done; if ('doneAt' in r || S().tasks.includes(r)) r.doneAt = M.fmtH(M.now() % 24); M.flash('t:' + r.id); M.flash('s:' + r.id); } else t.done = !t.done;
      if (!wasMs && msDone(m)) { M.flash('ms:' + m.id); p.log.unshift(['Dec 17', 'reached ' + m.t]); p.justLogged = true; }
      else if (tDone(t)) { p.log.unshift(['Dec 17', t.t]); p.justLogged = true; }
      sync(p);
    });
    const after = prog(p).pct;
    if (after > before) M.toast(`${esc(t.t)} · ${Math.round(after * 100)}% of ${p.title}`, () => M.act('vp.task', d));
    if (!wasMs && msDone(m)) setTimeout(() => M.toast('Milestone reached · ' + m.t), 900);
  });
  M.action('vp.msOpen', (d) => { M.view.vmOpen = M.view.vmOpen || {}; M.view.vmOpen[d.id] = !M.view.vmOpen[d.id]; M.store.set({}); });
  M.action('vp.one', () => { M.view.voneOpen = !M.view.voneOpen; M.store.set({}); });
  M.action('vp.sub', (d) => {
    const p = proj(d.p), t = allTasks(p).find((x) => x.id === d.t), st = t.subs[+d.i];
    M.store.set((s) => { st.done = !st.done; const it = st.place && placeItem(s, st.place); if (it) it.status = st.done ? 'finished' : 'want to'; const v = (p.venues || []).find((x) => x.id === st.place); if (v) v.state = st.done ? 'visited' : v.state === 'visited' ? 'to visit' : v.state; });
    if (st.place && st.done) M.toast(`${(placeItem(S(), st.place) || {}).title} · Been`);
  });
  M.action('vp.addTask', (d, form) => { const v = (d.t || '').trim(); if (!v) return; const p = proj(d.p), m = p.milestones.find((x) => x.id === d.m); M.store.set(() => { m.tasks.push(T(v, 0)); sync(p); }); M.toast('Added to ' + m.t); });
  M.action('vp.stOpen', (d) => { M.view.stOpen = M.view.stOpen === d.id ? null : d.id; M.store.set({}); });
  M.action('vp.toMs', (d) => { M.view.vmOpen = M.view.vmOpen || {}; M.view.vmOpen[d.id] = true; M.view.vpTab = 'plan'; M.store.set({}); requestAnimationFrame(() => { const e = document.querySelector('[data-ms="' + d.id + '"]'); if (e) e.scrollIntoView({ behavior: 'smooth', block: 'center' }); }); });
  M.action('vp.status', (d) => { M.view.stOpen = null; const p = proj(d.id), was = p.status; M.store.set(() => { p.status = d.s; if (d.s !== 'active') p.focus = false; p.log.unshift(['Dec 17', d.s === 'active' ? 'picked back up' : 'marked ' + d.s]); }); M.toast(`${p.title} · ${d.s}`, () => M.store.set(() => { p.status = was; p.log.shift(); })); });
  M.action('vp.focus', (d) => { const p = proj(d.id); M.store.set(() => { p.focus = !p.focus; if (p.focus) p.status = 'active'; }); M.toast(p.focus ? 'In focus' : 'Out of focus'); });
  M.action('vp.sprint', (d) => { const p = proj(d.id); M.store.set(() => { p.sprint = { on: true, start: 'Dec 17', day: 1, len: 30, checkin: true, checks: [], today: false }; p.log.unshift(['Dec 17', 'started a 30-day sprint']); }); M.toast('Sprint started · ends Jan 15'); });
  M.action('vp.sprintEnd', (d) => { const p = proj(d.id), old = p.sprint; M.store.set(() => { p.sprint = { on: false }; }); M.toast('Sprint ended', () => M.store.set(() => { p.sprint = old; })); });
  M.action('vp.archive', (d) => { const p = proj(d.id); M.sheet.close(); M.store.set(() => { p.archived = true; p.focus = false; }); M.route('/vision/projects'); M.toast(`${p.title} archived`, () => M.store.set(() => { p.archived = false; })); });
  M.action('vp.delete', (d) => { const p = proj(d.id); M.confirmDanger({ title: `Delete ${p.title}?`, body: 'Its milestones and notes links go with it.', label: 'Delete project', onConfirm: () => { const s = S(), i = s.projects.indexOf(p); M.store.set(() => { s.projects.splice(i, 1); }); M.route('/vision/projects'); M.toast(`${p.title} deleted`, () => M.store.set(() => { s.projects.splice(i, 0, p); })); } }); });
  M.action('vp.sprintEndAsk', (d) => M.confirmDanger({ title: 'End this sprint?', body: 'The check-ins so far stay in the log.', label: 'End sprint', onConfirm: () => M.act('vp.sprintEnd', d) }));
  M.action('vp.checkin', (d) => { const p = proj(d.id); M.flash('ci:' + p.id); M.store.set(() => { p.sprint.today = !p.sprint.today; }); });
  M.action('vp.venue', (d) => { const p = proj(d.p); M.store.set(() => { p.venues.forEach((v) => { v.fav = v.id === d.id; }); }); M.toast((p.venues.find((v) => v.id === d.id) || {}).name + ' is your first choice'); });
  M.action('vp.link', () => M.toast('Pick a file, a link or a Library item to attach'));

  /* ---------------- project edit + new */
  /** parseDue('Mar 31' | 'by march' | 'June 30' | 'may') -> {label, iso} */
  const MON = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
  const MONL = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const MONS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const BASE = new Date(2026, 11, 17);
  const isoOf = (dt) => `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, '0')}-${String(dt.getDate()).padStart(2, '0')}`;
  const outOf = (dt, monthOnly) => ({ label: monthOnly ? MONL[dt.getMonth()] : `${MONS[dt.getMonth()]} ${dt.getDate()}`, iso: isoOf(dt), full: `${MONS[dt.getMonth()]} ${dt.getDate()}, ${dt.getFullYear()}` });
  /** parseDue('June' | 'mar 31' | 'by march' | 'next friday' | 'tomorrow' | 'in 3 weeks' | '2027-06-30') -> {label, iso, full} | null */
  const parseDue = (txt) => {
    let t = (txt || '').toLowerCase().trim().replace(/^(by|on|before)\s+/, '').replace(/,/g, ''); if (!t) return null;
    let m = t.match(/^(\d{4})-(\d{2})-(\d{2})$/); if (m) return outOf(new Date(+m[1], +m[2] - 1, +m[3]));
    if (t === 'today') return outOf(new Date(BASE));
    if (t === 'tomorrow') return outOf(new Date(2026, 11, 18));
    m = t.match(/^in (\d+|a|an|one|two|three) (day|week|month)s?$/);
    if (m) { const n = { a: 1, an: 1, one: 1, two: 2, three: 3 }[m[1]] || +m[1], dt = new Date(BASE); if (m[2] === 'day') dt.setDate(dt.getDate() + n); else if (m[2] === 'week') dt.setDate(dt.getDate() + 7 * n); else dt.setMonth(dt.getMonth() + n); return outOf(dt); }
    m = t.match(/^(next |this )?(mon|tue|wed|thu|fri|sat|sun)[a-z]*$/);
    if (m) { const want = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'].indexOf(m[2]), dt = new Date(BASE); let add = (want - dt.getDay() + 7) % 7 || 7; if (m[1] === 'next ' && add < 7) add += 0; dt.setDate(dt.getDate() + add); return outOf(dt); }
    m = t.match(/^(end of )?([a-z]+)\.?\s*(\d{1,2})?(?:st|nd|rd|th)?\s*(\d{4})?$/);
    if (m) { const mo = MON.indexOf(m[2].slice(0, 3)); if (mo < 0) return null; const y = m[4] ? +m[4] : mo === 11 ? 2026 : 2027, last = new Date(y, mo + 1, 0).getDate(); return outOf(new Date(y, mo, m[3] ? Math.min(+m[3], last) : last), !m[3]); }
    m = t.match(/^(\d{1,2})[/.](\d{1,2})(?:[/.](\d{2,4}))?$/);
    if (m) { const mo = +m[1] - 1, y = m[3] ? (+m[3] < 100 ? 2000 + +m[3] : +m[3]) : mo === 11 ? 2026 : 2027; return outOf(new Date(y, mo, +m[2])); }
    return null;
  };
  const radios = (name, opts, cur) => `<span class="vseg">${opts.map(([v, l]) => `<label><input type="radio" name="${name}" value="${v}" ${v === cur ? 'checked' : ''}/><span>${l}</span></label>`).join('')}</span>`;
  /** areaPick(cur) — area chips that wrap; × clears the chosen one; "+ New area" types a new one in place */
  const areaPick = (cur) => { if (M.view.apSel !== undefined) cur = M.view.apSel; return `<div class="ap"><input type="hidden" name="areaId" value="${esc(cur || '')}"/>${areasLive().map((a) => apChip(a, a.id === cur)).join('')}<button type="button" class="chip ap-new" data-action="ap.new">${U.icon('plus', 11)}New area</button></div>`; };
  const apChip = (a, on) => `<button type="button" class="${cx('chip', 'ap-c', on && 'chip--on')}" data-action="ap.pick" data-id="${a.id}">${esc(a.name)}<span class="ap-x" aria-label="Clear area">${U.icon('close', 10)}</span></button>`;
  M.action('ap.pick', (d, el) => { const box = el.closest('.ap'), h = box.querySelector('input[name=areaId]'), on = h.value === d.id; box.querySelectorAll('.ap-c').forEach((c) => c.classList.remove('chip--on')); h.value = on ? '' : d.id; M.view.apSel = h.value; if (!on) el.classList.add('chip--on'); });
  M.action('ap.new', (d, el) => { const w = document.createElement('span'); w.className = 'ap-newf'; w.innerHTML = `<input class="vin ap-in" placeholder="Area name" aria-label="New area name"/><button type="button" class="btn btn-sm btn-dark" data-action="ap.make">Add</button>`; el.replaceWith(w); w.querySelector('input').focus(); });
  M.action('ap.make', (d, el) => {
    const w = el.closest('.ap-newf'), box = el.closest('.ap'), v = w.querySelector('input').value.trim(); if (!v) { w.querySelector('input').focus(); return; }
    const s = S(); let a = (s.areaList || []).find((x) => x.name.toLowerCase() === v.toLowerCase());
    if (a) a.archived = false; else { a = { id: 'ar-' + M.uid(), name: v, order: areasLive().length }; s.areaList.push(a); }
    syncAreas(s);
    box.querySelectorAll('.ap-c').forEach((c) => c.classList.remove('chip--on'));
    const t = document.createElement('span'); t.innerHTML = apChip(a, true); w.before(t.firstChild); box.querySelector('input[name=areaId]').value = a.id; M.view.apSel = a.id;
    const nb = document.createElement('span'); nb.innerHTML = `<button type="button" class="chip ap-new" data-action="ap.new">${U.icon('plus', 11)}New area</button>`; w.replaceWith(nb.firstChild);
    M.toast(`${v} added to your areas`);
  });
  document.addEventListener('keydown', (e) => { const i = e.target.closest && e.target.closest('.ap-in, .dl-in'); if (!i || e.key !== 'Enter') return; e.preventDefault(); if (i.classList.contains('ap-in')) M.act('ap.make', {}, i.parentNode.querySelector('button')); else i.blur(); });

  /** dueField(key, iso) — the shared date picker. Typed month-only ("June") means the end of that month and keeps "June" as the label. */
  M.view.dueLabel = M.view.dueLabel || {};
  const dueField = (key, iso, o) => { const html = U.datePicker(key, Object.assign({ value: iso || null, none: false, quick: false }, o || {})), st = M.view.pv[key]; return `<div class="due-f">${html}${st && st.value ? `<button type="button" class="btn btn-link due-clear" data-action="due.clear" data-k="${key}">Clear</button>` : ''}</div>`; };
  M.action('due.clear', (d) => { const st = M.view.pv[d.k]; if (!st) return; st.value = null; st.err = false; st.text = ''; M.view.dueLabel[d.k] = null; M.renderSheet(); });
  const dueInit = (key, iso, label) => { M.pvReset(key, { value: iso || null, month: (iso || '2027-01-01').slice(0, 7) + '-01', open: false, text: '', err: false }); M.view.dueLabel[key] = iso && label ? { iso, label } : null; };
  const monthOnly = (el) => { const r = parseDue(el.value); if (r && /^[A-Z][a-z]+$/.test(r.label) && MONL.includes(r.label)) { M.view.dueLabel[el.dataset.pkDate] = { iso: r.iso, label: r.label }; const k = el.dataset.pkDate; el.value = r.iso; setTimeout(() => { const st = M.view.pv[k]; if (st && !st.err) { st.value = r.iso; st.month = r.iso.slice(0, 7) + '-01'; st.text = ''; } const i = document.querySelector(`[data-pk-date="${k}"]`); if (i) i.value = ''; M.renderSheet(); }, 0); } };
  document.addEventListener('change', (e) => { const el = e.target.closest && e.target.closest('[data-pk-date]'); if (el && /^(vp|np|me)-due$/.test(el.dataset.pkDate)) monthOnly(el); }, true);
  document.addEventListener('keydown', (e) => { const el = e.target.closest && e.target.closest('[data-pk-date]'); if (el && e.key === 'Enter' && /^(vp|np|me)-due$/.test(el.dataset.pkDate)) monthOnly(el); }, true);
  /** dueOf(key) → {label, iso, full} | null, or false when the typed text could not be read (the old value stays) */
  const dueOf = (key) => { const st = M.view.pv[key]; if (st && st.err) return false; const v = M.pvValue(key); if (!v) return null; const r = parseDue(v), L = M.view.dueLabel[key]; return L && L.iso === v ? Object.assign(r, { label: L.label }) : r; };
  /** stepper(name, value, {min, max, step, fmt}) — on-theme − value + instead of native spinners */
  const stepper = (name, v, o) => { o = o || {}; return `<span class="vstep" data-min="${o.min ?? 0}" data-max="${o.max ?? 9999}" data-step="${o.step || 1}" data-fmt="${o.fmt || ''}"><button type="button" class="vstep-b" data-action="vstep" data-dir="-1" aria-label="Less">−</button><input type="hidden" name="${name}" value="${v}"/><b class="vstep-v num">${o.fmt === 'time' ? M.fmtH(+v, true) : v}</b><button type="button" class="vstep-b" data-action="vstep" data-dir="1" aria-label="More">+</button></span>`; };
  M.action('vstep', (d, el) => { const w = el.closest('.vstep'), i = w.querySelector('input'), st = +w.dataset.step; let v = Math.round((+i.value + st * +d.dir) * 100) / 100; v = M.clamp(v, +w.dataset.min, +w.dataset.max); i.value = v; if (M.view.re && el.closest('[data-submit="re.save"]') && i.name === 'h') M.view.re.h = v; w.querySelector('.vstep-v').textContent = w.dataset.fmt === 'time' ? M.fmtH(v, true) : v; if (i.dataset.ct) i.dispatchEvent(new Event('input', { bubbles: true })); });
  /** need(form, field, hint) — highlight a required field with a short hint */
  const need = (form, sel, hint) => { const el = form && form.querySelector(sel); if (!el) return; el.classList.add('ct-need'); el.focus(); let h = el.parentNode.querySelector('.v-hint'); if (!h) { h = document.createElement('span'); h.className = 'v-hint'; el.after(h); } h.textContent = hint; el.addEventListener('input', () => { el.classList.remove('ct-need'); h.remove(); }, { once: true }); };
  const fmtISO = (iso) => { const [y, m, d] = iso.split('-').map(Number); return new Date(y, m - 1, d).toLocaleDateString('en-US', { month: 'short', day: 'numeric' }); };
  const areaRadios = (cur) => `<span class="vseg vseg-clear">${areasLive().map((a) => `<label><input type="radio" name="areaId" value="${a.id}" ${a.id === cur ? 'checked' : ''}/><span>${esc(a.name)}</span></label>`).join('')}</span>`;
  /* tapping the chosen area again clears it */
  document.addEventListener('mousedown', (e) => { const l = e.target.closest('.vseg-clear label'); if (!l) return; const i = l.querySelector('input'); i.dataset.was = i.checked ? '1' : ''; });
  document.addEventListener('click', (e) => { const i = e.target.closest('.vseg-clear input'); if (i && i.dataset.was === '1') { i.checked = false; i.dataset.was = ''; } });
  M.registerSheet('project-edit', {
    size: 'md',
    init(d) { const p = proj(d.id) || {}; M.view.apSel = undefined; dueInit('vp-due', p.due, p.deadline); },
    render(d, ctx) {
      const p = proj(d.id) || {};
      return `<h2 class="ttl sheet-title">Edit project</h2>
<form class="vform" data-submit="vp.save"><input type="hidden" name="id" value="${esc(p.id)}"/>
<label class="vf-f"><span class="k">Title</span><input name="title" class="vin ttl" value="${esc(p.title)}" ${d.focus ? '' : 'autofocus'}/></label>
<div class="vf-row"><div class="vf-f"><span class="k">Deadline</span>${dueField('vp-due', p.due, { open: d.focus === 'due' })}</div><div class="vf-f"><span class="k">How firm?</span>${radios('kind', [['soft', 'Soft'], ['hard', 'Hard']], p.deadlineKind || 'soft')}</div></div>

<div class="vf-f"><span class="k">Status</span>${radios('status', STATUSES.map((s) => [s, s[0].toUpperCase() + s.slice(1)]), p.status)}</div>
<div class="vf-f"><span class="k">Area</span>${areaPick(p.areaId)}</div><div class="vf-row"><label class="vf-tog"><input type="checkbox" name="focus" ${p.focus ? 'checked' : ''}/><span class="vtog"></span>In focus</label></div>
<label class="vf-f"><span class="k">Why</span><textarea name="why" class="vin" rows="2" placeholder="why does this matter?" ${d.focus === 'why' ? 'autofocus' : ''}>${esc(p.why || '')}</textarea></label>
<label class="vf-f"><span class="k">Done means</span><textarea name="doneMeans" class="vin" rows="2" placeholder="what does done look like?" ${d.focus === 'doneMeans' ? 'autofocus' : ''}>${esc(p.doneMeans || '')}</textarea></label>
${d.focus === 'ms' ? `<label class="vf-f"><span class="k">First milestone</span><input name="ms" class="vin" placeholder="e.g. outline act two" autofocus/></label>` : ''}
<div class="sheet-acts"><button class="btn btn-dark">Save</button><button type="button" class="btn btn-ghost" data-close-sheet>Cancel</button><span class="vf-sp"></span>${U.btn('Archive', { action: 'vp.archive', data: { id: p.id }, kind: 'link' })}${U.btn('Delete', { action: 'vp.delete', data: { id: p.id }, kind: 'danger' })}</div></form>`;
    },
  });
  M.action('vp.save', (d, form) => {
    const p = proj(d.id); if (!p) return;
    if (!(d.title || '').trim()) { need(form, '[name=title]', 'A project needs a name'); return; }
    if (dueOf('vp-due') === false) { need(form, '[data-pk-date]', 'Try “June 30” or “next friday”. Your deadline is unchanged.'); return; }
    M.store.set(() => {
      const tx = (v) => String(v == null ? '' : v).trim(); p.title = tx(d.title) || p.title; p.deadlineKind = d.kind || p.deadlineKind || 'soft'; p.status = d.status || p.status; p.focus = !!d.focus; p.why = tx(d.why); p.doneMeans = tx(d.doneMeans);
      setArea(p, d.areaId || null);
      { const dl = dueOf('vp-due'); p.due = dl ? dl.iso : null; if (dl) p.deadline = dl.label; else { p.deadline = null; p.deadlineKind = null; } }
      if (d.ms && d.ms.trim()) { p.milestones.push({ id: 'm-' + M.uid(), t: d.ms.trim(), tasks: [], fresh: true }); }
      sync(p);
    });
    M.sheet.close(); M.toast('Saved');
  });
  M.view.np = M.view.np || { step: 0 };
  M.registerSheet('project-new', {
    size: 'md',
    render(d, ctx) {
      const n = M.view.np;
      if (n.step === 1) return `<span class="k">New project · 2 of 2</span><h2 class="ttl sheet-title">${esc(n.title)}</h2>
<form class="vform" data-submit="np.create"><div class="vf-row"><div class="vf-f"><span class="k">By when</span>${dueField('np-due', null)}</div><div class="vf-f"><span class="k">How firm?</span>${radios('kind', [['soft', 'Soft'], ['hard', 'Hard']], 'soft')}</div></div>
<div class="vf-f"><span class="k">Area</span>${areaPick(n.areaId)}</div>
<label class="vf-tog"><input type="checkbox" name="focus" checked/><span class="vtog"></span>Put it in focus</label>
<div class="sheet-acts"><button class="btn btn-dark">Make the project</button>${U.btn('Back', { action: 'np.back', kind: 'ghost' })}</div></form>`;
      return `<span class="k">New project</span><h2 class="ttl sheet-title">What do you want to get done?</h2>
<form class="vform" data-submit="np.next"><input name="title" class="vin ttl vin-big" placeholder="run a half marathon by may…" autofocus autocomplete="off" value="${esc(n.title || '')}"/>
<div class="vnp-tries"><span class="k">Try</span>${['plan mom\u2019s 60th by june', 'learn film photography', 'finish Player vs. Love draft'].map((x) => `<button type="button" class="chip" data-action="np.try" data-t="${x}">${x}</button>`).join('')}</div>
<div class="sheet-acts"><button class="btn btn-dark">Next</button></div></form>`;
    }
  });
  M.action('np.inArea', (d) => { M.view.np = { step: 0, areaId: d.id }; M.view.apSel = d.id; M.sheet.open('project-new', {}); });
  M.action('np.try', (d) => { M.view.np.title = d.t; M.renderSheet(); });
  M.action('np.back', () => { M.view.np.step = 0; M.renderSheet(); });
  M.action('np.next', (d, form) => { const t = (d.title || '').trim(); if (!t) { need(form, '[name=title]', 'Name it first'); return; } const m = t.match(/\bby ([a-z]+(?: \d{1,2})?)$/i), g = m && parseDue(m[1]); M.view.np = { areaId: M.view.np.areaId, step: 1, title: g ? t.replace(m[0], '').trim() : t }; M.view.apSel = M.view.np.areaId; dueInit('np-due', g ? g.iso : null, g ? g.label : null); M.renderSheet(); });
  M.action('np.create', (d, form) => {
    if (dueOf('np-due') === false) { need(form, '[data-pk-date]', 'Try “June 30” or “next friday”'); return; }
    const n = M.view.np, id = 'p-' + M.uid(), dl = dueOf('np-due');
    M.store.set((s) => { s.projects.push({ id, title: n.title, areaId: d.areaId || null, area: null, status: 'active', focus: !!d.focus, deadline: dl ? dl.label : null, deadlineKind: dl ? d.kind : null, due: dl ? dl.iso : null, why: '', doneMeans: '', milestones: [], typed: '', links: [], linked: [], sprint: { on: false }, log: [['Dec 17', 'project started']] }); });
    syncAreas(S()); M.view.np = { step: 0 }; M.sheet.close(); M.route('/vision/project', { id }); M.toast('Project made · fill in what helps');
  });

  /* ---------------- milestone editor */
  const msOf = (pid, id) => { const p = proj(pid); return [p, p && (p.milestones || []).find((m) => m.id === id)]; };
  M.registerSheet('milestone-edit', {
    size: 'sm',
    init(d) { const [, m] = msOf(d.p, d.id); dueInit('me-due', m && m.due); },
    render(d) {
      const [p, m] = msOf(d.p, d.id); if (!m) return '<h2 class="ttl sheet-title">Not found</h2>';
      const i = p.milestones.indexOf(m);
      return `<span class="k">${esc(p.title)} · milestone ${i + 1} of ${p.milestones.length}</span><h2 class="ttl sheet-title">Edit milestone</h2>
<form class="vform" data-submit="me.save"><input type="hidden" name="p" value="${p.id}"/><input type="hidden" name="id" value="${m.id}"/>
<label class="vf-f"><span class="k">Name</span><input name="t" class="vin ttl" value="${esc(m.t)}" autofocus/></label>
<div class="vf-f"><span class="k">By when</span>${dueField('me-due', m.due)}</div>
<div class="vf-f"><span class="k">How firm?</span>${radios('kind', [['soft', 'Soft'], ['hard', 'Hard']], m.kind || 'soft')}</div>
<div class="vf-f"><span class="k">Order</span><span class="re-b">${U.btn('Earlier', { action: 'me.move', data: { p: p.id, id: m.id, dir: -1 }, kind: 'soft', size: 'sm' })}${U.btn('Later', { action: 'me.move', data: { p: p.id, id: m.id, dir: 1 }, kind: 'soft', size: 'sm' })}</span></div>
<div class="sheet-acts"><button class="btn btn-dark">Save</button><button type="button" class="btn btn-ghost" data-close-sheet>Cancel</button><span class="vf-sp"></span>${U.btn('Delete', { action: 'me.del', data: { p: p.id, id: m.id }, kind: 'danger' })}</div></form>`;
    }
  });
  M.action('me.save', (d, form) => {
    const [p, m] = msOf(d.p, d.id); if (!m) return;
    if (!(d.t || '').trim()) { need(form, '[name=t]', 'A milestone needs a name'); return; }
    if (dueOf('me-due') === false) { need(form, '[data-pk-date]', 'Try “Feb 15”. The date is unchanged.'); return; }
    const dl = dueOf('me-due');
    M.store.set(() => { m.t = d.t.trim(); m.due = dl ? dl.iso : undefined; if (!dl) delete m.due; m.kind = d.kind; });
    M.sheet.close(); M.toast('Milestone saved');
  });
  M.action('me.move', (d) => { const [p, m] = msOf(d.p, d.id), i = p.milestones.indexOf(m), j = i + +d.dir; if (j < 0 || j >= p.milestones.length) return; M.store.set(() => { [p.milestones[i], p.milestones[j]] = [p.milestones[j], p.milestones[i]]; }); M.renderSheet(); });
  M.action('me.del', (d) => { const [p, m] = msOf(d.p, d.id); M.confirmDanger({ title: `Delete ${m.t}?`, body: `Its ${(m.tasks || []).length} tasks go with it.`, label: 'Delete milestone', onConfirm: () => { const i = p.milestones.indexOf(m); M.store.set(() => { p.milestones.splice(i, 1); }); M.toast(`${m.t} deleted`, () => M.store.set(() => { p.milestones.splice(i, 0, m); })); } }); });

  /* ---------------- Mira's milestone suggestions */
  const SUGG = {
    'p-pvl': ['finish the act two outline', 'draft chapters 4 to 8', 'midpoint: the fake date goes real', 'draft chapters 9 to 14', 'first full read-through'],
    'p-club': ['pick a date for the first event', 'founding member welcome kit', 'second event: supper club'],
    'p-stars': ['send act one to a first reader', 'title and cover sketch'],
    'p-dj': ['learn beatmatching by ear', 'one 30-minute mix', 'play a friend\u2019s party']
  };
  M.registerSheet('milestone-suggest', {
    size: 'md',
    render(d, ctx) {
      const p = proj(d.id), list = SUGG[d.id] || ['define what done looks like', 'first small win', 'halfway check', 'finish line'];
      M.view.ms = M.view.ms || {}; const sel = M.view.ms[d.id] || list.map(() => true); M.view.ms[d.id] = sel;
      return `<div class="vms-sh">${U.orb(30, 'breathe')}<div><h2 class="ttl sheet-title">Milestones for ${esc(p.title)}</h2></div></div>
<div class="vsug">${list.map((t, i) => `<div class="${cx('vsug-r', sel[i] && 'on')}" style="animation-delay:${(0.1 + i * 0.12).toFixed(2)}s"><span class="vsug-n num">${i + 1}</span><input class="vsug-t hand" value="${esc((M.view.msTxt || {})[d.id + i] || t)}" data-input="ms.txt" data-k="${d.id + i}" aria-label="Milestone ${i + 1}"/><button type="button" class="vsug-c" data-action="ms.pick" data-id="${d.id}" data-i="${i}" aria-label="${sel[i] ? 'Leave out' : 'Keep'}">${sel[i] ? U.icon('check', 14) : ''}</button></div>`).join('')}</div>
<div class="sheet-acts">${U.btn(`Add ${sel.filter(Boolean).length}`, { action: 'ms.add', data: { id: d.id }, kind: 'dark' })}${U.btn('Not now', { kind: 'ghost', action: 'ms.cancel' })}</div>`;
    }
  });
  M.action('ms.pick', (d) => { const s = M.view.ms[d.id]; s[+d.i] = !s[+d.i]; M.renderSheet(); });
  document.addEventListener('input', (e) => { const i = e.target.closest && e.target.closest('[data-input="ms.txt"]'); if (i) { M.view.msTxt = M.view.msTxt || {}; M.view.msTxt[i.dataset.k] = i.value; } });
  M.action('ms.cancel', () => M.sheet.close());
  M.action('ms.add', (d) => {
    const p = proj(d.id), list = SUGG[d.id] || ['define what done looks like', 'first small win', 'halfway check', 'finish line'], sel = M.view.ms[d.id];
    const add = list.map((t, i) => [(M.view.msTxt || {})[d.id + i] || t, i]).filter(([, i]) => sel[i]).map(([t]) => ({ id: 'm-' + M.uid(), t, tasks: [], fresh: true }));
    M.sheet.close(); M.store.set(() => { p.milestones.push(...add); p.log.unshift(['Dec 17', `${add.length} milestones from Mira`]); sync(p); });
    M.toast(`${add.length} milestones added`, () => M.store.set(() => { p.milestones = p.milestones.filter((m) => !add.includes(m)); p.log.shift(); }));
    setTimeout(() => add.forEach((m) => { m.fresh = false; }), 1500);
  });

  /* ================================================================ Area page */
  const fmtISO0 = (iso) => { const [y, m, d] = iso.split('-').map(Number); return new Date(y, m - 1, d).toLocaleDateString('en-US', { month: 'short', day: 'numeric' }); };
  function areaPage(ctx) {
    const s = ctx.state, a = areaById(ctx.params.id) || areasLive()[0]; if (!a) return placeTabs();
    syncAreas(s);
    const ps = s.projects.filter((p) => p.areaId === a.id), ids = ps.map((p) => p.id);
    const nexts = ps.filter((p) => p.status === 'active').map((p) => { const n = nextOf(p); return n ? { k: 'next', t: tTitle(n.t), p, task: n.t } : null; }).filter(Boolean);
    const dls = M.sel.deadlines('2026-12-17').filter((x) => ids.includes(x.project)).slice(0, 5);
    const loose = s.anytime.filter((x) => x.areaId === a.id), notes = s.notes.filter((n) => n.areaId === a.id);
    const head = `<header class="vh ar-h">${ctx.isPhone ? '' : `<button class="vback" data-action="vn.tab" data-id="areas">${U.icon('chevL', 14)}Areas</button>`}<div class="vh-row"><div class="vh-l"><input class="ttl vh-t ar-name" value="${esc(a.name)}" data-area-name="${a.id}" aria-label="Area name" spellcheck="false"/><div class="vh-meta"><span class="meta">${ps.length} ${ps.length === 1 ? 'project' : 'projects'}${loose.length ? ` · ${loose.length} ${loose.length === 1 ? 'task' : 'tasks'}` : ''}</span>${U.btn('New project', { action: 'np.inArea', data: { id: a.id }, kind: 'dark', size: 'sm', icon: 'plus' })}${U.btn('Edit areas', { sheet: 'area-edit', kind: 'ghost', size: 'sm' })}</div></div></div></header>`;
    const projects = `<section class="card vcard ar-p">${U.head('Projects', ps.length ? String(ps.length) : '')}${ps.length ? `<div class="ar-rows">${ps.map((p, i) => indexRow(p, ctx, i, i + 1)).join('')}</div>` : ''}<button class="vprompt sm" data-action="np.inArea" data-id="${a.id}">${U.icon('plus', 12)}<span>add a project</span></button></section>`;
    const up = nexts.length || dls.length ? `<section class="card vcard ar-up">${U.head('Coming up')}${nexts.map((x) => `<div class="vlk">${U.check(tDone(x.task), { action: 'vp.task', data: { p: x.p.id, t: x.task.id }, size: 18, flash: M.flashed('vt:' + x.task.id) })}<span class="vlk-t">${esc(x.t)}</span><button class="meta ar-pl" data-route="/vision/project" data-p-id="${x.p.id}">${esc(x.p.title)}</button></div>`).join('')}${dls.map((x) => `<div class="vlk"><span class="vlk-g">${x.kind === 'hard' ? '<i class="vdl-dot"></i>' : U.glyph(x.kind === 'task' ? 'task' : 'event', 10)}</span><span class="vlk-t">${esc(x.kind === 'hard' || x.kind === 'soft' ? x.title : x.title)}</span><span class="meta">${fmtISO(x.date)}</span></div>`).join('')}</section>` : '';
    const lt = loose.length ? `<section class="card vcard ar-t">${U.head('Tasks', String(loose.length))}${loose.map((x) => `<div class="${cx('trow', 'trow-sm', x.done && 'done')}">${U.check(x.done, { action: 'anytime.toggle1', data: { id: x.id }, size: 18, flash: M.flashed('a:' + x.id) })}<span class="trow-title">${esc(x.title)}</span></div>`).join('')}</section>` : '';
    const nt = notes.length ? `<section class="card vcard ar-n">${U.head('Notes', String(notes.length))}${notes.map((n) => `<button class="vnote" data-route="/library/note" data-p-id="${n.id}"><span class="vnote-t">${esc(n.title)}</span><span class="vnote-x">${esc(n.text)}</span><span class="meta">${esc(n.date)}</span></button>`).join('')}</section>` : '';
    if (ctx.isPhone) {
      const tabs = [['projects', 'Projects'], up && ['up', 'Coming up'], (lt || nt) && ['loose', 'Tasks & notes']].filter(Boolean);
      const t = tabs.find((x) => x[0] === M.view.arTab) ? M.view.arTab : 'projects';
      return placeTabs() + head + (tabs.length > 1 ? `<div class="vph-tabs">${U.seg(tabs.map(([id, label]) => ({ id, label })), t, { action: 'ar.tab', cls: 'seg-sm' })}</div>` : '') + `<div class="vstack">${t === 'up' ? up : t === 'loose' ? lt + nt : projects}</div>`;
    }
    if (ctx.isPadP) return placeTabs() + head + `<div class="vstack">${projects}${up}${lt}${nt}</div>`;
    return placeTabs() + head + `<div class="vp-grid"><div class="vcol">${projects}${lt}</div><div class="vcol">${up}${nt}</div></div>`;
  }
  M.register('/vision/area', { title: 'Area', ownTabs: true, render: areaPage, mount: dndAreas });
  M.action('ar.tab', (d) => { M.view.arTab = d.id; M.view.fresh = true; M.render(false); });
  const renameArea = (id, v) => { const a = areaById(id); v = (v || '').trim(); if (!a || !v || v === a.name) return; const old = a.name; M.store.set(() => { a.name = v; syncAreas(S()); }); M.toast(`Renamed to ${v}`, () => M.store.set(() => { a.name = old; syncAreas(S()); })); };
  document.addEventListener('change', (e) => { const i = e.target.closest('[data-area-name]'); if (i) renameArea(i.dataset.areaName, i.value); });
  document.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.closest && e.target.closest('[data-area-name]')) { e.preventDefault(); e.target.blur(); } });

  /* ---------------- area editor: add, rename, reorder (drag or arrows), archive */
  M.registerSheet('area-edit', {
    size: 'sm',
    render(d, ctx) {
      const live = areasLive(), arch = (S().areaList || []).filter((a) => a.archived);
      return `<h2 class="ttl sheet-title">Areas</h2><form class="ae-add" data-submit="ae.add"><input name="name" class="vin" placeholder="New area" ${d.add ? 'autofocus' : ''} autocomplete="off"/><button class="btn btn-dark btn-sm">Add</button></form><ol class="ae-l">${live.map((a, i) => { const n = S().projects.filter((p) => p.areaId === a.id).length; return `<li class="ae-r" draggable="${ctx.touch ? 'false' : 'true'}" data-ae="${a.id}"><span class="ae-grip" aria-hidden="true">${U.icon('dots', 14)}</span><input class="vin ae-in" value="${esc(a.name)}" data-area-name="${a.id}" aria-label="Area name"/><span class="meta ae-c">${n}</span><span class="re-b"><button type="button" class="pill-b" data-action="ae.move" data-id="${a.id}" data-dir="-1" aria-label="Move up" ${i === 0 ? 'disabled' : ''}>${U.icon('chevL', 14, 'ic up')}</button><button type="button" class="pill-b" data-action="ae.move" data-id="${a.id}" data-dir="1" aria-label="Move down" ${i === live.length - 1 ? 'disabled' : ''}>${U.icon('chevR', 14, 'ic dn')}</button></span>${U.btn('Archive', { action: 'ae.archive', data: { id: a.id }, kind: 'danger' })}</li>${M.view.aeAsk === a.id ? `<li class="ae-ask"><span>Move its ${n} ${n === 1 ? 'project' : 'projects'} to</span>${live.filter((x) => x.id !== a.id).map((x) => `<button type="button" class="chip" data-action="ae.archive" data-id="${a.id}" data-to="${x.id}">${esc(x.name)}</button>`).join('')}<button type="button" class="chip" data-action="ae.archive" data-id="${a.id}" data-to="">Leave loose</button><button type="button" class="btn-link" data-action="ae.askx">Keep ${esc(a.name)}</button></li>` : ''}`; }).join('')}</ol>

${arch.length ? `<div class="ae-arch"><span class="k">Archived</span>${arch.map((a) => `<div class="ae-ar"><span>${esc(a.name)}</span>${U.btn('Restore', { action: 'ae.restore', data: { id: a.id }, kind: 'link' })}</div>`).join('')}</div>` : ''}
<div class="sheet-acts"><button class="btn btn-ghost" data-close-sheet>Done</button></div>`;
    },
    mount(el) {
      let drag = null;
      el.addEventListener('dragstart', (e) => { const r = e.target.closest('[data-ae]'); if (r) { drag = r.dataset.ae; r.classList.add('dragging'); } });
      el.addEventListener('dragover', (e) => { if (drag && e.target.closest('[data-ae]')) e.preventDefault(); });
      el.addEventListener('drop', (e) => { const r = e.target.closest('[data-ae]'); if (!r || !drag) return; e.preventDefault(); const live = areasLive(), from = live.findIndex((a) => a.id === drag), to = live.findIndex((a) => a.id === r.dataset.ae); drag = null; if (from < 0 || to < 0 || from === to) { M.renderSheet(); return; } const [m] = live.splice(from, 1); live.splice(to, 0, m); M.store.set(() => { live.forEach((a, i) => { a.order = i; }); syncAreas(S()); }); M.renderSheet(); });
      el.addEventListener('dragend', () => { drag = null; el.querySelectorAll('.dragging').forEach((x) => x.classList.remove('dragging')); });
    }
  });
  M.action('ae.add', (d) => { const v = (d.name || '').trim(); if (!v) return; const s = S(); M.store.set(() => { s.areaList.push({ id: 'ar-' + M.uid(), name: v, order: areasLive().length }); syncAreas(s); }); M.renderSheet(); M.toast(`${v} added`); });
  M.action('ae.move', (d) => { const live = areasLive(), i = live.findIndex((a) => a.id === d.id), j = i + +d.dir; if (j < 0 || j >= live.length) return; [live[i], live[j]] = [live[j], live[i]]; M.store.set(() => { live.forEach((a, k) => { a.order = k; }); syncAreas(S()); }); M.renderSheet(); });
  M.action('ae.archive0', (d) => { const a = areaById(d.id); M.store.set(() => { a.archived = true; syncAreas(S()); }); M.renderSheet(); M.toast(`${a.name} archived`, () => { M.store.set(() => { a.archived = false; syncAreas(S()); }); M.renderSheet(); }); });
  M.action('ae.archive', (d, el) => {
    const a = areaById(d.id), ps = S().projects.filter((p) => p.areaId === a.id);
    if (!ps.length || d.to !== undefined) {
      const moved = ps.map((p) => [p, p.areaId]);
      M.store.set(() => { if (d.to !== undefined) ps.forEach((p) => { p.areaId = d.to || null; }); a.archived = true; syncAreas(S()); }); M.view.aeAsk = null; M.renderSheet();
      M.toast(`${a.name} archived`, () => { M.store.set(() => { a.archived = false; moved.forEach(([p, w]) => { p.areaId = w; }); syncAreas(S()); }); M.renderSheet(); });
      return;
    }
    M.view.aeAsk = a.id; M.renderSheet();
  });
  M.action('ae.askx', () => { M.view.aeAsk = null; M.renderSheet(); });
  M.action('ae.restore', (d) => { const a = areaById(d.id); M.store.set(() => { a.archived = false; a.order = areasLive().length; syncAreas(S()); }); M.renderSheet(); });

  /* ================================================================ Habits */
  M.view.vhSpan = M.view.vhSpan || 'today';
  M.view.vhTab = M.view.vhTab || 'habits';
  const RH = (h) => h.kind === 'week' ? `${h.per} times a week` : h.kind === 'month' ? `${h.per} times a month` : h.kind === 'amount' ? `${h.amount.toLocaleString()} ${h.unit} a day` : h.days && h.days.length === 7 ? (h.via ? 'every morning' : 'every day') : (h.days || []).map((i) => DOW[i]).join(' · ');
  const HS = (h, r) => M.sel.habitStats(h, r);
  const due = (h, d) => h.kind !== 'days' || h.days.includes(dowOf(d));
  /** dayVal(h, s, d) -> 1 met, 0 missed or open, null not due, undefined future — from the shared habit log */
  const dayVal = (h, s, d) => { const st = M.sel.habitDay(h, d).state; return st === 'done' ? 1 : st === 'off' ? null : st === 'future' ? undefined : 0; };
  const fmtV = (h, v) => (h.unit === 'steps' ? (v / 1000).toFixed(1) + 'k' : v);
  /** progress for the span, all read from M.sel.habitStats: {pct, big, sub, done, rest} */
  const span = (h, s, sp) => {
    const t = HS(h, 'today'), w = HS(h, 'week'), mo = HS(h, 'month'), doneT = t.todayState === 'done';
    if (sp === 'today') {
      if (h.kind === 'amount') return { pct: t.pct, big: fmtV(h, t.value), sub: t.sub, done: doneT };
      if (h.kind === 'week') return { pct: w.done / h.per, big: `${w.done}/${h.per}`, sub: doneT ? 'done today' : 'this week', done: doneT };
      if (h.kind === 'month') return { pct: mo.done / h.per, big: `${mo.done}/${h.per}`, sub: doneT ? 'done today' : 'this month', done: doneT };
      if (!M.sel.habitDueToday(h)) { const nx = h.days.find((x) => x > 3); return { pct: 0, big: '', sub: 'rest day · next ' + DOW[nx != null ? nx : h.days[0]], done: false, rest: true }; }
      return { pct: doneT ? 1 : 0, big: '', sub: doneT ? 'done today' : h.via ? 'in your ' + h.via : 'not yet today', done: doneT };
    }
    if (sp === 'week') {
      if (h.kind === 'month') return { pct: mo.done / h.per, big: `${mo.done}/${h.per}`, sub: 'this month', done: mo.done >= h.per };
      const of = h.kind === 'week' ? h.per : h.kind === 'days' ? h.days.length : 7;
      return { pct: w.done / of, big: `${w.done}/${of}`, sub: w.done >= of ? 'week met' : `${of - w.done} left this week`, done: w.done >= of };
    }
    if (h.kind === 'month') return { pct: mo.done / h.per, big: `${mo.done}/${h.per}`, sub: mo.done >= h.per ? 'month met' : `${h.per - mo.done} more by Dec 31`, done: mo.done >= h.per };
    if (h.kind === 'week') return { pct: mo.done / mo.due, big: `${mo.done}`, sub: 'sessions in December', done: false };
    return { pct: mo.done / Math.max(1, mo.due), big: `${mo.done}`, sub: `of ${mo.due} days${h.kind === 'amount' ? ' at ' + (h.unit === 'steps' ? '15k' : h.amount + ' ' + h.unit) : ''}`, done: false };
  };
  const streak = (h) => { const t = HS(h, 'today'); return [t.streak, t.streakLabel.replace(/^\d+ /, '')]; };
  const weekStrip = (h, s, ctx) => `<span class="vws">${DOW.map((dn, i) => { const d = 14 + i, v = d <= 17 ? dayVal(h, s, d) : (due(h, d) ? undefined : null); const prev = i > 0 && 14 + i - 1 <= 17 && dayVal(h, s, d - 1) === 1, nxt = d + 1 <= 17 && dayVal(h, s, d + 1) === 1; return `<span class="${cx('vws-d', v === 1 && 'met', v === 1 && prev && 'jl', v === 1 && nxt && 'jr', v === null && 'off', d === 17 && 'today', d > 17 && 'fut')}" style="${ctx.fresh && v === 1 ? `animation-delay:${(0.2 + i * 0.07).toFixed(2)}s` : ''}"><b>${dn[0]}</b></span>`; }).join('')}</span>`;
  /** month line: a ruled line with the highlighter running under the days met; amount habits get their daily line */
  const monthLine = (h, s, ctx, big) => {
    const W = 300, Hh = big ? 70 : 40;
    let runs = '', d0 = null;
    for (let d = 1; d <= 18; d++) { const v = d <= 17 ? dayVal(h, s, d) : 0; const on = v === 1 || (v === null && d0 !== null && d < 17 && dayVal(h, s, d + 1) === 1); if (on && d0 === null) d0 = d; if (!on && d0 !== null) { runs += `<i style="left:${((d0 - 1) / 31 * 100).toFixed(2)}%;width:${((d - d0) / 31 * 100).toFixed(2)}%"></i>`; d0 = null; } }
    return `<span class="vmr ${big ? 'big' : ''}"><span class="vmr-runs ${fresh(ctx, 'grow')}">${runs}</span><span class="vmr-today" style="left:${(16.5 / 31 * 100).toFixed(2)}%"></span><span class="vmr-lab"><b>1</b><b>8</b><b>15</b><b>22</b><b>31</b></span></span>`;
  };
  const logBtn = (h, ctx, p) => {
    if (h.id === 'h-steps') return U.btn('Walk at 5:30', { action: 'vh.walk', kind: 'soft', size: 'sm' });
    if (h.id === 'h-reading') return U.btn('+10 pages', { action: 'tracker.pages', kind: 'soft', size: 'sm' });
    if (p.rest) return `<span class="meta">${esc(p.sub)}</span>`;
    return '';
  };
  function habitWidget(h, ctx, i) {
    const s = ctx.state, sp = M.view.vhSpan, p = span(h, s, sp), t = span(h, s, 'today'), fl = M.flashed('h:' + h.id), [sk, sku] = streak(h);
    const canTick = h.kind !== 'amount' && !t.rest;
    const center = sp === 'today' && h.kind !== 'amount' && h.kind !== 'week' && h.kind !== 'month' ? '' : `<span class="num">${p.big}</span>`;
    const ringEl = ring(p.pct, ctx.isPhone ? 58 : 74, { sw: 6, grow: ctx.fresh, done: sp === 'today' && canTick && t.done && !center, flash: fl, center });
    const viz = sp === 'week' ? weekStrip(h, s, ctx) : sp === 'month' ? monthLine(h, s, ctx) : '';
const live = t.rest ? `<div class="hw-viz">${weekStrip(h, s, ctx)}</div>`
      : !canTick ? `<div class="hw-viz hw-act">${logBtn(h, ctx, t)}${bar(t.pct, ctx, 'hw-bar')}</div>`
        : t.done ? `<div class="hw-viz hw-act"><span class="hw-done">${U.doneAt(h.doneAt || '7:04')}</span><button class="btn-link hw-undo" data-action="vh.log" data-id="${h.id}">Undo</button></div>`
          : `<div class="hw-viz hw-act">${U.btn(h.kind === 'days' ? 'Log it' : 'Log one', { action: 'vh.log', data: { id: h.id }, kind: 'soft', size: 'sm', icon: 'check' })}</div>`;
    return `<article class="${cx('hw', t.done && 'met', t.rest && 'rest', fl && 'flash', fresh(ctx, 'rise'))}" style="${delay(ctx, i, 0.05)}">
<header class="hw-h"><span class="k">${esc(RH(h))}</span>${h.source === 'Apple Health' ? `<span class="hw-src">${esc(h.source)}</span>` : ''}</header>
<div class="hw-m">${canTick ? `<button class="hw-ring" data-action="vh.log" data-id="${h.id}" aria-label="Log ${esc(h.title)}">${ringEl}</button>` : `<span class="hw-ring">${ringEl}</span>`}<button class="hw-b" data-route="/vision/habit" data-p-id="${h.id}"><span class="ttl hw-t">${esc(h.title)}</span><span class="hw-s">${esc(p.sub)}</span>${sk ? `<span class="hw-sk"><svg width="10" height="12" viewBox="0 0 10 12" aria-hidden="true"><path d="M5 1c.6 2.2 3.6 3.4 3.6 6.4A3.6 3.6 0 0 1 1.4 7.6C1.4 5.8 2.8 5 3 3.4c.9.7 1.2 1.6 1.2 2.4C4.8 4.4 4.8 2.6 5 1z" fill="currentColor"/></svg><b class="num">${sk}</b> ${sku}</span>` : ''}</button></div>
${viz ? `<div class="hw-viz">${viz}</div>` : live}</article>`;
  }
  function routineWidget(r, ctx, i) {
    const n = r.steps.filter((x) => x.done).length, all = n === r.steps.length;
    return `<article class="${cx('hw', 'rw', all && 'met', fresh(ctx, 'rise'))}" style="${delay(ctx, i, 0.06, 0.3)}"><header class="hw-h"><span class="k">routine · ${esc(r.at)}</span><span class="hw-src">${r.steps.length} steps</span></header>
<div class="hw-m"><span class="hw-ring">${ring(n / r.steps.length, ctx.isPhone ? 58 : 74, { sw: 6, grow: ctx.fresh, center: `<span class="num">${n}/${r.steps.length}</span>` })}</span><button class="hw-b" data-route="/vision/habit" data-p-id="${r.id}"><span class="ttl hw-t">${esc(r.title)}</span><span class="hw-s">${all ? 'all steps done' : `next: ${esc((r.steps.find((x) => !x.done) || {}).t || '')}`}</span></button></div>
<div class="rw-steps">${r.steps.map((st, si) => `<div class="${cx('rw-s', st.done && 'done')}">${U.check(st.done, { action: 'routine.step', data: { id: r.id, i: si }, size: 18, flash: M.flashed('rt:' + r.id + si) })}<span>${esc(st.t)}</span>${st.habit ? '<em>habit</em>' : ''}</div>`).join('')}</div>
<div class="rw-f">${U.btn(all ? 'Run again' : 'Run it', { sheet: 'routine-run', data: { id: r.id }, kind: 'dark', size: 'sm' })}${U.btn('Edit', { sheet: 'routine-edit', data: { id: r.id }, kind: 'link' })}</div></article>`;
  }
  function habitsPage(ctx) {
    const s = ctx.state, sp = M.view.vhSpan;
    const ht = M.sel.habitsToday(), met = ht.done, due17 = ht.total;
    const tools = vhead(ctx, 'vh-tools', `<div class="vh-sum">${ring(met / due17, 34, { sw: 9, grow: ctx.fresh })}<span><b class="num">${met}</b> of ${due17} today</span></div>${U.seg([{ id: 'today', label: 'Today' }, { id: 'week', label: 'Week' }, { id: 'month', label: 'Month' }], sp, { action: 'vh.span', cls: ctx.isPhone ? 'seg-sm' : '' })}${ctx.isPhone ? '' : `<span class="vh-acts">${U.btn('Add a tracker', { sheet: 'tracker-library', kind: 'ghost', icon: 'plus' })}${U.btn('New habit', { sheet: 'habit-edit', kind: 'dark', icon: 'plus' })}</span>`}`);
    const habits = `<div class="hw-grid">${s.habits.map((h, i) => habitWidget(h, ctx, i)).join('')}</div>`;
    const routines = `<div class="hw-grid rw-grid">${s.routines.map((r, i) => routineWidget(r, ctx, i)).join('')}</div>`;
    const shelf = (s.habitsShelf || []).length ? `<section class="vshelf"><span class="k">Paused and archived</span>${s.habitsShelf.map((h) => `<div class="vshelf-r"><span class="vshelf-t">${esc(h.title)}</span><span class="meta">${h.state} ${h.since} · ${esc(h.note)}</span>${U.btn(h.state === 'paused' ? 'Resume' : 'Restore', { action: 'vh.resume', data: { id: h.id }, kind: 'link' })}</div>`).join('')}</section>` : '';
    const note = '';
    if (ctx.isPhone) {
      const t = M.view.vhTab;
      return tools + `<div class="vph-sub">${U.seg([{ id: 'habits', label: 'All' }, { id: 'routines', label: 'Routines' }], t, { action: 'vh.tab', cls: 'seg-sm' })}${U.btn('', { sheet: t === 'habits' ? 'habit-edit' : 'routine-edit', kind: 'dark', icon: 'plus', title: 'New', size: 'sm' })}</div>` + (t === 'habits' ? habits : routines + shelf);
    }
    return tools + (note ? `<div class="vh-note">${note}</div>` : '') + habits + `<div class="vp-sec"><h2 class="ttl vp-h">Routines</h2><span class="vp-sec-r">${U.btn('New routine', { sheet: 'routine-edit', kind: 'link', icon: 'plus' })}</span></div>` + routines + shelf;
  }
  M.register('/vision/habits', { title: 'Habits', ownTabs: true, render: habitsPage });
  M.action('vh.span', (d) => { M.view.vhSpan = d.id; M.view.fresh = true; M.render(false); });
  M.action('vh.tab', (d) => { M.view.vhTab = d.id; M.view.fresh = true; M.render(false); });
  M.action('vh.log', (d) => {
    const h = S().habits.find((x) => x.id === d.id); if (!h) return;
    M.flash('h:' + h.id);
    M.store.set(() => { h.doneToday = !h.doneToday; h.doneAt = M.fmtH(M.now() % 24); });
    if (h.doneToday) M.toast(`${h.title} · done`, () => M.act('vh.log', d));
  });
  M.action('vh.archive', (d) => { const h = S().habits.find((x) => x.id === d.id); M.confirmDanger({ title: `Archive ${h.title}?`, body: 'You can restore it from Paused and archived.', label: 'Archive', onConfirm: () => M.act('vh.pause', { id: d.id, how: 'archived' }) }); });
  M.action('vh.dtab', (d) => { M.view.hdTab = d.id; M.view.fresh = true; M.render(false); });
  M.action('vh.more', () => { M.view.hMore = !M.view.hMore; M.store.set({}); });
  M.action('vh.walk', () => { const w = S().schedule.find((x) => x.id === 's-walk'); if (w) M.act('session.toggle', { id: 's-walk' }); });
  M.action('vh.resume', (d) => { const s = S(), i = s.habitsShelf.findIndex((x) => x.id === d.id), h = s.habitsShelf[i]; M.store.set(() => { s.habitsShelf.splice(i, 1); if (h._h) { s.habits.push(h._h); return; } s.habits.push({ id: h.id, title: h.title, rhythm: h.rhythm, kind: 'days', days: [0, 1, 2, 3, 4, 5, 6], log: Array(16).fill(null), doneToday: false, prev: [] }); }); M.toast(`${h.title} is back`); });
  M.action('vh.pause', (d) => {
    const s = S(), i = s.habits.findIndex((x) => x.id === d.id), h = s.habits[i]; if (!h) return;
    M.store.set(() => { s.habits.splice(i, 1); s.habitsShelf.unshift({ id: h.id, title: h.title, rhythm: h.rhythm, state: d.how, since: 'Dec 17', note: 'all history', _h: h }); });
    M.route('/vision/habits');
    M.toast(`${h.title} ${d.how}`, () => M.store.set(() => { s.habitsShelf.shift(); s.habits.splice(i, 0, h); }));
  });

  /* ---------------- habit detail and routine detail */
  function habitDetail(ctx) {
    const s = ctx.state, id = ctx.params.id || 'h-steps';
    if (id.startsWith('r-')) return routineDetail(ctx, s.routines.find((r) => r.id === id) || s.routines[0]);
    const h = s.habits.find((x) => x.id === id) || s.habits[0];
    const t = span(h, s, 'today'), w = span(h, s, 'week'), m = span(h, s, 'month'), [sk, sku] = streak(h), fl = M.flashed('h:' + h.id);
    const canTick = h.kind !== 'amount' && !t.rest;
    const big = ctx.isPhone ? 96 : 132;
    const head = `<header class="vh hd-h"><button class="vback" data-route="/vision/habits">${U.icon('chevL', 14)}Habits</button><div class="vh-row"><div class="vh-l"><span class="k">${esc(RH(h))}</span><h1 class="ttl vh-t ${fresh(ctx, 'write')}">${esc(h.title)}</h1><div class="vh-meta"><span class="hd-sk"><svg width="12" height="15" viewBox="0 0 10 12" aria-hidden="true"><path d="M5 1c.6 2.2 3.6 3.4 3.6 6.4A3.6 3.6 0 0 1 1.4 7.6C1.4 5.8 2.8 5 3 3.4c.9.7 1.2 1.6 1.2 2.4C4.8 4.4 4.8 2.6 5 1z" fill="currentColor"/></svg><b class="num">${sk}</b> ${sku}</span>${h.source ? (h.source === 'Apple Health' ? U.chip(h.source) : '') : ''}${U.btn('Edit', { sheet: 'habit-edit', data: { id: h.id }, kind: 'ghost', size: 'sm', icon: 'pencil' })}${ctx.isPhone ? `<span class="vh-stw">${U.btn('', { action: 'vh.more', kind: 'ghost', size: 'sm', icon: 'dots', title: 'More' })}${M.view.hMore ? `<span class="vh-menu r">${U.btn('Pause', { action: 'vh.pause', data: { id: h.id, how: 'paused' }, kind: 'link', cls: 'vh-mi' })}${U.btn('Archive', { action: 'vh.archive', data: { id: h.id }, kind: 'danger', cls: 'vh-mi' })}</span>` : ''}</span>` : U.btn('Pause', { action: 'vh.pause', data: { id: h.id, how: 'paused' }, kind: 'link' }) + U.btn('Archive', { action: 'vh.archive', data: { id: h.id }, kind: 'danger' })}</div></div></div></header>`;
    const trk = h.id === 'h-steps' ? 'steps' : h.id === 'h-reading' ? 'reading' : null;
    const today = trk ? `<section class="card vcard hd-today hd-trk"><span class="k">Today</span>${U.tracker(trk, ctx, { big: true })}</section>` : `<section class="card vcard hd-today ${t.done ? 'met' : ''}"><span class="k">Today</span><div class="hd-tr">${canTick ? `<button class="hw-ring" data-action="vh.log" data-id="${h.id}">${ring(t.pct, big, { sw: 5, grow: ctx.fresh, done: t.done && h.kind === 'days', flash: fl, center: h.kind === 'days' ? '' : `<span class="num">${t.big}</span>` })}</button>` : ring(t.pct, big, { sw: 5, grow: ctx.fresh, center: `<span class="num">${t.big}</span><span class="vr-s">${h.kind === 'amount' ? 'of ' + (h.unit === 'steps' ? '15k' : h.amount) : ''}</span>` })}<div class="hd-tb"><span class="ttl hd-big">${esc(t.sub)}</span>${canTick ? (t.done ? `${U.doneAt(h.doneAt || '7:04')}<button class="btn-link" data-action="vh.log" data-id="${h.id}">Undo</button>` : U.btn('Log it', { action: 'vh.log', data: { id: h.id }, kind: 'soft', size: 'sm', icon: 'check' })) : logBtn(h, ctx, t)}</div></div></section>`;
    const week = `<section class="card vcard hd-week"><span class="k">This week</span><div class="hd-wr"><span class="num hd-n">${w.big}</span><span class="meta">${esc(w.sub)}</span></div>${weekStrip(h, s, ctx)}</section>`;
    const month = `<section class="card vcard hd-month"><span class="k">December</span><div class="hd-wr"><span class="num hd-n">${m.big}</span><span class="meta">${esc(m.sub)}${h.kind === 'amount' ? ' at ' + (h.unit === 'steps' ? '15k' : h.amount + ' ' + h.unit) : ''}</span><span class="hd-key"><i></i>met <b></b>today</span></div>${monthLine(h, s, ctx, true)}</section>`;
    const sess = h.sessions ? `<section class="card vcard hd-sess">${U.head('Sessions')}${h.sessions.map((x) => { const sc = s.schedule.find((y) => y.id === x.id) || {}; return `<div class="vlk"><button class="${cx('sch-loop', sc.done && 'done', M.flashed('s:' + x.id) && 'draw')}" data-action="session.toggle" data-id="${x.id}"><svg width="17" height="17" viewBox="0 0 16 16"><circle class="loop-fill" cx="8" cy="8" r="3.4" pathLength="100" transform="rotate(-90 8 8)"/><path d="M13 8a5 5 0 1 1-1.5-3.6M13 2.2v3h-3" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/></svg></button><span class="vlk-t">${esc(x.t)} · ${x.w}</span><span class="meta">${sc.done ? 'logged' : 'about +' + x.adds.toLocaleString()}</span></div>`; }).join('')}</section>`
      : h.source ? `<section class="card vcard hd-sess">${U.head('Source')}<p class="hd-src">${U.icon('loop', 13)} From your ${esc(h.source)}</p></section>`
        : h.via ? `<section class="card vcard hd-sess">${U.head('Part of a routine')}<button class="vlk" data-route="/vision/habit" data-p-id="r-morning"><span class="vlk-g">${U.glyph('routine', 11)}</span><span class="vlk-t">morning routine</span><span class="meta">7:00 AM · step 2</span></button></section>` : '';
    const mst = HS(h, 'month'), histRows = [['Dec', mst.done, h.kind === 'month' ? h.per : mst.due]].concat(h.prev || (M.vprev || {})[h.id] || []);
    const history = `<section class="card vcard hd-hist">${U.head('History', h.kind === 'week' ? 'weeks met' : h.kind === 'month' ? 'times each month' : 'days met')}${histRows.map(([mo, n, of], i) => `<div class="hd-hr"><span class="hd-mo">${mo}${i === 0 ? ' <em>so far</em>' : ''}</span>${bar(n / of, ctx, 'hd-bar')}<span class="num hd-hn">${n}<small>/${of}</small></span></div>`).join('')}</section>`;
    if (ctx.isPhone) { const t2 = M.view.hdTab || 'now'; return placeTabs() + head + `<div class="vph-tabs">${U.seg([{ id: 'now', label: 'Now' }, { id: 'month', label: 'December' }, { id: 'history', label: 'History' }], t2, { action: 'vh.dtab', cls: 'seg-sm' })}</div><div class="vstack">${t2 === 'now' ? today + week : t2 === 'month' ? month + sess : history}</div>`; }
    return placeTabs() + head + `<div class="hd-grid">${today}${week}<div class="hd-wide">${month}</div>${sess || ''}${history}</div>`;
  }
  function routineDetail(ctx, r) {
    const n = r.steps.filter((x) => x.done).length;
    const head = `<header class="vh hd-h"><button class="vback" data-route="/vision/habits">${U.icon('chevL', 14)}Habits</button><div class="vh-row"><div class="vh-l"><span class="k">routine · ${esc(r.at)} · ${r.when}</span><h1 class="ttl vh-t ${fresh(ctx, 'write')}">${esc(r.title)}</h1><div class="vh-meta">${U.btn(n === r.steps.length ? 'Run again' : 'Run it', { sheet: 'routine-run', data: { id: r.id }, kind: 'dark', size: 'sm' })}${U.btn('Edit steps', { sheet: 'routine-edit', data: { id: r.id }, kind: 'ghost', size: 'sm', icon: 'pencil' })}<span class="meta">${r.hist} of 17 days run in December</span></div></div><div class="vh-ring">${ring(n / r.steps.length, ctx.isPhone ? 76 : 112, { sw: 6, grow: ctx.fresh, center: `<span class="num">${n}/${r.steps.length}</span><span class="vr-s">steps today</span>` })}</div></div></header>`;
    const steps = `<section class="card vcard rd-steps">${U.head('Steps', 'in order')}<ol class="rd-ol">${r.steps.map((st, i) => `<li class="${cx('rd-s', st.done && 'done')}"><span class="rd-n num">${i + 1}</span>${U.check(st.done, { action: 'routine.step', data: { id: r.id, i }, size: 22, flash: M.flashed('rt:' + r.id + i) })}<span class="rd-t">${esc(st.t)}</span>${st.habit ? `<button class="chip" data-route="/vision/habit" data-p-id="${st.habit}">${U.glyph('habit', 9)} habit</button>` : ''}</li>`).join('')}</ol></section>`;
    const linked = r.steps.filter((x) => x.habit).map((x) => S().habits.find((h) => h.id === x.habit)).filter(Boolean);
    const lk = !linked.length ? '' : `<section class="card vcard">${U.head('Linked habits')}${linked.map((h) => `<button class="vlk" data-route="/vision/habit" data-p-id="${h.id}"><span class="vlk-g">${U.glyph('habit', 11)}</span><span class="vlk-t">${esc(h.title)}</span><span class="meta">${esc(RH(h))}</span></button>`).join('') || ''}<div class="hd-src">${U.glyph('routine', 11)} On your schedule at ${esc(r.at)}</div></section>`;
    return placeTabs() + head + `<div class="${ctx.isPhone ? 'vstack' : 'hd-grid'}">${steps}${lk}</div>`;
  }
  M.register('/vision/habit', { title: 'Habit', ownTabs: true, render: habitDetail });
  /* the routine step action also keeps linked habits in step */
  const baseStep = M.actions['routine.step'];
  M.action('routine.step', (d, el, ev) => {
    const r = S().routines.find((x) => x.id === d.id), st = r && r.steps[+d.i];
    baseStep(d, el, ev);
    if (st && st.habit) { const h = S().habits.find((x) => x.id === st.habit); if (h && !h.auto && h.kind !== 'amount' && h.doneToday !== st.done) { h.doneToday = st.done; M.flash('h:' + h.id); M.rerender(); } }
  });

  /* ---------------- routine run */
  M.registerSheet('routine-run', {
    size: 'md',
    render(d, ctx) {
      const r = S().routines.find((x) => x.id === d.id); if (!r) return '';
      const i = r.steps.findIndex((x) => !x.done && !x.skipped), n = r.steps.filter((x) => x.done).length, all = i < 0;
      return `<div class="rr ${all ? 'all' : ''}"><span class="k">${esc(r.title)} · ${esc(r.at)}</span><div class="rr-ring">${ring(n / r.steps.length, ctx.isWatch ? 90 : 150, { sw: 5, center: all ? `<span class="rr-done">${U.icon('check', 34)}</span>` : `<span class="num">${i + 1}</span><span class="vr-s">of ${r.steps.length}</span>` })}${all ? U.confetti() : ''}</div>
<h2 class="ttl rr-t" data-k="${i}">${all ? 'Routine done' : esc(r.steps[i].t)}</h2><p class="sheet-sub">${all ? 'All ' + r.steps.length + ' steps' : i + 1 < r.steps.length ? 'then ' + esc(r.steps[i + 1].t) : 'last step'}</p>
<div class="rr-acts">${all ? U.btn('Close', { action: 'rr.close', kind: 'dark' }) + U.btn('Start over', { action: 'rr.reset', data: { id: r.id }, kind: 'ghost' }) : U.btn('Done · next', { action: 'rr.next', data: { id: r.id }, kind: 'dark', icon: 'check' }) + U.btn('Skip', { action: 'rr.skip', data: { id: r.id }, kind: 'ghost' })}</div>
${ctx.isWatch ? '' : `<ol class="rr-list">${r.steps.map((st, k) => `<li class="${cx(st.done && 'done', st.skipped && !st.done && 'skip', k === i && 'cur')}">${esc(st.t)}</li>`).join('')}</ol>`}</div>`;
    }
  });
  M.action('rr.next', (d) => { const r = S().routines.find((x) => x.id === d.id), i = r.steps.findIndex((x) => !x.done && !x.skipped); if (i < 0) return; M.act('routine.step', { id: r.id, i }); });
  M.action('rr.skip', (d) => { const r = S().routines.find((x) => x.id === d.id), i = r.steps.findIndex((x) => !x.done && !x.skipped); if (i < 0) return; r.steps[i].skipped = true; M.renderSheet(); M.toast('Skipped for today', () => { r.steps[i].skipped = false; M.renderSheet(); }); });
  M.action('rr.reset', (d) => { const r = S().routines.find((x) => x.id === d.id); r.steps.forEach((x) => { x.done = false; x.skipped = false; }); M.renderSheet(); M.rerender(); });
  M.action('rr.close', () => M.sheet.close());

  /* ---------------- habit editor */
  M.registerSheet('habit-edit', {
    size: 'md',
    render(d, ctx) {
      const h = S().habits.find((x) => x.id === d.id) || { title: d.title || '', kind: 'days', days: [0, 1, 2, 3, 4, 5, 6], per: 3, amount: 20, unit: 'minutes' };
      const k = h.kind;
      return `<h2 class="ttl sheet-title">${d.id ? 'Edit habit' : 'New habit'}</h2>
<form class="vform he" data-submit="he.save"><input type="hidden" name="id" value="${esc(d.id || '')}"/><label class="vf-f"><span class="k">Name</span><input name="title" class="vin ttl" value="${esc(h.title)}" placeholder="stretch for ten minutes" autofocus/></label>
<div class="vf-f"><span class="k">Rhythm</span>${radios('kind', [['days', 'Specific days'], ['week', 'Times a week'], ['amount', 'Amount a day'], ['month', 'Times a month']], k)}</div>
<div class="he-p he-days"><span class="he-dd">${DOW.map((dn, i) => `<label><input type="checkbox" name="d" value="${i}" ${(h.days || []).includes(i) ? 'checked' : ''}/><span>${dn[0]}</span></label>`).join('')}</span><span class="meta">on these days</span></div>
<div class="he-p he-week">${stepper('perw', h.kind === 'week' ? h.per : 3, { min: 1, max: 7 })}<span class="meta">times a week</span></div>
<div class="he-p he-amount">${stepper('amount', h.amount || 20, { min: 1, max: 100000, step: (h.amount || 20) >= 1000 ? 500 : 5 })}<input name="unit" class="vin vin-u" value="${esc(h.unit || 'minutes')}"/><span class="meta">a day</span></div>
<div class="he-p he-month">${stepper('perm', h.kind === 'month' ? h.per : 4, { min: 1, max: 31 })}<span class="meta">times a month</span></div>
<div class="vf-f"><span class="k">Logged by</span>${radios('source', [['', 'Me'], ['Apple Health', 'Apple Health'], ['reading tracker', 'A tracker']], h.source || '')}</div>
<div class="vf-f"><span class="k">Sessions</span>${(h.sessions || []).map((x, i) => `<span class="chip he-sess">${U.glyph('habit', 10)} ${esc(x.t)}${x.w && x.w !== 'new' ? ' · ' + esc(x.w) : ''}<button type="button" class="ap-xb" data-action="he.sdel" data-id="${h.id}" data-i="${i}" aria-label="Remove session">${U.icon('close', 10)}</button></span>`).join('')}<span class="he-sadd"><input name="sess" class="vin" placeholder="e.g. walk at 10 AM, weekdays"/></span></div>
<div class="sheet-acts"><button class="btn btn-dark">${d.id ? 'Save' : 'Add habit'}</button><button type="button" class="btn btn-ghost" data-close-sheet>Cancel</button>${d.id ? `<span class="vf-sp"></span>${U.btn('Archive', { action: 'vh.archive', data: { id: d.id }, kind: 'danger' })}` : ''}</div></form>`;
    }
  });
  M.action('he.save', (d, form) => {
    const s = S(), days = new FormData(form).getAll('d').map(Number), title = (d.title || '').trim(); if (!title) { need(form, '[name=title]', 'A habit needs a name'); return; }
    const kind = d.kind, h = s.habits.find((x) => x.id === d.id) || { id: 'h-' + M.uid(), doneToday: false, log: Array(16).fill(null), prev: [], isNew: true };
    M.store.set(() => {
      Object.assign(h, { title, kind, source: d.source || undefined });
      if (kind === 'days') h.days = days.length ? days : [0, 1, 2, 3, 4, 5, 6];
      if (kind === 'week') { h.per = +d.perw || 3; }
      if (kind === 'month') { h.per = +d.perm || 4; }
      if (kind === 'amount') { h.amount = +d.amount || 20; h.unit = d.unit || 'minutes'; }
      h.rhythm = RH(h);
      if (d.sess && d.sess.trim()) { h.sessions = (h.sessions || []).concat([{ id: 'ss-' + M.uid(), t: d.sess.trim(), w: '', adds: 0 }]); }
      if (h.isNew) { delete h.isNew; s.habits.push(h); }
    });
    M.sheet.close(); M.toast(d.id ? 'Habit saved' : 'Habit added · it shows on Today too');
  });

  M.action('he.sdel', (d) => { const h = S().habits.find((x) => x.id === d.id); if (!h) return; const x = h.sessions.splice(+d.i, 1)[0]; M.renderSheet(); M.toast(`${x.t} removed`, () => { h.sessions.splice(+d.i, 0, x); M.renderSheet(); }); });
  M.action('vh.archive', (d) => { const h = S().habits.find((x) => x.id === d.id); M.confirmDanger({ title: `Archive ${h.title}?`, body: 'You can restore it from Paused and archived.', label: 'Archive', onConfirm: () => M.act('vh.pause', { id: d.id, how: 'archived' }) }); });

  /* ---------------- routine editor */
  M.registerSheet('routine-edit', {
    size: 'md',
    init(d) { M.view.re = null; },
    render(d, ctx) {
      const r = S().routines.find((x) => x.id === d.id);
      const toH = (at) => { const m = (at || '').match(/(\d+):(\d+)\s*(AM|PM)/i); return m ? (+m[1] % 12) + (m[3].toUpperCase() === 'PM' ? 12 : 0) + +m[2] / 60 : 7.5; };
      if (!M.view.re || M.view.re.id !== (d.id || 'new')) M.pvReset('re-time', { h: r ? toH(r.at) : 7.5, d: 1, open: false, text: '', err: false });
      if (!M.view.re || M.view.re.id !== (d.id || 'new')) M.view.re = { id: d.id || 'new', title: r ? r.title : '', h: r ? toH(r.at) : 7.5, days: r && r.days ? r.days.slice() : [0, 1, 2, 3, 4, 5, 6], steps: r ? r.steps.map((x) => Object.assign({}, x)) : [{ t: '', done: false }] };
      const e = M.view.re;
      return `<h2 class="ttl sheet-title">${r ? 'Edit routine' : 'New routine'}</h2>
<form class="vform" data-submit="re.save"><div class="vf-row"><label class="vf-f"><span class="k">Name</span><input name="title" class="vin ttl" value="${esc(e.title)}" placeholder="wind down"/></label></div><div class="vf-f re-at"><span class="k">At</span>${U.timePicker('re-time', { h: e.h, dur: false, none: false })}</div>
<div class="vf-f"><span class="k">On</span><span class="he-dd">${DOW.map((dn, i) => `<label><input type="checkbox" name="rd" value="${i}" ${e.days.includes(i) ? 'checked' : ''}/><span>${dn[0]}</span></label>`).join('')}</span></div>
<div class="vf-f"><span class="k">Steps</span><ol class="re-l">${e.steps.map((st, i) => `<li><span class="re-n num">${i + 1}</span><input class="vin" value="${esc(st.t)}" data-input="re.step" data-i="${i}" placeholder="a step"/>${st.habit ? U.chip('habit') : ''}<span class="re-b"><button type="button" class="pill-b" data-action="re.move" data-i="${i}" data-dir="-1" aria-label="Move up">${U.icon('chevL', 14, 'ic up')}</button><button type="button" class="pill-b" data-action="re.move" data-i="${i}" data-dir="1" aria-label="Move down">${U.icon('chevR', 14, 'ic dn')}</button><button type="button" class="pill-b" data-action="re.del" data-i="${i}" aria-label="Remove">${U.icon('close', 13)}</button></span></li>`).join('')}</ol>
<span class="re-add">${U.btn('Add a step', { action: 're.add', kind: 'soft', size: 'sm', icon: 'plus' })}<span class="k">or reuse a habit</span>${S().habits.filter((h) => h.kind !== 'amount').slice(0, 4).map((h) => `<button type="button" class="chip" data-action="re.habit" data-id="${h.id}">${U.glyph('habit', 9)} ${esc(h.title)}</button>`).join('')}</span></div>
<div class="sheet-acts"><button class="btn btn-dark">Save routine</button><button type="button" class="btn btn-ghost" data-close-sheet>Cancel</button>${r ? `<span class="vf-sp"></span>${U.btn('Delete', { action: 're.delete', data: { id: r.id }, kind: 'danger' })}` : ''}</div></form>`;
    }
  });
  document.addEventListener('change', (e) => { const i = e.target.closest && e.target.closest('[data-submit="re.save"] input[name=rd]'); if (i && M.view.re) { const v = +i.value; M.view.re.days = i.checked ? M.view.re.days.concat([v]) : M.view.re.days.filter((x) => x !== v); } });
  M.action('re.delete', (d) => { const s = S(), r = s.routines.find((x) => x.id === d.id); M.confirmDanger({ title: `Delete ${r.title}?`, body: 'Its steps go with it. Habits it used stay.', label: 'Delete routine', onConfirm: () => { const i = s.routines.indexOf(r); M.view.re = null; M.store.set(() => { s.routines.splice(i, 1); }); M.toast(`${r.title} deleted`, () => M.store.set(() => { s.routines.splice(i, 0, r); })); } }); });
  document.addEventListener('input', (e) => { const i = e.target.closest && e.target.closest('.vform [name=title]'); if (i && M.view.re && i.closest('[data-submit="re.save"]')) M.view.re.title = i.value; });
  M.action('re.add', () => { M.view.re.steps.push({ t: '', done: false }); M.renderSheet(); const ins = document.querySelectorAll('[data-input="re.step"]'); if (ins.length) ins[ins.length - 1].focus(); });
  M.action('re.del', (d) => { M.view.re.steps.splice(+d.i, 1); M.renderSheet(); });
  M.action('re.move', (d) => { const st = M.view.re.steps, i = +d.i, j = i + +d.dir; if (j < 0 || j >= st.length) return; [st[i], st[j]] = [st[j], st[i]]; M.renderSheet(); });
  M.action('re.habit', (d) => { const h = S().habits.find((x) => x.id === d.id); M.view.re.steps.push({ t: h.title, habit: h.id, done: false }); M.renderSheet(); });
  M.action('re.save', (d, form) => {
    const e = M.view.re, s = S(), steps = e.steps.filter((x) => x.t.trim());
    if (!(d.title || '').trim()) { need(form, '[name=title]', 'Name the routine'); return; }
    if (!steps.length) { need(form, '[data-input="re.step"]', 'Add at least one step'); return; }
    const days = new FormData(form).getAll('rd').map(Number);
    M.store.set(() => { let r = s.routines.find((x) => x.id === e.id); if (!r) { r = { id: 'r-' + M.uid(), when: 'custom', hist: 0 }; s.routines.push(r); } r.title = d.title.trim(); r.at = M.fmtH((M.pvValue('re-time') || {}).h ?? 7.5, true); r.days = days.length ? days : [0, 1, 2, 3, 4, 5, 6]; r.steps = steps; });
    M.view.re = null; M.sheet.close(); M.toast('Routine saved');
  });

  /* ================================================================ Widget picker (five kinds) */
  const TR = U.TRACKERS;
  TR.words = (s) => `<div class="tr tr-words"><span class="tr-b"><span class="k" style="color:var(--acc)">A few words</span><input class="hand vw-in" data-input="vw.words" value="${esc(s.vwWords || 'protect the afternoons')}" aria-label="A few words"/><span class="tr-s">tap to rewrite</span></span></div>`;
  TR.place = () => `<div class="tr tr-place"><span class="vmap"><i class="r1"></i><i class="r2"></i><i class="r3"></i><span class="vpin"></span></span><span class="tr-b"><span class="k" style="color:var(--acc)">A place</span><span class="ttl tr-title">Mercer Hall</span><span class="tr-s2">visit Mon 6 PM</span></span></div>`;
  TR.goal = (s) => `<div class="tr tr-goal">${ring(12 / 40, 56, { sw: 8, center: '<span class="num">12</span>' })}<span class="tr-b"><span class="k" style="color:var(--acc)">Goal</span><span class="ttl tr-title">members</span><span class="tr-s2">12 of 40</span></span></div>`;
  const KINDS = [
    ['thing', 'A thing', 'What is in progress in a collection, with its cover.', ['reading', 'watching', 'listening']],
    ['check', 'A daily check', 'Faces, a 1 to 5 scale, yes or no, a count, or Apple Health.', ['mood', 'water', 'steps', 'sleep', 'mindful']],
    ['number', 'A number', 'A goal, a running total, days since or days until.', ['countdown', 'goal']],
    ['words', 'A few words', 'An intention or a short list.', ['words']],
    ['place', 'A place', 'Somewhere you are going, with when.', ['place']]
  ];
  const WNAME = { reading: 'Reading', watching: 'Watching', listening: 'Listening', mood: 'Mood', water: 'Water', steps: 'Steps', sleep: 'Sleep', mindful: 'Mindful', countdown: 'Days until', goal: 'Goal', words: 'Intention', place: 'Place' };
  M.view.wp = M.view.wp || { kind: 'check', set: null };
  M.registerSheet('tracker-library', {
    size: 'lg',
    render(d, ctx) {
      const s = S(), wp = M.view.wp, K = KINDS.find((k) => k[0] === wp.kind);
      if (wp.set) {
        const k = wp.set, on = s.widgets.includes(k);
        return `<button class="vback" data-action="wp.back">${U.icon('chevL', 14)}All trackers</button><h2 class="ttl sheet-title">${WNAME[k]}</h2><div class="wp-prev">${U.tracker(k, ctx)}</div>
${(() => { const pr = Object.assign({ scope: 'today', style: k === 'mood' ? 'faces' : k === 'water' ? 'count' : 'health', num: k === 'goal' ? 'goal' : 'until' }, (s.trackerPrefs || {})[k]); return `<div class="vform wp-prefs" data-k="${k}"><div class="vf-f"><span class="k">Shows on</span>${radios('scope', [['today', 'Today'], ['week', 'Week'], ['month', 'Month']], pr.scope)}</div>
${wp.kind === 'check' ? `<div class="vf-f"><span class="k">Log it as</span>${radios('style', [['faces', 'Faces'], ['scale', '1 to 5'], ['yn', 'Yes or no'], ['count', 'A count'], ['health', 'Apple Health']], pr.style)}</div>` : ''}
${wp.kind === 'number' ? `<div class="vf-f"><span class="k">Counts</span>${radios('num', [['goal', 'A goal'], ['total', 'A running total'], ['since', 'Days since'], ['until', 'Days until']], pr.num)}</div>` : ''}
</div>`; })()}
<div class="sheet-acts">${U.btn(on ? 'Remove from Today' : 'Add to Today', { action: 'wp.toggle', data: { k }, kind: on ? 'ghost' : 'dark' })}${U.btn('Done', { action: 'wp.done', kind: 'ghost' })}</div>`;
      }
      if (wp.mode === 'new') return ctNew(ctx);
      const mine = (s.customTrackers || []);
      return `<h2 class="ttl sheet-title">Trackers</h2>
<button class="ct-new" data-action="wp.new"><span class="ct-plus">${U.icon('plus', 20)}</span><span class="ct-nb"><b class="ttl">New tracker</b><span class="meta">coffee, journaling, a countdown, anything</span></span>${U.icon('chevR', 16)}</button>
${mine.length ? `<div class="wp-mine"><span class="k">Yours</span><div class="wp-g">${mine.map((c) => { const on = s.widgets.includes(c.id); return `<div class="${cx('wp-c', on && 'on')}"><div class="wp-pv">${U.tracker(c.id, ctx)}</div><div class="wp-f"><span class="ttl">${esc(c.name)}</span>${on ? U.chip('on Today', { kind: 'on' }) : ''}<span class="wp-b">${U.btn('Edit', { action: 'ct.edit', data: { id: c.id }, kind: 'link' })}${U.btn(on ? 'Remove' : 'Add', { action: 'wp.toggle', data: { k: c.id }, kind: on ? 'ghost' : 'dark', size: 'sm' })}</span></div></div>`; }).join('')}</div></div>` : ''}
<span class="k wp-k-lab">Ready-made</span>
<div class="wp-kinds">${KINDS.map(([id, l]) => `<button class="${cx('wp-k', id === wp.kind && 'on')}" data-action="wp.kind" data-id="${id}">${l}</button>`).join('')}</div><p class="wp-d meta">${esc(K[2])}</p>
<div class="wp-g">${K[3].map((k, i) => { const on = s.widgets.includes(k); return `<div class="${cx('wp-c', on && 'on')}" style="animation-delay:${(i * 0.06).toFixed(2)}s"><div class="wp-pv">${U.tracker(k, ctx)}</div><div class="wp-f"><span class="ttl">${WNAME[k]}</span>${on ? U.chip('on Today', { kind: 'on' }) : ''}<span class="wp-b">${U.btn('Settings', { action: 'wp.set', data: { k }, kind: 'link' })}${U.btn(on ? 'Remove' : 'Add', { action: 'wp.toggle', data: { k }, kind: on ? 'ghost' : 'dark', size: 'sm' })}</span></div></div>`; }).join('')}</div>`;
    }
  });
  document.addEventListener('change', (e) => { const f = e.target.closest && e.target.closest('.wp-prefs'); if (!f || e.target.type !== 'radio') return; const s = S(); s.trackerPrefs = s.trackerPrefs || {}; s.trackerPrefs[f.dataset.k] = Object.assign(s.trackerPrefs[f.dataset.k] || {}, { [e.target.name]: e.target.value }); M.toast('Saved'); });
  M.action('wp.new', () => { M.view.wp.mode = 'new'; M.view.ct = ctFresh(); M.renderSheet(); });
  M.action('wp.kind', (d) => { M.view.wp.kind = d.id; M.renderSheet(); });
  M.action('wp.set', (d) => { M.view.wp.set = d.k; M.renderSheet(); });
  M.action('wp.back', () => { M.view.wp.set = null; M.view.wp.mode = null; M.renderSheet(); });
  M.action('wp.done', () => { M.view.wp.set = null; M.view.wp.mode = null; M.sheet.close(); });
  M.action('wp.toggle', (d) => { const s = S(), on = s.widgets.includes(d.k), prev = s.widgets.slice(); M.store.set(() => { s.widgets = on ? s.widgets.filter((x) => x !== d.k) : s.widgets.concat([d.k]); }); M.renderSheet(); M.toast(on ? `${tName(d.k)} removed from Today` : `${tName(d.k)} added to Today`, () => { M.store.set(() => { s.widgets = prev; }); M.renderSheet(); }); });

  /* ---------------- custom trackers: made in the sheet, rendered live on Today */
  const tName = (k) => { const c = (S().customTrackers || []).find((x) => x.id === k); return c ? c.name : WNAME[k] || k; };
  const ctFresh = () => ({ name: '', kind: 'check', style: 'count', unit: 'cups', goal: 2, scale: 'mood', health: 'sleep', num: 'until', target: 40, date: '2027-01-12', words: '', place: '', when: '', item: 'c-salt', where: { today: true, week: false, month: false } });
  const ITEM = (id) => U.findItem(S(), id);
  /** customTracker(c, s) — one tracker card in the same family as the living trackers */
  const ctCard = (c, s, o) => {
    const v = c.v == null ? 0 : c.v, prev = o && o.preview, act = (a, extra) => (prev ? '' : `data-action="${a}" data-id="${c.id}" ${extra || ''}`), name = esc(c.name || 'your tracker');
    const lab = (t) => `<span class="k">${t}</span>`;
    if (c.kind === 'check') {
      if (c.style === 'count') { const g = Math.max(1, +c.goal || 1); return `<div class="tr ct">${ring(v / g, 66, { sw: 8, center: `<span class="num">${v}</span>` })}<span class="tr-b">${lab(name)}<span class="num tr-big">${v}<small> of ${g} ${esc(c.unit || '')}</small></span><button class="btn btn-sm btn-soft tr-act" ${act('ct.add')}>+ 1</button></span></div>`; }
      if (c.style === 'yn') return `<div class="tr ct ${v ? 'ct-yes' : ''}">${U.check(!!v, { action: prev ? '' : 'ct.yn', data: { id: c.id }, size: 52, flash: M.flashed('ct:' + c.id) })}<span class="tr-b">${lab(name)}<span class="ttl tr-big">${v ? 'Yes' : 'Not yet'}</span>${v && c.at ? U.doneAt(c.at) : ''}</span></div>`;
      if (c.style === 'scale') return `<div class="tr ct ct-col">${lab(name)}<span class="ct-scale">${[1, 2, 3, 4, 5].map((n) => `<button class="${cx('ct-dot', v >= n && 'on')}" ${act('ct.set', `data-v="${n}"`)}>${n}</button>`).join('')}</span><span class="tr-s">${v ? v + ' of 5 today' : ''}</span></div>`;
      if (c.style === 'faces') { const F = ['tired', 'calm', 'content', 'hopeful', 'joyful'].filter((id) => M.MOODS.find((m) => m.id === id)); return `<div class="tr ct ct-col">${lab(name)}<span class="ct-faces">${F.map((id, i) => `<button class="${cx('ct-face', v === i + 1 && 'on')}" ${act('ct.set', `data-v="${i + 1}"`)}>${U.moodFace(id, 34)}</button>`).join('')}</span></div>`; }
      const hv = { sleep: ['7h 12m', 0.9], mindful: ['12 min', 0.6], workouts: ['1 today', 1], stand: ['9 hours', 0.75] }[c.health] || ['', 0];
      return `<div class="tr ct">${ring(hv[1], 66, { sw: 8 })}<span class="tr-b">${lab(name)}<span class="num tr-big">${hv[0]}</span><span class="tr-s">Apple Health</span></span></div>`;
    }
    if (c.kind === 'number') {
      if (c.num === 'until' || c.num === 'since') { const n = Math.abs(Math.round((new Date(c.date) - new Date(2026, 11, 17)) / 864e5)); return `<div class="tr ct"><span class="tr-b">${lab(name)}<span class="num count-n">${isNaN(n) ? '–' : n}</span><span class="tr-s2">days ${c.num === 'until' ? 'until' : 'since'} ${isNaN(n) ? '' : new Date(c.date + 'T12:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric' })}</span></span></div>`; }
      if (c.num === 'goal') { const g = Math.max(1, +c.target || 1); return `<div class="tr ct">${ring(v / g, 66, { sw: 8, center: `<span class="num">${v}</span>` })}<span class="tr-b">${lab(name)}<span class="num tr-big">${v}<small> of ${g}</small></span><button class="btn btn-sm btn-soft tr-act" ${act('ct.add')}>+ 1</button></span></div>`; }
      return `<div class="tr ct"><span class="tr-b">${lab(name)}<span class="num count-n">${v}</span><button class="btn btn-sm btn-soft tr-act" ${act('ct.add')}>+ 1</button></span></div>`;
    }
    if (c.kind === 'words') return `<div class="tr ct"><span class="tr-b">${lab(name)}<input class="hand vw-in" ${prev ? 'disabled' : `data-input="ct.words" data-id="${c.id}"`} value="${esc(c.words || '')}" placeholder="write a line"/></span></div>`;
    if (c.kind === 'place') return `<div class="tr ct"><span class="vmap"><i class="r1"></i><i class="r2"></i><i class="r3"></i><span class="vpin"></span></span><span class="tr-b">${lab(name)}<span class="ttl tr-title">${esc(c.place || 'a place')}</span><span class="tr-s2">${esc(c.when || '')}</span></span></div>`;
    const it = ITEM(c.item) || ITEM('c-salt');
    return `<div class="tr ct"><span class="tr-cover">${U.cover(it, 50, 72)}</span><span class="tr-b">${lab(name)}<span class="ttl tr-title">${esc(it.title)}</span><span class="tr-s2">${esc(it.by || '')}</span></span></div>`;
  };
  const ctPrev = (c) => ctCard(c, S(), { preview: true }).replace(/<button/g, '<span').replace(/<\/button>/g, '</span>').replace(/data-action="[^"]*"/g, '').replace(/<input /g, '<input tabindex="-1" ');
  const registerCt = (c) => { TR[c.id] = (s) => { const x = (s.customTrackers || []).find((y) => y.id === c.id); return x ? ctCard(x, s) : ''; }; };
  const SAMPLE = { thing: { kind: 'thing', name: 'Reading', item: 'c-salt' }, check: { kind: 'check', style: 'count', name: 'Coffee', unit: 'cups', goal: 2, v: 1 }, number: { kind: 'number', num: 'until', name: 'Puerto Rico', date: '2027-01-12' }, words: { kind: 'words', name: 'This week', words: 'protect the afternoons' }, place: { kind: 'place', name: 'Next up', place: 'Mercer Hall', when: 'Mon 6 PM' } };
  const KL = [['check', 'A daily check', 'faces, 1–5, yes or no, a count, or Apple Health'], ['number', 'A number', 'a goal, a total, days since, days until'], ['thing', 'A thing', 'from a collection'], ['words', 'A few words', 'a line for the day or week'], ['place', 'A place', 'where you are going next']];
  function ctNew(ctx) {
    const c = M.view.ct, f = (n, label, inner) => `<div class="vf-f ct-${n}"><span class="k">${label}</span>${inner}</div>`;
    const pick = (field, opts) => `<span class="vseg">${opts.map(([v, l]) => `<label><input type="radio" name="${field}" value="${v}" ${String(c[field]) === v ? 'checked' : ''} data-ct="${field}"/><span>${l}</span></label>`).join('')}</span>`;
    const ctStep = (field, dflt) => stepper(field, c[field] === '' || c[field] == null ? dflt : +c[field] || dflt, { min: 1, max: 9999 }).replace('type="hidden"', `type="hidden" data-ct="${field}"`);
    const inp = (field, ph, type, cls) => `<input class="vin ${cls || ''}" ${type ? `type="${type}"` : ''} value="${esc(c[field])}" placeholder="${ph}" data-ct="${field}"/>`;
    let det = '';
    if (c.kind === 'check') {
      det = f('style', 'Log it as', pick('style', [['count', 'A count'], ['yn', 'Yes or no'], ['scale', '1 to 5'], ['faces', 'Faces'], ['health', 'Apple Health']]));
      if (c.style === 'count') det += `<div class="vf-row">${f('unit', 'Unit', inp('unit', 'cups'))}${f('goal', 'Daily goal', ctStep('goal', 2))}</div>`;
      if (c.style === 'health') det += f('health', 'From Apple Health', pick('health', [['sleep', 'Sleep'], ['mindful', 'Mindful minutes'], ['workouts', 'Workouts'], ['stand', 'Stand hours']]));
    } else if (c.kind === 'number') {
      det = f('num', 'Counts', pick('num', [['until', 'Days until'], ['since', 'Days since'], ['goal', 'A goal'], ['total', 'A total']]));
      if (c.num === 'until' || c.num === 'since') det += f('date', c.num === 'until' ? 'Until' : 'Since', inp('date', '', 'date'));
      if (c.num === 'goal') det += f('target', 'Goal', ctStep('target', 40));
    } else if (c.kind === 'thing') {
      const items = S().collections.flatMap((k) => k.items.map((i) => [i.id, i.title]));
      det = f('item', 'Which one', `<select class="vin" data-ct="item">${items.map(([id, t]) => `<option value="${id}" ${id === c.item ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select>`);
    } else if (c.kind === 'words') det = f('words', 'Start it with', inp('words', 'protect the afternoons'));
    else det = `<div class="vf-row">${f('place', 'Place', inp('place', 'Mercer Hall'))}${f('when', 'When', inp('when', 'Mon 6 PM'))}</div>`;
    const where = `<span class="vseg">${[['today', 'Today'], ['week', 'Week'], ['month', 'Month']].map(([k, l]) => `<label><input type="checkbox" ${c.where[k] ? 'checked' : ''} data-ct-where="${k}"/><span>${l}</span></label>`).join('')}</span>`;
    return `<button class="vback" data-action="wp.back">${U.icon('chevL', 14)}All trackers</button><h2 class="ttl sheet-title">${c.editing ? 'Edit tracker' : 'New tracker'}</h2>
<div class="ct-wrap"><div class="vform ct-form">
${f('name', 'Name', `<input class="vin ttl" value="${esc(c.name)}" placeholder="e.g. coffee, journaling, period, mood" data-ct="name" autofocus/>`)}
${f('kind', 'What it tracks', `<div class="ct-kinds">${KL.map(([k, l, sub]) => `<div role="button" tabindex="0" class="${cx('ct-k', c.kind === k && 'on')}" data-action="ct.kind" data-k="${k}"><span class="ct-kp">${ctPrev(Object.assign({ id: 'pv-' + k }, SAMPLE[k]))}</span><b>${l}</b><em>${sub}</em></div>`).join('')}</div>`)}
<div class="ct-det">${det}</div>
${f('where', 'Shows on', where)}
</div><aside class="ct-side"><span class="k">Preview</span><div class="ct-prev">${ctPrev(Object.assign({ id: 'pv' }, c, { v: c.kind === 'check' && c.style === 'count' ? 1 : 0 }))}</div></aside></div>
<div class="sheet-acts">${U.btn(c.editing ? 'Save' : 'Create', { action: 'ct.create', kind: 'dark', icon: 'check' })}${U.btn('Cancel', { action: 'wp.back', kind: 'ghost' })}${c.editing ? `<span class="vf-sp"></span>${U.btn('Delete', { action: 'ct.del', data: { id: c.editing }, kind: 'danger' })}` : ''}</div>`;
  }
  const ctPreview = () => { const el = document.querySelector('.ct-prev'); const c = M.view.ct; if (el && c) el.innerHTML = ctPrev(Object.assign({ id: 'pv' }, c, { v: c.kind === 'check' && c.style === 'count' ? 1 : 0 })); };
  const RERENDER_ON = ['style', 'num', 'kind'];
  const ctField = (e) => {
    const el = e.target; if (!M.view.ct) return;
    if (el.dataset.ctWhere) { M.view.ct.where[el.dataset.ctWhere] = el.checked; return; }
    const k = el.dataset.ct; if (!k) return;
    M.view.ct[k] = el.value;
    if (RERENDER_ON.includes(k)) M.renderSheet(); else ctPreview();
  };
  document.addEventListener('input', (e) => { if (e.target.closest && e.target.closest('.ct-form') && e.target.type !== 'radio') ctField(e); });
  document.addEventListener('change', (e) => { if (e.target.closest && e.target.closest('.ct-form') && (e.target.type === 'radio' || e.target.type === 'checkbox' || e.target.tagName === 'SELECT')) ctField(e); });
  M.action('ct.kind', (d) => { M.view.ct.kind = d.k; M.renderSheet(); });
  M.action('ct.edit', (d) => { const c = (S().customTrackers || []).find((x) => x.id === d.id); if (!c) return; M.view.wp.mode = 'new'; M.view.ct = Object.assign(ctFresh(), JSON.parse(JSON.stringify(c)), { editing: c.id }); M.view.ct.where = Object.assign({ today: S().widgets.includes(c.id) }, c.where, { today: S().widgets.includes(c.id) }); M.renderSheet(); });
  M.action('ct.del', (d) => { const s = S(), c = s.customTrackers.find((x) => x.id === d.id); M.confirmDanger({ title: `Delete ${c.name}?`, body: 'What you logged goes with it.', label: 'Delete tracker', onConfirm: () => { const i = s.customTrackers.indexOf(c), w = s.widgets.slice(); M.view.wp.mode = null; M.view.ct = null; M.store.set(() => { s.customTrackers.splice(i, 1); s.widgets = s.widgets.filter((x) => x !== c.id); }); M.toast(`${c.name} deleted`, () => M.store.set(() => { s.customTrackers.splice(i, 0, c); s.widgets = w; })); } }); });
  M.action('ct.create', () => {
    const c = M.view.ct, name = (c.name || '').trim();
    if (!name) { const i = document.querySelector('.ct-form [data-ct="name"]'); if (i) { need(i.closest('form') || i.parentNode.parentNode, '[data-ct="name"]', 'Name it first'); } return; }
    if (c.editing) {
      const s = S(), x = s.customTrackers.find((y) => y.id === c.editing), keep = { id: x.id, v: x.v, at: x.at };
      M.store.set(() => { Object.assign(x, JSON.parse(JSON.stringify(c)), keep, { name, goal: +c.goal || 1, target: +c.target || 1 }); delete x.editing; const on = s.widgets.includes(x.id); if (c.where.today && !on) s.widgets = s.widgets.concat([x.id]); if (!c.where.today && on) s.widgets = s.widgets.filter((y) => y !== x.id); });
      M.view.wp.mode = null; M.view.ct = null; M.renderSheet(); M.toast(`${name} saved`); return;
    }
    const s = S(), t = JSON.parse(JSON.stringify(c)); t.id = 'ct-' + M.uid(); t.name = name; t.v = 0; t.goal = +t.goal || 1; t.target = +t.target || 1;
    registerCt(t);
    M.store.set(() => { s.customTrackers = (s.customTrackers || []).concat([t]); if (t.where.today) s.widgets = s.widgets.concat([t.id]); });
    M.view.wp.mode = null; M.view.ct = null; M.sheet.close();
    M.toast(t.where.today ? `${name} is on Today` : `${name} created`, () => M.store.set(() => { s.customTrackers = s.customTrackers.filter((x) => x.id !== t.id); s.widgets = s.widgets.filter((x) => x !== t.id); }));
    return t.id;
  });
  const ctById = (id) => (S().customTrackers || []).find((x) => x.id === id);
  M.action('ct.add', (d) => { const c = ctById(d.id); if (!c) return; M.store.set(() => { c.v = (c.v || 0) + 1; }); const g = c.style === 'count' ? c.goal : c.num === 'goal' ? c.target : 0; if (g && c.v === g) M.toast(`${c.name} · goal reached`); });
  M.action('ct.yn', (d) => { const c = ctById(d.id); if (!c) return; M.flash('ct:' + c.id); M.store.set(() => { c.v = c.v ? 0 : 1; c.at = M.fmtH(M.now() % 24); }); });
  M.action('ct.set', (d) => { const c = ctById(d.id); if (!c) return; M.store.set(() => { c.v = c.v === +d.v ? 0 : +d.v; }); });
  document.addEventListener('input', (e) => { const i = e.target.closest && e.target.closest('[data-input="ct.words"]'); if (i) { const c = ctById(i.dataset.id); if (c) c.words = i.value; } });

  /* ================================================================ Anytime */
  M.view.vaSort = M.view.vaSort || 'mira';
  const WEEK = [['Thu', 17, 'Today'], ['Fri', 18], ['Sat', 19], ['Sun', 20], ['Mon', 21], ['Tue', 22], ['Wed', 23]];
  const guessChip = (a) => {
    const g = a.guess || {}, s = S();
    if (a.project) { const p = proj(a.project); return p ? `<span class="trow-p">${esc(p.title)}</span>` : ''; }
    if (g.project) { const p = proj(g.project); return p ? `<button class="chip chip--suggested va-guess" data-action="va.accept" data-id="${a.id}" title="Mira's guess · tap to file">${esc(p.title)}<span class="va-q">?</span></button>` : ''; }
    if (g.person) return `<span class="trow-p">@${esc(g.person)}</span>`;
    return '';
  };
  function anytimePage(ctx) {
    const s = ctx.state, sort = M.view.vaSort;
    let list = s.anytime.slice();
    const score = (a) => (a.done ? 9 : 0) + (a.guess && a.guess.when ? -3 : 0) + (a.guess && a.guess.quick ? -1 : 0) + (a.project || (a.guess && a.guess.project) ? -2 : 0);
    if (sort === 'mira') list.sort((a, b) => score(a) - score(b));
    else if (sort === 'new') list.sort((a, b) => (a.done - b.done) || (a.added - b.added));
    else list.sort((a, b) => (a.done - b.done) || String((a.project || (a.guess || {}).project || 'zz')).localeCompare(String(b.project || (b.guess || {}).project || 'zz')));
    const open = M.view.vaOpen, left = list.filter((a) => !a.done).length;
    const cap = ctx.isPhone && !M.view.vaAll ? 6 : 99, extra = list.length - cap;
    const rows = list.slice(0, cap).map((a, i) => {
      const g = a.guess || {};
      return `<div class="${cx('va-row', a.done && 'done', open === a.id && 'open', fresh(ctx, 'vn-in'))}" data-va="${a.id}" draggable="${ctx.touch ? 'false' : 'true'}" style="${delay(ctx, i, 0.04, 0.1)}">${U.check(a.done, { action: 'anytime.toggle1', data: { id: a.id }, size: 20, flash: M.flashed('a:' + a.id) })}
<span class="va-b"><span class="va-t" data-sheet="edit" data-id="${a.id}">${esc(a.title)}</span><span class="va-m">${guessChip(a)}${g.when ? `<span class="pencil va-when">${esc(g.when)}</span>` : g.quick ? '<span class="pencil va-when">ten minutes</span>' : ''}</span></span>
${a.done ? '' : ctx.touch ? `<button class="va-chev ${open === a.id ? 'up' : ''}" data-action="va.open" data-id="${a.id}" aria-label="Plan it">${U.icon('chevR', 16)}</button>` : `<button class="btn btn-sm btn-soft va-plan" data-action="va.open" data-id="${a.id}">${open === a.id ? 'Close' : 'Plan it'}</button>`}
${open === a.id ? `<div class="va-days">${WEEK.slice(0, ctx.isPhone ? 4 : 5).map(([dn, d, l]) => `<button class="va-day" data-action="va.plan" data-id="${a.id}" data-d="${d}"><b>${l || dn}</b>${l ? '' : `<i>${d}</i>`}</button>`).join('')}<button class="va-day alt" data-sheet="cal-move" data-id="${a.id}" data-src="any" data-date="2026-12-17"><b>Pick a day</b></button><button class="va-day let btn-danger" data-action="va.letgo" data-id="${a.id}"><b>Let go</b></button></div>` : ''}</div>`;
    }).join('');
    const tools = vhead(ctx, 'vp-tools', `<span class="va-sum"><b class="num">${left}</b> to do</span>${U.seg([{ id: 'mira', label: ctx.isPhone ? 'Mira' : 'Mira\u2019s order' }, { id: 'new', label: 'Newest' }, { id: 'project', label: ctx.isPhone ? 'Project' : 'By project' }], sort, { action: 'va.sort', cls: ctx.isPhone ? 'seg-sm' : '' })}${ctx.isPhone ? '' : U.btn('Add', { sheet: 'add', kind: 'dark', icon: 'plus' })}`);
    const planned = s.planned || [];
    const dock = `<aside class="va-dock"><div class="card-h"><h3 class="ttl">This week</h3></div>${WEEK.map(([dn, d, l]) => { const its = planned.filter((x) => x.d === d), ev = (s.week.find((w) => w.date === d) || { items: [] }).items; if (ctx.isPadP) { const n = ev.length + its.length; return `<div class="${cx('va-wd', d === 17 && 'today', M.flashed('vd:' + d) && 'bump')}" data-vd="${d}" title="${esc(ev.map((x) => x.t).concat(its.map((x) => x.title)).join(', '))}"><span class="va-wn"><b>${l || dn}</b><i class="num">${d}</i></span><span class="va-cnt">${n} ${n === 1 ? 'thing' : 'things'}${its.length ? ` <em>+${its.length} planned</em>` : ''}</span></div>`; }
      return `<div class="${cx('va-wd', d === 17 && 'today', M.flashed('vd:' + d) && 'bump')}" data-vd="${d}"><span class="va-wn"><b>${l || dn}</b><i class="num">${d}</i></span><span class="va-wi">${ev.slice(0, 2).map((x) => `<span class="va-ev">${M.fmtH(x.h)} ${esc(x.t)}</span>`).join('')}${its.map((x) => `<span class="va-pl ${M.flashed('vd:' + d) ? 'write' : ''}">${U.glyph('task', 9)} ${esc(x.title)}</span>`).join('')}</span></div>`; }).join('')}</aside>`;
    const note = left > 8 ? `<div class="va-note">${U.pencil('3 of these fit in Saturday morning')}</div>` : '';
    if (ctx.isPhone) return tools + `<section class="card va-card">${rows}${extra > 0 ? `<button class="more" data-action="va.all">+${extra} more</button>` : M.view.vaAll ? '<button class="more" data-action="va.all">Show fewer</button>' : ''}</section>` + (planned.length ? `<p class="va-sum2 meta">${planned.length} planned this week · see Calendar</p>` : '');
    if (ctx.isPadP) return tools + dock.replace('va-dock', 'va-dock row') + `<section class="card va-card">${rows}</section>`;
    return tools + `<div class="va-grid"><section class="card va-card">${note}${rows}</section>${dock}</div>`;
  }
  function flyTo(id, d, then) {
    const row = document.querySelector(`[data-va="${id}"]`), tgt = document.querySelector(`[data-vd="${d}"]`), scr = document.querySelector('.m-screen');
    if (!row || !scr) { then(); return; }
    const sr = scr.getBoundingClientRect(), rr = row.getBoundingClientRect(), sc = scr.getBoundingClientRect().width / scr.offsetWidth;
    const ghost = row.cloneNode(true); ghost.classList.add('va-ghost');
    Object.assign(ghost.style, { left: (rr.left - sr.left) / sc + 'px', top: (rr.top - sr.top) / sc + 'px', width: rr.width / sc + 'px' });
    scr.appendChild(ghost); row.classList.add('leaving');
    let dx = 0, dy = -140;
    if (tgt) { const tr = tgt.getBoundingClientRect(); dx = (tr.left + tr.width / 2 - rr.left - rr.width / 2) / sc; dy = (tr.top + tr.height / 2 - rr.top - rr.height / 2) / sc; }
    requestAnimationFrame(() => { ghost.style.transform = `translate(${dx}px, ${dy}px) scale(.42)`; ghost.style.opacity = '0'; });
    setTimeout(() => { ghost.remove(); then(); }, 560);
  }
  function plan(id, d) {
    const s = S(), i = s.anytime.findIndex((x) => x.id === id); if (i < 0) return; const a = s.anytime[i];
    const label = d === 17 ? 'today' : (WEEK.find((w) => w[1] === d) || [`Dec ${d}`])[0] + ' ' + d;
    flyTo(id, d, () => {
      M.flash('vd:' + d); M.view.vaOpen = null;
      M.store.set(() => { s.anytime.splice(i, 1); s.planned.push({ id: a.id, title: a.title, d }); if (d === 17) s.tasks.push({ id: a.id, title: a.title, chip: 'today', done: false, project: a.project || null }); });
      M.toast(`Planned for ${label}`, () => M.store.set(() => { s.planned = s.planned.filter((x) => x.id !== a.id); s.tasks = s.tasks.filter((x) => x.id !== a.id); s.anytime.splice(i, 0, a); }));
    });
  }
  M.register('/vision/anytime', {
    title: 'Anytime', ownTabs: true, render: anytimePage,
    mount(el) {
      if (el.dataset.vaDnd) return; el.dataset.vaDnd = 1;
      el.addEventListener('dragstart', (e) => { const r = e.target.closest('[data-va]'); if (!r) return; e.dataTransfer.setData('text/plain', r.dataset.va); r.classList.add('dragging'); });
      el.addEventListener('dragend', (e) => { const r = e.target.closest('[data-va]'); if (r) r.classList.remove('dragging'); el.querySelectorAll('.va-wd.over').forEach((x) => x.classList.remove('over')); });
      el.addEventListener('dragover', (e) => { const w = e.target.closest('[data-vd]'); if (!w) return; e.preventDefault(); el.querySelectorAll('.va-wd.over').forEach((x) => x !== w && x.classList.remove('over')); w.classList.add('over'); });
      el.addEventListener('drop', (e) => { const w = e.target.closest('[data-vd]'); if (!w) return; e.preventDefault(); const id = e.dataTransfer.getData('text/plain'); w.classList.remove('over'); const d = +w.dataset.vd, s = S(), i = s.anytime.findIndex((x) => x.id === id); if (i < 0) return; const a = s.anytime[i]; M.flash('vd:' + d); M.store.set(() => { s.anytime.splice(i, 1); s.planned.push({ id: a.id, title: a.title, d }); if (d === 17) s.tasks.push({ id: a.id, title: a.title, chip: 'today', done: false }); }); M.toast('Planned for Dec ' + d, () => M.store.set(() => { s.planned = s.planned.filter((x) => x.id !== a.id); s.tasks = s.tasks.filter((x) => x.id !== a.id); s.anytime.splice(i, 0, a); })); });
    }
  });
  M.action('va.all', () => { M.view.vaAll = !M.view.vaAll; M.store.set({}); });
  M.action('va.sort', (d) => { M.view.vaSort = d.id; M.view.fresh = true; M.render(false); });
  M.action('va.open', (d) => { M.view.vaOpen = M.view.vaOpen === d.id ? null : d.id; M.store.set({}); });
  M.action('va.plan', (d) => plan(d.id, +d.d));
  M.action('va.accept', (d) => { const a = S().anytime.find((x) => x.id === d.id); M.store.set(() => { a.project = a.guess.project; }); M.toast('Filed under ' + proj(a.project).title, () => M.store.set(() => { a.project = null; })); });
  M.action('va.letgo', (d) => { const s = S(), i = s.anytime.findIndex((x) => x.id === d.id), a = s.anytime[i]; const row = document.querySelector(`[data-va="${d.id}"]`); if (row) row.classList.add('letgo'); setTimeout(() => { M.view.vaOpen = null; M.store.set(() => { s.anytime.splice(i, 1); }); M.toast('Let go of ' + a.title, () => M.store.set(() => { s.anytime.splice(i, 0, a); })); }, 380); });
  M.registerSheet('vision-day', {
    size: 'sm',
    render(d) {
      const a = S().anytime.find((x) => x.id === d.id) || { title: '' };
      const days = Array.from({ length: 21 }, (_, i) => { const dt = new Date(2026, 11, 17 + i); return [dt.getDate(), ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][dt.getDay()], dt.getMonth() === 11 ? 'Dec' : 'Jan', 17 + i]; });
      return `<h2 class="ttl sheet-title">Pick a day</h2><p class="sheet-sub">${esc(a.title)}</p><div class="vd-g">${days.map(([dd, wd, mo, k], i) => `<button class="${cx('vd-b', i === 0 && 'today', (wd === 'Sat' || wd === 'Sun') && 'we')}" data-action="vd.pick" data-id="${d.id}" data-d="${k}"><i>${wd}</i><b class="num">${dd}</b>${dd === 1 || i === 0 ? `<em>${mo}</em>` : ''}</button>`).join('')}</div><div class="sheet-acts">${U.btn('Let go instead', { action: 'vd.letgo', data: { id: d.id }, kind: 'ghost' })}</div>`;
    }
  });
  M.action('vd.pick', (d) => {
    const k = +d.d; M.sheet.close();
    if (k <= 23) setTimeout(() => plan(d.id, k), 240);
    else { const s = S(), i = s.anytime.findIndex((x) => x.id === d.id), a = s.anytime[i]; const dt = new Date(2026, 11, k); M.store.set(() => { s.anytime.splice(i, 1); s.planned.push({ id: a.id, title: a.title, d: k }); }); M.toast(`Planned for ${dt.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' })}`, () => M.store.set(() => { s.planned = s.planned.filter((x) => x.id !== a.id); s.anytime.splice(i, 0, a); })); }
  });
  M.action('vd.letgo', (d) => { M.sheet.close(); setTimeout(() => M.act('va.letgo', d), 240); });
})(window.Mira);
