/* Mira prototype · system group: Inbox, Ask Mira (+ action log), Search, Settings, Onboarding, nudges, Watch nudge + complications.
   Owned by the system builder. Uses only M.ui helpers and local helpers below. */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx;
  const S = () => M.store.state;
  const V = M.view;

  /* =================================================================== mock data */
  const baseSeed = M.seed;
  M.seed = (phase) => {
    const s = baseSeed(phase);
    const am = phase === 'am';
    s.inbox = [
      { id: 'i-1', kind: 'unsure', text: 'dj class saturday?', guess: 'event · Sat 2 PM', source: 'Wed, Dec 16 page', hand: true, age: 1, why: 'Saturdays at 2, last month' },
      { id: 'i-erase', kind: 'erased', text: 'call the loft about parking', guess: 'task · social club', source: 'Thu, Dec 17 page', hand: true, age: 0 },
      { id: 'i-dupe', kind: 'dupe', text: 'venue shortlist, 3 max', guess: 'same as venue shortlist', twin: 't-venue', source: 'Thu, Dec 17 page', hand: true, age: 0 },
      { id: 'i-ink', kind: 'ink', text: 'spanish flashcards', guess: 'task · spanish flashcards?', source: 'Wed, Dec 16 page', hand: true, age: 1 },
      { id: 'i-2', kind: 'capture', text: 'nebula vet in january', guess: 'task · January', source: 'Watch · voice', age: 2 },
      { id: 'i-maria', kind: 'capture', text: 'what maria said about the shoes', guess: '', source: 'iPhone · typed', age: 3, why: 'a note about Maria, or a task?' },
    ];
    s.inboxOld = [
      { id: 'i-old1', kind: 'capture', text: 'look into podcast mics', guess: 'anytime', source: 'Mac · typed', age: 16 },
      { id: 'i-old2', kind: 'unsure', text: 'label maker?', guess: 'anytime?', source: 'Mon, Nov 30 page', hand: true, age: 19 }
    ];
    if (!s.trash || !s.trash.length) s.trash = [
      { id: 'tr-a', title: 'old packing list', kind: 'note', when: 'Dec 9', list: 'notes', item: { id: 'n-old-pack', title: 'old packing list', topic: 'Lists', date: 'Nov 28', pinned: false, text: 'swimsuit, sandals, charger' } },
      { id: 'tr-b', title: 'call the caterer', kind: 'task', when: 'Dec 2', list: 'anytime', item: { id: 'a-caterer', title: 'call the caterer', done: false } },
      { id: 'tr-c', title: 'Garden Room', kind: 'place', when: 'Nov 30', item: { id: 'c-gone', title: 'Garden Room' } }
    ];
    s.prefs = Object.assign({}, s.prefs || {}, { weekStart: (M.view.sys && M.view.sys.weekStart) || 'Mon' });
    s.syFiled = am ? [
      { id: 'f-a', t: 'wedding guest dress', to: 'today · from yesterday', at: '7:02 AM' }
    ] : [
      { id: 'f-1', t: 'cat food for nebula', to: 'task · today', at: '2:04 PM' },
      { id: 'f-2', t: 'venue shortlist', to: 'task · social club', at: '2:04 PM' },
      { id: 'f-3', t: 'walk at 5:30', to: 'habit session · 5:30', at: '2:04 PM' },
      { id: 'f-4', t: 'draft ch 7 after dinner', to: '8:00 PM · Of All the Stars', at: '2:04 PM' },
      { id: 'f-5', t: 'bible study 6:15', to: 'event · 6:15', at: '2:04 PM' },
      { id: 'f-6', t: 'feeling calm today', to: 'mood · calm', at: '2:04 PM' }
    ];
    s.syLog = [
      ...(am ? [] : [
        { id: 'l-1', day: 'Today', at: '2:04 PM', t: 'Filed 6 things from Thursday’s page', k: 'file' },
        { id: 'l-2', day: 'Today', at: '2:04 PM', t: 'Linked “text zoya re: co-host” to Zoya', k: 'link' },
        { id: 'l-3', day: 'Today', at: '2:04 PM', t: 'Counted the 5:30 walk toward your steps', k: 'link' }
      ]),
      { id: 'l-4', day: 'Today', at: '7:02 AM', t: 'Moved wedding guest dress to today', k: 'move' },
      { id: 'l-5', day: 'Today', at: '6:40 AM', t: 'Sent “nebula vet in january” to Inbox', k: 'inbox' },
      { id: 'l-6', day: 'Yesterday', at: '9:40 PM', t: 'Filed 5 things from Wednesday’s page', k: 'file' },
      { id: 'l-7', day: 'Yesterday', at: '9:40 PM', t: 'Added “zoya might co-host” to the social club notes', k: 'link' },
      { id: 'l-8', day: 'Yesterday', at: '7:15 PM', t: 'Counted spanish class toward your streak', k: 'habit' }
    ];
    s.ask = { thread: am ? [] : [
      { id: 'q0', who: 'me', t: 'what’s left for the social club?', at: 'earlier today' },
      { id: 'a0', who: 'mira', key: 'club', at: 'earlier today' }
    ] };
    s.notes.push(
      { id: 'n-price', title: 'Mira pricing thoughts', topic: 'Ideas', date: 'Dec 10', project: 'p-mira', pinned: false, text: 'Free on the device. Pay only for cloud AI. No ads, ever. Ask early users before deciding.' },
      { id: 'n-unsorted', title: 'Unsorted', topic: 'Inbox', date: 'Dec 13', pinned: false, text: 'string lights for the club?\nthat ramen place maria liked\nreturn the blue sweater', unsorted: true }
    );
    if (s.pages[2]) s.pages[2].lines.push({ t: 'venue deposit due mar 1', to: 'task · social club', mark: '' });
    if (s.pages[1]) s.pages[1].lines.push({ t: 'mira pricing: ask early users first', to: 'note · Mira app', mark: '' });
    return s;
  };

  /* =================================================================== settings state (UI, survives reseeds) */
  V.sys = V.sys || {
    lightTheme: 'studio', darkTheme: 'ink', appearance: 'light',
    ai: 'device', key: null, proactive: 'helpful',
    privacy: { notebook: false, items: true, notes: true, health: false, people: false, location: false },
    weekStart: 'Mon', resetDay: 'Sun', remindDay: 'feb26', remindH: 9, accent: null, paperTone: 0, dayEnd: 3, start: 8, startOn: true, close: 21, closeOn: true, resetH: 17, resetOn: true,
    paper: 'lined', flow: 'scroll', hand: 'right', marks: true, markInk: 'amber',
    quietFrom: 22, quietTo: 7, maxDay: 4,
    kinds: { reminders: 'banner', pacing: 'banner', resurfacing: 'banner', rituals: 'banner', errands: 'off' },
    cals: { personal: true, work: true, holidays: true, birthdays: false, church: true },
    health: true, spotify: false, covers: { books: true, films: true, games: true, music: false }, contacts: 3,
    tzAuto: true, travel: 'home', location: 'using',
    imported: {}, importing: null, backup: '2:04 AM', notify: false
  };

  /* =================================================================== small local helpers */
  const tg = (on, action, data, label) => `<button class="${cx('sy-tg', on && 'on')}" role="switch" aria-checked="${on ? 'true' : 'false'}" ${label ? `aria-label="${esc(label)}"` : ''} data-action="${action}" ${U.data(data || {})}><i></i></button>`;
  /** a tappable value inside a sentence, underlined in pencil: opens the time or day picker */
  const tv = (k, label, kind) => `<button class="sy-tv" data-action="${kind ? 'pick.day' : 'pick.time'}" data-k="${k}" ${kind === 'remday' ? 'data-list="rem"' : ''} aria-label="Change ${esc(label)}">${esc(label)}</button>`;
  const REM_DAYS = { feb22: 'Mon, Feb 22', feb24: 'Wed, Feb 24', feb26: 'Fri, Feb 26', feb28: 'Sun, Feb 28' };
  const DAYS = [['Mon', 'Monday'], ['Tue', 'Tuesday'], ['Wed', 'Wednesday'], ['Thu', 'Thursday'], ['Fri', 'Friday'], ['Sat', 'Saturday'], ['Sun', 'Sunday']];
  const dayName = (d) => (DAYS.find(([s]) => s === d) || [d, d])[1];
  /** a sentence row in Fraunces: words with tappable values, optional control on the right */
  const sentence = (html, ctrl, o) => `<div class="${cx('sy-sent', o && o.cls)}"><span class="sy-sent-t">${html}</span>${ctrl ? `<span class="sy-row-c">${ctrl}</span>` : ''}</div>`;
  const row = (title, sub, ctrl, o) => `<div class="${cx('sy-row', o && o.cls)}"><span class="sy-row-b"><span class="sy-row-t">${title}</span>${sub ? `<span class="sy-row-s">${sub}</span>` : ''}</span><span class="sy-row-c">${ctrl || ''}</span></div>`;
  const hm = (h) => { h = ((h % 24) + 24) % 24; const H = Math.floor(h + 1e-6), m = Math.round((h - H) * 60); return `${((H + 11) % 12) + 1}:${String(m).padStart(2, '0')} ${H < 12 ? 'AM' : 'PM'}`; };
  const hr = hm;
  const get = (k) => k.split('.').reduce((o, p) => o && o[p], V.sys);
  const put = (k, v) => { const p = k.split('.'), last = p.pop(); const o = p.reduce((a, q) => a[q], V.sys); o[last] = v; };
  const hl = (text, q) => { if (!q) return esc(text); const i = text.toLowerCase().indexOf(q.toLowerCase()); if (i < 0) return esc(text); return esc(text.slice(0, i)) + `<mark class="sy-hl">${esc(text.slice(i, i + q.length))}</mark>` + esc(text.slice(i + q.length)); };
  /** destructive action: one muted red link everywhere (C-10). Swap for the shared btn-danger once it lands. */
  /** destructive action: the shared muted red link (Cohesion v2) */
  const dangerBtn = (label, action, data, o) => `<button class="${cx('btn', o && o.solid ? 'btn-danger-solid' : 'btn-danger', o && o.size === 'md' ? '' : 'btn-sm', o && o.disabled && 'disabled')}" data-action="${action}" ${U.data(data || {})} ${o && o.disabled ? 'aria-disabled="true"' : ''}>${label}</button>`;
  /** page header: the shared U.pageHead (grey Inter subtitle, right actions, auto back on touch for Inbox/Search/Settings) */
  const pageHead = (ctx, title, meta, right) => U.pageHead(ctx, { title, sub: meta, actions: right || '' });
  const backBtn = () => `<button class="ph-back" data-action="nav.back">${U.icon('chevL', 15)}<span>${esc(M.view.prevTitle || 'Today')}</span></button>`;
  const scrollTop = () => { const sc = document.querySelector('.m-scroll'); if (sc) sc.scrollTop = 0; };
  const mono = (name, size) => `<span class="sy-mono" style="width:${size}px;height:${size}px;font-size:${Math.round(size * 0.44)}px">${esc(name[0].toUpperCase())}</span>`;
  /** handwriting scribble for illegible ink */
  const scribble = (fresh) => `<svg class="sy-scrib ${fresh ? 'draw' : ''}" viewBox="0 0 220 44" width="220" height="44" aria-label="Handwriting Mira could not read" role="img"><path d="M6 30 C 12 8, 20 8, 22 26 S 30 36, 36 20 S 44 6, 48 24 C 50 34, 58 34, 62 22 S 70 12, 74 26 L 80 26 M 92 30 C 96 14, 104 12, 106 24 S 112 34, 120 18 C 124 10, 128 30, 134 28 S 142 14, 148 22 S 156 34, 162 24 C 168 14, 172 16, 176 26 S 186 32, 192 18 L 198 30 M 204 14 l 4 16" pathLength="100"/></svg>`;

  /* =================================================================== INBOX */
  const KIND_LABEL = { unsure: 'Not sure how to file', erased: 'Erased line', dupe: 'Possible duplicate', ink: 'Couldn’t read this', capture: 'Couldn’t file' };
  const guessTag = (g, cls) => g ? `<span class="${cx('chip', 'chip--suggested', 'sy-guess', cls)}">${U.glyph(/^event/.test(g) ? 'event' : /habit/.test(g) ? 'habit' : /note/.test(g) ? 'routine' : 'task', 10)}<span>${esc(g)}</span></span>` : '';
  V.syEdit = V.syEdit || {};
  const OPT = { kind: ['task', 'event', 'note', 'habit'], when: ['today', 'Fri', 'Sat', 'next week', 'January', 'anytime'], proj: ['social club', 'Of All the Stars', 'Puerto Rico trip', 'Mira app'] };

  const WDN = { Mon: 'Monday', Tue: 'Tuesday', Wed: 'Wednesday', Thu: 'Thursday', Fri: 'Friday', Sat: 'Saturday', Sun: 'Sunday' };
  /** "Wed, Dec 16 page" → "from Wednesday’s page"; today’s page → "from today’s page"; captures stay plain ("from Watch") */
  const srcLabel = (src) => { const m = /^(\w{3}), (\w{3}) (\d+) page$/.exec(src || ''); if (m) return m[2] === 'Dec' && +m[3] === 17 ? 'from today’s page' : +m[3] >= 11 && m[2] === 'Dec' ? `from ${WDN[m[1]]}’s page` : `from your ${m[2]} ${m[3]} page`; return 'from ' + (src || '').split(' · ')[0]; };
  function ibItem(it, ctx, i) {
    const s = ctx.state, ed = V.syEdit[it.id], fresh = ctx.fresh;
    const text = it.kind === 'ink' ? scribble(fresh) : it.hand ? `<span class="sy-ink ${it.kind === 'erased' ? 'erased' : ''}">${esc(it.text)}</span>` : `<span class="sy-typed">${esc(it.text)}</span>`;
    let body = '', acts = '';
    if (it.kind === 'erased') {
      body = `<p class="sy-q">This was erased from your page. Delete its task too?</p>`;
      acts = U.btn('Keep the task', { action: 'ib.resolve', data: { id: it.id, r: 'keep' }, kind: 'ghost', size: 'sm' }) + dangerBtn('Delete the task', 'ib.resolve', { id: it.id, r: 'delete' });
    } else if (it.kind === 'dupe') {
      const tw = M.store.find(it.twin);
      body = `<div class="sy-twins"><div class="sy-twin"><span class="k">New</span><span class="sy-ink sm">${esc(it.text)}</span></div><span class="sy-twin-eq">≈</span><div class="sy-twin"><span class="k">Already have</span><span class="sy-twin-t">${U.glyph('task')} ${esc(tw ? tw.title : 'venue shortlist')}</span>${U.chip('social club')}</div></div>`;
      acts = U.btn('Merge', { action: 'ib.resolve', data: { id: it.id, r: 'merge' }, kind: 'dark', size: 'sm', icon: 'check' }) + U.btn('Keep both', { action: 'ib.resolve', data: { id: it.id, r: 'both' }, kind: 'ghost', size: 'sm' });
    } else if (it.kind === 'ink' && V.syInkType === it.id) {
      body = `<form class="sy-inkform" data-submit="ib.typed" ><input type="hidden" name="id" value="${it.id}"><input name="t" class="sy-inkin" placeholder="type what it says" autocomplete="off" autofocus><button class="btn btn-dark btn-sm">File it</button></form>`;
    } else {
      const g = ed ? `${ed.kind}${ed.when ? ' · ' + ed.when : ''}${ed.proj && ed.proj !== 'none' ? ' · ' + ed.proj : ''}` : it.guess;
      body = `<div class="sy-guessrow">${g ? `<span class="k">Mira’s guess</span>${guessTag(g, ed && 'pop')}` : ''}${it.why ? U.pencil(it.why, { cls: 'sy-why' }) : ''}</div>`;
      acts = (g ? U.btn(it.kind === 'ink' ? 'Yes, that' : ed ? 'File it' : 'Accept', { action: 'ib.accept', data: { id: it.id }, kind: 'dark', size: 'sm', icon: 'check' }) : '') +
        U.btn(ed ? 'Close' : it.kind === 'ink' ? 'Type it' : g ? 'Change' : 'File it', { action: it.kind === 'ink' && !ed ? 'ib.type' : 'ib.change', data: { id: it.id }, kind: g ? 'ghost' : 'dark', size: 'sm', icon: ed ? null : 'pencil' }) +
        (it.kind !== 'ink' ? U.btn('Edit…', { sheet: 'edit', data: { id: it.id }, kind: 'link', size: 'sm' }) : '');
    }
    const del = `<button class="sy-del" data-action="ib.delete" data-id="${it.id}" aria-label="Delete">${U.icon('close', 15)}</button>`;
    const drawer = ed ? `<div class="sy-drawer">${Object.entries(OPT).map(([k, opts]) => `<div class="sy-opt"><span class="k">${{ kind: 'As', when: 'When', proj: 'Project' }[k]}</span><span class="sy-opt-c">${opts.map((o) => `<button class="${cx('chip', 'sy-ochip', ed[k] === o && 'chip--on')}" data-action="ib.opt" data-id="${it.id}" data-k="${k}" data-v="${o}">${o}</button>`).join('')}</span></div>`).join('')}</div>` : '';
    return `<article class="${cx('sy-ib', 'sy-ib-' + it.kind, fresh && 'rise', ed && 'editing')}" data-key="${it.id}" style="${fresh ? `animation-delay:${(0.05 + i * 0.06).toFixed(2)}s` : ''}">
<div class="sy-ib-top"><span class="k sy-ib-k">${KIND_LABEL[it.kind]}</span><span class="sy-ib-src">${it.hand ? U.icon('pencil', 12) : it.source.startsWith('Watch') ? U.icon('mic', 12) : U.icon('inbox', 12)} ${esc(srcLabel(it.source))}</span>${del}</div>
<div class="sy-ib-text">${text}</div>${body}${acts ? `<div class="sy-ib-acts">${acts}</div>` : ''}${drawer}</article>`;
  }
  function filedRing(ctx, size) {
    const s = ctx.state, f = s.syFiled.length, w = s.inbox.length, p = f / Math.max(1, f + w), r = 30, C = 2 * Math.PI * r;
    const clear = false;
    return `<div class="sy-ring ${M.flashed('sy:filed') ? 'bump' : ''}"><svg width="${size}" height="${size}" viewBox="0 0 76 76"><circle cx="38" cy="38" r="${r}" class="hr-track" stroke-width="5"/><circle cx="38" cy="38" r="${r}" class="hr-fill sy-ring-f" stroke-width="5" stroke-dasharray="${(p * C).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 38 38)"/>${clear ? `<path d="M26 39l8 8 16-17" class="sy-ring-tick" pathLength="24"/>` : ''}</svg><span class="sy-ring-n"><b class="num">${f}</b><small>filed</small></span></div>`;
  }
  function filedCard(ctx) {
    const s = ctx.state;
    return `<section class="card sy-filed">${U.head('Filed today')}<div class="sy-filed-top">${filedRing(ctx, 84)}<p class="sy-filed-p">${s.inbox.length ? '' : ''}</p></div><div class="sy-flist">${s.syFiled.slice(0, 6).map((f) => `<div class="${cx('sy-fl', M.flashed('sy:f:' + f.id) && 'new')}" data-key="${f.id}">${U.icon('check', 13)}<span class="sy-fl-t">${esc(f.t)}</span><span class="sy-fl-to">${esc(f.to)}</span></div>`).join('')}${s.syFiled.length > 6 ? `<span class="meta sy-more">+${s.syFiled.length - 6} more</span>` : ''}</div></section>`;
  }
  function unsortedCard(ctx) {
    const s = ctx.state, old = s.inboxOld || [], note = s.notes.find((n) => n.id === 'n-unsorted');
    const lines = note ? note.text.split('\n') : [];
    return `<section class="card sy-unsorted">${U.head('Unsorted', old.length ? `${old.length} older` : '')}${old.length ? `<div class="sy-old">${old.map((x) => `<div class="sy-old-r" data-key="${x.id}"><span class="${x.hand ? 'sy-ink sm' : 'sy-typed sm'}">${esc(x.text)}</span><span class="meta">${x.age} days</span></div>`).join('')}</div><div class="sy-ib-acts">${U.btn('File these', { action: 'ib.fold', kind: 'soft', size: 'sm' })}</div>` : ''}<div class="sy-unote" data-route="/library/note" data-p-id="n-unsorted"><span class="sy-unote-h">${U.icon('book', 13)} Unsorted note</span>${lines.slice(-4).map((l, i) => `<span class="${cx('sy-ink sm', M.flashed('sy:fold') && i >= lines.length - 2 - 0 && 'write')}">${esc(l)}</span>`).join('')}</div></section>`;
  }
  function inboxEmpty(ctx) {
    return `<div class="sy-clear"><svg width="96" height="96" viewBox="0 0 96 96"><circle cx="48" cy="48" r="40" class="sy-clear-c" pathLength="100"/><path d="M32 49l11 11 22-24" class="sy-clear-t" pathLength="100"/></svg><h2 class="ttl">Inbox clear</h2></div>`;
  }
  function inboxList(ctx) {
    const s = ctx.state, now = s.inbox.filter((x) => x.age < 14);
    if (!now.length) return inboxEmpty(ctx);
    return `<div class="sy-iblist">${now.map((it, i) => ibItem(it, ctx, i)).join('')}</div>`;
  }
  /** iPhone: one card on top, the rest as a short "next up" list, so the tab stays one screen */
  function inboxStack(ctx) {
    const s = ctx.state, now = s.inbox.filter((x) => x.age < 14);
    if (!now.length) return inboxEmpty(ctx);
    const top = now[0], rest = now.slice(1), max = V.syIbAll ? rest.length : 3;
    const nx = rest.slice(0, max).map((it) => `<button class="sy-nx" data-action="ib.top" data-id="${it.id}" data-key="nx-${it.id}"><span class="sy-nx-k">${KIND_LABEL[it.kind]}</span><span class="${it.hand ? 'sy-ink sm' : 'sy-typed sm'}">${it.kind === 'ink' ? '(handwriting)' : esc(it.text)}</span>${U.icon('chevR', 14, 'ic sy-nx-c')}</button>`).join('');
    return `<div class="sy-stack ${rest.length ? 'has-more' : ''}">${ibItem(top, Object.assign({}, ctx, { fresh: ctx.fresh || M.flashed('sy:top') }), 0)}</div>${rest.length ? `<div class="sy-next-up">${nx}${rest.length > max ? `<button class="more" data-action="ib.all">+${rest.length - max} more</button>` : ''}</div>` : ''}`;
  }
  M.register('/inbox', {
    ownTabs: true,
    title: 'Inbox',
    render(ctx) {
      const s = ctx.state, n = s.inbox.length, fresh = s.inbox.filter((x) => x.age < 14).length;
      const right = fresh > 1 && s.inbox.some((x) => x.guess && x.kind !== 'erased' && x.kind !== 'dupe' && x.age < 14) ? U.btn('Accept every guess', { action: 'ib.acceptAll', kind: 'soft', icon: 'check' }) : '';
      const head = ctx.isPhone ? U.pageHead(ctx, { title: 'Inbox' }) : pageHead(ctx, 'Inbox', n ? `${n} waiting` : 'Nothing waiting', ctx.isPhone ? '' : right);
      if (ctx.isPhone) {
        const tab = V.syIbTab || 'wait';
        const tabs = U.phoneTabs(ctx, [['wait', `Waiting${fresh ? ' · ' + fresh : ''}`], ['filed', 'Filed'], ['unsorted', 'Unsorted']], tab, { action: 'ib.tab' });
        const body = tab === 'wait' ? inboxStack(ctx) + (right ? `<div class="sy-ph-acts">${right}</div>` : '') : tab === 'filed' ? filedCard(ctx) : unsortedCard(ctx);
        return head + tabs + `<div class="sy-sec" data-key="${tab}">${body}</div>`;
      }
      if (ctx.isPadP) return head + `<div class="sy-ib-p">${filedCard(ctx)}</div>${inboxList(ctx)}<div class="sy-ib-p2">${unsortedCard(ctx)}</div>`;
      return head + `<div class="sy-grid sy-grid-ib"><div class="col">${inboxList(ctx)}</div><div class="col">${filedCard(ctx)}${unsortedCard(ctx)}</div></div>`;
    }
  });

  /* inbox actions: everything files away with motion first */
  function fileAway(id, fn, msg, undoable) {
    const el = document.querySelector(`.sy-ib[data-key="${id}"]`);
    const go = () => {
      const s = S(), i = s.inbox.findIndex((x) => x.id === id); if (i < 0) return; const it = s.inbox[i];
      const snap = { inbox: s.inbox.slice(), filed: s.syFiled.slice(), tasks: s.tasks.slice(), anytime: s.anytime.slice() };
      M.flash('sy:filed'); M.flash('sy:top');
      M.store.set(() => { s.inbox.splice(i, 1); delete V.syEdit[id]; fn && fn(s, it); });
      M.toast(msg, undoable === false ? null : () => M.store.set(() => { s.inbox = snap.inbox; s.syFiled = snap.filed; s.tasks = snap.tasks; s.anytime = snap.anytime; }));
    };
    if (el) {
      el.style.height = el.offsetHeight + 'px'; void el.offsetHeight;
      el.classList.add(msg.startsWith('Deleted') ? 'sy-tossing' : 'sy-filing');
      setTimeout(go, 430);
    } else go();
  }
  const addFiled = (s, t, to) => { const id = 'f-' + M.uid(); s.syFiled.unshift({ id, t, to, at: M.fmtH(M.now() % 24, true) }); M.flash('sy:f:' + id); };
  M.action('ib.top', (d) => { const s = S(), i = s.inbox.findIndex((x) => x.id === d.id); if (i < 0) return; const [it] = s.inbox.splice(i, 1); s.inbox.unshift(it); M.flash('sy:top'); M.store.set({}); scrollTop(); });
  M.action('ib.all', () => { V.syIbAll = true; M.store.set({}); });
  M.action('ib.tab', (d) => { V.syIbTab = d.id; V.fresh = true; M.render(false); scrollTop(); });
  M.action('ib.accept', (d) => {
    const it = S().inbox.find((x) => x.id === d.id); if (!it) return; const ed = V.syEdit[d.id];
    const to = ed ? `${ed.kind}${ed.when ? ' · ' + ed.when : ''}${ed.proj && ed.proj !== 'none' ? ' · ' + ed.proj : ''}` : it.guess.replace(/\?$/, '');
    fileAway(d.id, (s) => { addFiled(s, it.text, to); if (/today/.test(to)) s.tasks.push({ id: 't-' + M.uid(), title: it.text, chip: 'today', done: false }); else if (/anytime/.test(to)) s.anytime.unshift({ id: 'a-' + M.uid(), title: it.text, done: false }); }, `Filed · ${to}`);
  });
  M.action('ib.resolve', (d) => {
    const it = S().inbox.find((x) => x.id === d.id); if (!it) return;
    const msg = { delete: 'Deleted the line’s task too', keep: 'Kept the task', merge: 'Merged into venue shortlist', both: 'Kept both' }[d.r];
    fileAway(d.id, (s) => { if (d.r === 'keep') addFiled(s, it.text, 'task · social club'); if (d.r === 'merge') addFiled(s, it.text, 'merged · venue shortlist'); if (d.r === 'both') { addFiled(s, it.text, 'task · social club'); } }, msg);
  });
  M.action('ib.delete', (d) => fileAway(d.id, null, 'Deleted from Inbox'));
  M.action('ib.change', (d) => { if (V.syEdit[d.id]) delete V.syEdit[d.id]; else { const it = S().inbox.find((x) => x.id === d.id) || {}; const g = it.guess || ''; V.syEdit[d.id] = { kind: (g.match(/^(task|event|note|habit)/) || [])[1] || 'task', when: /Sat/.test(g) ? 'Sat' : /January/.test(g) ? 'January' : /anytime/.test(g) ? 'anytime' : '', proj: /club/.test(g) ? 'social club' : '' }; } M.store.set({}); });
  M.action('ib.opt', (d) => { const e = V.syEdit[d.id]; if (!e) return; e[d.k] = e[d.k] === d.v && d.k !== 'kind' ? '' : d.v; M.store.set({}); });
  M.action('ib.type', (d) => { V.syInkType = d.id; M.store.set({}); setTimeout(() => { const i = document.querySelector('.sy-inkin'); if (i) i.focus(); }, 50); });
  M.action('ib.typed', (d) => { const t = (d.t || '').trim() || 'spanish flashcards'; V.syInkType = null; fileAway(d.id, (s) => { addFiled(s, t, 'task · anytime'); s.anytime.unshift({ id: 'a-' + M.uid(), title: t, done: false }); }, `Filed “${t}” to Anytime`); });
  M.action('ib.acceptAll', () => {
    const s = S(), list = s.inbox.filter((x) => x.guess && x.kind !== 'erased' && x.kind !== 'dupe' && x.age < 14);
    list.forEach((x, i) => { const el = document.querySelector(`.sy-ib[data-key="${x.id}"]`); if (el) { el.style.height = el.offsetHeight + 'px'; void el.offsetHeight; setTimeout(() => el.classList.add('sy-filing'), i * 90); } });
    setTimeout(() => {
      const snap = { inbox: s.inbox.slice(), filed: s.syFiled.slice() }; M.flash('sy:filed');
      M.store.set(() => { list.forEach((x) => addFiled(s, x.text, x.guess.replace(/\?$/, ''))); s.inbox = s.inbox.filter((x) => !list.includes(x)); });
      M.toast(`Filed ${list.length}`, () => M.store.set(() => { s.inbox = snap.inbox; s.syFiled = snap.filed; }));
    }, 430 + list.length * 90);
  });
  M.action('ib.fold', () => {
    const s = S(), old = s.inboxOld || []; if (!old.length) return; const note = s.notes.find((n) => n.id === 'n-unsorted');
    const snap = { old: old.slice(), text: note.text };
    document.querySelectorAll('.sy-old-r').forEach((el, i) => setTimeout(() => el.classList.add('sy-folding'), i * 100));
    setTimeout(() => { M.flash('sy:fold'); M.store.set(() => { note.text += '\n' + old.map((x) => x.text).join('\n'); s.inboxOld = []; }); M.toast(`Folded ${old.length} into Unsorted`, () => M.store.set(() => { s.inboxOld = snap.old; note.text = snap.text; })); }, 520);
  });

  /* =================================================================== ASK MIRA */
  const SUGGEST = ['when is the venue deposit due', 'what did I write about pricing', 'move these to Friday', 'when is mom’s birthday', 'what’s left for the social club?'];
  function matchQ(q) {
    q = q.toLowerCase();
    if (/deposit|loft/.test(q)) return 'deposit';
    if (/pric/.test(q)) return 'pricing';
    if (/move|friday|reschedul/.test(q)) return 'movefri';
    if (/mom|birthday/.test(q)) return 'mom';
    if (/club|venue/.test(q)) return 'club';
    return 'none';
  }
  const openTasks = () => S().tasks.filter((t) => !t.done && t.chip !== 'today');
  const ANSWERS = {
    deposit: () => ({ text: 'The venue deposit is due <b>Monday, March 1</b>, a month before the club opens. The Loft on 9th is first on your shortlist.', cites: [{ type: 'page', id: 'pg-15', line: 'venue deposit due mar 1', label: 'Tue, Dec 15 · your page' }, { type: 'place', id: 'c-loft', label: 'The Loft on 9th', sub: 'Places' }, { type: 'project', id: 'p-club', label: 'social club', sub: 'hard deadline Mar 31' }], act: { kind: 'remind', label: 'Remind me Feb 26' }, where: 'on device' }),
    pricing: () => ({ text: 'You wrote about pricing twice:<ul><li>Free on the device; pay only for cloud AI.</li><li>No ads, ever.</li><li>Ask early users before deciding.</li></ul>', cites: [{ type: 'note', id: 'n-price', label: 'Mira pricing thoughts', sub: 'note · Dec 10' }, { type: 'page', id: 'pg-16', line: 'mira pricing: ask early users first', label: 'Wed, Dec 16 · your page' }], where: 'on device' }),
    movefri: (m) => { const t = (m.items || openTasks()); return t.length ? { text: `These have no time and are still open: ${t.map((x) => `<b>${esc(x.title)}</b>`).join(t.length > 2 ? ', ' : ' and ')}. Move ${t.length > 1 ? 'them' : 'it'} to Friday, Dec 18?`, cites: t.map((x) => ({ type: 'item', id: x.id, label: x.title, sub: x.chip || 'today' })), act: { kind: 'movefri', label: `Review the move` }, where: 'on device' } : { text: 'Nothing open without a time is left on today. All clear.', cites: [], where: 'on device' }; },
    moved: (m) => ({ text: `Done. ${m.n} moved to Friday. They’ll be on Friday’s page.`, cites: [], undo: m.logId, where: 'on device' }),
    reminded: (m) => ({ text: 'Done. Reminder set for the venue deposit.', cites: [], undo: m.logId, where: 'on device' }),
    mom: () => ({ text: 'Mom’s birthday is <b>Saturday, January 9</b>, 23 days from today. You noted a gift on your Dec 15 page, and <b>gift for mom</b> is waiting in Anytime.', cites: [{ type: 'person', id: 'mom', label: 'Mom', sub: 'birthday Jan 9' }, { type: 'page', id: 'pg-15', line: 'mom bday jan 9 → gift', label: 'Tue, Dec 15 · your page' }, { type: 'item', id: 'a-7', label: 'gift for mom', sub: 'Anytime' }], where: 'on device' }),
    club: () => { const p = S().projects.find((x) => x.id === 'p-club') || {}, sp = M.sel && M.sel.project ? M.sel.project('p-club') : null; const dn = sp ? sp.done : p.done || 0, tt = sp ? sp.total : p.total || 0, nx = (sp && sp.nextTitle) || p.next || 'venue shortlist'; return { text: `Social club is <b>${dn} of ${tt}</b> done, with a ${p.deadlineKind || 'hard'} deadline of <b>${p.deadline === 'Mar 31' || !p.deadline ? 'March 31' : esc(p.deadline)}</b>. Next up: <b>${esc(nx)}</b>. Three venues are already saved, and Zoya may co-host.`, cites: [{ type: 'project', id: 'p-club', label: 'social club', sub: `${dn} of ${tt} · Mar 31` }, { type: 'item', id: 't-venue', label: 'venue shortlist', sub: 'today' }, { type: 'note', id: 'n-5', label: 'Zoya as co-host', sub: 'note · Dec 16' }], where: 'on device' }; },
    none: (m) => ({ text: 'Nothing about that yet.', cites: [], search: m.q, where: 'on device' })
  };
  function cite(c) {
    const open = c.type === 'page' ? 'data-route="/notebook"' : c.type === 'note' ? `data-route="/library/note" data-p-id="${c.id}"` : c.type === 'project' ? `data-route="/vision/project" data-p-id="${c.id}"` : c.type === 'person' ? `data-route="/library/person" data-p-id="${c.id}"` : c.type === 'place' ? `data-sheet="collection-item" data-id="${c.id}"` : `data-sheet="item" data-id="${c.id}"`;
    if (c.type === 'page') return `<button class="sy-cite sy-cite-page" ${open}><span class="sy-cite-paper"><span class="sy-ink sm hlm">${esc(c.line)}</span></span><span class="sy-cite-l">${U.icon('pencil', 11)} ${esc(c.label)}</span></button>`;
    const ic = c.type === 'person' ? mono(c.label, 22) : c.type === 'note' ? `<span class="sy-cite-ic">${U.icon('book', 13)}</span>` : c.type === 'place' ? `<span class="sy-cite-ic">${U.cover(U.findItem(S(), c.id) || { cover: { g: '#ccc' }, title: '' }, 20, 26, { title: false })}</span>` : `<span class="sy-cite-ic">${U.glyph(c.type === 'project' ? 'event' : 'task', 11)}</span>`;
    return `<button class="sy-cite" ${open}>${ic}<span class="sy-cite-b"><span class="sy-cite-t">${esc(c.label)}</span>${c.sub ? `<span class="sy-cite-s">${esc(c.sub)}</span>` : ''}</span></button>`;
  }
  function msg(m, ctx, last) {
    if (m.who === 'me') return `<div class="sy-me ${M.flashed('ask:' + m.id) ? 'rise' : ''}" data-key="${m.id}"><span>${esc(m.t)}</span></div>`;
    if (m.pending) return `<div class="sy-mira pending" data-key="${m.id}">${U.orb(26, 'breathe')}<span class="sy-think"><i></i><i></i><i></i></span></div>`;
    const a = ANSWERS[m.key](m), fl = M.flashed('ask:' + m.id);
    const log = m.undo ? (S().syLog.find((l) => l.id === m.undo) || {}) : null;
    return `<div class="sy-mira" data-key="${m.id}">${U.orb(26)}<div class="sy-mira-b"><div class="sy-ans ${fl ? 'write' : ''}">${a.text}</div>${a.cites.length ? `<div class="sy-cites ${fl ? 'rise' : ''}" style="${fl ? 'animation-delay:.5s' : ''}"><span class="k">From</span>${a.cites.map(cite).join('')}</div>` : ''}<div class="sy-ans-f ${fl ? 'rise' : ''}" style="${fl ? 'animation-delay:.7s' : ''}">${a.act && !m.acted ? U.btn(a.act.label, { action: 'ask.act', data: { kind: a.act.kind, mid: m.id }, kind: 'dark', size: 'sm', icon: a.act.kind === 'movefri' ? 'chevR' : 'check' }) : ''}${log ? (log.undone ? `<span class="pencil">undone</span>` : U.btn('Undo', { action: 'log.undo', data: { id: log.id }, kind: 'ghost', size: 'sm', icon: 'undo' })) : ''}${a.search ? U.btn('Search instead', { route: '/search', kind: 'ghost', size: 'sm', icon: 'search' }) : ''}<span class="sy-where">${m.at}</span></div></div></div>`;
  }
  function thread(ctx) {
    const t = ctx.state.ask.thread;
    const empty = `<div class="sy-ask-empty ${ctx.fresh ? 'rise' : ''}">${U.orb(ctx.isPhone ? 54 : 64, 'breathe')}<h2 class="ttl">Ask about your own things</h2><p>Your pages, tasks and projects</p></div>`;
    return `<div class="sy-thread">${t.length ? `<div class="sy-day k">Today</div>` + t.map((m, i) => msg(m, ctx, i === t.length - 1)).join('') : empty}</div>`;
  }
  const suggestChips = (ctx, max) => `<div class="sy-sugg">${SUGGEST.slice(0, max || 5).map((q, i) => `<button class="chip sy-sq ${ctx.fresh ? 'rise' : ''}" style="${ctx.fresh ? `animation-delay:${0.2 + i * 0.07}s` : ''}" data-action="ask.q" data-q="${esc(q)}">${U.orb(10)}<span>${esc(q)}</span></button>`).join('')}</div>`;
  const composer = (ctx) => `<form class="sy-comp" data-submit="ask.send">${U.orb(20, 'breathe')}<input name="q" placeholder="Ask Mira…" autocomplete="off" ${ctx.isMac ? 'autofocus' : ''}><button type="button" class="sy-comp-b" data-action="ask.voice" aria-label="Speak">${U.icon('mic', 17)}</button><button class="sy-comp-send" aria-label="Send">${U.icon('chevR', 16)}</button></form>`;
  function logList(ctx, max) {
    const L = ctx.state.syLog, list = max ? L.slice(0, max) : L; let day = '';
    return `<div class="sy-log">${list.map((l) => { const d = l.day !== day ? `<span class="k sy-log-day">${(day = l.day)}</span>` : ''; return d + `<div class="${cx('sy-lr', l.undone && 'undone', M.flashed('log:' + l.id) && 'new')}" data-key="${l.id}"><span class="sy-lr-at">${l.at}</span><span class="sy-lr-t">${esc(l.t)}</span>${l.undone ? `<button class="btn btn-link btn-sm" data-action="log.redo" data-id="${l.id}">Redo</button>` : `<button class="btn btn-ghost btn-sm sy-lr-u" data-action="log.undo" data-id="${l.id}">${U.icon('undo', 12)}<span>Undo</span></button>`}</div>`; }).join('')}${max && L.length > max ? `<button class="more" data-sheet="mira-log">See all ${L.length}</button>` : ''}</div>`;
  }
  const logCard = (ctx, max) => `<section class="card sy-logc">${U.head('What Mira did')}${logList(ctx, max)}</section>`;
  const howCard = (ctx) => '' && `<section class="card sy-how">${U.head('How Mira answers')}<div class="sy-how-r">${U.icon('check', 14)}<span>Simple questions run on this ${ctx.isMac ? 'Mac' : ctx.isPhone ? 'iPhone' : 'iPad'}.</span></div><div class="sy-how-r">${U.icon('check', 14)}<span>Nothing changes until you confirm, and every change can be undone.</span></div><div class="sy-how-r off">${U.icon('close', 14)}<span>Notebook pages never go to the cloud.</span></div>${U.btn('AI privacy', { route: '/settings', data: { pSec: 'privacy' }, kind: 'link' })}</section>`;
  M.register('/ask', {
    ownTabs: true,
    title: 'Ask Mira',
    render(ctx) {
      if (ctx.isPhone) {
        const tab = V.syAskTab || 'ask';
        const tabs = U.phoneTabs(ctx, [['ask', 'Ask'], ['log', 'What Mira did']], tab, { action: 'ask.tab' });
        const body = tab === 'ask' ? thread(ctx) + suggestChips(ctx, ctx.state.ask.thread.length ? 3 : 5) + composer(ctx) : logCard(ctx);
        return tabs + `<div class="${cx('sy-sec', tab === 'ask' && 'sy-ask-dock', tab === 'ask' && !ctx.state.ask.thread.length && 'empty')}" data-key="${tab}">${body}</div>`;
      }
      const conv = `<section class="card sy-conv">${thread(ctx)}${suggestChips(ctx, ctx.state.ask.thread.length ? 3 : 5)}${composer(ctx)}</section>`;
      if (ctx.isPadL) {
        const tab = V.syAskTab || 'ask', n = ctx.state.syLog.filter((l) => !l.undone).length;
        const tabs = U.tabs([['ask', 'Ask'], ['log', `What Mira did · ${n}`]], tab, { action: 'ask.tab' });
        return pageHead(ctx, 'Ask Mira', '') + `<div class="sy-tabs">${tabs}</div><div class="sy-sec" data-key="${tab}">${tab === 'ask' ? conv : `<div class="sy-grid">${logCard(ctx)}${howCard(ctx)}</div>`}</div>`;
      }
      if (ctx.isPadP) return pageHead(ctx, 'Ask Mira') + conv + `<div class="sy-grid">${logCard(ctx, 5)}</div>`;
      return pageHead(ctx, 'Ask Mira', '') + `<div class="sy-grid sy-grid-ask"><div class="col">${conv}</div><div class="col">${logCard(ctx, 6)}${howCard(ctx)}</div></div>`;
    },
    mount(el, ctx) { if (V.syScrollEnd && ctx.isPhone) { V.syScrollEnd = false; const sc = document.querySelector('.m-scroll'); if (sc) setTimeout(() => sc.scrollTo({ top: sc.scrollHeight, behavior: 'smooth' }), 60); return; } if (V.syScrollEnd) { V.syScrollEnd = false; const sc = document.querySelector('.m-scroll'), c = document.querySelector('.sy-comp'); if (sc && c) sc.scrollTo({ top: sc.scrollTop + c.getBoundingClientRect().bottom - sc.getBoundingClientRect().bottom + 120, behavior: 'smooth' }); } }
  });
  const stamp = () => M.fmtH(M.now() % 24, true);
  function ask(q) {
    q = (q || '').trim(); if (!q) return; const s = S(), id = M.uid();
    M.flash('ask:q' + id);
    M.store.set(() => { s.ask.thread.push({ id: 'q' + id, who: 'me', t: q, at: stamp() }, { id: 'a' + id, who: 'mira', pending: true }); });
    V.syScrollEnd = true; M.rerender();
    setTimeout(() => { const m = s.ask.thread.find((x) => x.id === 'a' + id); if (!m) return; M.flash('ask:a' + id); M.store.set(() => { m.pending = false; m.key = matchQ(q); m.q = q; m.at = stamp(); if (m.key === 'movefri') m.items = openTasks().map((x) => ({ id: x.id, title: x.title, chip: x.chip })); }); V.syScrollEnd = true; M.rerender(); }, 1100);
  }
  M.action('ask.q', (d) => { if (V.device === 'phone') V.syAskTab = 'ask'; ask(d.q); });
  M.action('ask.send', (d, f) => { ask(d.q); const i = f.querySelector('input'); if (i) i.value = ''; });
  M.action('ask.tab', (d) => { V.syAskTab = d.id; V.fresh = true; M.render(false); scrollTop(); });
  M.action('ask.voice', () => { const i = document.querySelector('.sy-comp input'); if (!i) return; const words = 'when is mom’s birthday'.split(' '); i.value = ''; i.classList.add('listening'); words.forEach((w, k) => setTimeout(() => { i.value += (k ? ' ' : '') + w; if (k === words.length - 1) { i.classList.remove('listening'); setTimeout(() => { ask(i.value); i.value = ''; }, 400); } }, 260 * (k + 1))); });
  M.action('ask.act', (d) => M.sheet.open('mira-confirm', { kind: d.kind, mid: d.mid }));
  function logPush(t, k, undo) { const id = 'l-' + M.uid(); S().syLog.unshift({ id, day: 'Today', at: stamp(), t, k, undo }); M.flash('log:' + id); return id; }
  const UNDO = {};
  M.action('log.undo', (d) => { const l = S().syLog.find((x) => x.id === d.id); if (!l) return; if (UNDO[l.id]) UNDO[l.id].undo(); M.flash('log:' + l.id); M.store.set(() => { l.undone = true; }); M.renderSheet(); M.toast(`Undone · ${l.t}`, () => M.act('log.redo', d)); });
  M.action('log.redo', (d) => { const l = S().syLog.find((x) => x.id === d.id); if (!l) return; if (UNDO[l.id]) UNDO[l.id].redo(); M.store.set(() => { l.undone = false; }); M.renderSheet(); });

  /* ---- confirm-action sheet */
  V.syConfirmOff = V.syConfirmOff || {};
  M.registerSheet('mira-confirm', {
    size: 'sm',
    render(d, ctx) {
      if (d.kind === 'movefri') {
        const t = movable(d.mid);
        return `<div class="sy-cf-h">${U.orb(34, 'breathe')}<div><span class="k">Mira will</span><h2 class="ttl sheet-title">Move ${t.length} to Friday</h2></div></div><p class="sheet-sub"></p><div class="sy-cf-list">${t.map((x) => { const on = !V.syConfirmOff[x.id]; return `<div class="${cx('trow', 'sy-cf-r', !on && 'off')}">${U.check(on, { action: 'cf.tog', data: { id: x.id }, size: 20 })}<span class="trow-title">${esc(x.title)}</span><span class="sy-cf-diff"><s>${esc(x.chip || 'today')}</s> → <b>Fri, Dec 18</b></span></div>`; }).join('')}</div><p class="sy-cf-note">${U.icon('undo', 12)} You can undo this from the toast or from What Mira did.</p><div class="sheet-acts">${U.btn(`Move ${t.filter((x) => !V.syConfirmOff[x.id]).length}`, { action: 'cf.go', data: { kind: 'movefri', mid: d.mid }, kind: 'dark' })}<button class="btn btn-ghost" data-close-sheet>Not now</button></div>`;
      }
      return `<div class="sy-cf-h">${U.orb(34, 'breathe')}<div><span class="k">Mira will</span><h2 class="ttl sheet-title">Add a reminder</h2></div></div><div class="sy-cf-list"><div class="trow sy-cf-r">${U.glyph('task', 12)}<span class="trow-title">venue deposit due Mar 1</span></div></div>${sentence(`Remind me ${tv('remindDay', REM_DAYS[V.sys.remindDay], 'remday')} at ${tv('remindH', hm(V.sys.remindH))}`)}<div class="sheet-acts">${U.btn('Add reminder', { action: 'cf.go', data: { kind: 'remind', mid: d.mid }, kind: 'dark' })}<button class="btn btn-ghost" data-close-sheet>Not now</button></div>`;
    }
  });
  function movable(mid) { const m = S().ask.thread.find((x) => x.id === mid), ids = m && m.items ? m.items.map((x) => x.id) : null; return openTasks().filter((x) => !ids || ids.includes(x.id)); }
  M.action('cf.tog', (d) => { V.syConfirmOff[d.id] = !V.syConfirmOff[d.id]; M.renderSheet(); });
  M.action('cf.go', (d) => {
    const s = S(), src = s.ask.thread.find((x) => x.id === d.mid);
    if (d.kind === 'movefri') {
      const moving = movable(d.mid).filter((x) => !V.syConfirmOff[x.id]); if (!moving.length) { M.sheet.close(); return; }
      const idx = moving.map((x) => s.tasks.indexOf(x));
      const doIt = () => { s.tasks = s.tasks.filter((x) => !moving.includes(x)); };
      const undo = () => { moving.forEach((x, k) => s.tasks.splice(Math.min(idx[k], s.tasks.length), 0, x)); };
      M.sheet.close();
      const lid = logPush(`Moved ${moving.map((x) => x.title).join(' and ')} to Friday`, 'move');
      UNDO[lid] = { undo: () => M.store.set(undo), redo: () => M.store.set(doIt) };
      M.store.set(() => { doIt(); if (src) src.acted = true; s.ask.thread.push({ id: 'm' + lid, who: 'mira', key: 'moved', n: moving.length, logId: lid, at: stamp() }); });
      M.flash('ask:m' + lid); V.syScrollEnd = true; V.syConfirmOff = {};
      M.toast(`Moved ${moving.length} to Friday`, () => M.act('log.undo', { id: lid }));
    } else {
      M.sheet.close();
      const when = `${REM_DAYS[V.sys.remindDay]} · ${hm(V.sys.remindH)}`, rem = { id: 'rem-' + M.uid(), t: 'venue deposit due Mar 1', when };
      const lid = logPush('Added a reminder for the venue deposit · ' + REM_DAYS[V.sys.remindDay], 'remind');
      s.syReminders = s.syReminders || []; s.syReminders.push(rem);
      UNDO[lid] = { undo: () => { s.syReminders = s.syReminders.filter((r) => r !== rem); }, redo: () => { if (!s.syReminders.includes(rem)) s.syReminders.push(rem); } };
      M.store.set(() => { if (src) src.acted = true; s.ask.thread.push({ id: 'm' + lid, who: 'mira', key: 'reminded', logId: lid, at: stamp() }); });
      M.flash('ask:m' + lid); V.syScrollEnd = true;
      M.toast('Reminder added · ' + when, () => M.act('log.undo', { id: lid }));
    }
  });
  M.registerSheet('mira-log', {
    size: 'md',
    render(d, ctx) { return `<div class="sy-cf-h">${U.orb(30)}<div><h2 class="ttl sheet-title">What Mira did</h2><p class="sheet-sub"></p></div></div>${logList(ctx)}`; }
  });

  /* =================================================================== SEARCH */
  const FILTERS = [['all', 'All'], ['items', 'Items'], ['ink', 'Handwriting'], ['notes', 'Notes'], ['people', 'People'], ['collections', 'Collections'], ['dates', 'Dates']];
  function searchPools(s) {
    const items = [].concat(
      s.tasks.map((x) => ({ t: x.title, sub: x.done ? 'done today' : x.chip || 'today', g: 'task', open: `data-sheet="item" data-id="${x.id}"`, done: x.done })),
      s.anytime.map((x) => ({ t: x.title, sub: 'Anytime', g: 'task', open: `data-sheet="item" data-id="${x.id}"` })),
      s.schedule.filter((x) => !x.band).map((x) => ({ t: x.title, sub: 'today · ' + M.fmtH(x.h, true), g: x.kind, open: x.routine ? `data-sheet="routine" data-id="${x.routine}"` : `data-sheet="item" data-id="${x.id}"` })),
      s.projects.map((x) => ({ t: x.title, sub: 'project' + (x.deadline ? ' · ' + x.deadline : ''), g: 'event', open: `data-route="/vision/project" data-p-id="${x.id}"` })),
      s.habits.map((x) => ({ t: x.title, sub: 'habit · ' + x.rhythm, g: 'habit', open: `data-sheet="habit" data-id="${x.id}"` }))
    );
    const ink = s.pages.flatMap((p) => p.lines.map((l) => ({ t: l.t, sub: p.label, to: l.to, open: 'data-route="/notebook"' })));
    const notes = s.notes.map((n) => ({ t: n.title, body: n.text.replace(/\n/g, ' · '), sub: (n.topic || '') + ' · ' + n.date, open: `data-route="/library/note" data-p-id="${n.id}"` }));
    const people = s.people.map((p) => ({ t: p.name, sub: p.about, bday: p.birthday, open: `data-route="/library/person" data-p-id="${p.id}"` }));
    const collections = s.collections.flatMap((c) => c.items.map((i) => ({ t: i.title, sub: c.title + ' · ' + i.status, item: i, open: `data-sheet="collection-item" data-id="${i.id}"` })));
    const dates = [].concat(
      s.bigDates.map((b) => ({ d: b.d, t: b.t, open: 'data-route="/calendar/year"' })),
      s.month.map((m) => ({ d: 'Dec ' + m.d, t: m.t, open: 'data-route="/calendar/month"' })),
      s.week.flatMap((w) => w.items.map((it) => ({ d: `${w.day} ${w.date}`, t: it.t + ' · ' + M.fmtH(it.h, true), open: `data-route="/calendar/day" data-p-date="2026-12-${w.date}"` }))),
      s.people.map((p) => ({ d: p.birthday, t: p.name + '’s birthday', open: `data-route="/library/person" data-p-id="${p.id}"` }))
    );
    const seen = new Set(), dd = dates.filter((x) => { const k = (x.d + x.t).toLowerCase(); if (seen.has(k)) return false; seen.add(k); return true; });
    return { items, ink, notes, people, collections, dates: dd };
  }
  function searchResults(ctx, q) {
    const P = searchPools(ctx.state);
    const clean = (v) => (v == null ? '' : String(v).split(' · ').map((x) => x.trim()).filter(Boolean).join(' · '));
    Object.values(P).forEach((list) => list.forEach((x) => { x.sub = clean(x.sub); if ('to' in x) x.to = clean(x.to); }));
    const m = (x) => (x.t + ' ' + (x.body || '') + ' ' + (x.sub || '') + ' ' + (x.d || '')).toLowerCase().includes(q.toLowerCase());
    const R = {}; Object.keys(P).forEach((k) => { R[k] = q ? P[k].filter(m) : []; }); return R;
  }
  const GROUP_T = { items: 'Items', ink: 'Handwriting', notes: 'Notes', people: 'People', collections: 'Collections', dates: 'Dates' };
  function group(k, list, q, ctx, max) {
    if (!list.length) return '';
    const shown = list.slice(0, max), more = list.length - shown.length, f = ctx.fresh || M.flashed('sy:q');
    let inner;
    if (k === 'ink') inner = shown.map((x, i) => `<button class="sy-sr-ink" ${x.open}><span class="sy-sr-paper"><span class="sy-ink ${f ? 'write' : ''}" style="${f ? `animation-delay:${0.1 + i * 0.12}s` : ''}">${hl(x.t, q)}</span></span><span class="sy-sr-m">${U.icon('pencil', 11)} ${esc(x.sub)}${x.to ? ` · <i>${esc(x.to)}</i>` : ''}</span></button>`).join('');
    else if (k === 'people') inner = `<div class="sy-sr-people">${shown.map((x) => `<button class="sy-sr-person" ${x.open}>${mono(x.t, 40)}<span><b class="sy-sr-t">${hl(x.t, q)}</b><span class="sy-sr-s">${esc([x.sub, x.bday ? 'birthday ' + x.bday : ''].filter(Boolean).join(' · '))}</span></span></button>`).join('')}</div>`;
    else if (k === 'collections') inner = `<div class="sy-sr-covers">${shown.map((x) => `<button class="sy-sr-cov" ${x.open}>${U.cover(x.item, 62, 88)}<span class="sy-sr-t">${hl(x.t, q)}</span><span class="sy-sr-s">${esc(x.sub)}</span></button>`).join('')}</div>`;
    else if (k === 'dates') inner = shown.map((x) => { const [a, b] = x.d.split(' '); return `<button class="sy-sr-date" ${x.open}><span class="sy-stamp"><small>${esc(a)}</small><b class="num">${esc(b || '')}</b></span><span class="sy-sr-t">${hl(x.t, q)}</span></button>`; }).join('');
    else if (k === 'notes') inner = shown.map((x) => `<button class="sy-sr-note" ${x.open}><span class="sy-sr-t">${hl(x.t, q)}</span><span class="sy-sr-body">${hl(x.body, q)}</span><span class="sy-sr-s">${esc(x.sub)}</span></button>`).join('');
    else inner = shown.map((x) => `<button class="sy-sr-item ${x.done ? 'done' : ''}" ${x.open}><span class="sy-sr-g">${U.glyph(x.g, 11)}</span><span class="sy-sr-t">${hl(x.t, q)}</span><span class="sy-sr-s">${esc(x.sub)}</span>${U.icon('chevR', 14, 'ic sy-sr-chev')}</button>`).join('');
    return `<section class="card sy-sg sy-sg-${k} ${f ? 'rise' : ''}" data-key="g-${k}">${U.head(GROUP_T[k], `${list.length}`, more > 0 ? `<button class="btn btn-link" data-action="sr.filter" data-id="${k}">+${more} more</button>` : '')}${inner}</section>`;
  }
  M.register('/search', {
    ownTabs: true,
    title: 'Search',
    render(ctx) {
      const q = V.syQ != null ? V.syQ : '', f = V.syF || 'all', R = searchResults(ctx, q);
      const counts = Object.fromEntries(Object.entries(R).map(([k, v]) => [k, v.length])); counts.all = Object.values(counts).reduce((a, b) => a + b, 0);
      const field = `<div class="sy-sfield ${ctx.fresh ? 'rise' : ''}">${U.icon('search', 20)}<input data-input="sy.q" value="${esc(q)}" placeholder="Search everything" autocomplete="off" ${ctx.isMac ? 'autofocus' : ''}>${q ? `<button class="sy-sclear" data-action="sr.clear" aria-label="Clear">${U.icon('close', 14)}</button>` : ''}<button class="sy-sask" data-action="sr.ask">${U.orb(14)}<span>Ask Mira</span></button></div>`;
      const chips = `<div class="sy-filters">${FILTERS.filter(([id]) => !q || id === 'all' || counts[id] || f === id).map(([id, l]) => `<button class="${cx('chip', 'sy-fchip', f === id && 'chip--on', q && !counts[id] && 'zero')}" data-action="sr.filter" data-id="${id}">${l}${q ? `<b>${counts[id]}</b>` : ''}</button>`).join('')}</div>`;
      let body;
      if (!q) {
        const rec = ['venue', 'ch 7', 'zoya', 'pricing', 'jan'], s = ctx.state, fr = ctx.fresh ? 'rise' : '';
        const jump = [['/today', 'Today', 'Thursday, Dec 17', 'sun'], ['/calendar/week', 'This week', (S().prefs || {}).weekStart === 'Sun' ? 'Dec 13 to 19' : 'Dec 14 to 20', 'chevR'], ['/library/people', 'People', `${s.people.length} people · birthdays`, 'dots'], ['/library/collections', 'Collections', `${s.collections.length} libraries`, 'book']];
        const latest = [].concat(s.tasks.filter((x) => !x.done).slice(0, 2).map((x) => ({ t: x.title, sub: x.chip || 'today', g: 'task', open: `data-sheet="item" data-id="${x.id}"` })), s.notes.slice(0, 2).map((n) => ({ t: n.title, sub: 'note · ' + n.date, g: 'routine', open: `data-route="/library/note" data-p-id="${n.id}"` })), (s.pages[0] ? [{ t: s.pages[0].lines[0].t, sub: s.pages[0].label + ' · your page', g: 'task', ink: true, open: 'data-route="/notebook"' }] : []));
        const recent = `<section class="card ${fr}">${U.head('Recent')}<div class="sy-recent">${rec.map((r) => `<button class="chip sy-rchip" data-action="sr.set" data-q="${r}">${U.icon('search', 11)}${r}</button>`).join('')}</div></section>`;
        const jumpC = `<section class="card ${fr}">${U.head('Jump to')}${jump.map(([r, l, sub, ic]) => `<button class="sy-sr-item sy-jump" data-route="${r}"><span class="sy-sr-g">${U.icon(ic, 14)}</span><span class="sy-sr-t">${l}</span><span class="sy-sr-s">${esc(sub)}</span>${U.icon('chevR', 14, 'ic sy-sr-chev')}</button>`).join('')}</section>`;
        const latestC = `<section class="card ${fr}">${U.head('Latest')}${latest.map((x) => `<button class="sy-sr-item" ${x.open}><span class="sy-sr-g">${U.glyph(x.g, 11)}</span><span class="${x.ink ? 'sy-ink sm' : 'sy-sr-t'}">${esc(x.t)}</span><span class="sy-sr-s">${esc(x.sub)}</span>${U.icon('chevR', 14, 'ic sy-sr-chev')}</button>`).join('')}</section>`;
        body = ctx.isPhone ? `<div class="sy-sempty">${recent}${jumpC}</div>` : `<div class="sy-sempty"><div class="col">${recent}${jumpC}</div><div class="col">${latestC}<section class="card sy-sink ${ctx.fresh ? 'rise' : ''}">${U.head('From your pages')}<span class="sy-sr-paper"><span class="sy-ink ${ctx.fresh ? 'write' : ''}">venue shortlist, <mark class="sy-hl">3 max</mark></span></span></section></div></div>`;
      } else if (!counts.all) {
        body = `<div class="ph sy-none"><h2 class="ttl">Nothing for “${esc(q)}”</h2>${U.btn('Ask Mira instead', { action: 'sr.ask', kind: 'dark' })}</div>`;
      } else {
        const keys = f === 'all' ? Object.keys(GROUP_T) : [f], max = f === 'all' ? (ctx.isPhone ? 3 : 4) : 40;
        const groups = keys.map((k) => group(k, R[k], q, ctx, max)).filter(Boolean);
        body = `<div class="${cx('sy-sres', f !== 'all' && 'one')}">${groups.join('')}</div>`;
      }
      return (ctx.isPhone ? U.pageHead(ctx, { title: 'Search' }) : pageHead(ctx, 'Search', q ? `${counts.all} results for “${esc(q)}”` : '')) + field + (q ? chips : '') + body;
    }
  });
  let qT;
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="sy.q"]'); if (!el) return; V.syQ = el.value; clearTimeout(qT); qT = setTimeout(() => { M.flash('sy:q'); M.store.set({}); }, 160); });
  M.action('sr.filter', (d) => { V.syF = d.id; M.store.set({}); });
  M.action('sr.set', (d) => { V.syQ = d.q; V.syF = 'all'; M.flash('sy:q'); M.store.set({}); });
  M.action('sr.clear', () => { V.syQ = ''; V.syF = 'all'; M.store.set({}); setTimeout(() => { const i = document.querySelector('[data-input="sy.q"]'); if (i) i.focus(); }, 30); });
  M.action('sr.ask', () => { const q = V.syQ || M.view.q || ''; M.view.q = ''; M.route('/ask'); if (q) setTimeout(() => ask(q), 250); });
  /* hand-off from the ⌘K search sheet */
  const baseSearch = M.sheets.search;
  if (baseSearch) {
    M.registerSheet('search', Object.assign({}, baseSearch, {
      render(d, ctx) {
        const q = M.view.q || '', R = q ? searchResults(ctx, q) : null, rows = [];
        if (R) Object.keys(GROUP_T).forEach((k) => R[k].slice(0, 3).forEach((x) => rows.push(`<button class="sr" ${x.open} data-action-q="1"><span class="sr-k">${GROUP_T[k]}</span><span class="sr-t">${k === 'ink' ? `<span class="sy-ink sm">${hl(x.t, q)}</span>` : hl(x.t, q)}</span></button>`)));
        const recent = ['venue', 'ch 7', 'zoya'].map((x) => `<button class="sr" data-action="search.set" data-q="${x}"><span class="sr-k">${U.icon('search', 13)}</span><span class="sr-t">${x}</span></button>`).join('');
        const head = `<div class="search-in">${U.icon('search', 18)}<input placeholder="Search everything" autofocus data-input="search.q" value="${esc(q)}"/>${ctx.isMac ? '<kbd>esc</kbd>' : ''}</div>`;
        const body = `<div class="search-res">${q ? (rows.slice(0, 9).join('') || '') + `<button class="sr sr-ask" data-action="sr.ask">${U.orb(16)}<span class="sr-t">Ask Mira “${esc(q)}”</span></button>` : `<span class="k">Recent</span>${recent}`}</div>`;
        return head + body + (q ? `<button class="sy-handoff" data-action="sr.handoff">${U.icon('search', 14)}<span>See all results for “${esc(q)}”</span><kbd>↵</kbd></button>` : `<button class="btn btn-link sy-handoff-l" data-action="sr.handoff"><span>Open full search</span>${U.icon('chevR', 13)}</button>`); }
    }));
  }
  document.addEventListener('click', (e) => { if (e.target.closest('.m-sheet [data-action-q]')) M.view.q = ''; }, true);
  M.action('sr.handoff', () => { V.syQ = M.view.q || ''; V.syF = 'all'; M.view.q = ''; M.route('/search'); });
  document.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.closest && e.target.closest('[data-input="search.q"]')) { e.preventDefault(); M.act('sr.handoff'); } });

  /* =================================================================== THEMES (CSS variables on the app root) */
  const THEMES = {
    studio: { mode: 'light', name: 'Studio', v: {} , sw: ['#F4F1EC', '#FFFFFF', '#D18A26'] },
    linen: { mode: 'light', name: 'Linen', v: { paper: '#F2F1EA', 'paper-2': '#E9E8DE', 'card-warm': '#FBFBF6', line: '#DFDDD1', rule: '#E0DED2', acc: '#5F8A55', 'acc-2': '#86AE7A', 'acc-soft': '#E9F1E3', 'acc-ink': '#476B3E', chip: '#E9E8DE', 'chip-ink': '#5C6152' }, sw: ['#F2F1EA', '#FBFBF6', '#5F8A55'] },
    rose: { mode: 'light', name: 'Rose', v: { paper: '#F6EEEB', 'paper-2': '#F0E4E0', 'card-warm': '#FFF9F7', line: '#EBD8D2', rule: '#EBDAD4', acc: '#BE5F76', 'acc-2': '#DA8B9D', 'acc-soft': '#FBE8EC', 'acc-ink': '#984157', chip: '#F2E4E0', 'chip-ink': '#7A5A5E' }, sw: ['#F6EEEB', '#FFF9F7', '#BE5F76'] },
    harbor: { mode: 'light', name: 'Harbor', v: { paper: '#EDF0F1', 'paper-2': '#E3E8EA', 'card-warm': '#FAFCFC', line: '#D5DDE0', rule: '#D8DFE2', acc: '#3C7891', 'acc-2': '#6CA0B6', 'acc-soft': '#E1EEF3', 'acc-ink': '#2C5A6E', chip: '#E1E7EA', 'chip-ink': '#54636A' }, sw: ['#EDF0F1', '#FAFCFC', '#3C7891'] },
    ink: { mode: 'dark', name: 'Ink', v: {}, sw: ['#1E1B19', '#2A2623', '#E9A84A'] },
    forest: { mode: 'dark', name: 'Forest', v: { paper: '#161B18', 'paper-2': '#1D231F', card: '#222924', 'card-warm': '#242B26', line: '#323B35', rule: '#323B35', acc: '#8DBE86', 'acc-2': '#A9D3A2', 'acc-soft': '#25332A', 'acc-ink': '#A9D3A2', chip: '#2A322C' }, sw: ['#161B18', '#222924', '#8DBE86'] },
    plum: { mode: 'dark', name: 'Plum', v: { paper: '#1C171F', 'paper-2': '#241E28', card: '#29222D', 'card-warm': '#2B242F', line: '#3A313F', rule: '#3A313F', acc: '#D59BC2', 'acc-2': '#E5B6D5', 'acc-soft': '#382837', 'acc-ink': '#E5B6D5', chip: '#322A36' }, sw: ['#1C171F', '#29222D', '#D59BC2'] },
    midnight: { mode: 'dark', name: 'Midnight', v: { paper: '#141922', 'paper-2': '#1A202A', card: '#202733', 'card-warm': '#222936', line: '#313A48', rule: '#313A48', acc: '#E4B765', 'acc-2': '#EFCB85', 'acc-soft': '#332F20', 'acc-ink': '#EFCB85', chip: '#28303C' }, sw: ['#141922', '#202733', '#E4B765'] }
  };
  const ACCENTS = [['Amber', '#D18A26'], ['Clay', '#C0643C'], ['Rose', '#BE5F76'], ['Sage', '#5F8A55'], ['Harbor', '#3C7891'], ['Iris', '#7D63B0']];
  const PAPERS = [{ n: 'Theme' }, { n: 'Warm', l: ['#F6EFE4', '#EFE6D8', '#FFFBF3'], d: ['#211C17', '#29231D'] }, { n: 'Neutral', l: ['#F2F1EF', '#E9E8E5', '#FCFCFB'], d: ['#1C1C1C', '#242424'] }, { n: 'Cool', l: ['#EEF1F3', '#E4E9EC', '#FAFCFD'], d: ['#171B1F', '#1E2328'] }, { n: 'Cream', l: ['#F8F3E6', '#F1EAD8', '#FFFCF4'], d: ['#221E16', '#2A251B'] }];
  function applyTheme() {
    let el = document.getElementById('sy-theme'); if (!el) { el = document.createElement('style'); el.id = 'sy-theme'; document.head.appendChild(el); }
    const rule = (mode, id) => { const t = THEMES[id]; const body = Object.entries(t.v).map(([k, v]) => `--${k}:${v};`).join(''); return body ? `.m-screen.m-screen[data-theme="${mode}"]{${body}}` : ''; };
    let extra = '';
    const a = V.sys.accent;
    if (a) extra += `.m-screen.m-screen{--acc:${a};--acc-2:color-mix(in srgb, ${a} 70%, white);--acc-soft:color-mix(in srgb, ${a} 14%, var(--card));--acc-ink:color-mix(in srgb, ${a} 72%, black);}[data-theme="dark"].m-screen.m-screen{--acc-ink:color-mix(in srgb, ${a} 60%, white);}`;
    const P = PAPERS[V.sys.paperTone || 0];
    if (P && P.l) extra += `.m-screen.m-screen[data-theme="light"]{--paper:${P.l[0]};--paper-2:${P.l[1]};--card-warm:${P.l[2]};}`;
    if (P && P.d) extra += `.m-screen.m-screen[data-theme="dark"]{--paper:${P.d[0]};--paper-2:${P.d[1]};}`;
    el.textContent = rule('light', V.sys.lightTheme) + rule('dark', V.sys.darkTheme) + extra;
  }
  applyTheme();

  /* =================================================================== SETTINGS */
  const SECS = [
    ['themes', 'Themes', ''], ['ai', 'AI', ''], ['privacy', 'AI privacy', ''],
    ['planner', 'Planner', ''], ['notebook', 'Notebook', ''], ['notifications', 'Notifications', ''],
    ['connections', 'Connections', ''], ['time', 'Time zone & travel', ''], ['account', 'Account', ''], ['data', 'Data', '']
  ];
  const AI_L = { device: 'On device', cloud: 'Apple cloud', key: 'Your own key' };
  const PRO_L = { quiet: 'Quiet', helpful: 'Helpful', hands: 'Hands-on' };
  function secSummary(id) {
    const y = V.sys;
    return {
      themes: `${THEMES[y.lightTheme].name} and ${THEMES[y.darkTheme].name}`, ai: `${AI_L[y.ai]} · ${PRO_L[y.proactive]}`, privacy: (() => { const N = { notebook: 'notebook pages', items: 'tasks', notes: 'notes', health: 'health', people: 'people', location: 'location' }, on = Object.keys(y.privacy).filter((k) => y.privacy[k]).map((k) => N[k]); if (!on.length) return 'On device only'; const l = on.length > 1 ? on.slice(0, -1).join(', ') + ' and ' + on[on.length - 1] : on[0]; return l[0].toUpperCase() + l.slice(1) + ' can use cloud AI'; })(),
      planner: `Week starts ${dayName(y.weekStart)} · reset ${y.resetDay} ${hr(y.resetH)}`, notebook: `${y.paper[0].toUpperCase() + y.paper.slice(1)} paper · ${y.flow} · ${y.hand} hand`, notifications: `Quiet ${hr(y.quietFrom)}–${hr(y.quietTo)} · at most ${y.maxDay} a day`,
      connections: `${Object.values(y.cals).filter(Boolean).length} calendars · Health ${y.health ? 'on' : 'off'}`, time: y.tzAuto ? 'Pacific time, automatic' : 'Pacific time', account: 'Mira Free · Sign in with Apple', data: `Backed up ${y.backup}`
    }[id];
  }
  /** a ruled day strip (6 am → 6 am): fine ink rule, pencil hour ticks, ink-bead handles you can drag */
  const RX = (h) => ((((h - 6) % 24) + 24) % 24) / 24 * 100;
  function ruleStrip(ctx, o) {
    const y = V.sys;
    const ticks = Array.from({ length: 25 }, (_, i) => { const h = (6 + i) % 24, key = i % 6 === 0; return `<i class="${key ? 'key' : ''}" style="left:${(i / 24 * 100).toFixed(3)}%">${key && i < 24 ? `<em>${['6a', '12p', '6p', '12a'][i / 6]}</em>` : ''}</i>`; }).join('');
    let band = '';
    if (o.band) { const a = RX(y[o.band[0]]), b = RX(y[o.band[1]]); band = (b >= a ? [[a, b]] : [[a, 100], [0, b]]).map(([p, q]) => `<span class="sy-rl-band" style="left:${p.toFixed(2)}%;width:${(q - p).toFixed(2)}%"></span>`).join(''); }
    const now = `<span class="sy-rl-now" style="left:${RX(ctx.now).toFixed(2)}%"><b>now</b></span>`;
    const hs = o.handles.filter((h) => h.on !== false).map((h) => `<button class="${cx('sy-rl-h', 'sy-rl-' + h.kind, M.flashed('sy:v:' + h.k) && 'settle')}" data-rl-k="${h.k}" data-min="${h.min != null ? h.min : 0}" data-max="${h.max != null ? h.max : 24}" style="left:${RX(y[h.k]).toFixed(2)}%" aria-label="${esc(h.name)} ${hm(y[h.k])}"><span class="sy-rl-tag">${hm(y[h.k]).replace(/ (AM|PM)/, '<small>$1</small>')}</span><i class="sy-rl-bead"></i>${h.name ? `<span class="sy-rl-name">${esc(h.name)}</span>` : ''}</button>`).join('');
    return `<div class="sy-rl" data-band="${o.band ? o.band.join(',') : ''}"><div class="sy-rl-track"><span class="sy-rl-line"></span>${ticks}${band}${now}${hs}</div></div>`;
  }
  const scard = (title, meta, inner, o) => `<section class="${cx('card sy-sc', o && o.cls)}">${title ? U.head(title, meta) : ''}${inner}</section>`;
  function secBody(id, ctx) {
    const y = V.sys;
    if (id === 'themes') {
      const sw = (t) => { const T = THEMES[t], on = (T.mode === 'light' ? y.lightTheme : y.darkTheme) === t; const [p, c, a] = T.sw; return `<button class="${cx('sy-theme', on && 'on', M.flashed('th:' + t) && 'pop')}" data-action="set.theme" data-id="${t}"><span class="sy-th-prev" style="background:${p}"><span class="sy-th-card" style="background:${c}"><i style="background:${a}"></i><b style="background:${T.mode === 'dark' ? 'rgba(255,255,255,.5)' : 'rgba(40,30,20,.55)'}"></b><b class="s" style="background:${T.mode === 'dark' ? 'rgba(255,255,255,.22)' : 'rgba(40,30,20,.18)'}"></b></span><span class="sy-th-line" style="background:${a}"></span><span class="sy-th-dot" style="background:${a}"></span></span><span class="sy-th-n">${T.name}</span>${on ? `<span class="sy-th-on">${U.icon('check', 11)}</span>` : ''}</button>`; };
      return scard('Appearance', '', `<div class="sy-row">${U.seg([{ id: 'light', label: 'Light', icon: 'sun' }, { id: 'dark', label: 'Dark', icon: 'moon' }, { id: 'auto', label: 'Match sunset' }], y.appearance, { action: 'set.appear' })}</div>`) +
        scard('Light', THEMES[y.lightTheme].name, `<div class="sy-themes">${['studio', 'linen', 'rose', 'harbor'].map(sw).join('')}</div>`) +
        scard('Dark', THEMES[y.darkTheme].name, `<div class="sy-themes">${['ink', 'forest', 'plum', 'midnight'].map(sw).join('')}</div>`, { cls: 'sy-sc-dark' }) +
        scard('Make it yours', '', `<div class="sy-cust"><span class="k">Accent</span><div class="sy-sw-row"><button class="${cx('sy-sw', 'sy-sw-theme', !y.accent && 'on')}" data-action="set.accent" data-id="" aria-label="Theme accent"><i></i></button>${ACCENTS.map(([n, c]) => `<button class="${cx('sy-sw', y.accent === c && 'on')}" style="--c:${c}" data-action="set.accent" data-id="${c}" aria-label="${n}"><i></i></button>`).join('')}<label class="${cx('sy-sw', 'sy-sw-custom', y.accent && !ACCENTS.some(([, c]) => c === y.accent) && 'on')}" style="--c:${y.accent && !ACCENTS.some(([, c]) => c === y.accent) ? y.accent : 'conic-gradient(#D18A26,#BE5F76,#7D63B0,#3C7891,#5F8A55,#D18A26)'}" aria-label="Custom colour"><i></i><input type="color" data-input="sy.accent" value="${y.accent || '#D18A26'}"></label></div></div><div class="sy-cust"><span class="k">Paper</span><div class="sy-paper-row">${PAPERS.map((p, i) => `<button class="${cx('sy-ptone', (y.paperTone || 0) === i && 'on')}" data-action="set.paperTone" data-id="${i}"><i style="background:${p.l ? p.l[0] : 'var(--paper)'}"></i><span>${p.n}</span></button>`).join('')}</div></div><div class="sy-cust-pv"><span class="chip chip--due">today</span><button class="btn btn-acc btn-sm">Start</button>${U.pencil('petco is on your walk')}${U.btn('Reset', { action: 'set.custReset', kind: 'link', size: 'sm' })}</div>`, { cls: 'sy-sc-wide' });
    }
    if (id === 'ai') {
      const opt = (k, t, sub, extra) => `<button class="${cx('sy-radio', y.ai === k && 'on')}" data-action="set.ai" data-id="${k}"><span class="sy-rd"><i></i></span><span class="sy-radio-b"><b>${t}</b><span>${sub}</span>${extra || ''}</span></button>`;
      const lvl = ['quiet', 'helpful', 'hands'];
      const ex = { quiet: ['Reminders only', 'Bible study at 6:15.'], helpful: ['Reminders, pacing and the odd good idea', 'Walk at 5:30 closes your steps. Petco is on the way.'], hands: ['Plans ahead and offers to move things', 'Ch 7 has slipped twice. Block Saturday 10 to 12?'] }[y.proactive];
      return scard('Where Mira thinks', '', opt('device', 'On device', 'Private and offline') + opt('cloud', 'Apple cloud model', 'Private Cloud Compute') + opt('key', 'Your own API key', y.key ? `Saved in your Keychain · ${esc(y.key)}` : '', y.ai === 'key' ? `<span class="sy-radio-x">${U.btn(y.key ? 'Change key' : 'Add a key', { sheet: 'sys-apikey', kind: 'soft', size: 'sm' })}</span>` : '')) +
        scard('Proactivity', '', `<div class="sy-pro3"><div class="sy-pro3-track"><span class="sy-rl-line"></span>${lvl.map((l, i) => `<i class="sy-pro3-stop" style="left:${i * 50}%"></i>`).join('')}<button class="${cx('sy-rl-h', 'sy-rl-bead-only', M.flashed('sy:pro') && 'settle')}" data-pro="1" style="left:${lvl.indexOf(y.proactive) * 50}%" aria-label="Proactivity ${PRO_L[y.proactive]}"><i class="sy-rl-bead"></i></button></div><div class="sy-pro3-l">${lvl.map((l, i) => `<button class="${y.proactive === l ? 'on' : ''}" style="left:${i * 50}%" data-action="set.pro" data-id="${l}">${PRO_L[l]}</button>`).join('')}</div></div><div class="sy-pro-ex" data-key="ex-${y.proactive}">${U.orb(16)}<span class="hand">${ex[1]}</span></div>`);
    }
    if (id === 'privacy') {
      const K = [['notebook', 'Notebook pages', ''], ['items', 'Tasks and events', 'Titles, times and projects'], ['notes', 'Notes', 'Typed and parsed notes'], ['health', 'Health', 'Steps, sleep, mindful minutes'], ['people', 'People', 'Names, birthdays and what mentions them'], ['location', 'Location', 'For errands']];
      return scard('What may go to the cloud', `${Object.values(y.privacy).filter(Boolean).length} of 6`, `${K.map(([k, t, sub]) => row(t, sub, tg(y.privacy[k], 'set.tog', { k: 'privacy.' + k }, t), { cls: y.privacy[k] ? 'lit' : '' })).join('')}`) +
        scard('Always', '', `<div class="sy-how-r">${U.icon('check', 14)}<span>Nothing is used to train models.</span></div><div class="sy-how-r">${U.icon('check', 14)}<span>Your data lives in your iCloud. Mira’s server only runs paid cloud AI.</span></div><div class="sy-how-r">${U.icon('check', 14)}<span>Every action Mira takes is listed, with undo.</span></div>${U.btn('What Mira did', { sheet: 'mira-log', kind: 'link' })}`);
    }
    if (id === 'planner') {
      const eve = [y.closeOn && `close out ${hm(y.close).replace(/ (AM|PM)/, '')}`, `quiet from ${hm(V.sys.quietFrom).replace(/ (AM|PM)/, '')}`].filter(Boolean).join(', ');
      return scard('Your day', '', ruleStrip(ctx, { handles: [{ k: 'start', name: 'start', kind: 'dot', on: y.startOn }, { k: 'close', name: 'close out', kind: 'dot', on: y.closeOn }, { k: 'dayEnd', name: 'day ends', kind: 'end', min: 0, max: 6 }] }) + sentence(`Start the day at ${y.startOn ? tv('start', hm(y.start)) : '<i class="sy-off">off</i>'}`, tg(y.startOn, 'set.tog', { k: 'startOn' }, 'Start the day'), { cls: y.startOn ? '' : 'dim' }) +
        sentence(`Close out at ${y.closeOn ? tv('close', hm(y.close)) : '<i class="sy-off">off</i>'}`, tg(y.closeOn, 'set.tog', { k: 'closeOn' }, 'Close out'), { cls: y.closeOn ? '' : 'dim' }) +
        sentence(`My day ends at ${tv('dayEnd', hm(y.dayEnd))}`) + `<p class="sy-pv-line">${U.pencil('your evening: ' + eve, { size: 18 })}</p>`) +
        scard('Your week', '', sentence(`Week starts on ${tv('weekStart', dayName(y.weekStart), 'day')}`) +
        sentence(`Reset on ${tv('resetDay', dayName(y.resetDay), 'day')}${y.resetOn ? ` at ${tv('resetH', hm(y.resetH))}` : ''}`, tg(y.resetOn, 'set.tog', { k: 'resetOn' }, 'Weekly reset'), { cls: y.resetOn ? '' : 'dim' }) + ``);
    }
    if (id === 'notebook') {
      const papers = ['lined', 'dotted', 'grid', 'plain'];
      return scard('Paper', '', `<div class="sy-papers">${papers.map((p) => `<button class="${cx('sy-paper', 'sy-paper-' + p, y.paper === p && 'on')}" data-action="set.paper" data-id="${p}"><span class="sy-paper-in"><span class="sy-ink sm">wfh, bible study</span></span><span class="sy-paper-n">${p[0].toUpperCase() + p.slice(1)}</span></button>`).join('')}</div>`) +
        scard('Pages', '', row('Scroll or flip', '', U.seg([{ id: 'scroll', label: 'Scroll' }, { id: 'flip', label: 'Flip' }], y.flow, { action: 'set.flow', cls: 'seg-sm' })) + `<div class="sy-flowpv sy-flow-${y.flow}"><i></i><i></i><i></i></div>` + row('Handedness', '', U.seg([{ id: 'left', label: 'Left' }, { id: 'right', label: 'Right' }], y.hand, { action: 'set.hand', cls: 'seg-sm' }))) +
        scard('Mira’s marks', y.marks ? 'shown' : 'hidden', row('Show pencil marks', '', tg(y.marks, 'set.tog', { k: 'marks' }, 'Show pencil marks')) + `<div class="sy-markpv ${y.marks ? '' : 'off'}"><span class="sy-ink">cat food for nebula!!</span><span class="sy-markpv-m">${U.pencil('petco is on your walk', { arrow: true })}</span></div>`);
    }
    if (id === 'notifications') {
      const K = [['reminders', 'Reminders', ''], ['pacing', 'Pacing', ''], ['resurfacing', 'Resurfacing', ''], ['rituals', 'Ritual prompts', ''], ['errands', 'Errands', '']];
      return scard('Quiet hours', '', ruleStrip(ctx, { band: ['quietFrom', 'quietTo'], handles: [{ k: 'quietFrom', name: '', kind: 'bead' }, { k: 'quietTo', name: '', kind: 'bead' }] }) + sentence(`Quiet from ${tv('quietFrom', hm(y.quietFrom))} to ${tv('quietTo', hm(y.quietTo))}`) ) +
        scard('Daily maximum', '', sentence(`Up to <span class="sy-count"><button class="sy-ink-b" data-action="set.max" data-d="-1" aria-label="Fewer">−</button><b class="num sy-count-n ${M.flashed('sy:max') ? 'pop' : ''}">${y.maxDay}</b><button class="sy-ink-b" data-action="set.max" data-d="1" aria-label="More">+</button></span> nudge${y.maxDay === 1 ? '' : 's'} a day`) + ``) +
        scard('Nudges', '', K.map(([k, t, sub]) => row(t, sub, U.seg([{ id: 'banner', label: ctx.isMac ? 'Mac' : 'Phone' }, { id: 'watch', label: 'Watch' }, { id: 'off', label: 'Off' }], y.kinds[k], { action: 'set.kind', data: { k }, cls: 'seg-sm sy-seg-xs' }))).join('') + `<div class="sy-preview">${U.btn('Preview a nudge', { action: 'nudge.preview', kind: 'dark', icon: 'chevR' })}</div>`, { cls: 'sy-sc-wide' });
    }
    if (id === 'connections') {
      const CS = M.store.state.cal || { hidden: [] }, HID = CS.hidden || [];
      const C = (CS.cals && CS.cals.length ? CS.cals.map((c) => [c.id, c.name, c.src || '']) : [['personal', 'Personal', 'iCloud'], ['work', 'Work', 'Google'], ['grace', 'Grace Community', 'iCloud'], ['holidays', 'US holidays', ''], ['birthdays', 'Birthdays', 'Contacts']]);
      const shownC = (k) => !HID.includes(k);
      return scard('Calendars', `${C.filter(([k]) => shownC(k)).length} shown`, C.map(([k, t, sub]) => row(esc(t), sub, tg(shownC(k), 'cal.hide', { id: k }, t))).join('')) +
        scard('Apple Health', y.health ? 'connected' : 'off', row('Steps, sleep, mindful minutes', '', tg(y.health, 'set.tog', { k: 'health' }, 'Apple Health')) + (y.health ? `<div class="sy-health">${['steps', 'sleep', 'mindful'].map((k) => `<span class="chip chip-acc">${U.icon('check', 10)} ${k}</span>`).join('')}</div>` : '')) +
        scard('Spotify', y.spotify ? 'connected' : '', row('Albums and playlists in Collections', 'Covers and what you played', U.btn(y.spotify ? 'Disconnect' : 'Connect', { action: 'set.tog', data: { k: 'spotify' }, kind: y.spotify ? 'ghost' : 'dark', size: 'sm' }))) +
        scard('Cover sources', '', [['books', 'Books', 'Open Library'], ['films', 'Films and shows', 'TMDB'], ['games', 'Games', 'IGDB'], ['music', 'Music', 'MusicBrainz']].map(([k, t, src]) => row(t, src, tg(y.covers[k], 'set.tog', { k: 'covers.' + k }, t))).join('') + ``) +
        scard('Birthdays from Contacts', `${y.contacts} people`, `<div class="sy-bdays">${S().people.map((p) => `<span class="sy-bday">${mono(p.name, 30)}<span><b>${esc(p.name)}</b><small>${esc(p.birthday)}</small></span></span>`).join('')}</div>${U.btn('Pick people', { action: 'set.contacts', kind: 'soft', size: 'sm' })}`);
    }
    if (id === 'time') {
      return scard('Time zone', 'Pacific', row('Set automatically', 'Los Angeles · ' + ctx.timeLabel, tg(y.tzAuto, 'set.tog', { k: 'tzAuto' }, 'Automatic time zone')) + `<div class="sy-tz"><span class="sy-tz-c"><b class="num">${ctx.timeLabel.replace(/ ?(AM|PM)/, '')}</b><small>${/PM/.test(ctx.timeLabel) ? 'PM' : 'AM'} · Pacific</small></span><span class="sy-tz-arrow">${U.icon('chevR', 14)}</span><span class="sy-tz-c dim"><b class="num">${M.fmtH((ctx.now + 4) % 24)}</b><small>${(ctx.now + 4) % 24 >= 12 ? 'PM' : 'AM'} · San Juan</small></span></div>`) +
        scard('Travel', 'Puerto Rico · Jan 12', `` + `<button class="${cx('sy-radio', y.travel === 'home' && 'on')}" data-action="set.travel" data-id="home"><span class="sy-rd"><i></i></span><span class="sy-radio-b"><b>Keep home time</b><span>Events stay in Pacific time. Good for short trips.</span></span></button><button class="${cx('sy-radio', y.travel === 'local' && 'on')}" data-action="set.travel" data-id="local"><span class="sy-rd"><i></i></span><span class="sy-radio-b"><b>Follow where I am</b><span>The day, rituals and nudges move to local time.</span></span></button>`) +
        scard('Location', '', row('Use location', '', U.seg([{ id: 'using', label: 'While using' }, { id: 'never', label: 'Never' }], y.location, { action: 'set.loc', cls: 'seg-sm' })) + ``);
    }
    if (id === 'account') {
      return scard('', '', `<div class="sy-acct">${mono('V', 64)}<div><h3 class="ttl">Vera</h3><p class="sy-help">Signed in with Apple · email hidden</p><p class="sy-sync"><i></i> iCloud synced just now · Mac, iPad, iPhone, Watch</p></div></div>`, { cls: 'sy-sc-acct' }) +
        scard('Plan', 'Mira Free', `<div class="sy-plan"><div class="sy-plan-b"><b class="ttl">Mira Free</b><span>Everything on your devices: notebook, planner, parsing and on-device answers.</span></div>${U.btn('Upgrade', { sheet: 'sys-upgrade', kind: 'dark' })}</div>`) +
        scard('', '', row('Replay the welcome', '', U.btn('Replay', { route: '/onboarding', kind: 'soft', size: 'sm' })) + row('Sign out', '', U.btn('Sign out', { action: 'set.signout', kind: 'ghost', size: 'sm' })));
    }
    // data
    const IMP = [['nebula', 'Nebula', 'Tasks, habits, goals, notes'], ['reminders', 'Apple Reminders', 'Lists and due dates'], ['things', 'Things', 'Areas, projects, to-dos'], ['todoist', 'Todoist', 'Projects and labels']];
    const TR = (S().trash || []);
    const trashCard = scard('Trash', TR.length ? `${TR.length}` : '', TR.length ? `<div class="sy-trash">${TR.slice(0, V.syTrashAll ? 99 : 5).map((x) => `<div class="sy-tr-r" data-key="${x.id}"><span class="sy-tr-g">${U.glyph(x.kind === 'note' || x.kind === 'page' ? 'routine' : x.kind === 'event' ? 'event' : 'task', 11)}</span><span class="sy-tr-t">${esc(x.title || (x.item && (x.item.title || x.item.name)) || '')}</span><span class="meta">${esc(x.when || '')}</span><button class="btn btn-soft btn-sm" data-action="tr.restore" data-id="${x.id}">Restore</button></div>`).join('')}${TR.length > 5 && !V.syTrashAll ? `<button class="more" data-action="tr.all">+${TR.length - 5} more</button>` : ''}</div><div class="sy-ib-acts"><button class="btn btn-danger" data-action="tr.empty">Empty trash</button></div>` : '<p class="meta sy-tr-empty">Nothing here</p>');
    return trashCard + scard('Import', '', IMP.map(([k, t, sub]) => { const st = y.imported[k], ing = y.importing === k; return `<div class="sy-row sy-imp ${ing ? 'ing' : ''}"><span class="sy-row-b"><span class="sy-row-t">${t}</span><span class="sy-row-s">${st ? esc(st) : sub}</span>${ing ? '<span class="sy-imp-bar"><i></i></span>' : ''}</span><span class="sy-row-c">${st ? `<span class="chip chip-acc">${U.icon('check', 10)} done</span>` : U.btn(ing ? 'Importing…' : 'Import', { action: 'set.import', data: { id: k }, kind: 'soft', size: 'sm' })}</span></div>`; }).join('')) +
      scard('Export and backup', '', row('Export everything', 'Open format: Markdown and JSON', U.btn('Export', { action: 'set.export', kind: 'soft', size: 'sm' })) + row('Pages as PDF', 'Any range of notebook pages', U.btn('Make PDF', { action: 'set.pdf', kind: 'soft', size: 'sm' })) + row('iCloud backup', `Last backed up ${y.backup}`, U.btn(V.syBacking ? 'Backing up…' : 'Back up now', { action: 'set.backup', kind: 'soft', size: 'sm', cls: V.syBacking ? 'sy-spin' : '' }))) +
      scard('Delete everything', '', `<p class="sy-help sy-help-top">Removes every page, item and note from all your devices and iCloud. This can’t be undone.</p><button class="btn btn-danger" data-sheet="sys-delete">Delete everything…</button>`);
  }
  /* small line icons for the settings list (local; the shared icon set has no lock, bell, link…) */
  const SI = {
    account: '<circle cx="12" cy="8.5" r="3.5"/><path d="M5 20c1.2-3.6 4-5.5 7-5.5s5.8 1.9 7 5.5"/>',
    themes: '<circle cx="12" cy="12" r="8"/><path d="M12 4a8 8 0 0 0 0 16z" fill="currentColor" stroke="none"/>',
    ai: '<circle cx="12" cy="12" r="4.5"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2"/>',
    privacy: '<rect x="5" y="10.5" width="14" height="9.5" rx="2.5"/><path d="M8.5 10.5V8a3.5 3.5 0 0 1 7 0v2.5"/>',
    planner: '<rect x="4" y="5.5" width="16" height="14.5" rx="2.5"/><path d="M4 10h16M8.5 3.5v4M15.5 3.5v4"/>',
    notebook: '<path d="M6 3.5h11a2 2 0 0 1 2 2v13a2 2 0 0 1-2 2H6z"/><path d="M9 3.5v17M12 8h4M12 11.5h4"/>',
    notifications: '<path d="M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 2h-15z"/><path d="M10 20.5a2 2 0 0 0 4 0"/>',
    connections: '<path d="M10 14l4-4"/><path d="M8.5 11.5l-2 2a3 3 0 0 0 4.2 4.2l2-2M15.5 12.5l2-2a3 3 0 0 0-4.2-4.2l-2 2"/>',
    time: '<circle cx="12" cy="12" r="8"/><path d="M4 12h16M12 4c2.4 2.4 2.4 13.6 0 16M12 4c-2.4 2.4-2.4 13.6 0 16"/>',
    data: '<ellipse cx="12" cy="6.5" rx="7" ry="2.8"/><path d="M5 6.5v11c0 1.5 3.1 2.8 7 2.8s7-1.3 7-2.8v-11M5 12c0 1.5 3.1 2.8 7 2.8s7-1.3 7-2.8"/>'
  };
  const sIcon = (id) => `<span class="sy-si"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${SI[id] || ''}</svg></span>`;
  const GROUPS = [['account'], ['themes', 'ai', 'privacy'], ['planner', 'notebook', 'notifications'], ['connections', 'time'], ['data']];
  /** a settings list row */
  function sRow(id, ctx, cur) {
    const [, t] = SECS.find(([i]) => i === id), on = cur === id;
    const live = '';
    if (id === 'account') return `<button class="${cx('sy-srow', 'sy-srow-acct', on && 'on')}" data-route="/settings" data-p-sec="account">${mono('V', ctx.isPhone ? 42 : 38)}<span class="sy-srow-b"><span class="sy-srow-t">Vera</span><span class="sy-sync"><i></i> Signed in with Apple · Mira Free</span></span>${U.icon('chevR', 15, 'ic sy-srow-c')}</button>`;
    return `<button class="${cx('sy-srow', on && 'on')}" data-route="/settings" data-p-sec="${id}">${sIcon(id)}<span class="sy-srow-b"><span class="sy-srow-t">${t}</span><span class="sy-srow-s">${esc(secSummary(id))}</span>${live}</span>${U.icon('chevR', 15, 'ic sy-srow-c')}</button>`;
  }
  const sList = (ctx, cur) => GROUPS.map((g, gi) => `<div class="sy-sgroup ${ctx.fresh ? 'rise' : ''}" style="${ctx.fresh ? `animation-delay:${(gi * 0.05).toFixed(2)}s` : ''}">${g.map((id) => sRow(id, ctx, cur)).join('')}</div>`).join('');
  function sDetail(sec, ctx, withBack) {
    const k = SECS.findIndex(([i]) => i === sec), [, t, d] = SECS[k], next = SECS[(k + 1) % SECS.length];
    const back = withBack ? `<button class="sy-back" data-route="/settings">${U.icon('chevL', 15)}<span>Settings</span></button>` : '';
    return `<div class="sy-sec-h ${ctx.fresh ? 'rise' : ''}">${back}<h${withBack ? 1 : 2} class="ttl page-title">${t}</h${withBack ? 1 : 2}><p class="sy-ph-m">${d}</p></div><div class="sy-sgrid sy-sgrid-${sec}" data-key="s-${sec}">${secBody(sec, ctx)}</div>${withBack ? `<button class="sy-next" data-route="/settings" data-p-sec="${next[0]}"><span class="k">Next</span><span class="ttl">${next[1]}</span>${U.icon('chevR', 16)}</button>` : ''}`;
  }
  M.register('/settings', {
    ownTabs: true,
    title: 'Settings',
    render(ctx) {
      let sec = ctx.params.sec; if (sec && !SECS.find(([i]) => i === sec)) sec = null;
      const split = ctx.isMac || ctx.isPadL;
      if (split) {
        const cur = sec || 'account';
        return `<div class="sy-split"><nav class="sy-slist" aria-label="Settings">${sList(ctx, cur)}</nav><div class="sy-sdetail" data-key="d-${cur}">${sDetail(cur, ctx, false)}</div></div>`;
      }
      if (!sec) return U.pageHead(ctx, { title: 'Settings' }) + `<div class="sy-slist sy-slist-full">${sList(ctx, null)}</div>`;
      return sDetail(sec, ctx, true);
    }
  });
  /* a finished background job never covers a toast that offers Undo */
  const softToast = (m) => { if (!document.querySelector('.m-toast .m-toast-undo')) M.toast(m); };
  const sysSet = (fn, flash) => { fn(); if (flash) M.flash(flash); applyTheme(); M.store.set({}); };
  M.action('set.theme', (d) => { const T = THEMES[d.id]; sysSet(() => { if (T.mode === 'light') V.sys.lightTheme = d.id; else V.sys.darkTheme = d.id; if (V.sys.appearance !== 'auto') { V.sys.appearance = T.mode; V.theme = T.mode; } }, 'th:' + d.id); M.writeHash(); M.render(false); M.toast(`${T.name} theme`); });
  M.action('set.accent', (d) => sysSet(() => { V.sys.accent = d.id || null; }));
  M.action('set.paperTone', (d) => sysSet(() => { V.sys.paperTone = +d.id; }));
  M.action('set.custReset', () => { const was = { a: V.sys.accent, p: V.sys.paperTone }; sysSet(() => { V.sys.accent = null; V.sys.paperTone = 0; }); M.toast('Back to the theme’s colours', () => sysSet(() => { V.sys.accent = was.a; V.sys.paperTone = was.p; })); });
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="sy.accent"]'); if (!el) return; V.sys.accent = el.value; applyTheme(); });
  document.addEventListener('change', (e) => { if (e.target.closest('[data-input="sy.accent"]')) M.store.set({}); });
  /* trash: restore puts the item back where it lived; empty confirms, then offers undo */
  const trList = (s, x) => (Array.isArray(x.list) ? x.list : typeof x.list === 'string' && Array.isArray(s[x.list]) ? s[x.list] : null);
  M.action('tr.restore', (d) => {
    const s = S(), i = (s.trash || []).findIndex((y) => y.id === d.id); if (i < 0) return; const x = s.trash[i], L = trList(s, x);
    const el = document.querySelector(`.sy-tr-r[data-key="${x.id}"]`); if (el) el.classList.add('out');
    setTimeout(() => {
      M.store.set(() => { s.trash.splice(i, 1); if (L && x.item && !L.includes(x.item)) L.splice(Math.min(x.index != null ? x.index : 0, L.length), 0, x.item); });
      M.toast(`Restored ${x.title || 'item'}`, () => M.store.set(() => { if (L) { const k = L.indexOf(x.item); if (k >= 0) L.splice(k, 1); } s.trash.splice(i, 0, x); }));
    }, 260);
  });
  M.action('tr.all', () => { V.syTrashAll = true; M.store.set({}); });
  M.action('tr.empty', () => {
    const go = () => { const s = S(), old = s.trash.slice(); M.store.set(() => { s.trash = []; }); M.toast(`Emptied ${old.length} from Trash`, () => M.store.set(() => { s.trash = old; })); };
    if (M.confirmDanger) M.confirmDanger({ title: 'Empty the trash?', body: `${S().trash.length} items will be gone for good.`, label: 'Empty trash', onConfirm: go }); else go();
  });
  M.action('set.appear', (d) => sysSet(() => { V.sys.appearance = d.id; V.theme = d.id === 'auto' ? (M.now() >= M.SUNSET ? 'dark' : 'light') : d.id; M.writeHash(); }));
  M.action('set.ai', (d) => { sysSet(() => { V.sys.ai = d.id; }); if (d.id === 'key' && !V.sys.key) setTimeout(() => M.sheet.open('sys-apikey'), 250); });
  M.action('set.pro', (d) => sysSet(() => { V.sys.proactive = d.id; }, 'sy:pro'));
  /* dragging: beads move live, the tag rewrites itself, and the value snaps to 15 minutes (or a stop) on release */
  let drag = null;
  document.addEventListener('pointerdown', (e) => {
    const h = e.target.closest('.sy-rl-h'); if (!h) return;
    const track = h.closest('.sy-rl-track, .sy-pro3-track'); if (!track) return;
    e.preventDefault(); drag = { h, track, k: h.dataset.rlK, pro: !!h.dataset.pro, min: +h.dataset.min, max: +h.dataset.max, val: null, moved: false };
    h.classList.add('dragging'); h.classList.remove('settle'); try { h.setPointerCapture(e.pointerId); } catch (_) {}
  });
  document.addEventListener('pointermove', (e) => {
    if (!drag) return; const r = drag.track.getBoundingClientRect(); let f = M.clamp((e.clientX - r.left) / r.width, 0, 1); drag.moved = true;
    if (drag.pro) { drag.h.style.left = (f * 100).toFixed(2) + '%'; drag.val = ['quiet', 'helpful', 'hands'][Math.round(f * 2)]; drag.track.parentElement.querySelectorAll('.sy-pro3-l button').forEach((b) => b.classList.toggle('on', b.dataset.id === drag.val)); return; }
    let hh = (6 + f * 24) % 24; hh = Math.round(hh * 4) / 4;
    if (drag.max < 24) { const lo = drag.min, hi = drag.max; if (hh > 12) hh = hh < 15 ? hi : lo; hh = M.clamp(hh, lo, hi); }
    drag.val = hh % 24; drag.h.style.left = RX(drag.val).toFixed(2) + '%';
    const tag = drag.h.querySelector('.sy-rl-tag'); if (tag) tag.innerHTML = hm(drag.val).replace(/ (AM|PM)/, '<small>$1</small>');
    const strip = drag.h.closest('.sy-rl'), bk = strip && strip.dataset.band;
    if (bk) { const [ka, kb] = bk.split(','), va = drag.k === ka ? drag.val : get(ka), vb = drag.k === kb ? drag.val : get(kb), a = RX(va), b = RX(vb); const segs = b >= a ? [[a, b], [b, b]] : [[a, 100], [0, b]]; strip.querySelectorAll('.sy-rl-band').forEach((el, i) => { const s = segs[i] || [0, 0]; el.style.left = s[0].toFixed(2) + '%'; el.style.width = (s[1] - s[0]).toFixed(2) + '%'; }); if (strip.querySelectorAll('.sy-rl-band').length < 2) { const n = document.createElement('span'); n.className = 'sy-rl-band'; strip.querySelector('.sy-rl-track').appendChild(n); } }
  });
  const endDrag = () => {
    if (!drag) return; const d = drag; drag = null; d.h.classList.remove('dragging');
    if (!d.moved || d.val == null) return;
    if (d.pro) { if (d.val !== V.sys.proactive) M.act('set.pro', { id: d.val }); else { d.h.style.left = ['quiet', 'helpful', 'hands'].indexOf(d.val) * 50 + '%'; d.h.classList.add('settle'); } return; }
    sysSet(() => put(d.k, d.val), 'sy:v:' + d.k);
  };
  document.addEventListener('pointerup', endDrag); document.addEventListener('pointercancel', endDrag);
  M.action('set.tog', (d) => { sysSet(() => put(d.k, !get(d.k))); });
  M.action('set.hour', (d) => { sysSet(() => { const min = +d.min, max = +d.max; let v = get(d.k) + +d.d; if (v > max) v = min; if (v < min) v = max; put(d.k, v); }); });
  /* ---- time and day pickers: a small paper popover (Mac, iPad) or bottom sheet (iPhone) */
  let pick = null;
  function closePick(commit) {
    const el = document.querySelector('.sy-pop-layer'); if (!pick) return; const p = pick; pick = null;
    if (el) { el.classList.add('out'); setTimeout(() => el.remove(), 220); }
    if (commit && p.val != null && p.val !== get(p.k)) { sysSet(() => { put(p.k, p.val); if (p.k === 'weekStart') S().prefs = Object.assign(S().prefs || {}, { weekStart: p.val }); }, 'sy:v:' + p.k); M.toast(p.day ? `${p.label} · ${p.nameOf(p.val)}` : `${p.label} · ${hm(p.val)}`); }
  }
  const PICK_LABEL = { remindDay: 'Remind me on', remindH: 'Remind me at', start: 'Start the day', close: 'Close out', dayEnd: 'Day ends', resetH: 'Reset time', quietFrom: 'Quiet from', quietTo: 'Quiet until', weekStart: 'Week starts', resetDay: 'Reset day' };
  function openPick(btn, k, day) {
    closePick(false);
    const scr = document.querySelector('.m-screen'); if (!scr) return; const ctx = M.ctx(), phone = ctx.isPhone;
    pick = { k, day, val: get(k), label: PICK_LABEL[k] || 'Time' };
    const lay = document.createElement('div'); lay.className = 'sy-pop-layer' + (phone ? ' phone' : '');
    const v = pick.val, H = Math.floor(v + 1e-6) % 24, Mn = Math.round((v - Math.floor(v)) * 60), h12 = ((H + 11) % 12) + 1, pm = H >= 12;
    const LIST = day === 'rem' ? Object.entries(REM_DAYS) : DAYS, nameOf = (x) => (LIST.find(([s]) => s === x) || [x, x])[1];
    pick.nameOf = nameOf;
    const body = day ? `<div class="sy-pk-days">${LIST.map(([s, n]) => `<button class="${cx('sy-pk-day', s === v && 'on')}" data-d="${s}">${phone ? n.slice(0, 3) : n}</button>`).join('')}</div>`
      : `<div class="sy-pk-cols"><div class="sy-pk-col" data-col="h">${Array.from({ length: 12 }, (_, i) => `<button class="sy-pk-i ${i + 1 === h12 ? 'on' : ''}" data-v="${i + 1}">${i + 1}</button>`).join('')}</div><span class="sy-pk-colon">:</span><div class="sy-pk-col" data-col="m">${Array.from({ length: 12 }, (_, i) => `<button class="sy-pk-i ${i * 5 === Mn ? 'on' : ''}" data-v="${i * 5}">${String(i * 5).padStart(2, '0')}</button>`).join('')}</div><div class="sy-pk-ap"><button class="${pm ? '' : 'on'}" data-ap="am">AM</button><button class="${pm ? 'on' : ''}" data-ap="pm">PM</button></div></div>`;
    lay.innerHTML = `<div class="sy-pop-scrim"></div><div class="sy-pop ${day ? 'days' : ''}">${phone ? '<span class="grabber"></span>' : ''}<div class="sy-pop-h"><span class="k">${esc(pick.label)}</span><button class="btn btn-link sy-pop-done">Done</button></div>${body}</div>`;
    scr.appendChild(lay);
    const pop = lay.querySelector('.sy-pop');
    if (!phone) { const s = scr.getBoundingClientRect(), sc = s.width / scr.offsetWidth, r = btn.getBoundingClientRect(); const pw = pop.offsetWidth, ph = pop.offsetHeight; let x = (r.left - s.left) / sc + (r.width / sc) / 2 - pw / 2, y = (r.bottom - s.top) / sc + 10; x = M.clamp(x, 12, scr.offsetWidth - pw - 12); if (y + ph > scr.offsetHeight - 12) y = (r.top - s.top) / sc - ph - 10; pop.style.left = x + 'px'; pop.style.top = y + 'px'; }
    const live = () => { btn.textContent = day ? nameOf(pick.val) : hm(pick.val); btn.classList.remove('tick'); void btn.offsetWidth; btn.classList.add('tick'); };
    const cur = { h: h12, m: Mn, pm };
    const P0 = pick; const setT = () => { if (pick !== P0) return; pick.val = ((cur.h % 12) + (cur.pm ? 12 : 0)) + cur.m / 60; live(); };
    const IH = 38;
    lay.querySelectorAll('.sy-pk-col').forEach((col) => {
      const on = col.querySelector('.on'); if (on) col.scrollTop = on.offsetTop - (col.clientHeight - IH) / 2;
      let tm; col.addEventListener('scroll', () => { clearTimeout(tm); tm = setTimeout(() => { const items = [...col.children], mid = col.scrollTop + col.clientHeight / 2; let best = items[0]; items.forEach((b) => { if (Math.abs(b.offsetTop + IH / 2 - mid) < Math.abs(best.offsetTop + IH / 2 - mid)) best = b; }); items.forEach((b) => b.classList.toggle('on', b === best)); cur[col.dataset.col] = +best.dataset.v; setT(); }, 90); });
      col.addEventListener('click', (e) => { const b = e.target.closest('.sy-pk-i'); if (!b) return; e.stopPropagation(); [...col.children].forEach((x) => x.classList.toggle('on', x === b)); cur[col.dataset.col] = +b.dataset.v; setT(); col.scrollTo({ top: b.offsetTop - (col.clientHeight - IH) / 2, behavior: 'smooth' }); });
    });
    lay.addEventListener('click', (e) => {
      e.stopPropagation();
      if (e.target.closest('.sy-pop-done') || e.target.classList.contains('sy-pop-scrim')) { closePick(true); return; }
      const ap = e.target.closest('[data-ap]'); if (ap) { cur.pm = ap.dataset.ap === 'pm'; lay.querySelectorAll('[data-ap]').forEach((b) => b.classList.toggle('on', b === ap)); setT(); return; }
      const dd = e.target.closest('.sy-pk-day'); if (dd) { pick.val = dd.dataset.d; lay.querySelectorAll('.sy-pk-day').forEach((b) => b.classList.toggle('on', b === dd)); live(); setTimeout(() => closePick(true), 260); }
    });
  }
  M.action('pick.time', (d, el) => openPick(el, d.k, false));
  M.action('pick.day', (d, el) => openPick(el, d.k, d.list || true));
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && pick) closePick(false); });
  M.action('set.week', (d) => sysSet(() => { V.sys.weekStart = d.id; S().prefs = Object.assign(S().prefs || {}, { weekStart: d.id }); }));
  M.action('set.reset', (d) => sysSet(() => { V.sys.resetDay = d.id; }));
  M.action('set.paper', (d) => sysSet(() => { V.sys.paper = d.id; }));
  M.action('set.flow', (d) => sysSet(() => { V.sys.flow = d.id; }));
  M.action('set.hand', (d) => sysSet(() => { V.sys.hand = d.id; }));
  M.action('set.max', (d) => sysSet(() => { V.sys.maxDay = M.clamp(V.sys.maxDay + +d.d, 1, 12); }, 'sy:max'));
  M.action('set.kind', (d) => { const k = d.k; sysSet(() => { V.sys.kinds[k] = d.id; }); if (k === 'errands' && d.id !== 'off' && V.sys.location === 'never') 0; });
  M.action('set.travel', (d) => sysSet(() => { V.sys.travel = d.id; }));
  M.action('set.loc', (d) => sysSet(() => { V.sys.location = d.id; }));
  M.action('set.contacts', () => M.toast('Contacts'));
  M.action('set.signout', () => M.toast('Signed out', () => M.toast('Signed back in')));
  M.action('set.export', () => M.toast('Exported · mira-export-2026-12-17.zip'));
  M.action('set.pdf', () => M.toast('PDF of Dec 1–17 ready to share'));
  M.action('set.backup', () => { if (V.syBacking) return; V.syBacking = true; M.store.set({}); setTimeout(() => { V.syBacking = false; V.sys.backup = 'just now'; M.store.set({}); softToast('Backed up to iCloud'); }, 1600); });
  M.action('set.import', (d) => {
    if (V.sys.importing || V.sys.imported[d.id]) return; V.sys.importing = d.id; M.store.set({});
    const res = { nebula: '214 tasks · 9 habits · 6 goals · 41 notes', reminders: '38 reminders from 4 lists', things: '57 to-dos in 5 projects', todoist: '62 tasks · 7 projects' }[d.id];
    setTimeout(() => { V.sys.importing = null; V.sys.imported[d.id] = res + ' · 3 to Inbox'; M.store.set({}); softToast('Imported · ' + res); }, 1800);
  });

  /* sheets: API key, upgrade, delete everything */
  M.registerSheet('sys-apikey', {
    size: 'sm',
    render(d, ctx) {
      const p = V.syProv || 'anthropic';
      return `<h2 class="ttl sheet-title">Add your own API key</h2><div class="sy-prov">${[['anthropic', 'Anthropic'], ['openai', 'OpenAI'], ['other', 'Other']].map(([k, l]) => `<button class="${cx('chip', 'sy-fchip', p === k && 'chip--on')}" data-action="key.prov" data-id="${k}">${l}</button>`).join('')}</div><form data-submit="key.save" class="sy-keyf"><input name="key" type="password" class="sy-keyin" placeholder="Paste your key" autocomplete="off" autofocus><div class="sheet-acts">${U.btn('Save key', { kind: 'dark' }).replace('<button', '<button type="submit"')}<button type="button" class="btn btn-ghost" data-close-sheet>Cancel</button></div></form>`;
    }
  });
  M.action('key.prov', (d) => { V.syProv = d.id; M.renderSheet(); });
  M.action('key.save', (d) => { const k = (d.key || '').trim(); if (!k) { const i = document.querySelector('.sy-keyin'); if (i) { i.classList.add('invalid'); i.classList.remove('shake'); void i.offsetWidth; i.classList.add('shake'); i.placeholder = 'Paste a key to save'; i.focus(); } return; } V.sys.key = '••••' + k.slice(-4); V.sys.ai = 'key'; M.sheet.close(); M.store.set({}); M.toast('Key saved to your Keychain'); });
  M.registerSheet('sys-upgrade', {
    size: 'sm',
    render(d, ctx) {
      return `<div class="sy-up">${U.orb(70, 'breathe')}<span class="sy-up-ring"></span></div><h2 class="ttl sheet-title sy-center">Cloud AI, coming later</h2><p class="sheet-sub sy-center">Longer answers, smarter plans and deeper search through Mira’s own cloud model. Pricing comes later; everything you use today stays free.</p><div class="sy-up-list">${['Deeper questions across years of pages', 'Plans that look ahead a whole season', 'Your own key still works'].map((t) => `<span>${U.icon('check', 13)} ${t}</span>`).join('')}</div>${row('Tell me when it’s ready', '', tg(V.sys.notify, 'set.notify', {}, 'Tell me when it is ready'))}<div class="sheet-acts">${U.btn('Done', { kind: 'dark', cls: 'sy-done' }).replace('<button', '<button data-close-sheet')}</div>`;
    }
  });
  M.action('set.notify', () => { V.sys.notify = !V.sys.notify; M.renderSheet(); if (V.sys.notify) M.toast('We’ll tell you once'); });
  M.registerSheet('sys-delete', {
    size: 'sm',
    render(d, ctx) {
      const ok = (V.syDel || '').trim().toLowerCase() === 'delete';
      return `<h2 class="ttl sheet-title">Delete everything?</h2><p class="sheet-sub">This removes 412 items, 63 notebook pages, 41 notes and 6 collections from every device and from iCloud. It can’t be undone.</p>${row('Export a copy first', '', U.btn('Export', { action: 'set.export', kind: 'soft', size: 'sm' }))}<label class="sy-del-l">Type <b>delete</b> to confirm</label><input class="sy-keyin" data-input="sy.del" value="${esc(V.syDel || '')}" placeholder="delete" autocomplete="off"><div class="sheet-acts sy-del-acts"><button class="btn btn-dark" data-close-sheet>Keep my data</button>${dangerBtn('Delete everything', 'set.delete', {}, { size: 'md', solid: true, disabled: !ok })}</div>`;
    }
  });
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="sy.del"]'); if (!el) return; V.syDel = el.value; const b = document.querySelector('[data-action="set.delete"]'); if (b) { const ok = el.value.trim().toLowerCase() === 'delete'; b.classList.toggle('disabled', !ok); if (ok) b.removeAttribute('aria-disabled'); else b.setAttribute('aria-disabled', 'true'); } });
  M.action('set.delete', () => { if ((V.syDel || '').trim().toLowerCase() !== 'delete') { const i = document.querySelector('[data-input="sy.del"]'); if (i) { i.classList.remove('shake'); void i.offsetWidth; i.classList.add('shake'); i.focus(); } return; } V.syDel = ''; M.sheet.close(); M.toast('Everything deleted'); });

  /* =================================================================== NUDGE PREVIEW (banner) */
  const NUDGES = [
    { k: 'Reminder', t: 'Walk at 5:30', b: 'Closes your steps before bible study. Petco is on the way.', walk: true },
    { k: 'Pacing', t: 'Venue shortlist', b: 'Social club is due Mar 31 with 8 tasks left. Shortlist today?', task: /venue shortlist/i },
    { k: 'Resurfacing', t: 'Club book swap night', b: 'You wrote this Dec 15. Zoya ran supper clubs; ask her Thursday?' }
  ];
  let nudgeI = 0, nudgeT;
  M.action('nudge.preview', () => {
    if (M.view.device === 'watch') { V.syWNudge = null; V.syWForce = true; M.route('/watch'); return; }
    const scr = document.querySelector('.m-screen'); if (!scr) return; const old = scr.querySelector('.sy-nudge'); if (old) old.remove();
    const n = NUDGES[nudgeI++ % NUDGES.length], ctx = M.ctx(); V.syNudgeCur = n;
    const el = document.createElement('div'); el.className = 'sy-nudge sy-nudge-' + ctx.device;
    el.innerHTML = `<div class="sy-nudge-top"><span class="sy-nudge-app">${U.orb(18)}</span><b>MIRA</b><span>· ${n.k.toLowerCase()} · now</span></div><div class="sy-nudge-t">${esc(n.t)}</div><div class="sy-nudge-b">${esc(n.b)}</div><div class="sy-nudge-acts"><button data-action="nudge.do" data-r="done">${U.icon('check', 14)} Done</button><button data-action="nudge.do" data-r="later">Later</button><button data-action="nudge.do" data-r="tomorrow">Tomorrow</button></div>`;
    scr.appendChild(el); clearTimeout(nudgeT); nudgeT = setTimeout(() => dismissNudge(), 9000);
  });
  function dismissNudge(msg, undo) { const el = document.querySelector('.sy-nudge'); if (el) { el.classList.add('out'); setTimeout(() => el.remove(), 380); } if (msg) M.toast(msg, undo); }
  M.action('nudge.do', (d) => {
    clearTimeout(nudgeT); const n = V.syNudgeCur || {}, st = S();
    const walk = n.walk && st.schedule.find((x) => x.session), task = n.task && st.tasks.find((x) => n.task.test(x.title));
    if (d.r === 'done') {
      if (walk && !walk.done) { M.act('session.toggle', { id: walk.id }); dismissNudge('Walk marked done'); return; }
      if (task && !task.done) { M.store.set(() => { task.done = true; task.doneAt = M.fmtH(M.now() % 24); }); dismissNudge(`${task.title} · done`, () => M.store.set(() => { task.done = false; })); return; }
      dismissNudge('Done'); return;
    }
    if (d.r === 'later') { const at = M.fmtH(Math.min(23.5, (M.now() % 24) + 1), true); V.sySnoozed = (V.sySnoozed || []).concat({ t: n.t, at }); dismissNudge(`Back at ${at}`, () => { V.sySnoozed = (V.sySnoozed || []).filter((x) => x.t !== n.t); }); return; }
    if (d.r === 'tomorrow') {
      const target = task || (walk ? null : null);
      if (task) { let un; M.store.set(() => { const i = st.tasks.indexOf(task); st.tasks.splice(i, 1); un = M.placeOnDay({ id: task.id, title: task.title }, '2026-12-18'); const back = un; un = () => { back && back(); st.tasks.splice(i, 0, task); }; }); dismissNudge('Moved to tomorrow', () => M.store.set(() => un())); return; }
      if (walk) { M.store.set(() => { walk.skipped = true; }); dismissNudge('Walk moved to tomorrow', () => M.store.set(() => { walk.skipped = false; })); return; }
      dismissNudge('Moved to tomorrow'); return;
    }
  });

  /* =================================================================== ONBOARDING */
  V.ob = V.ob || { step: 0, signed: false, cal: null, health: null, hand: 'right', imp: null, text: '', voice: false, photo: false };
  const obSteps = (ctx) => ['welcome', 'calendar', 'health', ...(ctx.isPad ? ['pencil'] : []), 'import', 'prompt', 'answer'];
  const SAMPLE = 'cat food for nebula today\nvenue shortlist this week\nfinish the of all the stars draft this year\nopen the social club by march\nlearn to dj someday\npuerto rico trip in january';
  function sortLines(text) {
    const lines = (text.trim() || SAMPLE).split(/\n|,|;/).map((x) => x.trim()).filter(Boolean).slice(0, 10);
    const G = { today: [], week: [], year: [], someday: [] };
    lines.forEach((l) => { const t = l.toLowerCase(); const clean = l.replace(/\b(today|tonight|this week|this year|someday|by march|in january)\b/gi, '').trim(); if (/today|tonight|now/.test(t)) G.today.push(clean); else if (/week|friday|monday|tuesday|wednesday|thursday|saturday|sunday|tomorrow/.test(t)) G.week.push(clean); else if (/year|20\d\d|march|january|february|april|may|june|finish|launch|open|draft|trip/.test(t)) G.year.push(clean); else G.someday.push(clean); });
    return G;
  }
  const appleBtn = (label, signed) => `<button class="sy-apple ${signed ? 'done' : ''}" data-action="ob.sign">${signed ? U.icon('check', 18) : '<svg width="17" height="20" viewBox="0 0 17 20" aria-hidden="true"><path fill="currentColor" d="M14.1 10.6c0-2.6 2.1-3.8 2.2-3.9-1.2-1.8-3.1-2-3.7-2-1.6-.2-3.1.9-3.9.9s-2-.9-3.4-.9C3.6 4.8 2 5.8 1.1 7.3c-1.8 3.2-.5 7.9 1.3 10.4.9 1.3 1.9 2.7 3.2 2.6 1.3 0 1.8-.8 3.4-.8s2 .8 3.4.8c1.4 0 2.3-1.3 3.1-2.5 1-1.4 1.4-2.8 1.4-2.9 0 0-2.8-1.1-2.8-4.3zM11.6 3c.7-.9 1.2-2 1-3.1-1 0-2.2.7-2.9 1.5-.6.7-1.2 1.9-1 3 1.1.1 2.2-.6 2.9-1.4z"/></svg>'}<span>${signed ? 'Signed in' : label}</span></button>`;
  function obStep(step, ctx) {
    const o = V.ob;
    if (step === 'welcome') return `<div class="sy-ob-orb">${U.orb(ctx.isPhone ? 92 : 112, 'breathe')}<i></i><i></i><i></i></div><span class="k">Welcome</span><h1 class="ttl sy-ob-t">Hello, I’m Mira.</h1><p class="sy-ob-p">One calm place for your plans and pages.</p>${appleBtn('Sign in with Apple', o.signed)}`;
    if (step === 'calendar') {
      const on = o.cal === true; const evs = [[1, 10, 'standup'], [3, 14, 'design review'], [3, 18.25, 'bible study'], [5, 11, 'farmers market'], [0, 10, 'church']];
      return `<span class="k">Optional</span><h1 class="ttl sy-ob-t">Bring your calendar?</h1><p class="sy-ob-p"></p><div class="sy-ob-week ${on ? 'on' : ''}">${['S', 'M', 'T', 'W', 'T', 'F', 'S'].map((d, i) => `<span class="sy-ob-day ${i === 4 ? 'today' : ''}"><b>${d}</b><em class="num">${13 + i}</em>${evs.filter((e) => e[0] === (i + 6) % 7 || (i === 4 && e[0] === 3)).filter((e) => i === 4 ? e[0] === 3 : true).map((e, k) => `<i style="transition-delay:${(0.1 + i * 0.07 + k * 0.1).toFixed(2)}s">${e[2]}</i>`).join('')}</span>`).join('')}</div>${on ? `<div class="sy-ob-ok">${U.icon('check', 14)} iCloud · Personal, Work, Grace Community</div>` : ''}`;
    }
    if (step === 'health') {
      const on = o.health === true;
      return `<span class="k">Optional</span><h1 class="ttl sy-ob-t">Apple Health?</h1><p class="sy-ob-p">Steps, sleep and mindful minutes.</p><div class="sy-ob-health ${on ? 'on' : ''}">${[['Steps', '9,240', '#E06A9B', 0.62], ['Sleep', '7h 12m', '#8776C9', 0.82], ['Mindful', '12 min', '#4C9E90', 0.6]].map(([l, v, c, p], i) => `<span class="sy-ob-ring"><svg width="74" height="74" viewBox="0 0 74 74"><circle cx="37" cy="37" r="30" fill="none" stroke="${c}" stroke-opacity=".18" stroke-width="7"/><circle cx="37" cy="37" r="30" fill="none" stroke="${c}" stroke-width="7" stroke-linecap="round" stroke-dasharray="${on ? (p * 188.5).toFixed(1) : 0} 188.5" transform="rotate(-90 37 37)" style="transition-delay:${i * 0.15}s"/></svg><b class="num">${on ? v : '—'}</b><small>${l}</small></span>`).join('')}</div>`;
    }
    if (step === 'pencil') {
      return `<span class="k">This iPad</span><h1 class="ttl sy-ob-t">Which hand holds the Pencil?</h1><p class="sy-ob-p"></p><div class="sy-ob-hands">${['left', 'right'].map((hnd) => `<button class="${cx('sy-ob-hand', o.hand === hnd && 'on')}" data-action="ob.hand" data-id="${hnd}"><span class="sy-ob-hpaper ${hnd}"><span class="sy-ob-tools"><i></i><i></i><i></i></span><svg class="sy-ob-scr" viewBox="0 0 120 30" width="120" height="30"><path d="M4 20 C 14 6, 22 6, 24 18 S 34 26, 40 14 S 50 4, 56 18 S 70 24, 76 12 S 90 8, 96 20 L 112 14" pathLength="100"/></svg></span><b>${hnd === 'left' ? 'Left' : 'Right'} hand</b></button>`).join('')}</div>`;
    }
    if (step === 'import') {
      const I = [['nebula', 'Nebula', 'Everything carries over'], ['reminders', 'Reminders', 'Lists and due dates'], ['things', 'Things', 'Projects and to-dos'], ['todoist', 'Todoist', 'Projects and labels']];
      return `<span class="k">Optional</span><h1 class="ttl sy-ob-t">Coming from somewhere?</h1><p class="sy-ob-p">Bring your lists with you.</p><div class="sy-ob-imps">${I.map(([k, t, s]) => `<button class="${cx('sy-ob-imp', o.imp === k && 'on', o.imp === k && o.impDone && 'done')}" data-action="ob.imp" data-id="${k}"><b>${t}</b><span>${o.imp === k && o.impDone ? '214 tasks · 9 habits · 41 notes' : s}</span>${o.imp === k ? `<span class="sy-imp-bar ${o.impDone ? 'full' : ''}"><i></i></span>` : ''}</button>`).join('')}</div>`;
    }
    if (step === 'prompt') {
      const hints = ['today', 'this week', 'this year', 'someday'];
      if (ctx.isPad) return `<h1 class="ttl sy-ob-t">What do you want to get done?</h1><p class="sy-ob-p"></p><div class="sy-ob-paper">${hints.map((h) => `<span class="sy-ob-hint">${h}</span>`).join('')}<textarea class="sy-ob-hand" data-input="ob.text" placeholder="" aria-label="Write here">${esc(o.text)}</textarea></div><div class="sy-ob-row">${U.btn('Write a sample for me', { action: 'ob.sample', kind: 'link' })}</div>`;
      const modes = ctx.isPhone ? `<div class="sy-ob-modes"><button class="${cx('sy-ob-mode', o.voice && 'on')}" data-action="ob.voice">${U.icon('mic', 18)}<span>Say it</span></button><button class="${cx('sy-ob-mode', o.photo && 'on')}" data-action="ob.photo">${U.icon('camera', 18)}<span>Photo of a list</span></button></div>` : '';
      return `<h1 class="ttl sy-ob-t">What do you want to get done?</h1><p class="sy-ob-p"></p><div class="sy-ob-type">${o.photo ? `<div class="sy-ob-photo"><span class="sy-ink sm">cat food today</span><span class="sy-ink sm">venue shortlist this wk</span><span class="sy-ink sm">learn to dj someday</span><i class="sy-ob-scan"></i></div>` : ''}<textarea class="sy-ob-in" data-input="ob.text" rows="${ctx.isPhone ? 5 : 6}" placeholder="${hints.map((h) => h + '…').join('\n')}">${esc(o.text)}</textarea></div>${modes}<div class="sy-ob-row">${U.btn('Use a sample', { action: 'ob.sample', kind: 'link' })}</div>`;
    }
    // answer
    const G = sortLines(o.text), names = { today: 'Today', week: 'This week', year: 'This year', someday: 'Someday' };
    const n = Object.values(G).reduce((a, b) => a + b.length, 0); let k = 0;
    const groups = Object.entries(G).filter(([, v]) => v.length).map(([g, v]) => `<div class="sy-ob-g"><span class="k">${names[g]}</span>${v.map((t) => `<span class="sy-ob-it" style="animation-delay:${(0.35 + (k++) * 0.12).toFixed(2)}s">${U.glyph(g === 'year' ? 'event' : 'task', 10)} ${esc(t)}</span>`).join('')}</div>`).join('');
    const mini = `<div class="sy-ob-mini"><span class="sy-ob-mini-h"><b class="ttl">Thursday</b><small>Dec 17</small></span>${[['8:00', 'start the day'], ['10:00', 'standup'], ['2:00', 'design review'], ['5:30', 'walk']].map(([t, l], i) => `<span class="sy-ob-mini-r" style="animation-delay:${(1 + i * 0.12).toFixed(2)}s"><em>${t}</em>${l}</span>`).join('')}<span class="sy-ob-mini-now"></span>${(G.today[0] ? `<span class="sy-ob-mini-t">${U.glyph('task', 10)} ${esc(G.today[0])}</span>` : '')}</div>`;
    return `<div class="sy-ob-ans"><div class="sy-ob-ans-l"><span class="sy-ob-mira">${U.orb(22, 'breathe')} Mira</span><h1 class="ttl sy-ob-t">I found ${n} things.</h1><p class="sy-ob-p"></p><div class="sy-ob-gs">${groups}</div></div><div class="sy-ob-ans-r"><span class="k">Your first planner</span>${mini}</div></div>`;
  }
  M.register('/onboarding', {
    title: 'Welcome',
    render(ctx) {
      const steps = obSteps(ctx), i = Math.min(V.ob.step, steps.length - 1), step = steps[i], o = V.ob;
      const optional = ['calendar', 'health', 'import'].includes(step);
      const canNext = step !== 'welcome' || o.signed;
      const primary = step === 'welcome' ? '' : step === 'answer' ? U.btn('Open Today', { action: 'ob.finish', kind: 'dark', icon: 'chevR' }) : step === 'calendar' ? U.btn(o.cal ? 'Continue' : 'Connect calendar', { action: o.cal ? 'ob.next' : 'ob.cal', kind: 'dark' }) : step === 'health' ? U.btn(o.health ? 'Continue' : 'Allow Health', { action: o.health ? 'ob.next' : 'ob.health', kind: 'dark' }) : step === 'prompt' ? U.btn('Show me', { action: 'ob.next', kind: 'dark', icon: 'chevR' }) : U.btn('Continue', { action: 'ob.next', kind: 'dark' });
      const skip = optional && !(step === 'calendar' ? o.cal : step === 'health' ? o.health : o.impDone) ? U.btn(step === 'import' ? 'Start fresh' : 'Not now', { action: 'ob.next', kind: 'ghost' }) : '';
      const dots = `<div class="sy-ob-prog">${steps.map((s, k) => `<i class="${k < i ? 'done' : k === i ? 'on' : ''}"></i>`).join('')}</div>`;
      const glow = ['18% 22%', '78% 18%', '70% 72%', '24% 70%', '50% 20%', '82% 50%', '50% 60%'][i % 7];
      return `<div class="sy-ob sy-ob-${ctx.device}" style="--glow:${glow}"><div class="sy-ob-bg"></div><header class="sy-ob-top">${i > 0 ? `<button class="sy-back" data-action="ob.back">${U.icon('chevL', 15)}<span>Back</span></button>` : '<span class="sy-ob-mark">mira</span>'}${dots}<button class="btn btn-link sy-ob-x" data-action="ob.finish">${step === 'answer' ? '' : 'Skip to Today'}</button></header><main class="sy-ob-main"><section class="sy-ob-step sy-ob-s-${step} ${step === 'answer' ? 'wide' : ''}" data-key="st-${step}">${obStep(step, ctx)}</section></main><footer class="sy-ob-foot">${skip}${primary}</footer></div>`;
    },
    watch(ctx) {
      const st = V.obW || 0, picks = V.obWPick || { next: true, rings: true, tasks: false, capture: true };
      if (st === 0) return `<div class="sy-w-ob">${U.orb(56, 'breathe')}<b class="sy-w-t">Mira on your wrist</b><span class="sy-w-s">Now and next, habits and quick capture.</span><button class="sy-w-btn" data-action="obw.next">Set up</button></div>`;
      if (st === 1) return `<div class="sy-w-ob left"><span class="w-k">Complications</span>${[['next', 'Now and next'], ['rings', 'Habit rings'], ['tasks', 'Tasks left'], ['capture', 'Capture']].map(([k, l]) => `<button class="sy-w-pick ${picks[k] ? 'on' : ''}" data-action="obw.pick" data-id="${k}"><span>${l}</span><i></i></button>`).join('')}<button class="sy-w-btn" data-action="obw.next">Preview</button></div>`;
      return `<div class="sy-w-ob">${face(ctx, picks)}<button class="sy-w-btn" data-action="obw.done">Done</button></div>`;
    }
  });
  /* the onboarding covers the screen; never let focus scroll the clipped screen underneath */
  document.addEventListener('scroll', (e) => { const el = e.target; if (el && el.classList && el.classList.contains('m-screen') && el.querySelector(':scope .sy-ob')) { el.scrollTop = 0; el.scrollLeft = 0; } }, true);
  M.pages['/onboarding'].mount = () => { const scr = document.querySelector('.m-screen'); if (scr) { scr.scrollTop = 0; scr.scrollLeft = 0; } };
  const obGo = (d) => { V.ob.step = M.clamp(V.ob.step + d, 0, obSteps(M.ctx()).length - 1); M.store.set({}); };
  M.action('ob.next', () => obGo(1));
  M.action('ob.back', () => obGo(-1));
  M.action('ob.sign', () => { if (V.ob.signed) { obGo(1); return; } const b = document.querySelector('.sy-apple'); if (b) b.classList.add('busy'); setTimeout(() => { V.ob.signed = true; M.store.set({}); setTimeout(() => obGo(1), 650); }, 700); });
  M.action('ob.cal', () => { V.ob.cal = true; M.store.set({}); });
  M.action('ob.health', () => { V.ob.health = true; M.store.set({}); });
  M.action('ob.hand', (d) => { V.ob.hand = d.id; V.sys.hand = d.id; M.store.set({}); });
  M.action('ob.imp', (d) => { if (V.ob.imp === d.id) return; V.ob.imp = d.id; V.ob.impDone = false; M.store.set({}); setTimeout(() => { V.ob.impDone = true; M.store.set({}); }, 1500); });
  M.action('ob.sample', () => { V.ob.text = ''; const ta = document.querySelector('[data-input="ob.text"]'); const full = SAMPLE; let i = 0; const tick = () => { i += 3; V.ob.text = full.slice(0, i); if (ta) ta.value = V.ob.text; if (i < full.length) setTimeout(tick, 22); }; tick(); });
  M.action('ob.voice', () => { V.ob.voice = true; M.store.set({}); const ta = document.querySelector('[data-input="ob.text"]'); const words = 'cat food for nebula today\nvenue shortlist this week\nlearn to dj someday'.split(' '); V.ob.text = ''; words.forEach((w, k) => setTimeout(() => { V.ob.text += (k && !V.ob.text.endsWith('\n') ? ' ' : '') + w; if (ta) ta.value = V.ob.text; if (k === words.length - 1) { V.ob.voice = false; M.store.set({}); } }, 180 * (k + 1))); });
  M.action('ob.photo', () => { V.ob.photo = true; M.store.set({}); setTimeout(() => { V.ob.text = 'cat food today\nvenue shortlist this week\nlearn to dj someday'; V.ob.photo = false; M.store.set({}); M.toast('Read 3 lines from your photo'); }, 1700); });
  M.action('ob.finish', () => { V.ob.step = 0; V.ob.signed = false; V.ob.cal = null; V.ob.health = null; V.ob.imp = null; V.ob.text = ''; M.route('/today'); M.toast('Welcome, Vera'); });
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="ob.text"]'); if (el) V.ob.text = el.value; });
  M.action('obw.next', () => { V.obW = (V.obW || 0) + 1; M.store.set({}); });
  M.action('obw.pick', (d) => { V.obWPick = V.obWPick || { next: true, rings: true, tasks: false, capture: true }; V.obWPick[d.id] = !V.obWPick[d.id]; M.store.set({}); });
  M.action('obw.done', () => { V.obW = 0; M.route('/watch'); M.toast('Complications added'); });

  /* =================================================================== WATCH: nudge screen + complications (extends the foundation’s stack) */
  function face(ctx, picks) {
    const s = ctx.state, p = Math.min(1, s.trackers.steps / s.trackers.stepsGoal), C = 2 * Math.PI * 13, next = s.schedule.filter((x) => !x.band && x.h > ctx.now).sort((a, b) => a.h - b.h)[0];
    picks = picks || { next: true, rings: true, tasks: true, capture: true };
    return `<div class="sy-face"><span class="sy-face-t num">${M.fmtH(ctx.now % 24)}</span>${picks.next && next ? `<span class="sy-face-next">${M.fmtH(next.h)} ${esc(next.title)}</span>` : ''}<span class="sy-face-cx">${picks.rings ? `<span class="sy-cx"><svg width="34" height="34" viewBox="0 0 34 34"><circle cx="17" cy="17" r="13" fill="none" stroke="rgba(255,255,255,.15)" stroke-width="4"/><circle cx="17" cy="17" r="13" fill="none" stroke="#E9A84A" stroke-width="4" stroke-linecap="round" stroke-dasharray="${(p * C).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 17 17)" class="sy-cx-fill"/></svg></span>` : ''}${picks.tasks ? `<span class="sy-cx sy-cx-n"><b>${s.tasks.filter((t) => !t.done).length}</b><small>to do</small></span>` : ''}${picks.capture ? `<span class="sy-cx sy-cx-mic">${U.icon('mic', 14)}</span>` : ''}</span></div>`;
  }
  /* Watch: one stack that reads the live schedule. Done things never show as now; the nudge appears only when it is due. */
  function wStack(ctx) {
    const s = ctx.state, now = ctx.now, list = s.schedule.filter((x) => !x.band && !x.done).sort((a, b) => a.h - b.h);
    const cur = list.find((x) => x.h <= now && x.h + x.d > now), next = list.find((x) => x.h > now);
    const walk = s.schedule.find((x) => x.session), stepsDone = s.trackers.steps >= s.trackers.stepsGoal;
    const due = walk && !walk.done && !stepsDone && now >= walk.h - 0.1 && now < walk.h + walk.d;
    const n = V.syWNudge, show = (due || V.syWForce) && n !== 'gone';
    const nudge = !show ? '' : n ? `<section class="w-card sy-w-nudge done"><span class="w-k">Mira</span><b class="w-t sm">${{ done: 'Logged', later: 'Back at ' + M.fmtH((now + 1) % 24, true), tomorrow: 'Moved to tomorrow' }[n]}</b></section>`
      : `<section class="w-card sy-w-nudge"><span class="w-k">${U.orb(10)} Mira · ${M.fmtH(walk.h, true)}</span><b class="w-t sm">${esc(walk.title)}</b><span class="w-s">closes your steps</span><div class="sy-w-acts"><button data-action="wn.do" data-r="done" aria-label="Done">${U.icon('check', 13)}</button><button data-action="wn.do" data-r="later">Later</button><button data-action="wn.do" data-r="tomorrow" aria-label="Tomorrow">${U.icon('chevR', 13)}</button></div></section>`;
    const nowCard = `<section class="w-card w-now"><span class="w-k">${cur ? 'Now' : 'Next'}</span>${cur ? `<b class="w-t">${esc(cur.title)}</b><span class="w-s pencil">${M.fmtDur(cur.h + cur.d - now)} left</span><span class="w-bar"><i style="width:${((now - cur.h) / cur.d * 100).toFixed(0)}%"></i></span>` : ''}${next ? `${cur ? '<span class="w-k w-k2">Next</span>' : ''}<b class="w-t ${cur ? 'sm' : ''}">${esc(next.title)}</b><span class="w-s">${M.fmtH(next.h, true)} · <span class="pencil">in ${M.fmtDurShort(next.h - now)}</span></span>` : cur ? '' : '<span class="w-s">Nothing else today</span>'}</section>`;
    const timed = s.schedule.filter((x) => x.kind === 'task' && !s.tasks.some((t) => t.id === x.id));
    const all = s.tasks.map((t) => ({ t, act: 'task.toggle' })).concat(timed.map((t) => ({ t, act: 'sched.toggle' })));
    const openL = all.filter((x) => !x.t.done), doneL = all.filter((x) => x.t.done);
    const wrow = ({ t, act }) => `<div class="${cx('w-task', t.done && 'done')}">${U.check(t.done, { action: act, data: { id: t.id }, size: 20, flash: M.flashed('t:' + t.id) || M.flashed('s:' + t.id) })}<span>${esc(t.title)}</span></div>`;
    const tasks = `<section class="w-card"><span class="w-k">To do · ${openL.length}</span>${openL.slice(0, 5).map(wrow).join('')}${!openL.length ? '<span class="w-s">All done</span>' : ''}${doneL.length ? `<span class="w-s sy-w-done">${doneL.length} done</span>` : ''}</section>`;
    const HT = M.sel && M.sel.habitsToday ? M.sel.habitsToday() : { list: s.habits, done: 0, total: s.habits.length };
    const C = 2 * Math.PI * 15;
    const rings = HT.list.map((hb) => { const st = M.sel && M.sel.habitStats ? M.sel.habitStats(hb, 'today') : null, done = M.sel && M.sel.habitDay ? M.sel.habitDay(hb, 17).state === 'done' : U.habitProgress(hb, s).done, pct = done ? 1 : Math.min(st ? st.pct : U.habitProgress(hb, s).pct, 0.95); return `<button class="${cx('w-ring', 'sy-w-ring', done && 'done')}" data-action="habit.log" data-id="${hb.id}"><svg width="34" height="34" viewBox="0 0 38 38"><circle cx="19" cy="19" r="15" class="sy-wr-track"/><circle cx="19" cy="19" r="15" class="sy-wr-fill" stroke-dasharray="${(pct * C).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 19 19)"/>${done ? '<circle cx="19" cy="19" r="11" class="sy-wr-disc"/><path d="M13.5 19.5l3.6 3.6 7.4-7.6" class="sy-wr-tick" pathLength="24"/>' : ''}</svg><span>${esc(hb.title.split(' ')[0])}</span></button>`; }).join('');
    const habits = `<section class="w-card"><span class="w-k">Habits · ${HT.done} of ${HT.total}</span><div class="sy-w-rings">${rings}</div></section>`;
    const capture = `<section class="w-card w-cap"><button class="w-mic" data-action="watch.voice">${U.icon('mic', 22)}</button><span class="w-s">Hold to add by voice</span><button class="w-mood" data-sheet="mood">${U.moodFace(s.trackers.mood, 34)}<span>Mood</span></button></section>`;
    const onList = new Set(openL.map((x) => (x.t.title || '').toLowerCase())), FP = (M.sel && M.sel.projects ? M.sel.projects({ focus: true }) : []).filter((p) => p.nextTitle && !onList.has(p.nextTitle.toLowerCase())).slice(0, 3);
    const steps = !FP.length ? '' : `<section class="w-card"><span class="w-k">Next steps</span>${FP.map((p) => { const t = p.next && p.next.task; return `<div class="w-task">${t ? U.check(false, { action: 'vp.task', data: { p: p.id, t: t.id }, size: 20 }) : ''}<span>${esc(p.nextTitle || (t && t.title) || '')}<span class="w-s sy-w-proj">${esc(p.title)}</span></span></div>`; }).join('')}</section>`;
    return `<div class="w-stack">${nudge}${nowCard}${tasks}${steps}${habits}${capture}</div>`;
  }
  const baseWatch = M.pages['/watch'];
  M.register('/watch', Object.assign({}, baseWatch || { title: 'Watch' }, { render: wStack, watch: wStack }));
  M.watchStack = wStack;
  M.action('wn.do', (d) => { V.syWNudge = d.r; if (d.r === 'done') { const w = S().schedule.find((x) => x.session); if (w && !w.done) M.act('session.toggle', { id: w.id }); } M.store.set({}); setTimeout(() => { V.syWNudge = 'gone'; V.syWForce = false; M.store.set({}); }, 1800); });
})(window.Mira);
