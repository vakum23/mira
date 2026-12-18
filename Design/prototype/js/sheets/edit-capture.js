/* Mira prototype · edit sheets (task, event) and capture flows (voice, photo of paper). */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx;
  const S = () => M.store.state;

  /* ---------------------------------------------------------------- the universal item editor
     data-sheet="edit" data-id="<id>" from anywhere. Works for tasks, Anytime, today's schedule, calTasks, cal.tasks,
     cal.events, Inbox items and project tasks. Every field: title, task/event, date, time + duration, repeat, project,
     area, people, notes, deadline (soft/hard), subtasks. Save places the item where its date/time says it lives. */
  const TODAY = '2026-12-17';
  const clone = (o) => JSON.parse(JSON.stringify(o));
  const REP = { 'every day': { freq: 'daily' }, daily: { freq: 'daily' }, weekdays: { freq: 'weekdays' }, 'every week': { freq: 'weekly', days: [3] }, weekly: { freq: 'weekly', days: [3] }, 'every month': { freq: 'monthly' }, monthly: { freq: 'monthly' } };
  /** Calendar's generated (repeating) occurrences aren't stored; Calendar exposes M.calFind(id, date) for them. */
  function occurrence(id, date) { const x = M.calFind ? M.calFind(id, date) : null; return x && (x.rep || /@/.test(id)) ? x : null; }
  function draftFor(id, onDate) {
    let L = M.locate(id);
    if (!L) { const x = occurrence(id, onDate); if (!x) return null; L = { list: 'occurrence', item: Object.assign({}, x, { date: onDate || x.date }), arr: null, index: -1 }; }
    if (L.list === 'milestone') {
      const m = L.item; M.pvReset('ed-date', { value: m.due || null, month: (m.due || TODAY).slice(0, 7) + '-01', open: false, text: '', err: false });
      return { id, list: 'milestone', kind: 'milestone', title: m.t, project: L.project.id, err: '' };
    }
    const x = L.item, s = S();
    const proj = L.list === 'project' ? L.project.id : x.project || '';
    const date = L.list === 'anytime' ? null : L.list === 'tasks' || L.list === 'schedule' || L.list === 'inbox' ? (x.chip === 'tomorrow' ? '2026-12-18' : TODAY) : x.date || TODAY;
    const kind = x.kind === 'event' ? 'event' : 'task';
    const rule = x.repeatRule || (typeof x.repeat === 'string' && REP[x.repeat]) || { freq: 'none' };
    M.pvReset('ed-date', { value: date, month: (date || TODAY).slice(0, 7) + '-01', open: false, text: '', err: false });
    M.pvReset('ed-time', { h: x.h != null ? x.h : null, d: x.d || (kind === 'event' ? 1 : 0.5), open: false, text: '', err: false });
    M.pvReset('ed-rep', Object.assign({ freq: 'none', every: 1, unit: 'week', days: [], until: null, untilOn: false }, rule, { untilOn: !!rule.until }));
    const dl = x.deadline && typeof x.deadline === 'object' ? x.deadline : null;
    M.pvReset('ed-dl', { value: dl ? dl.date : '2026-12-24', month: '2026-12-01', open: false, text: '', err: false });
    let ms = L.list === 'project' ? L.milestone.id : '';
    if (!ms) for (const p of s.projects) for (const m of p.milestones || []) if ((m.tasks || []).some((t) => t.ref === id)) ms = m.id;
    return { id, list: L.list, occ: L.list === 'occurrence' ? L.item : null, kind, title: x.title || x.t || x.text || '', project: proj, milestone: ms, area: x.area || '', people: (x.people || (x.person ? [x.person] : [])).slice(), notes: x.notes || '', dlKind: dl ? dl.kind : '', subtasks: clone(x.subtasks || x.subs || []), err: '' };
  }
  const row = (label, html, cls) => `<div class="ed-row ${cls || 'ed-col'}"><span class="k">${label}</span><div class="ed-val">${html}</div></div>`;
  M.registerSheet('edit', {
    size: 'md',
    enter: 'edit.save',
    init(d) { M.view.draft = draftFor(d.id, d.date); },
    render(d, ctx) {
      const f = M.view.draft && M.view.draft.id === d.id ? M.view.draft : (M.view.draft = draftFor(d.id, d.date));
      if (!f) return '<h2 class="ttl sheet-title">Not found</h2>';
      const s = S(), ev = f.kind === 'event';
      if (f.kind === 'milestone') return `<span class="k">Milestone</span><input class="${cx('ed-title', 'ttl', f.err === 'title' && 'invalid')}" data-field="title" value="${esc(f.title)}" aria-label="Title" autofocus/>${f.err === 'title' ? '<span class="v-hint">Add a title</span>' : ''}<div class="ed-grid">${row('Due', U.datePicker('ed-date', { none: 'No date' }))}${row('Project', `<div class="ed-chips">${s.projects.filter((p) => p.status !== 'done').map((p) => U.chip(p.title, { kind: p.id === f.project ? 'on' : 'neutral', action: 'edit.pick', data: { f: 'project', id: p.id } })).join('')}</div>`)}</div><div class="sheet-acts"><button class="btn btn-dark" data-action="edit.save">Save</button><button class="btn btn-ghost" data-close-sheet>Cancel</button><button class="btn btn-danger ed-del" data-action="edit.delete">Delete</button></div>`;
      if (f.series === 'ask') return `<h2 class="ttl sheet-title">Change “${esc(f.title)}”</h2><p class="sheet-sub">${esc(U.dateLabel(f.occ.date))}</p><div class="sheet-acts ed-series"><button class="btn btn-dark" data-action="edit.series" data-v="one">This day only</button><button class="btn btn-ghost" data-action="edit.series" data-v="all">Every time</button><button class="btn btn-link" data-action="edit.series" data-v="back">Back</button></div>`;
      const kindSeg = U.seg([{ id: 'task', label: 'Task' }, { id: 'event', label: 'Event' }], f.kind, { action: 'edit.kind', cls: 'seg-sm' });
      const projs = s.projects.filter((p) => p.status !== 'done');
      const pj = f.project && M.sel.project(f.project);
      const areas = s.areas || [];
      const people = s.people || [];
      return `<div class="ed-top">${kindSeg}</div>
<input class="${cx('ed-title', 'ttl', f.err === 'title' && 'invalid')}" data-field="title" value="${esc(f.title)}" placeholder="${ev ? 'What’s happening?' : 'What needs doing?'}" aria-label="Title" autofocus/>${f.err === 'title' ? '<span class="v-hint">Add a title</span>' : ''}
<div class="ed-grid">
${row('Date', U.datePicker('ed-date', { none: ev ? false : 'Anytime' }))}
${row('Time', U.timePicker('ed-time', { none: ev ? false : 'No time' }) + (f.err === 'time' ? '<span class="v-hint">Events need a time</span>' : ''))}
${row('Repeat', U.repeatPicker('ed-rep'))}
${row('Project', `<div class="ed-chips">${projs.map((p) => U.chip(p.title, { kind: p.id === f.project ? 'on' : 'neutral', action: 'edit.pick', data: { f: 'project', id: p.id } })).join('')}</div>`)}
${pj && pj.milestones.length ? row('Milestone', `<div class="ed-chips">${pj.milestones.filter((m) => !m.done || m.id === f.milestone).map((m) => U.chip(m.t, { kind: m.id === f.milestone ? 'on' : 'neutral', action: 'edit.pick', data: { f: 'milestone', id: m.id } })).join('')}</div>`) : ''}
${areas.length ? row('Area', `<div class="ed-chips">${areas.map((a) => { const id = a.id || a, l = a.title || a.name || a; return U.chip(l, { kind: id === f.area ? 'on' : 'neutral', action: 'edit.pick', data: { f: 'area', id } }); }).join('')}</div>`) : ''}
${row('People', `<div class="ed-chips">${people.map((p) => U.chip(p.name, { kind: f.people.includes(p.id) ? 'on' : 'neutral', action: 'edit.person', data: { id: p.id } })).join('')}</div>`)}
${ev ? '' : row('Deadline', `<div class="ed-chips">${[['soft', 'Soft target'], ['hard', 'Hard deadline']].map(([k, l]) => U.chip(l, { kind: f.dlKind === k ? 'on' : 'neutral', action: 'edit.dl', data: { k } })).join('')}</div>${f.dlKind ? U.datePicker('ed-dl', { none: false }) : ''}`)}
${row('Notes', `<textarea class="fld ed-notes" data-field="notes" rows="2" placeholder="Anything to remember">${esc(f.notes)}</textarea>`)}
${ev ? '' : row('Subtasks', `<div class="ed-subs">${f.subtasks.map((t, i) => `<div class="${cx('trow', 'trow-sm', t.done && 'done')}">${U.check(t.done, { action: 'edit.subtoggle', data: { i }, size: 18 })}<span class="trow-title">${esc(t.t)}</span><button type="button" class="ghost-x" data-action="edit.subdel" data-i="${i}" aria-label="Remove">${U.icon('close', 12)}</button></div>`).join('')}<form class="ed-subadd" data-submit="edit.subadd"><input class="fld" name="t" placeholder="Add a subtask…" autocomplete="off"/></form></div>`)}
</div>
<div class="sheet-acts"><button class="btn btn-dark" data-action="edit.save">Save</button><button class="btn btn-ghost" data-close-sheet>Cancel</button><button class="btn btn-link" data-action="edit.dup">Duplicate</button><button class="btn btn-danger ed-del" data-action="edit.delete">Delete</button></div>`;
    }
  });
  // typed fields update the draft without a re-render
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-field]'); if (!el || !M.view.draft || M.view.sheet !== 'edit') return; M.view.draft[el.dataset.field] = el.value; if (el.dataset.field === 'title' && el.value.trim() && M.view.draft.err === 'title') { M.view.draft.err = ''; el.classList.remove('invalid'); const h = el.nextElementSibling; if (h && h.classList.contains('v-hint')) h.remove(); } });
  M.action('edit.kind', (d) => { const f = M.view.draft; f.kind = d.id; const t = M.view.pv['ed-time']; if (d.id === 'event') { if (t.h == null) t.h = 9; if (t.d < 0.5) t.d = 1; if (M.view.pv['ed-date'].value == null) M.view.pv['ed-date'].value = TODAY; } M.renderSheet(); });
  M.action('edit.pick', (d) => { const f = M.view.draft; f[d.f] = f[d.f] === d.id ? '' : d.id; if (d.f === 'project') f.milestone = ''; M.renderSheet(); });
  M.action('edit.person', (d) => { const f = M.view.draft; f.people = f.people.includes(d.id) ? f.people.filter((x) => x !== d.id) : f.people.concat(d.id); M.renderSheet(); });
  M.action('edit.dl', (d) => { const f = M.view.draft; f.dlKind = f.dlKind === d.k ? '' : d.k; M.renderSheet(); });
  M.action('edit.subtoggle', (d) => { const t = M.view.draft.subtasks[+d.i]; t.done = !t.done; M.renderSheet(); });
  M.action('edit.subdel', (d) => { M.view.draft.subtasks.splice(+d.i, 1); M.renderSheet(); });
  M.action('edit.subadd', (d) => { const t = (d.t || '').trim(); if (!t) return; M.view.draft.subtasks.push({ t, done: false }); M.renderSheet(); const i = document.querySelector('.ed-subadd input'); if (i) i.focus(); });

  /* snapshot every list the editor can touch, for undo */
  const snap = () => { const s = S(); return { lists: M.LISTS.map((p) => [p, M.listAt(p).slice()]), projects: clone(s.projects), trash: M.listAt('trash').slice() }; };
  const restore = (sn) => { const s = S(); sn.lists.forEach(([p, arr]) => { const a = M.listAt(p); a.length = 0; arr.forEach((x) => a.push(x)); }); s.projects.forEach((p, i) => { const o = sn.projects.find((q) => q.id === p.id); if (o) p.milestones = o.milestones; }); const t = M.listAt('trash'); t.length = 0; sn.trash.forEach((x) => t.push(x)); };
  /** place(item, kind, date, time) → removes the item from wherever it is and puts it where the date/time says */
  function place(id, rec, kind, date, time) {
    const L = M.locate(id);
    if (L && L.list !== 'project') L.arr.splice(L.index, 1);
    const timed = time.h != null;
    Object.assign(rec, { id, kind, h: timed ? time.h : undefined, d: timed ? time.d : undefined, date: date || undefined });
    if (!timed) { delete rec.h; delete rec.d; }
    if (!date) { delete rec.date; M.listAt('anytime').unshift(rec); return 'Anytime'; }
    if (date === TODAY) {
      if (timed) { rec.sub = rec.sub || ''; M.listAt('schedule').push(rec); }
      else M.listAt('tasks').push(rec);
      return 'Today';
    }
    if (kind === 'event') { rec.cal = rec.cal || 'personal'; M.listAt('cal.events').push(rec); }
    else if (timed) M.listAt('cal.tasks').push(rec);
    else M.listAt('calTasks').push(rec);
    return U.dateLabel(date);
  }
  M.action('edit.save', () => {
    const f = M.view.draft; if (!f) return; const s = S();
    const titleEl = document.querySelector('.m-sheet .ed-title'); if (titleEl) f.title = titleEl.value;
    const notesEl = document.querySelector('.m-sheet .ed-notes'); if (notesEl) f.notes = notesEl.value;
    const date = M.pvValue('ed-date'), time = M.pvValue('ed-time'), rule = M.pvValue('ed-rep');
    if (!f.title.trim()) { f.err = 'title'; M.renderSheet(); const el = document.querySelector('.m-sheet .ed-title'); if (el) el.focus(); return; }
    if (f.kind === 'event' && time.h == null) { f.err = 'time'; M.renderSheet(); return; }
    f.err = '';
    if (f.kind === 'milestone') {
      const L = M.locate(f.id); if (!L) return; const sn = snap(), due = M.pvValue('ed-date');
      M.store.set(() => { const m = L.item; m.t = f.title.trim(); if (due) m.due = due; else delete m.due; if (f.project !== L.project.id) { L.arr.splice(L.index, 1); s.projects.find((p) => p.id === f.project).milestones.push(m); } });
      M.view.draft = null; M.sheet.close(); M.toast('Saved', () => M.store.set(() => restore(sn))); return;
    }
    if (f.list === 'occurrence') {
      if (!f.seriesChoice) { f.series = 'ask'; M.renderSheet(); return; }
      const sn = snap(), o = f.occ, c = s.cal || (s.cal = {}); c.exc = c.exc || {}; c.series = c.series || {};
      const rec = { title: f.title.trim(), h: time.h, d: time.d, sub: o.sub || '', kind: f.kind === 'event' ? 'event' : o.kind, cal: o.cal || 'personal', project: f.project || null, people: f.people.slice(), notes: f.notes };
      const excBefore = clone(c.exc), serBefore = clone(c.series);
      M.store.set(() => {
        if (f.seriesChoice === 'one') { c.exc[f.id] = true; M.listAt('cal.events').push(Object.assign(rec, { id: f.id.split('@')[0] + '-1' + M.uid().slice(0, 4), date: date || o.date })); }
        else c.series[f.id.split('@')[0]] = rec; // Calendar applies s.cal.series[key] to every generated occurrence
      });
      M.view.draft = null; M.sheet.close();
      M.toast(f.seriesChoice === 'one' ? 'Saved for this day' : 'Saved for every time', () => M.store.set(() => { restore(sn); c.exc = excBefore; c.series = serBefore; })); return;
    }
    const sn = snap(), L = M.locate(f.id); if (!L) return;
    let where = '';
    M.store.set(() => {
      const x = L.item;
      if (L.list === 'project') {
        x.t = f.title.trim(); x.subs = clone(f.subtasks); if (date && date !== TODAY) x.date = date; else delete x.date;
        x.notes = f.notes; x.people = f.people.slice(); x.repeatRule = rule.freq === 'none' ? null : rule; where = 'project';
        return;
      }
      const rec = Object.assign({}, x, { title: f.title.trim(), project: f.project || null, area: f.area || null, people: f.people.slice(), person: f.people[0] || null, notes: f.notes, subtasks: clone(f.subtasks), repeatRule: rule.freq === 'none' ? null : rule, repeat: rule.freq === 'none' ? null : U.repeatLabel(rule), deadline: f.kind === 'task' && f.dlKind ? { date: M.pvValue('ed-dl'), kind: f.dlKind } : null });
      delete rec.text;
      if (L.list === 'inbox') rec.done = false;
      if (rec.chip === 'tomorrow' && date !== '2026-12-18') rec.chip = '';
      where = place(f.id, rec, f.kind, f.kind === 'event' && !date ? TODAY : date, time);
      // milestone link: one project task refers to this item
      s.projects.forEach((p) => (p.milestones || []).forEach((m) => { m.tasks = (m.tasks || []).filter((t) => t.ref !== f.id || (p.id === f.project && m.id === f.milestone)); }));
      if (f.project && f.milestone) { const m = (s.projects.find((p) => p.id === f.project).milestones || []).find((y) => y.id === f.milestone); if (m && !m.tasks.some((t) => t.ref === f.id)) m.tasks.push({ id: 'pt-' + M.uid(), t: rec.title, done: !!rec.done, ref: f.id }); }
    });
    M.view.draft = null; M.sheet.close();
    M.toast(where && where !== 'Today' && where !== 'project' && L.list !== 'anytime' ? `Saved · ${where}` : 'Saved', () => M.store.set(() => restore(sn)));
  });
  M.action('edit.series', (d) => { const f = M.view.draft; if (d.v === 'back') { f.series = ''; M.renderSheet(); return; } f.series = ''; f.seriesChoice = d.v; M.act('edit.save'); });
  M.action('edit.dup', () => {
    const f = M.view.draft, L = f && M.locate(f.id); if (!L || L.list === 'project') return;
    const copy = Object.assign(clone(L.item), { id: L.item.id + '-c' + M.uid().slice(0, 3), title: (L.item.title || L.item.text) + ' (copy)', done: false });
    M.store.set(() => { L.arr.splice(L.index + 1, 0, copy); });
    M.sheet.close(); M.toast('Duplicated', () => M.store.set(() => { const i = L.arr.indexOf(copy); if (i >= 0) L.arr.splice(i, 1); }));
  });
  M.action('edit.delete', () => {
    const f = M.view.draft; if (!f) return; M.confirmDanger({ title: `Delete “${f.title}”?`, body: 'It goes to Trash.', label: 'Delete', onConfirm: () => M.act('edit.delete.do', { id: f.id }) });
  });
  M.action('edit.delete.do', (d) => {
    const f = M.view.draft;
    if (f && f.list === 'occurrence') { const c = S().cal; M.store.set(() => { c.exc[d.id] = true; }); M.view.draft = null; M.toast('Removed from this day', () => M.store.set(() => { delete c.exc[d.id]; })); return; }
    const L = M.locate(d.id); if (!L) return; let rec;
    M.store.set(() => { L.arr.splice(L.index, 1); rec = M.trashPut(L.item, L.list, L.index, L.arr); });
    M.view.draft = null;
    M.toast(`Deleted ${rec.title} · in Trash`, () => M.store.set(() => M.trashRestore(rec.id)));
  });

  /* ---------------------------------------------------------------- voice capture (scripted) */
  const SCRIPT = 'pick up cat food on the walk, and call mom friday at 6';
  let vT;
  M.registerSheet('capture-voice', {
    size: 'sm',
    render(d, ctx) {
      const v = M.view.voice || { n: 0 }, done = v.n >= SCRIPT.length;
      return `<div class="vc"><div class="${cx('vc-orb', done && 'still')}">${U.orb(ctx.isWatch ? 56 : 84)}<span class="vc-ring"></span><span class="vc-ring r2"></span></div>
<div class="vc-wave ${done ? 'still' : ''}">${Array.from({ length: 22 }, (_, i) => `<i style="animation-delay:${(i * 0.07) % 0.9}s"></i>`).join('')}</div>
<span class="k">${done ? 'Mira heard' : 'Listening…'}</span><p class="vc-text">${esc(SCRIPT.slice(0, v.n))}<span class="vc-caret"></span></p>
${done ? `<div class="vc-items"><div class="vc-item">${U.glyph('task')}<span>cat food for nebula</span>${U.chip('today', { kind: 'acc' })}<em>on the 5:30 walk</em></div><div class="vc-item">${U.glyph('event')}<span>call mom</span>${U.chip('Fri 6:00 PM')}</div></div><div class="sheet-acts vc-acts"><button class="btn btn-dark" data-action="voice.file">File 2 items</button><button class="btn btn-ghost" data-action="voice.again">Say it again</button></div>` : `<div class="sheet-acts vc-acts"><button class="btn btn-ghost" data-action="voice.stop">Done</button></div>`}</div>`;
    },
    init() { M.view.voice = { n: 0 }; },
    mount() { M.act('voice.again'); }
  });
  M.action('voice.again', () => {
    clearInterval(vT); M.view.voice = { n: 0 }; M.renderSheet();
    setTimeout(() => { vT = setInterval(() => { if (M.view.sheet !== 'capture-voice') return clearInterval(vT); const v = M.view.voice; v.n = Math.min(SCRIPT.length, v.n + (SCRIPT[v.n] === ' ' ? 2 : 1)); M.renderSheet(); if (v.n >= SCRIPT.length) clearInterval(vT); }, 55); }, 700);
  });
  M.action('voice.stop', () => { clearInterval(vT); M.view.voice = { n: SCRIPT.length }; M.renderSheet(); });
  M.action('voice.file', () => {
    const s = S(); const cat = s.tasks.find((t) => t.id === 't-cat'); const id = M.uid();
    M.store.set(() => { if (cat) { cat.note = 'on the 5:30 walk'; } s.inbox.push({ id, text: 'call mom friday at 6', guess: 'event · Fri 6 PM', source: 'voice' }); });
    M.sheet.close(); M.toast('Filed: 1 task updated, 1 event on Friday', () => M.store.set(() => { s.inbox = s.inbox.filter((i) => i.id !== id); }));
  });

  /* ---------------------------------------------------------------- photo of paper (scripted) */
  const LINES = [{ t: 'oakland venue tour sat 11am', k: 'event', g: 'Sat 11:00 AM · social club' }, { t: 'ask zoya re: budget', k: 'task', g: 'task · social club' }, { t: 'book swap night idea!', k: 'note', g: 'note · ideas' }];
  let pT;
  M.registerSheet('capture-photo', {
    size: 'md',
    render(d, ctx) {
      const st = M.view.photo || { step: 0, keep: [true, true, true] };
      const sticky = `<div class="pp-shot ${st.step === 1 ? 'scanning' : ''}"><div class="pp-note">${LINES.map((l, i) => `<span class="hand ${st.step >= 2 ? 'hl' : ''}" style="transform:rotate(${[-2, 1, -1][i]}deg)">${esc(l.t)}</span>`).join('')}</div>${st.step === 1 ? '<span class="pp-scan"></span>' : ''}</div>`;
      if (st.step === 0) return `<h2 class="ttl sheet-title">Photo of paper</h2><p class="sheet-sub">A page or a sticky note.</p>${sticky}<div class="sheet-acts"><button class="btn btn-dark" data-action="photo.take">${U.icon('camera', 15)}<span>Take photo</span></button></div>`;
      if (st.step === 1) return `<h2 class="ttl sheet-title">Reading your page…</h2>${sticky}`;
      return `<h2 class="ttl sheet-title">Mira found ${LINES.length} things</h2><div class="pp-grid">${sticky}<div class="pp-items">${LINES.map((l, i) => `<div class="${cx('trow', 'trow-sm', 'pp-it')}" style="animation-delay:${i * 0.15}s">${U.check(st.keep[i], { action: 'photo.keep', data: { i }, size: 18 })}<span class="pp-b"><span class="trow-title">${U.glyph(l.k)} ${esc(l.t.replace('!', ''))}</span><span class="trow-p">${esc(l.g)}</span></span></div>`).join('')}</div></div><div class="sheet-acts"><button class="btn btn-dark" data-action="photo.file">File ${st.keep.filter(Boolean).length} items</button><button class="btn btn-ghost" data-action="photo.retake">Retake</button></div>`;
    },
    init() { M.view.photo = { step: 0, keep: [true, true, true] }; }
  });
  M.action('photo.take', () => { M.view.photo.step = 1; M.renderSheet(); clearTimeout(pT); pT = setTimeout(() => { if (M.view.sheet !== 'capture-photo') return; M.view.photo.step = 2; M.renderSheet(); }, 2000); });
  M.action('photo.retake', () => { M.view.photo = { step: 0, keep: [true, true, true] }; M.renderSheet(); });
  M.action('photo.keep', (d) => { const k = M.view.photo.keep; k[+d.i] = !k[+d.i]; M.renderSheet(); });
  M.action('photo.file', () => {
    const s = S(), keep = M.view.photo.keep, added = [];
    M.store.set(() => {
      if (keep[0]) { const id = M.uid(); s.inbox.push({ id, text: 'oakland venue tour', guess: 'event · Sat 11 AM', source: 'photo of paper' }); added.push(['inbox', id]); }
      if (keep[1]) { const id = M.uid(); s.tasks.push({ id, title: 'ask zoya re: budget', chip: '', project: 'p-club', person: 'zoya', done: false }); added.push(['tasks', id]); }
      if (keep[2]) { const id = M.uid(); s.notes.unshift({ id, title: 'Book swap night', topic: 'Ideas', date: 'Dec 17', text: 'book swap night idea!' }); added.push(['notes', id]); }
    });
    M.sheet.close(); M.toast(`Filed ${added.length} items from your photo`, () => M.store.set(() => { added.forEach(([k, id]) => { s[k] = s[k].filter((x) => x.id !== id); }); }));
  });
})(window.Mira);
