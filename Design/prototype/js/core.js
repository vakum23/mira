/* Mira prototype · core: namespace, time, store, router, actions, sheets, toast, render loop.
   Classic script. Everything hangs off window.Mira. See CONTRACT.md. */
window.Mira = window.Mira || {};
(function (M) {
  'use strict';

  /* ---------------------------------------------------------------- utils */
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  M.esc = esc;
  M.h = (strings, ...vals) => strings.reduce((a, s, i) => a + s + (i < vals.length ? (Array.isArray(vals[i]) ? vals[i].join('') : (vals[i] == null || vals[i] === false ? '' : vals[i])) : ''), '');
  M.cx = (...a) => a.filter(Boolean).join(' ');
  M.attrs = (o) => Object.entries(o || {}).filter(([, v]) => v != null && v !== false).map(([k, v]) => v === true ? k : `${k}="${esc(v)}"`).join(' ');
  M.uid = () => Math.random().toString(36).slice(2, 9);
  M.clamp = (v, a, b) => Math.max(a, Math.min(b, v));

  /* ---------------------------------------------------------------- time
     The prototype lives on Thursday Dec 17. The toolbar picks 8:10 AM, 2:20 PM, 9:05 PM or Live. */
  M.TIMES = { am: 8 + 10 / 60, mid: 14 + 20 / 60, pm: 21 + 5 / 60 };
  M.SUNRISE = 7 + 19 / 60; M.SUNSET = 16 + 53 / 60;
  M.fmtH = (h, ap) => { const hh = Math.floor(h + 1e-6), mm = Math.round((h - hh) * 60); const H = ((hh + 11) % 12) + 1; return H + ':' + String(mm).padStart(2, '0') + (ap ? (hh < 12 || hh >= 24 ? ' AM' : ' PM') : ''); };
  M.fmtDur = (hrs) => { const m = Math.round(hrs * 60); if (m < 60) return m + ' min'; return Math.floor(m / 60) + 'h' + (m % 60 ? ' ' + (m % 60) + 'm' : ''); };
  M.fmtDurShort = (hrs) => { const m = Math.round(hrs * 60); if (m < 60) return m + 'm'; return Math.floor(m / 60) + 'h' + (m % 60 ? ' ' + (m % 60) + 'm' : ''); };
  M.now = function () {
    const t = M.view.time;
    if (t !== 'live') return M.TIMES[t];
    const d = new Date(); let h = d.getHours() + d.getMinutes() / 60;
    if (h < 4) h += 24; // the day ends in the early morning: 12:40 AM still belongs to the night before
    return M.clamp(h, 6, 27.9);
  };
  M.phaseOf = (h) => (h < 12 ? 'am' : h < 18 ? 'mid' : 'pm');
  M.phase = () => M.phaseOf(M.now());

  /* ---------------------------------------------------------------- ui state (not app data) */
  M.view = { device: 'mac', time: 'mid', theme: 'light', path: '/today', params: {}, sheet: null, sheetData: null, fresh: true, flash: {} };

  /* ---------------------------------------------------------------- store */
  const listeners = [];
  M.store = {
    state: null,
    get() { return this.state; },
    /** Mutate with a function or merge a patch, then re-render. */
    set(patch, opts) {
      if (typeof patch === 'function') patch(this.state); else Object.assign(this.state, patch);
      if (!(opts && opts.silent)) M.rerender();
      listeners.forEach((f) => f(this.state));
    },
    subscribe(f) { listeners.push(f); },
    /** Find any item by id across tasks, schedule, habits, projects, notes, people, collection items. */
    find(id) {
      const s = this.state;
      for (const k of ['tasks', 'anytime', 'schedule', 'calTasks', 'planned', 'habits', 'projects', 'notes', 'people', 'inbox', 'routines']) {
        const x = (s[k] || []).find((i) => i.id === id); if (x) return x;
      }
      for (const c of s.collections || []) { const x = c.items.find((i) => i.id === id); if (x) return x; }
      if (s.cal) for (const k of ['tasks', 'events']) { const x = (s.cal[k] || []).find((i) => i.id === id); if (x) return x; }
      for (const pr of s.projects || []) for (const m of pr.milestones || []) { const x = (m.tasks || []).find((t) => t.id === id); if (x) return x; }
      return null;
    }
  };

  /* ---------------------------------------------------------------- lists by path + trash */
  /** M.listAt('cal.events') → the live array in the store (created if missing) */
  M.listAt = (path) => { const st = M.store.state; const parts = path.split('.'); let o = st; for (let i = 0; i < parts.length - 1; i++) o = o[parts[i]] = o[parts[i]] || {}; const k = parts[parts.length - 1]; return (o[k] = o[k] || []); };
  M.LISTS = ['tasks', 'anytime', 'schedule', 'calTasks', 'cal.tasks', 'cal.events', 'inbox', 'notes'];
  /** M.locate(id) → {list:'tasks', arr, index, item} across every list (and project tasks as list 'project') */
  M.locate = (id) => {
    for (const p of M.LISTS) { const arr = M.listAt(p), i = arr.findIndex((x) => x.id === id); if (i >= 0) return { list: p, arr, index: i, item: arr[i] }; }
    for (const pr of M.store.state.projects || []) for (const m of pr.milestones || []) { const i = (m.tasks || []).findIndex((t) => t.id === id); if (i >= 0) return { list: 'project', arr: m.tasks, index: i, item: m.tasks[i], project: pr, milestone: m }; }
    for (const pr of M.store.state.projects || []) { const i = (pr.milestones || []).findIndex((m) => m.id === id); if (i >= 0) return { list: 'milestone', arr: pr.milestones, index: i, item: pr.milestones[i], project: pr }; }
    return null;
  };
  /** M.trashPut(item, list, index, arr?) — deleting anything puts it here; Trash › Restore puts it back exactly */
  M.trashPut = (item, list, index, arr) => { const t = M.listAt('trash'); const rec = { id: 'tr-' + M.uid(), item, list, index, when: 'Dec 17', title: item.title || item.text || item.name || 'item', kind: item.kind || (list === 'notes' ? 'note' : 'task'), arr: list === 'project' ? arr : null }; t.unshift(rec); return rec; };
  M.trashRestore = (recId) => { const t = M.listAt('trash'), i = t.findIndex((r) => r.id === recId); if (i < 0) return null; const r = t[i]; t.splice(i, 1); const arr = r.list === 'project' ? r.arr : r.list ? M.listAt(r.list) : M.listAt('anytime'); arr.splice(Math.min(r.index == null ? arr.length : r.index, arr.length), 0, r.item); return r; };

  /* ---------------------------------------------------------------- actions (event delegation) */
  M.actions = {};
  /** Register: Mira.action('task.toggle', (data, el, ev) => {...}) — data is el.dataset */
  M.action = (name, fn) => { M.actions[name] = fn; };
  M.act = (name, data, el, ev) => { const f = M.actions[name]; if (!f) { console.warn('No action', name); return; } return f(data || {}, el, ev); };
  /** Mark something as just changed so its render plays a one-off animation (ink check, fill). */
  M.flash = (key) => { M.view.flash[key] = Date.now(); };
  M.flashed = (key) => M.view.flash[key] && Date.now() - M.view.flash[key] < 1500;

  /* ---------------------------------------------------------------- router */
  M.pages = {};
  M.PLACES = [
    { id: 'today', word: 'Today', path: '/today' },
    { id: 'calendar', word: 'Calendar', path: '/calendar/day' },
    { id: 'ask', word: 'Mira', path: '/ask', orb: true },
    { id: 'vision', word: 'Vision', path: '/vision/projects' },
    { id: 'library', word: 'Library', path: '/library/notebook' }
  ];
  M.SECTIONS = {
    calendar: [['/calendar/day', 'Day'], ['/calendar/week', 'Week'], ['/calendar/month', 'Month'], ['/calendar/year', 'Year']],
    vision: [['/vision/projects', 'Projects'], ['/vision/habits', 'Habits'], ['/vision/anytime', 'Anytime']],
    library: [['/library/notebook', 'Notebook'], ['/library/notes', 'Notes'], ['/library/collections', 'Collections'], ['/library/people', 'People']]
  };
  /** Detail pages light up their section's tab: '/library/note' → '/library/notes' */
  M.SECTION_PARENT = { '/library/note': '/library/notes', '/library/collection': '/library/collections', '/library/person': '/library/people', '/vision/project': '/vision/projects', '/vision/habit': '/vision/habits' };
  M.sectionOf = (path) => M.SECTION_PARENT[path] || path;
  M.placeOf = (path) => { const seg = path.split('/')[1]; return ({ today: 'today', calendar: 'calendar', ask: 'ask', vision: 'vision', library: 'library' })[seg] || seg; };
  /** Register a page. def = { title, render(ctx) -> html string, mount?(el, ctx), place?, sections? } */
  M.register = (path, def) => { M.pages[path] = Object.assign({ path }, def); };
  /** Go to a page. params are plain values ({id:'social-club'}). */
  M.route = (path, params) => {
    if (!M.pages[path]) { console.warn('Unknown route', path); path = '/today'; }
    const same = M.view.path === path && JSON.stringify(M.view.params || {}) === JSON.stringify(params || {});
    if (!same && M.view.path !== path) { M.view.prevPath = M.view.path; M.view.prevParams = M.view.params; M.view.prevTitle = (M.pages[M.view.path] || {}).title; }
    M.view.path = path; M.view.params = params || {}; M.view.sheet = null;
    M.view.fresh = !same;
    M.writeHash(); M.render(true);
  };
  M.back = () => M.route(M.view.prevPath || '/today', M.view.prevParams || {});
  M.action('nav.back', () => M.back());

  /* ---------------------------------------------------------------- sheets */
  M.sheets = {};
  /** Register a sheet: Mira.registerSheet('mood', { title, render(data, ctx) -> html, size?: 'sm'|'md'|'lg', mount?(el,data,ctx) })
      or Mira.registerSheet('mood', (data, ctx) => html) */
  M.registerSheet = (name, def) => { M.sheets[name] = typeof def === 'function' ? { render: def } : def; };
  M.sheet = {
    open(name, data) { if (!M.sheets[name]) { console.warn('Unknown sheet', name); return; } M.view.sheet = name; M.view.sheetData = data || {}; M.view.sheetFresh = true; M.renderSheet(); },
    close() { const el = document.querySelector('.m-sheet-layer'); M.view.sheet = null; if (el) { el.classList.add('closing'); setTimeout(() => M.renderSheet(), 220); } else M.renderSheet(); },
    get current() { return M.view.sheet; }
  };

  /* ---------------------------------------------------------------- toast */
  let toastT;
  /** Mira.toast('Moved to tomorrow', () => undo()) */
  M.toast = (msg, undo) => {
    const host = document.querySelector('.m-screen'); if (!host) return;
    let t = host.querySelector('.m-toast'); if (t) t.remove();
    t = document.createElement('div'); t.className = 'm-toast';
    t.innerHTML = `<span>${esc(msg)}</span>` + (undo ? '<button class="m-toast-undo">Undo</button>' : '');
    host.appendChild(t);
    if (undo) t.querySelector('button').onclick = () => { t.remove(); undo(); };
    clearTimeout(toastT); toastT = setTimeout(() => { t.classList.add('out'); setTimeout(() => t.remove(), 300); }, 4200);
  };

  /* ---------------------------------------------------------------- hash */
  M.writeHash = () => {
    const q = new URLSearchParams({ d: M.view.device, t: M.view.time, p: M.view.path });
    if (M.view.theme !== 'light') q.set('th', M.view.theme);
    Object.entries(M.view.params || {}).forEach(([k, v]) => q.set('_' + k, v));
    const h = '#' + q.toString(); if (location.hash !== h) history.replaceState(null, '', h);
  };
  M.readHash = () => {
    const q = new URLSearchParams(location.hash.slice(1));
    if (q.get('d')) M.view.device = q.get('d');
    if (q.get('t')) M.view.time = q.get('t');
    if (q.get('th')) M.view.theme = q.get('th');
    if (q.get('p')) M.view.path = q.get('p');
    const params = {}; q.forEach((v, k) => { if (k[0] === '_') params[k.slice(1)] = v; }); M.view.params = params;
  };

  /* ---------------------------------------------------------------- ctx */
  M.DEVICES = {
    mac: { label: 'Mac', w: 1440, h: 900 },
    padL: { label: 'iPad landscape', w: 1194, h: 834 },
    padP: { label: 'iPad portrait', w: 834, h: 1194 },
    phone: { label: 'iPhone', w: 393, h: 852 },
    watch: { label: 'Watch', w: 198, h: 242 }
  };
  M.ctx = () => {
    const d = M.view.device, now = M.now();
    return {
      device: d, isMac: d === 'mac', isPad: d === 'padL' || d === 'padP', isPadL: d === 'padL', isPadP: d === 'padP', isPhone: d === 'phone', isWatch: d === 'watch',
      touch: d !== 'mac', compact: d === 'phone' || d === 'watch',
      now, phase: M.phaseOf(now), timeLabel: M.fmtH(now % 24, true), state: M.store.state,
      path: M.view.path, params: M.view.params || {}, place: M.placeOf(M.view.path), fresh: M.view.fresh
    };
  };

  /* ---------------------------------------------------------------- render loop */
  let raf = 0;
  M.rerender = () => { if (raf) return; raf = requestAnimationFrame(() => { raf = 0; M.view.fresh = false; M.render(false); }); };
  M.render = (full) => { M.shell.render(full); M.renderSheet(); };
  M.renderSheet = () => M.shell.renderSheet();

  /* ---------------------------------------------------------------- delegation */
  document.addEventListener('click', (ev) => {
    const a = ev.target.closest('[data-action],[data-route],[data-sheet],[data-close-sheet]');
    if (!a) return;
    if (a.hasAttribute('data-close-sheet')) { if (a === ev.target || a.tagName === 'BUTTON' || a.closest('button')) { ev.preventDefault(); M.sheet.close(); } return; }
    ev.preventDefault();
    const data = Object.assign({}, a.dataset);
    if (a.dataset.route) { const p = {}; Object.keys(data).forEach((k) => { if (k.startsWith('p') && k.length > 1 && k[1] === k[1].toUpperCase()) p[k[1].toLowerCase() + k.slice(2)] = data[k]; }); M.route(a.dataset.route, p); return; }
    if (a.dataset.sheet) { M.sheet.open(a.dataset.sheet, data); return; }
    M.act(a.dataset.action, data, a, ev);
  });
  document.addEventListener('keydown', (ev) => {
    if (ev.key === 'Escape' && M.view.sheet) { M.sheet.close(); return; }
    if (ev.key === 'Enter' && M.view.sheet) {
      const def = M.sheets[M.view.sheet] || {}, t = ev.target, inSheet = t.closest && t.closest('.m-sheet');
      if (def.enter && inSheet && (ev.metaKey || ev.ctrlKey || (/^(INPUT)$/.test(t.tagName) && !t.hasAttribute('data-noenter') && !t.closest('form[data-submit]')))) { ev.preventDefault(); M.act(def.enter, {}, t, ev); return; }
    }
    if ((ev.metaKey || ev.ctrlKey) && ev.key.toLowerCase() === 'k') { ev.preventDefault(); M.sheet.open('search'); return; }
    if ((ev.metaKey || ev.ctrlKey) && /^[0-4]$/.test(ev.key) && M.view.device === 'mac') {
      ev.preventDefault(); const map = ['/notebook', '/today', '/calendar/day', '/vision/projects', '/library/notebook']; M.route(map[+ev.key]);
    }
  });
  // span checkboxes (used inside clickable rows) respond to the keyboard too
  document.addEventListener('keydown', (ev) => { if ((ev.key === 'Enter' || ev.key === ' ') && ev.target.matches && ev.target.matches('[role="checkbox"][data-action]')) { ev.preventDefault(); ev.stopPropagation(); M.act(ev.target.dataset.action, Object.assign({}, ev.target.dataset), ev.target, ev); } });
  document.addEventListener('submit', (ev) => { const f = ev.target.closest('form[data-submit]'); if (!f) return; ev.preventDefault(); M.act(f.dataset.submit, Object.fromEntries(new FormData(f)), f, ev); });

  /* Live time: re-render each minute */
  setInterval(() => { if (M.view.time === 'live') M.rerender(); }, 30000);
})(window.Mira);
