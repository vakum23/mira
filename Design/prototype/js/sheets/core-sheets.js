/* Mira prototype · built sheets: add (+ capture), mood, item, routine, habit, search. */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx;
  const S = () => M.store.state;

  /* ---------------------------------------------------------------- + capture */
  const KINDS = [['task', 'Task'], ['event', 'Event'], ['habit', 'Habit'], ['note', 'Note'], ['project', 'Project']];
  function guess(text) {
    const t = text.toLowerCase(); const out = [];
    const tm = t.match(/\b(at |@ ?)?(\d{1,2})(:(\d{2}))?\s?(am|pm)\b/);
    if (/every|daily|each day/.test(t)) out.push(['habit', 'Habit']);
    else if (tm) out.push(['event', 'Event']); else if (/idea|remember|note/.test(t)) out.push(['note', 'Note']); else out.push(['task', 'Task']);
    if (tm) out.push(['time', tm[0].replace(/^(at |@ ?)/, '')]);
    if (/tomorrow/.test(t)) out.push(['date', 'tomorrow']); else if (/friday|fri\b/.test(t)) out.push(['date', 'Friday']); else if (tm || /today|tonight/.test(t)) out.push(['date', 'today']);
    if (/club|venue/.test(t)) out.push(['project', 'social club']); if (/ch(apter)? ?\d|draft|stars/.test(t)) out.push(['project', 'Of All the Stars']); if (/puerto|flight|airbnb/.test(t)) out.push(['project', 'Puerto Rico trip']);
    const p = (t.match(/@(\w+)/) || [])[1] || ['zoya', 'maria', 'mom'].find((n) => t.includes(n)); if (p) out.push(['person', p]);
    return out;
  }
  M.registerSheet('add', {
    size: 'md',
    render(d, ctx) {
      const txt = M.view.addText || '', g = txt ? guess(txt) : [];
      return `<h2 class="ttl sheet-title">Add anything</h2><p class="sheet-sub">Write it the way you would say it.</p>
<form class="add-form" data-submit="add.save"><textarea name="text" class="add-in" rows="2" placeholder="text zoya about thursday at 6pm…" autofocus data-input="add.text">${esc(txt)}</textarea>
<div class="add-und">${g.length ? `<span class="k">Mira heard</span><span class="add-chips">${addKinds(g)}${g.filter(([k]) => !['task', 'event', 'habit', 'note', 'project'].includes(k)).map(([k, v]) => `<span class="chip chip--suggested">${esc(v)}</span>`).join('')}</span>` : `<span class="k">Try</span><span class="add-tries">${['walk at 10am tomorrow', 'ch 8 beats for the novel', 'call mom friday'].map((x) => `<button type="button" class="chip" data-action="add.try" data-t="${x}">${x}</button>`).join('')}</span>`}</div>
<div class="add-foot"><span class="add-modes"><button type="button" class="pill-b" data-sheet="capture-voice" aria-label="Voice">${U.icon('mic', 17)}</button><button type="button" class="pill-b" data-sheet="capture-photo" aria-label="Photo of paper">${U.icon('camera', 17)}</button></span><span class="add-alt">${U.btn('Not sure? Keep in Inbox', { action: 'add.inbox', kind: 'link' })}<button class="btn btn-dark">Add</button></span></div></form>`;
    }
  });
  /* kind chips: what Mira heard, tappable to correct before saving */
  function addKinds(g) { const k = M.view.addKind || g[0][0]; return KINDS.map(([id, l]) => `<button type="button" class="${cx('chip', id === k ? 'chip--on' : 'chip--suggested')}" data-action="add.kind" data-id="${id}">${l}</button>`).join(''); }
  M.action('add.kind', (d) => { M.view.addKind = d.id; const i = document.querySelector('.add-in'); if (i) M.view.addText = i.value; M.renderSheet(); });
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="add.text"]'); if (!el) return; M.view.addText = el.value; el.classList.remove('invalid'); const host = el.closest('.sheet-body'); const und = host && host.querySelector('.add-und'); if (und) { const g = guess(el.value); und.innerHTML = g.length && el.value ? `<span class="k">Mira heard</span><span class="add-chips">${addKinds(g)}${g.filter(([k]) => !KINDS.some(([id]) => id === k)).map(([k, v]) => `<span class="chip chip--suggested">${esc(v)}</span>`).join('')}</span>` : ''; } });
  M.action('add.try', (d) => { M.view.addText = d.t; M.renderSheet(); });
  M.action('add.inbox', () => { const t = (M.view.addText || (document.querySelector('.add-in') || {}).value || '').trim(); if (!t) { const i = document.querySelector('.add-in'); if (i) { i.classList.add('invalid'); i.focus(); } return; } M.store.set((s) => s.inbox.push({ id: M.uid(), text: t, guess: '', source: 'typed' })); M.view.addText = ''; M.sheet.close(); M.toast('In your Inbox'); });
  M.action('add.save', (d) => {
    const t = (d.text || '').trim(); if (!t) { const i = document.querySelector('.add-in'); if (i) { i.classList.add('invalid'); i.focus(); } return; }
    const g = guess(t), kind = M.view.addKind || g[0][0], s = S(); M.view.addKind = null;
    if (kind === 'habit') { M.view.addText = ''; M.view.habitDraftTitle = t; M.sheet.open('habit-edit', { title: t }); return; }
    if (kind === 'project') { M.view.addText = ''; M.view.np = { step: 0, title: t }; M.sheet.open('project-new', {}); return; }
    if (kind === 'event' && !g.find((x) => x[0] === 'time') && !g.find((x) => x[0] === 'date' && x[1] !== 'today')) { const id = M.uid(); s.schedule.push({ id, h: 12, d: 1, title: t, sub: '', kind: 'event' }); M.view.addText = ''; M.sheet.close(); M.toast('Added at 12 PM · tap to set the time', () => M.store.set(() => { s.schedule = s.schedule.filter((x) => x.id !== id); })); M.rerender(); return; }
    const tm = g.find((x) => x[0] === 'time');
    let undo;
    const later = g.find((x) => x[0] === 'date' && x[1] !== 'today');
    const ctxD = (M.view.sheetData || {}).date;
    if (ctxD && ctxD !== '2026-12-17' && !later && kind !== 'note') {
      /* opened from a Day page: the item belongs to that day */
      let h = null; if (tm) { const m = tm[1].match(/(\d{1,2})(:(\d{2}))?\s?(am|pm)/); if (m) h = +m[1] % 12 + (m[4] === 'pm' ? 12 : 0) + (m[3] ? +m[3] / 60 : 0); }
      const id = M.uid(), clean = (tm ? t.replace(tm[1], '').replace(/\b(at|@)\s*$/, '') : t).trim() || t;
      let un; M.store.set(() => { un = kind === 'event' ? (() => { const ev = { id, date: ctxD, h: h != null ? h : 12, d: 1, title: clean, kind: 'event', cal: 'personal' }; M.listAt('cal.events').push(ev); return () => { const a = M.listAt('cal.events'); a.splice(a.indexOf(ev), 1); }; })() : M.placeOnDay(h != null ? { id, title: clean, h, d: 0.5 } : { id, title: clean }, ctxD); });
      M.toast(`Added to ${U.dateLabel(ctxD)}${kind === 'event' || h != null ? ' at ' + M.fmtH(h != null ? h : 12, true) : ''}`, () => M.store.set(() => un()));
      M.view.addText = ''; M.sheet.close(); M.view.fresh = false; M.rerender(); return;
    }
    if ((kind === 'event' || kind === 'task') && tm && !later) {
      const m = tm[1].match(/(\d{1,2})(:(\d{2}))?\s?(am|pm)/); let hh = +m[1] % 12 + (m[4] === 'pm' ? 12 : 0) + (m[3] ? +m[3] / 60 : 0);
      const id = M.uid(); s.schedule.push({ id, h: hh, d: 0.5, title: t.replace(tm[1], '').replace(/\b(at|@)\s*$/, '').trim(), sub: 'just added', kind });
      undo = () => M.store.set(() => { s.schedule = s.schedule.filter((x) => x.id !== id); });
      M.toast(`Added to your schedule at ${M.fmtH(hh, true)}`, undo);
    } else if (kind === 'note') { const id = M.uid(); s.notes.unshift({ id, title: t, topic: 'Ideas', date: 'Dec 17', text: t }); M.toast('Saved as a note', () => M.store.set(() => { s.notes = s.notes.filter((x) => x.id !== id); })); }
    else if (later) {
      const dw = g.find((x) => x[0] === 'date')[1], iso = M.parseDate(dw) || '2026-12-18', id = M.uid(), title = t.replace(new RegExp('\\b' + dw + '\\b', 'i'), '').replace(/\s+/g, ' ').trim() || t;
      let h = null; if (tm) { const m = tm[1].match(/(\d{1,2})(:(\d{2}))?\s?(am|pm)/); if (m) h = +m[1] % 12 + (m[4] === 'pm' ? 12 : 0) + (m[3] ? +m[3] / 60 : 0); }
      const clean = tm ? title.replace(tm[1], '').replace(/\b(at|@)\s*$/, '').trim() : title;
      let un; M.store.set(() => { un = kind === 'event' && h != null ? (() => { const ev = { id, date: iso, h, d: 1, title: clean, kind: 'event', cal: 'personal' }; M.listAt('cal.events').push(ev); return () => { const a = M.listAt('cal.events'); a.splice(a.indexOf(ev), 1); }; })() : M.placeOnDay(h != null ? { id, title: clean, h, d: 0.5 } : { id, title: clean }, iso); });
      M.toast(`Added to ${U.dateLabel(iso)}${h != null ? ' at ' + M.fmtH(h, true) : ''}`, () => M.store.set(() => un()));
    }
    else { const id = M.uid(); s.tasks.push({ id, title: t, chip: 'today', done: false }); M.toast('Added to today', () => M.store.set(() => { s.tasks = s.tasks.filter((x) => x.id !== id); })); }
    M.view.addText = ''; M.sheet.close(); M.view.fresh = false; M.rerender();
  });

  /* ---------------------------------------------------------------- mood */
  M.registerSheet('mood', {
    size: 'md',
    render(d, ctx) {
      const cur = S().trackers.mood;
      return `<h2 class="ttl sheet-title">How are you feeling?</h2><div class="moods ${ctx.isWatch ? 'w' : ''}">${M.MOODS.map((m) => `<button class="${cx('mood-b', m.id === cur && 'on')}" data-action="mood.set" data-id="${m.id}">${U.moodFace(m.id, ctx.isWatch ? 44 : ctx.isPhone ? 52 : 58)}<span>${m.label}</span></button>`).join('')}</div>`;
    }
  });

  /* ---------------------------------------------------------------- item detail */
  M.registerSheet('item', {
    size: 'sm',
    render(d, ctx) {
      const s = S(), x = M.store.find(d.id);
      if (!x) return `<h2 class="ttl sheet-title">Not found</h2>`;
      const proj = x.project && s.projects.find((p) => p.id === x.project);
      const isSched = s.schedule.includes(x), isTask = s.tasks.includes(x) || s.anytime.includes(x);
      const kind = isSched ? x.kind : isTask ? 'task' : 'item';
      const rows = [];
      if (isSched) rows.push(['When', `${M.fmtH(x.h, true)} – ${M.fmtH(x.h + x.d, true)} · ${M.fmtDur(x.d)}`]);
      if (x.place) rows.push(['Where', esc(x.place)]);
      if (proj) rows.push(['Project', `<button class="btn-link" data-route="/vision/project" data-p-id="${proj.id}">${esc(proj.title)} →</button>`]);
      if (x.session) { const hb = s.habits.find((h) => h.id === x.session); if (hb) rows.push(['Habit', `<button class="btn-link" data-sheet="habit" data-id="${hb.id}">${esc(hb.title)} →</button>`]); }
      if (x.note) rows.push(['Mira', U.pencil(x.note)]);
      const done = !!x.done;
      const acts = isTask ? U.btn(done ? 'Mark not done' : 'Mark done', { action: 'task.toggle', data: { id: x.id }, kind: 'dark' }) + U.btn('Tomorrow', { action: 'item.tomorrow', data: { id: x.id }, kind: 'ghost' }) + U.btn('Move to…', { sheet: 'cal-move', data: { id: x.id, src: 'block', date: x.date || '2026-12-17' }, kind: 'ghost' }) + U.btn('Anytime', { action: 'item.anytime', data: { id: x.id }, kind: 'ghost' })
        : x.kind === 'task' ? U.btn(done ? 'Mark not done' : 'Mark done', { action: 'sched.toggle', data: { id: x.id }, kind: 'dark' })
          : x.session ? U.btn(done ? 'Undo the walk' : 'Log the walk', { action: 'session.toggle', data: { id: x.id }, kind: 'dark' }) : '';
      const edit = U.btn('Edit', { sheet: 'edit', data: { id: x.id }, kind: 'ghost', icon: 'pencil' });
      const quiet = x.chip && !done ? `<p class="item-q">${U.pencil(x.chip)}</p>` : '';
      return `<h2 class="ttl sheet-title ${done ? 'struck' : ''}">${esc(x.title)}</h2>${quiet}${x.sub ? `<p class="sheet-sub">${esc(x.sub)}</p>` : ''}<dl class="item-dl">${rows.map(([k, v]) => `<dt>${k}</dt><dd>${v}</dd>`).join('')}</dl><div class="sheet-acts">${acts}${edit}</div>`;
    }
  });
  M.action('item.tomorrow', (d) => { M.sheet.close(); M.act('task.tomorrow', d); });
  M.action('item.anytime', (d) => { const s = S(), i = s.tasks.findIndex((t) => t.id === d.id); if (i < 0) return; const t = s.tasks[i]; M.sheet.close(); M.store.set(() => { s.tasks.splice(i, 1); s.anytime.unshift({ id: t.id, title: t.title, done: false }); }); M.toast('Moved to Anytime', () => M.store.set(() => { s.anytime.shift(); s.tasks.splice(i, 0, t); })); });

  /* ---------------------------------------------------------------- routine steps */
  M.registerSheet('routine', {
    size: 'sm',
    render(d, ctx) {
      const r = S().routines.find((x) => x.id === d.id); if (!r) return '';
      const n = r.steps.filter((x) => x.done).length, C = 2 * Math.PI * 26;
      return `<div class="rt-top"><svg width="64" height="64" viewBox="0 0 64 64"><circle cx="32" cy="32" r="26" class="hr-track" stroke-width="5"/><circle cx="32" cy="32" r="26" class="hr-fill" stroke-width="5" stroke-dasharray="${(n / r.steps.length * C).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 32 32)"/><text x="32" y="37" text-anchor="middle" class="rt-n">${n}/${r.steps.length}</text></svg><div><h2 class="ttl sheet-title">${esc(r.title)}</h2><p class="sheet-sub">${r.at} · ${r.steps.length} steps</p></div></div><div class="rt-steps">${r.steps.map((st, i) => `<div class="${cx('trow', st.done && 'done')}">${U.check(st.done, { action: 'routine.step', data: { id: r.id, i }, flash: M.flashed('rt:' + r.id + i) })}<span class="trow-title">${esc(st.t)}</span>${st.habit ? U.chip('habit') : ''}</div>`).join('')}</div><div class="sheet-acts">${M.sheets['routine-run'] ? `<button class="btn btn-dark" data-sheet="routine-run" data-id="${r.id}">${U.icon('loop', 14)}<span>Run it</span></button>` : ''}${U.btn('Edit', { sheet: 'routine-edit', data: { id: r.id }, kind: 'ghost', icon: 'pencil' })}</div>`;
    }
  });
  M.action('routine.step', (d) => { const r = S().routines.find((x) => x.id === d.id); const st = r.steps[+d.i]; M.flash('rt:' + r.id + d.i); st.done = !st.done; M.renderSheet(); M.rerender(); });

  /* ---------------------------------------------------------------- habit (auto habits explain their source) */
  M.registerSheet('habit', {
    size: 'sm',
    render(d, ctx) {
      const hb = S().habits.find((x) => x.id === d.id); if (!hb) return '';
      const p = U.habitProgress(hb, S());
      return `<h2 class="ttl sheet-title">${esc(hb.title)}</h2><p class="sheet-sub">${esc(hb.rhythm)}</p><div class="hb-big">${U.habitRing(hb, ctx, { size: 76 })}</div><p class="sheet-sub">${p.sub}${hb.id === 'h-steps' ? ' · walk at 5:30' : ''}</p><div class="sheet-acts">${(hb.auto ? '' : U.btn(p.done ? 'Undo today' : 'Log it', { action: 'habit.toggle', data: { id: hb.id }, kind: 'dark' })) + U.btn('Edit', { sheet: 'habit-edit', data: { id: hb.id }, kind: 'ghost', icon: 'pencil' })}</div>`;
    }
  });

  /* ---------------------------------------------------------------- search (⌘K on Mac) */
  M.registerSheet('search', {
    size: 'md',
    render(d, ctx) {
      const q = (M.view.q || '').toLowerCase(), s = S();
      const pool = [].concat(s.tasks.map((x) => ['Task', x.title, x.id, 'item']), s.schedule.filter((x) => !x.band).map((x) => ['Today', x.title, x.id, 'item']), s.projects.map((x) => ['Project', x.title, x.id, 'project']), s.notes.map((x) => ['Note', x.title, x.id, 'note']), s.people.map((x) => ['Person', x.name, x.id, 'person']), s.pages.flatMap((p) => p.lines.map((l) => ['Page · ' + p.label.replace(/^\w+, /, ''), l.t, p.id, 'page'])));
      const res = q ? pool.filter((r) => r[1].toLowerCase().includes(q)).slice(0, 8) : pool.slice(0, 0);
      return `<div class="search-in">${U.icon('search', 18)}<input placeholder="Search everything, or ask Mira…" autofocus data-input="search.q" value="${esc(M.view.q || '')}"/>${ctx.isMac ? '<kbd>esc</kbd>' : ''}</div><div class="search-res">${q ? (res.length ? res.map((r) => `<button class="sr" data-action="search.go" data-kind="${r[3]}" data-id="${r[2]}"><span class="sr-k">${r[0]}</span><span class="sr-t">${esc(r[1])}</span></button>`).join('') : '') + `<button class="sr sr-ask" data-route="/ask">${U.orb(16)}<span class="sr-t">Ask Mira “${esc(M.view.q)}”</span></button>` : `<span class="k">Recent</span>${['venue shortlist', 'ch 7 beats', 'zoya'].map((x) => `<button class="sr" data-action="search.set" data-q="${x}"><span class="sr-k sr-ic">${U.icon('search', 13)}</span><span class="sr-t">${x}</span></button>`).join('')}`}</div>`;
    }
  });
  // typing updates only the results: the sheet is patched with morph, which never touches the focused input
  document.addEventListener('input', (e) => { if (e.target.closest('[data-input="search.q"]')) { M.view.q = e.target.value; M.renderSheet(); } });
  M.action('search.set', (d) => { M.view.q = d.q; M.renderSheet(); });
  M.action('search.go', (d) => {
    M.view.q = '';
    if (d.kind === 'project') M.route('/vision/project', { id: d.id });
    else if (d.kind === 'note') M.route('/library/note', { id: d.id });
    else if (d.kind === 'person') M.route('/library/person', { id: d.id });
    else if (d.kind === 'page') M.route('/library/notebook');
    else M.sheet.open('item', { id: d.id });
  });
})(window.Mira);

/* Mira prototype · confirm sheet for destructive actions (Cohesion v2). Use M.confirmDanger({title, body, label, onConfirm}). */
(function (M) {
  'use strict';
  const esc = M.esc;
  M.registerSheet('confirm', {
    size: 'sm',
    render() { const c = M.view.confirm || {}; return `<h2 class="ttl sheet-title">${esc(c.title || 'Are you sure?')}</h2>${c.body ? `<p class="sheet-sub">${esc(c.body)}</p>` : ''}<div class="sheet-acts"><button class="btn btn-danger-solid" data-action="confirm.yes" autofocus>${esc(c.label || 'Delete')}</button><button class="btn btn-ghost" data-close-sheet>Cancel</button></div>`; }
  });
  M.action('confirm.yes', () => { const c = M.view.confirm || {}; M.view.confirm = null; M.sheet.close(); if (c.onConfirm) setTimeout(c.onConfirm, 50); });
})(window.Mira);

/* Trash: deleted items wait 30 days (Settings › Data opens it) */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc;
  M.registerSheet('trash', {
    size: 'md',
    render() {
      const s = M.store.state; if (!s.trash) s.trash = [{ id: 'tr-1', title: 'old packing list', kind: 'note', when: 'Dec 9', list: 'notes', index: 0, item: { id: 'n-old', title: 'old packing list', topic: 'Lists', date: 'Dec 9', text: 'sunscreen, snorkel' } }, { id: 'tr-2', title: 'call the caterer', kind: 'task', when: 'Dec 2', list: 'anytime', index: 0, item: { id: 'a-cater', title: 'call the caterer', done: false } }];
      return `<h2 class="ttl sheet-title">Trash</h2><div class="tlist trash-l">${s.trash.length ? s.trash.map((x) => `<div class="trow trow-sm"><span class="trow-title">${U.glyph(x.kind === 'note' ? 'routine' : x.kind === 'event' ? 'event' : 'task', 10)} ${esc(x.title)}</span><span class="meta">${esc(x.when)}</span><button class="btn btn-sm btn-soft" data-action="trash.restore" data-id="${x.id}">Restore</button></div>`).join('') : '<p class="meta">Nothing in the trash.</p>'}</div>${s.trash.length ? `<div class="sheet-acts"><button class="btn btn-danger" data-action="trash.empty">Empty trash</button></div>` : ''}`;
    }
  });
  M.action('trash.restore', (d) => {
    let r; M.store.set(() => { r = M.trashRestore(d.id); }); if (!r) return; M.renderSheet();
    M.toast(`Restored ${r.title}`, () => M.store.set(() => { const arr = r.list === 'project' ? r.arr : M.listAt(r.list || 'anytime'); const i = arr.indexOf(r.item); if (i >= 0) arr.splice(i, 1); M.listAt('trash').unshift(r); }) || M.renderSheet());
  });
  M.action('trash.empty', () => M.confirmDanger({ title: 'Empty the trash?', body: 'These are gone for good after this.', label: 'Empty trash', onConfirm: () => { const s = M.store.state, old = s.trash; M.store.set(() => { s.trash = []; }); M.toast('Trash emptied', () => { M.store.set(() => { s.trash = old; }); }); } }));
})(window.Mira);



(function (M) { M.action('habit.toggle', (d) => { const hb = M.store.state.habits.find((x) => x.id === d.id); if (!hb) return; M.flash('h:' + hb.id); M.store.set(() => { hb.doneToday = !hb.doneToday; }); M.renderSheet(); }); })(window.Mira);

(function (M) { document.addEventListener('keydown', (e) => { const el = e.target.closest && e.target.closest('.add-in'); if (!el || e.key !== 'Enter' || e.shiftKey) return; e.preventDefault(); M.act('add.save', { text: el.value }); }); })(window.Mira);
