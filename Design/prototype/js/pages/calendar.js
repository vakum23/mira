/* Mira prototype · Calendar: Day, Week, Month, Year, plus the day-jump, calendar-settings, weekly-reset, cal-item and cal-move sheets.
   Built on the Stationery schedule (M.ui.schedule). No category colour: colour only shows time (today, now) or state. */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx;
  const S = () => M.store.state;

  /* ================================================================ dates */
  const TODAY = '2026-12-17';
  const MON = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const MSH = MON.map((m) => m.slice(0, 3));
  const WD = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  const WSH = WD.map((d) => d.slice(0, 3));
  const DT = (iso) => { const [y, m, d] = iso.split('-').map(Number); return new Date(Date.UTC(y, m - 1, d)); };
  const ISO = (dt) => dt.toISOString().slice(0, 10);
  const add = (iso, n) => { const d = DT(iso); d.setUTCDate(d.getUTCDate() + n); return ISO(d); };
  const addM = (iso, n) => { const d = DT(iso.slice(0, 7) + '-01'); d.setUTCMonth(d.getUTCMonth() + n); return ISO(d); };
  const dow = (iso) => DT(iso).getUTCDay();
  const Y = (iso) => +iso.slice(0, 4), Mo = (iso) => +iso.slice(5, 7), Dd = (iso) => +iso.slice(8, 10);
  const dim = (y, m) => new Date(Date.UTC(y, m, 0)).getUTCDate();
  const diff = (a, b) => Math.round((DT(b) - DT(a)) / 864e5);
  const ws = () => (M.sel && M.sel.weekStart ? M.sel.weekStart().jsDay : 1);
  const wkStart = (iso) => add(iso, -((dow(iso) - ws() + 7) % 7));
  const weekDays = (iso) => { const a = wkStart(iso); return Array.from({ length: 7 }, (_, i) => add(a, i)); };
  const yr = (iso) => (Y(iso) === 2026 ? '' : ', ' + Y(iso));
  const dayLong = (iso) => `${WD[dow(iso)]}, ${MON[Mo(iso) - 1]} ${Dd(iso)}${yr(iso)}`;
  const dayShort = (iso) => `${WSH[dow(iso)]}, ${MSH[Mo(iso) - 1]} ${Dd(iso)}`;
  const md = (iso) => `${MSH[Mo(iso) - 1]} ${Dd(iso)}`;
  const weekLabel = (iso) => { const d = weekDays(iso), a = d[0], b = d[6]; return Mo(a) === Mo(b) ? `${MSH[Mo(a) - 1]} ${Dd(a)}–${Dd(b)}` : `${md(a)} – ${md(b)}`; };
  const rel = (iso) => { const n = diff(TODAY, iso); if (n === 0) return 'today'; if (n === 1) return 'tomorrow'; if (n === -1) return 'yesterday'; return n > 0 ? (n < 14 ? `in ${n} days` : n < 60 ? `in ${Math.round(n / 7)} weeks` : `in ${Math.round(n / 30.4)} months`) : (n > -14 ? `${-n} days ago` : `${Math.round(-n / 7)} weeks ago`); };
  const hash = (str) => { let h = 2166136261; for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 16777619); } return ((h >>> 0) % 1000) / 1000; };
  const HOL = { '2026-12-24': 'christmas eve', '2026-12-25': 'christmas', '2027-01-01': 'new year\u2019s day', '2027-01-18': 'mlk day', '2027-05-31': 'memorial day', '2027-07-04': 'independence day', '2027-09-06': 'labor day', '2027-11-25': 'thanksgiving', '2027-12-24': 'christmas eve', '2027-12-25': 'christmas', '2026-11-26': 'thanksgiving' };
  const CALS = [['personal', 'Personal', 'iCloud'], ['work', 'Work', 'Google · Salesforce'], ['grace', 'Grace Community', 'iCloud'], ['holidays', 'US holidays', ''], ['birthdays', 'Birthdays', '']];

  /* ================================================================ seed */
  const base = M.seed;
  M.seed = (p) => {
    const s = base(p);
    s.cal = {
      cals: CALS.map(([id, name, src]) => ({ id, name, src })), weekStart: 1, resetDay: 0, resetDone: false, resetDismissed: false, hidden: [], exc: {}, done: {},
      events: [
        { id: 'e-demo', date: '2026-12-15', h: 15, d: 1, title: 'sprint demo', sub: 'service assistant', kind: 'event', cal: 'work' },
        { id: 'e-maria-lunch', date: '2026-12-16', h: 12.5, d: 1, title: 'lunch with maria', sub: 'ferry building', kind: 'event', cal: 'personal' },
        { id: 'e-dentist', date: '2026-12-18', h: 9.5, d: 1, title: 'dentist', sub: 'cleaning', kind: 'event', cal: 'personal' },
        { id: 'e-market', date: '2026-12-19', h: 11, d: 1.5, title: 'farmers market', sub: 'with mom', kind: 'event', cal: 'personal' },
        { id: 'e-kemi', date: '2026-12-19', h: 20, d: 2, title: 'kemi\u2019s dinner', sub: 'her place', kind: 'event', cal: 'personal' },
        { id: 'e-yr', date: '2026-12-31', h: 18, d: 1, title: 'year review', sub: 'notebook + tea', kind: 'event', cal: 'personal' },
        { id: 'e-flight', date: '2027-01-12', h: 8.25, d: 5.5, title: 'flight to san juan', sub: 'SFO → SJU', kind: 'event', cal: 'personal' },
        { id: 'e-venues', date: '2027-02-06', h: 13, d: 3, title: 'venue visits', sub: 'social club', kind: 'event', cal: 'personal', project: 'p-club' },
        { id: 'e-wedding', date: '2027-08-22', h: 16, d: 6, title: 'maria\u2019s wedding', sub: 'napa', kind: 'event', cal: 'personal', big: true }
      ],
      spans: [
        { id: 'sp-mom', from: '2026-12-19', to: '2026-12-23', title: 'mom visits', cal: 'personal' },
        { id: 'sp-pr', from: '2027-01-12', to: '2027-01-16', title: 'Puerto Rico', cal: 'personal', project: 'p-pr', away: true },
        { id: 'sp-napa', from: '2027-08-21', to: '2027-08-23', title: 'wedding weekend', cal: 'personal', away: true }
      ],
      tasks: [
        { id: 'ct-notes', date: '2026-12-14', title: 'send sprint notes', done: true, doneAt: '4:10 PM' },
        { id: 'ct-dent', date: '2026-12-14', title: 'book the dentist', done: true, doneAt: '11:20 AM' },
        { id: 'ct-oak', date: '2026-12-15', title: 'look at venues in oakland', done: true, doneAt: '8:30 PM', project: 'p-club' },
        { id: 'ct-hw', date: '2026-12-15', title: 'spanish homework', done: false, moved: 'anytime' },
        { id: 'ct-dress', date: '2026-12-16', title: 'wedding guest dress', done: false, moved: 'today' },
        { id: 'ct-ch6', date: '2026-12-16', h: 20, d: 1.5, title: 'draft ch 6', done: true, doneAt: '9:10 PM', project: 'p-stars' },
        { id: 'ct-maria', date: '2026-12-16', title: 'reply to maria', done: true, doneAt: '1:15 PM', person: 'maria' },
        { id: 'ct-log', date: '2026-12-18', title: 'mistakes log template', ref: 't-log', due: true },
        { id: 'ct-airport', date: '2026-12-19', h: 13, d: 1, title: 'pick up mom', sub: 'OAK arrivals', done: false },
        { id: 'ct-wrap', date: '2026-12-22', title: 'wrap gifts', done: false },
        { id: 'ct-pack', date: '2027-01-10', title: 'pack for Puerto Rico', done: false, project: 'p-pr' },
        { id: 'ct-callmom', date: '2027-01-09', title: 'call mom', done: false, person: 'mom' }
      ],
      monthOnly: [
        { id: 'mo-cards', month: '2026-12', title: 'mail holiday cards', done: false },
        { id: 'mo-review', month: '2026-12', title: 'write the year review', done: false },
        { id: 'mo-gift', month: '2027-01', title: 'gift for mom', done: false }
      ],
      bdays: [['2027-01-09', 'mom'], ['2027-04-03', 'zoya'], ['2027-08-21', 'maria']],
      weekPage: { '2026-12-14': { head: 'week of the 14th', lines: ['finish ch 6, start 7', 'venue shortlist by sunday', 'walk every day', 'call mom re: visit'] } },
      monthPage: { '2026-12': { head: 'december', lines: ['finish ch 7 + 8', 'venue shortlist → 3', 'PR: stay + packing list', 'mom\u2019s gift before the 9th', 'rest over christmas'] } },
      snap: {
        '2026-12-14': { mood: 'focused', water: 7, steps: 15820, sleep: '7h 40m', pages: 22 },
        '2026-12-15': { mood: 'proud', water: 8, steps: 12140, sleep: '6h 55m', pages: 20 },
        '2026-12-16': { mood: 'tired', water: 6, steps: 11204, sleep: '6h 40m', pages: 24 }
      },
      resetLook: ''
    };
    if (!s.masterLists.some((l) => l.id === 'ml-4')) s.masterLists.push({ id: 'ml-4', title: 'books for 2027', lines: ['Ember Year', 'North Field (show)', 'something by Ines Calloway'] });
    return s;
  };

  /* ================================================================ data access */
  const C = () => S().cal;
  const CL = () => C().cals || CALS.map(([id, name, src]) => ({ id, name, src }));
  const calOfToday = (id) => (['s-work', 's-standup', 's-review', 's-sprint'].includes(id) ? 'work' : id === 's-bible' ? 'grace' : 'personal');
  const visible = (x) => !C().hidden.includes(x.cal || 'personal');
  /** Timed items on a day, in the shape U.schedule wants. Today reads the live schedule. */
  function itemsOn(iso) {
    const s = S(), c = C();
    if (iso === TODAY) return s.schedule.map((x) => { x.cal = x.cal || calOfToday(x.id); return x; }).filter(visible).concat(c.events.filter((e) => e.date === iso).filter(visible), repeatsOn(iso, true).filter(visible));
    const w = dow(iso), wk = w >= 1 && w <= 5 && !HOL[iso] && !C().spans.some((x) => x.away && x.from <= iso && x.to >= iso), out = [], id = (k) => k + '@' + iso;
    const push = (o) => { if (!c.exc[o.id]) out.push(o); };
    push({ id: id('morning'), h: 7, d: 0.5, title: 'morning routine', sub: '4 steps', kind: 'routine', cal: 'personal', rep: true });
    if (wk) push({ id: id('work'), h: 9, d: 8, title: w === 3 ? 'office day' : 'work from home', sub: '9 to 5', kind: 'event', band: true, cal: 'work', rep: true });
    if (wk) push({ id: id('standup'), h: 10, d: 0.5, title: 'team standup', sub: 'Zoom', kind: 'event', cal: 'work', rep: true });
    if (w === 1) push({ id: id('muay'), h: 18, d: 1.5, title: 'muay thai', sub: 'gym on 4th', kind: 'habit', cal: 'personal', rep: true });
    if (w === 3) push({ id: id('spanish'), h: 19, d: 1, title: 'spanish class', sub: 'online', kind: 'event', cal: 'personal', rep: true });
    if (w === 4 && wk) push({ id: id('bible'), h: 18.25, d: 1.25, title: 'bible study', sub: 'grace community', kind: 'event', cal: 'grace', rep: true });
    if (w === 0 && !C().spans.some((x) => x.away && x.from <= iso && x.to >= iso)) push({ id: id('church'), h: 10, d: 1.5, title: 'church', sub: 'grace community', kind: 'event', cal: 'grace', rep: true });
    if (w === 0) push({ id: id('reset'), h: 17, d: 0.5, title: 'weekly reset', sub: 'four steps', kind: 'routine', cal: 'personal', rep: true });
    if (wk && w !== 1) push({ id: id('walk'), h: 17.5, d: 0.5, title: 'walk', sub: 'toward 15k', kind: 'habit', session: 'h-steps', cal: 'personal', rep: true, done: iso < TODAY && hash(iso + 'w') < 0.8 });
    push({ id: id('night'), h: 22, d: 0.5, title: 'night routine', sub: '4 steps', kind: 'routine', cal: 'personal', rep: true });
    c.events.filter((e) => e.date === iso).forEach((e) => out.push(e));
    c.tasks.filter((t) => t.date === iso && t.h != null).forEach((t) => out.push(Object.assign(t, { kind: 'task', d: t.d || 1, cal: 'personal' })));
    (S().calTasks || []).filter((t) => t.date === iso && t.h != null && !c.tasks.some((x) => x.id === t.id)).forEach((t) => out.push(Object.assign(t, { kind: t.kind || 'task', d: t.d || 1, cal: 'personal' })));
    repeatsOn(iso, true).forEach((o) => out.push(o));
    const ser = c.series || {};
    return out.filter(visible).map((x) => { const k = String(x.id).split('@')[0]; if (x.rep && ser[k]) Object.assign(x, ser[k]); if (c.done[x.id] != null) x.done = c.done[x.id]; return x; });
  }
  /* ---- repeating items: expand repeatRule (set in the universal editor) onto later dates ---- */
  const repHits = (r, start, iso) => {
    if (!r || !r.freq || r.freq === 'none' || !start || iso <= start) return false;
    if (r.until && iso > r.until) return false;
    const w = (dow(iso) + 6) % 7, sw = (dow(start) + 6) % 7, n = diff(start, iso), e = Math.max(1, r.every || 1);
    const days = r.days && r.days.length ? r.days : [sw];
    if (r.freq === 'daily') return true;
    if (r.freq === 'weekdays') return w < 5;
    if (r.freq === 'weekly') return days.includes(w);
    if (r.freq === 'monthly') return iso.slice(8) === start.slice(8);
    if (r.freq === 'custom') {
      if (r.unit === 'day') return n % e === 0;
      if (r.unit === 'month') { const m = (+iso.slice(0, 4) * 12 + +iso.slice(5, 7)) - (+start.slice(0, 4) * 12 + +start.slice(5, 7)); return iso.slice(8) === start.slice(8) && m % e === 0; }
      return days.includes(w) && Math.floor((n + sw) / 7) % e === 0;
    }
    return false;
  };
  function repeatsOn(iso, timed) {
    const s = S(), c = C(), out = [];
    const src = [[s.tasks, TODAY], [s.schedule, TODAY], [c.tasks, null], [c.events, null], [s.calTasks || [], null]];
    const seen = new Set();
    src.forEach(([arr, def]) => (arr || []).forEach((x) => {
      if (!x || !x.repeatRule || seen.has(x.id)) return; seen.add(x.id);
      const start = x.date || def; if (!repHits(x.repeatRule, start, iso)) return;
      if ((x.h != null) !== !!timed) return;
      const oid = x.id + '@' + iso; if (c.exc && c.exc[oid]) return;
      const o = Object.assign({}, x, { id: oid, date: iso, occ: true, src: x.id, done: c.done && c.done[oid] != null ? c.done[oid] : false, doneAt: null });
      if (timed) { o.kind = x.kind || 'task'; o.d = x.d || 1; o.cal = x.cal || 'personal'; }
      out.push(o);
    }));
    return out;
  }
  const spansOn = (iso) => C().spans.filter((x) => x.from <= iso && x.to >= iso && visible(x));
  const allDayOn = (iso) => {
    const out = spansOn(iso).map((x) => ({ id: x.id, title: x.title, span: x }));
    if (HOL[iso] && !C().hidden.includes('holidays')) out.push({ id: 'hol-' + iso, title: HOL[iso], hol: true });
    C().bdays.forEach(([d, p]) => { if (d.slice(5) === iso.slice(5) && !C().hidden.includes('birthdays')) out.push({ id: 'bd-' + p, title: `${p}\u2019s birthday`, bday: true }); });
    return out;
  };
  /** deadlines come from the project store (M.sel.deadlines): hard / soft project deadlines, milestone dates, dated project tasks */
  const DL = () => (M.sel ? M.sel.deadlines() : []).filter((d) => !C().spans.some((x) => x.project && x.project === d.project && x.from === d.date && d.kind !== 'milestone' && d.kind !== 'task')).map((d) => Object.assign({}, d, { kind: d.kind === 'hard' ? 'hard' : 'soft', ms: d.kind === 'milestone', ptask: d.kind === 'task' }));
  const deadlinesOn = (iso) => DL().filter((d) => d.date === iso);
  /** Untimed dated tasks */
  function tasksOn(iso) {
    const s = S();
    if (iso === TODAY) return s.tasks.map((t) => ({ id: t.id, title: t.title, done: t.done, doneAt: t.doneAt, chip: t.chip, live: true }));
    const ext = (s.calTasks || []).filter((t) => t.date === iso && !C().tasks.some((c) => c.id === t.id));
    return C().tasks.concat(ext).filter((t) => t.date === iso && t.h == null).concat(repeatsOn(iso, false)).map((t) => { if (t.ref) { const r = s.tasks.find((x) => x.id === t.ref); return Object.assign({}, t, { done: r ? r.done : false, live: !!r, id: r ? r.id : t.id }); } return t; });
  }
  const pageOn = (iso) => S().pages.find((p) => p.date === iso);
  const notesOn = (iso) => S().notes.filter((n) => n.date === md(iso));
  /** Snapshot of trackers at day end */
  function snapOn(iso) {
    const c = C(); if (c.snap[iso]) { const o = Object.assign({}, c.snap[iso]), hs = S().habits.find((h) => h.id === 'h-steps' && h.amounts), hr = S().habits.find((h) => h.id === 'h-reading' && h.amounts); if (hs) o.steps = hAmt(hs, iso); if (hr) o.pages = hAmt(hr, iso); return o; }
    if (iso >= TODAY) return null;
    if (hash(iso + 'open') < 0.14) return { none: true };
    const r = hash(iso + 'm'); const moods = ['calm', 'content', 'focused', 'hopeful', 'tired', 'grateful', 'joyful'];
    const hs = S().habits.find((h) => h.id === 'h-steps'), hr = S().habits.find((h) => h.id === 'h-reading');
    return { mood: moods[Math.floor(r * moods.length)], water: 5 + Math.floor(hash(iso + 'wa') * 4), steps: hs ? hAmt(hs, iso) : 8000 + Math.floor(hash(iso + 'st') * 9000), sleep: ['6h 50m', '7h 20m', '7h 45m', '8h 05m'][Math.floor(hash(iso + 'sl') * 4)], pages: hr ? hAmt(hr, iso) : 10 + Math.floor(hash(iso + 'pg') * 18) };
  }
  /** Habit state on a day: done | partial | skipped | expected | live */
  const DM = (iso) => (dow(iso) + 6) % 7; // Mon = 0, matching the habit store
  const isAmt = (h) => h.kind === 'amount' || (h.amount && !h.kind);
  const hDue = (h, iso) => (h.kind === 'days' && h.days ? h.days.includes(DM(iso)) : true);
  const todayAmt = (h) => { const t = S().trackers; return h.id === 'h-steps' ? t.steps : h.id === 'h-reading' ? t.reading.page - t.reading.startPage : 0; };
  /** amount logged on a day (amount habits) */
  const inDec = (iso) => iso.slice(0, 7) === '2026-12' && M.sel && M.sel.habitDay;
  function hAmt(h, iso) {
    if (iso === TODAY) return todayAmt(h);
    if (iso > TODAY) return null;
    if (inDec(iso)) { const v = M.sel.habitDay(h, Dd(iso)).v; if (typeof v === 'number') return v; }
    const sn = C().snap[iso]; if (sn) return h.id === 'h-steps' ? sn.steps : sn.pages;
    return Math.round(h.amount * (0.6 + hash(iso + h.id) * 0.6));
  }
  /** 1 done · 0 missed · null not due (rest) · 'exp' expected (future) */
  function hv(h, iso) {
    if (inDec(iso)) {
      const st = M.sel.habitDay(h, Dd(iso)).state, per = h.kind === 'week' || h.kind === 'month';
      return st === 'done' ? 1 : st === 'missed' ? 0 : st === 'open' ? (per ? null : 0) : st === 'future' ? (per ? null : 'exp') : null;
    }
    if (iso > TODAY) return hDue(h, iso) && h.kind !== 'week' && h.kind !== 'month' ? 'exp' : null;
    if (isAmt(h)) return hAmt(h, iso) >= h.amount ? 1 : 0;
    if (!hDue(h, iso)) return null;
    if (iso === TODAY) return h.doneToday ? 1 : (h.kind === 'week' || h.kind === 'month' ? null : 0);
    let v;
    if (iso.slice(0, 7) === '2026-12' && h.hist && h.hist[Dd(iso) - 1] != null) v = h.hist[Dd(iso) - 1] ? 1 : 0;
    else v = hash(iso + h.id) < (h.kind === 'week' ? 0.4 : h.kind === 'month' ? 0.13 : 0.84) ? 1 : 0;
    return v === 0 && (h.kind === 'week' || h.kind === 'month') ? null : v;
  }
  const RHY = (h) => h.rhythm || (h.kind === 'week' ? `${h.per} times a week` : '');
  /** progress for a set of days, in the habit's own rhythm */
  function hSpan(h, days, scope) {
    const upto = days.filter((d) => d <= TODAY);
    const store = M.sel && ((scope === 'week' && days[0] === '2026-12-14') || (scope === 'month' && days[0].slice(0, 7) === '2026-12'));
    if (store) {
      const st = M.sel.habitStats(h, scope), n = st.done, of = st.due, sf = scope === 'month' ? ' so far' : '';
      if (h.kind === 'month') { const mn = M.sel.habitStats(h, 'month').done; return { n: mn, of: h.per, pct: Math.min(1, mn / h.per), sub: `${mn} of ${h.per} this month` }; }
      const sub = h.kind === 'week' ? (scope === 'week' ? `${n} of ${h.per} this week` : `${n} this month`) : h.kind === 'month' ? `${n} of ${h.per} this month` : h.kind === 'amount' ? `${n} of ${of} days at ${h.unit === 'pages' ? h.amount + ' pages' : h.amount / 1000 + 'k'}${sf}` : `${n} of ${of} ${h.days && h.days.length < 7 ? 'sessions' : 'days'}${sf}`;
      return { n, of, pct: st.pct, sub };
    }
    const n = upto.filter((d) => hv(h, d) === 1).length;
    if (h.kind === 'week') { const per = h.per || 3; if (scope === 'week') return { n, of: per, pct: n / per, sub: `${n} of ${per} this week` }; const w = Math.ceil(days.length / 7); return { n, of: per * w, pct: n / (per * w), sub: `${n} this month` }; }
    if (h.kind === 'month') { const per = h.per || 4, mn = monthDays(days[0]).filter((d) => d <= TODAY && hv(h, d) === 1).length; return { n: mn, of: per, pct: mn / per, sub: scope === 'week' ? `${mn} of ${per} this month` : `${mn} of ${per} this month` }; }
    const span = scope === 'week' || days[0] > TODAY ? days : upto, of = span.filter((d) => hDue(h, d)).length, sofar = scope !== 'week' && days.some((d) => d > TODAY) && days[0] <= TODAY ? ' so far' : '';
    if (isAmt(h)) return { n, of, pct: n / of, sub: `${n} of ${of} days at ${h.unit === 'pages' || h.id === 'h-reading' ? h.amount + ' pages' : (h.amount / 1000) + 'k'}${sofar}` };
    const word = h.kind === 'days' && h.days && h.days.length < 7 ? 'sessions' : 'days';
    return { n, of, pct: of ? n / of : 0, sub: `${n} of ${of} ${word}${sofar}` };
  }
  const monthDays = (iso) => { const y = Y(iso), m = Mo(iso); return Array.from({ length: dim(y, m) }, (_, i) => `${y}-${String(m).padStart(2, '0')}-${String(i + 1).padStart(2, '0')}`); };
  /** kept for snapshots: state of a habit on one day */
  function habitOn(hb, iso) {
    const v = hv(hb, iso);
    if (v === null) return null;
    if (v === 'exp') return { st: 'expected', pct: 0, sub: '' };
    if (isAmt(hb)) { const a = hAmt(hb, iso); return { st: v ? 'done' : 'partial', pct: Math.min(1, a / hb.amount), sub: a.toLocaleString() + ' ' + (hb.id === 'h-steps' ? 'steps' : 'pages') }; }
    return v ? { st: 'done', pct: 1, sub: 'done' } : { st: 'skipped', pct: 0, sub: 'skipped' };
  }
  /** seven day pips for the week around a date */
  const pips = (h, days) => `<span class="chw-pips">${days.map((d) => { const v = hv(h, d); return `<span class="${cx('cp', v === 1 && 'met', v === 0 && 'miss', v === null && 'off', v === 'exp' && 'exp', d === TODAY && 'today')}" title="${dayShort(d)}"><b>${WSH[dow(d)][0]}</b></span>`; }).join('')}</span>`;
  /** a month as a ruled strip: an ink tick for each day kept, blank where missed */
  const strip31 = (h, days, fresh) => `<span class="chw-strip ${fresh ? 'grow' : ''}">${days.map((d, i) => { const v = hv(h, d); return `<i class="${cx(v === 1 && 'met', v === 0 && 'miss', v === null && 'off', v === 'exp' && 'exp', d === TODAY && 'today')}" style="${fresh && v === 1 ? `animation-delay:${(0.2 + i * 0.02).toFixed(2)}s` : ''}" title="${md(d)}"></i>`; }).join('')}</span>`;
  /** habit widget in its own rhythm. scope: 'day' (with iso), 'week' or 'month' */
  function habitWidget(ctx, h, scope, iso, i) {
    const fresh = ctx.fresh, wk = weekDays(iso), mo = monthDays(iso);
    let st, pct, sub, viz, tap = '';
    if (scope === 'day') {
      const v = hv(h, iso), p = hSpan(h, wk, 'week');
      if (isAmt(h) && iso <= TODAY) { const a = hAmt(h, iso); pct = Math.min(1, a / h.amount); st = pct >= 1 ? 'done' : 'partial'; sub = `${a.toLocaleString()} of ${h.amount.toLocaleString()}${iso === TODAY ? ' so far' : ''}`; }
      else if (v === 'exp') { st = 'expected'; pct = 0; sub = ''; }
      else if (v === null) { st = 'rest'; pct = 0; sub = h.kind === 'week' || h.kind === 'month' ? p.sub : 'rest day'; }
      else { st = v ? 'done' : iso === TODAY ? 'open' : 'skipped'; pct = v ? 1 : 0; sub = v ? (iso === TODAY ? 'done today' : 'done') : iso === TODAY ? 'not yet' : 'skipped'; }
      if (h.kind === 'week' || h.kind === 'month') sub += v === 1 ? ` · ${p.sub}` : '';
      viz = pips(h, wk);
      if (iso === TODAY && M.sel) { const st = M.sel.habitStats(h, 'today'); sub = st.todayState === 'off' ? 'rest day' : st.sub; pct = st.pct; }
      if (iso === TODAY && !isAmt(h) && hDue(h, iso)) tap = `data-action="habit.log" data-id="${h.id}"`;
    } else {
      const p = hSpan(h, scope === 'week' ? wk : mo, scope); pct = Math.min(1, p.pct); st = pct >= 1 ? 'done' : 'partial'; sub = p.sub;
      viz = scope === 'week' ? pips(h, wk) : strip31(h, mo, fresh);
    }
    const ringEl = ring(st === 'rest' || st === 'open' ? 'partial' : st, pct, 44, fresh);
    return `<article class="${cx('chw', st === 'done' && 'met', st === 'rest' && 'rest', fresh && 'rise', M.flashed('h:' + h.id) && 'land')}" style="${fresh ? `animation-delay:${(0.05 + (i || 0) * 0.05).toFixed(2)}s` : ''}"><header class="chw-h"><span class="k">${esc(RHY(h))}</span></header><div class="chw-m">${tap ? `<button class="chw-ring" ${tap} aria-label="Log ${esc(h.title)}">${ringEl}</button>` : `<span class="chw-ring">${ringEl}</span>`}<button class="chw-b" data-route="/vision/habit" data-p-id="${h.id}"><span class="ttl chw-t">${esc(h.title)}</span><span class="chw-s">${esc(sub)}</span>${scope === 'day' || ctx.isPhone ? `<span class="chw-r">${esc(RHY(h))}</span>` : ''}</button></div><div class="chw-viz">${viz}</div></article>`;
  }
  const habitGrid = (ctx, scope, iso) => `<div class="chw-grid ${scope === 'day' || ctx.isPhone ? 'rows' : ''} ${scope === 'month' ? 'mo' : ''}">${S().habits.map((h, i) => habitWidget(ctx, h, scope, iso, i)).join('')}</div>`;

  /** Mira's pencil notes for a future day: only a clash, or a hard deadline tomorrow */
  function miraNotes(iso) {
    if (iso <= TODAY) return [];
    const out = [], it = itemsOn(iso).filter((x) => !x.band).sort((a, b) => a.h - b.h);
    for (let i = 1; i < it.length; i++) if (it[i].h < it[i - 1].h + it[i - 1].d - 0.01) out.push({ h: it[i].h, t: `${it[i - 1].title} runs into ${it[i].title}`, clash: true });
    deadlinesOn(add(iso, 1)).filter((d) => d.kind === 'hard').forEach((d) => out.push({ h: 9, t: `${d.title} tomorrow · hard` }));
    return out;
  }

  /* ================================================================ little drawn pieces */
  const C15 = 2 * Math.PI * 15;
  /** ring(st, pct, size) — one neutral ink; expected is dashed, skipped is an open ring */
  const ring = (st, pct, size, fresh) => `<svg class="${cx('cr', 'cr-' + st, fresh && 'cr-in')}" width="${size || 34}" height="${size || 34}" viewBox="0 0 38 38" aria-hidden="true"><circle cx="19" cy="19" r="15" class="cr-track"/>${pct > 0 && pct < 1 ? `<circle cx="19" cy="19" r="15" class="cr-fill" stroke-dasharray="${(pct * C15).toFixed(1)} ${C15.toFixed(1)}" transform="rotate(-90 19 19)"/>` : ''}${st === 'done' ? '<circle cx="19" cy="19" r="12" class="cr-disc"/><path d="M13.5 19.5l3.6 3.6 7.4-7.6" class="cr-tick" pathLength="24"/>' : ''}${st === 'skipped' ? '<path d="M14 19h10" class="cr-dash"/>' : ''}</svg>`;
  const bar = (pct, o) => `<span class="${cx('cbar', o && o.cls)}"><i style="width:${(Math.max(0, Math.min(1, pct)) * 100).toFixed(1)}%"></i></span>`;
  const dlLabel = (d) => d.kind === 'hard' ? 'hard deadline' : d.ms ? 'milestone' : d.ptask ? 'task' : 'soft target';
  const projT = (id) => { const p = S().projects.find((x) => x.id === id); return p ? p.title : ''; };
  const boxIc = (done, fl) => `<svg class="${cx('cbox', done && 'done', fl && 'draw')}" width="15" height="15" viewBox="0 0 14 14" aria-hidden="true"><rect x="1.5" y="1.5" width="11" height="11" rx="2.6" fill="none" stroke="currentColor" stroke-width="1.4"/><path class="tick" d="M3.6 7.4l2.4 2.4L11.6 3" pathLength="24"/></svg>`;

  /* ================================================================ header: scale words, neighbours, title dropdown, views */
  M.view.calV = M.view.calV || { day: 'agenda', week: 'time', month: 'grid', year: 'glance' };
  const VIEWS = {
    day: (iso) => [{ id: 'agenda', label: 'Agenda' }, { id: 'time', label: 'Blocks' }].concat(pageOn(iso) ? [{ id: 'journal', label: 'Journal' }] : []),
    week: () => [{ id: 'journal', label: 'Spread' }, { id: 'time', label: 'Blocks' }, { id: 'list', label: 'List' }],
    month: () => [{ id: 'spread', label: 'Spread' }, { id: 'grid', label: 'Grid' }, { id: 'due', label: 'Due' }],
    year: () => [{ id: 'glance', label: 'Glance' }, { id: 'lists', label: 'Lists' }, { id: 'line', label: 'Ahead' }]
  };
  M.view.calPV = M.view.calPV || { day: 'agenda', week: 'list', month: 'grid', year: 'glance' };
  const PVIEWS = {
    day: (iso) => [{ id: 'agenda', label: 'Agenda' }, { id: 'time', label: 'Blocks' }].concat(pageOn(iso) ? [{ id: 'journal', label: 'Journal' }] : [], iso === TODAY ? [] : [{ id: 'todo', label: iso < TODAY ? 'Done' : 'To do' }, { id: 'habits', label: 'Habits' }]),
    week: () => [{ id: 'list', label: 'List' }, { id: 'time', label: 'Blocks' }, { id: 'journal', label: 'Spread' }, { id: 'habits', label: 'Habits' }, { id: 'focus', label: 'Projects' }],
    month: () => [{ id: 'grid', label: 'Grid' }, { id: 'due', label: 'Due' }, { id: 'spread', label: 'Spread' }, { id: 'habits', label: 'Habits' }, { id: 'focus', label: 'Projects' }],
    year: () => [{ id: 'glance', label: 'Glance' }, { id: 'lists', label: 'Lists' }, { id: 'line', label: 'Ahead' }]
  };
  const phView = (scale, iso) => { const v = M.view.calPV[scale], o = PVIEWS[scale](iso); return o.some((x) => x.id === v) ? v : o[0].id; };
  const curView = (scale, iso) => { const v = M.view.calV[scale], opts = VIEWS[scale](iso); return opts.some((o) => o.id === v) ? v : opts[0].id === 'journal' && scale === 'day' ? 'agenda' : opts.find((o) => o.id !== 'journal').id; };
  function dateOf(ctx, scale) {
    const p = ctx.params.date;
    if (scale === 'year') return p ? p.slice(0, 4) + '-01-01' : TODAY.slice(0, 4) + '-01-01';
    return p || TODAY;
  }
  /** small segmented control for iPhone (scale words and content tabs share one row) */
  const mini = (items, active, o) => `<div class="cmini ${o.cls || ''}">${items.map(([id, l]) => `<button class="${cx('cmini-b', String(id) === String(active) && 'on')}" ${o.route ? `data-route="/calendar/${id}" data-p-date="${o.date(id)}"` : `data-action="${o.action}" data-id="${id}"`}>${l}</button>`).join('')}</div>`;
  function head(ctx, scale, iso, extra, ctabs) {
    const ph = ctx.isPhone;
    const yearIso = scale === 'year' ? iso : dateOf({ params: {} }, 'year');
    const words = [['day', 'Day', iso], ['week', 'Week', iso], ['month', 'Month', iso], ['year', 'Year', yearIso]];
    const dayFor = scale === 'year' ? (Y(iso) === 2026 ? TODAY : iso) : iso;
    const tabs = `<nav class="tabs cal-words">${words.map(([id, l, d]) => `<button class="${cx('tab', id === scale && 'on')}" data-route="/calendar/${id}" data-p-date="${id === 'year' ? d : dayFor}">${l}</button>`).join('')}</nav>`;
    let prev, next, title, kicker, isNow;
    if (scale === 'day') { prev = add(iso, -1); next = add(iso, 1); title = ph ? dayShort(iso) : dayLong(iso); isNow = iso === TODAY; kicker = isNow ? 'today' : rel(iso); }
    if (scale === 'week') { prev = add(wkStart(iso), -7); next = add(wkStart(iso), 7); const wd = weekDays(iso); isNow = wd.includes(TODAY); title = weekLabel(iso) + (Y(wd[6]) !== 2026 ? ', ' + Y(wd[6]) : ''); kicker = isNow ? 'this week' : diff(TODAY, wd[0]) > 0 ? rel(wd[0]).replace('in ', 'starts in ') : 'past week'; }
    if (scale === 'month') { prev = addM(iso, -1); next = addM(iso, 1); isNow = iso.slice(0, 7) === TODAY.slice(0, 7); title = MON[Mo(iso) - 1] + (Y(iso) !== 2026 ? ' ' + Y(iso) : ''); kicker = isNow ? 'this month · ' + Y(iso) : String(Y(iso)); }
    if (scale === 'year') { prev = (Y(iso) - 1) + '-01-01'; next = (Y(iso) + 1) + '-01-01'; isNow = Y(iso) === 2026; title = String(Y(iso)); kicker = isNow ? 'this year' : Y(iso) === 2027 ? 'starts in ' + diff(TODAY, '2027-01-01') + ' days' : ''; }
    const nm = (d) => scale === 'day' ? (ph ? md(d) : dayShort(d)) : scale === 'week' ? weekLabel(d) : scale === 'month' ? (ph ? MSH[Mo(d) - 1] : MON[Mo(d) - 1]) + (Y(d) !== Y(iso) && !ph ? ' ' + Y(d) : '') : String(Y(d));
    const todayBtn = isNow ? '' : `<button class="btn btn-soft btn-sm cal-today" data-route="/calendar/${scale}" data-p-date="${TODAY}">Today</button>`;
    const vopts = VIEWS[scale](iso), cv = curView(scale, iso);
    const seg = U.seg(vopts, cv, { action: 'cal.view', cls: 'cal-seg', data: { scale } });
    const pv = ph ? phView(scale, iso) : null, popts = ph ? PVIEWS[scale](iso) : null;
    const vpill = `<button class="cal-vpill" data-sheet="cal-views" data-scale="${scale}" data-date="${iso}">${esc(ph ? popts.find((o) => o.id === pv).label : (vopts.find((o) => o.id === cv) || vopts[0]).label)}${U.icon('chev', 13)}</button>`;
    const gear = `<button class="cal-gear" data-sheet="calendar-settings" aria-label="Calendars">${U.icon('gear', 17)}</button>`;
    const nav = `<div class="cal-nav ${isNow ? 'is-now' : ''}"><button class="cal-nb" data-route="/calendar/${scale}" data-p-date="${prev}" data-key="prev" aria-label="Previous: ${esc(nm(prev))}">${U.icon('chevL', 16)}<span class="cal-nl">${nm(prev)}</span></button><button class="cal-title" data-sheet="day-jump" data-scale="${scale}" data-date="${iso}"><span class="cal-kick k ${isNow ? 'lit' : ''}">${isNow ? '<i class="lit-dot"></i>' : ''}${esc(kicker)}</span><span class="ttl cal-t">${esc(title)}${U.icon('chev', ph ? 16 : 20, 'ic cal-chev')}</span></button><button class="cal-nb nx" data-route="/calendar/${scale}" data-p-date="${next}" data-key="next" aria-label="Next: ${esc(nm(next))}"><span class="cal-nl">${nm(next)}</span>${U.icon('chevR', 16)}</button>${todayBtn}${extra ? `<div class="cal-extra">${extra}</div>` : ''}</div>`;
    if (ph) {
      const sc = mini([['day', 'Day'], ['week', 'Week'], ['month', 'Month'], ['year', 'Year']], scale, { route: true, cls: 'cmini-sc', date: (id) => (id === 'year' ? yearIso : dayFor) });
      const r1 = `<div class="cph-r1 ${isNow ? 'is-now' : ''}"><button class="cph-arr" data-route="/calendar/${scale}" data-p-date="${prev}" data-key="prev" aria-label="Previous: ${esc(nm(prev))}">${U.icon('chevL', 17)}</button><button class="cph-t" data-sheet="day-jump" data-scale="${scale}" data-date="${iso}">${isNow ? '<i class="lit-dot"></i>' : ''}<span class="ttl">${esc(title)}</span>${U.icon('chev', 15, 'ic cal-chev')}</button><button class="cph-arr" data-route="/calendar/${scale}" data-p-date="${next}" data-key="next" aria-label="Next: ${esc(nm(next))}">${U.icon('chevR', 17)}</button><span class="cph-sp"></span>${isNow ? '' : `<button class="cph-today" data-route="/calendar/${scale}" data-p-date="${TODAY}">Today</button>`}${vpill}</div>`;
      return `<div class="cal-head cal-hp2">${r1}<div class="cph-r2">${sc}</div></div>`;
    }
    const acts = ph ? `${vpill}${gear}` : `${seg}${gear}`;
    const top = U.pageHead ? U.pageHead(ctx, { actions: acts }).replace(/data-route="\/calendar\/(day|week|month|year)"/g, (m, sc) => `${m} data-p-date="${sc === 'year' ? yearIso : dayFor}"`) : `<div class="cal-r1">${tabs}<div class="cal-r1r">${acts}</div></div>`;
    return `<div class="cal-head ${ph ? 'cal-hp' : ''}">${top}${nav}</div>`;
  }
  const strip = (iso, o) => {
    const a = allDayOn(iso), dl = deadlinesOn(iso);
    if (!a.length && !dl.length) return '';
    return `<div class="cal-strip ${o && o.cls || ''}">${a.map((x) => x.span ? `<span class="cs-span">${esc(x.title)} <em>· day ${diff(x.span.from, iso) + 1} of ${diff(x.span.from, x.span.to) + 1}</em></span>` : `<span class="cs-span plain">${esc(x.title)}</span>`).join('')}${dl.filter((d) => !d.ptask).map((d) => `<span class="cs-dl"><span>${esc(d.ms ? `${projT(d.project)}: ${d.title}` : projT(d.project) || d.title)}</span><span class="pencil pl-due">due${d.kind === 'hard' && !d.ms ? ' · hard' : ''}</span></span>`).join('')}</div>`;
  };

  /* ================================================================ schedule reuse (Stationery) for any date */
  function dayTimeline(ctx, iso, o) {
    o = o || {};
    if (iso === TODAY) return U.schedule(ctx, Object.assign({ items: itemsOn(iso) }, o)).replace(/>open · /g, '>free · ');
    const past = iso < TODAY, notes = miraNotes(iso);
    const c2 = Object.assign({}, ctx, { now: past ? 99 : 0, state: Object.assign({}, ctx.state, { suggestions: [] }) });
    let html = U.schedule(c2, Object.assign({ items: itemsOn(iso), live: false, marginNotes: notes }, o, notes.length && o.margin !== false ? {} : { margin: false }));
    html = html.replace(/<span class="pencil next-in">[^<]*<\/span>/g, '').replace(/data-action="(sched|session)\.toggle"/g, `data-action="cal.task" data-date="${iso}"`).replace(/data-sheet="(item|routine)"/g, `data-sheet="cal-item" data-date="${iso}"`);
    return html.replace(/>open · /g, '>free · ');
  }

  /* ================================================================ DAY */
  function agenda(ctx, iso) {
    const items = itemsOn(iso).filter((x) => !x.band).sort((a, b) => a.h - b.h), band = itemsOn(iso).find((x) => x.band);
    const now = iso === TODAY ? ctx.now : iso < TODAY ? 99 : -1, fresh = ctx.fresh;
    let nowDone = false, rows = '';
    const nowRow = () => `<div class="ag-now"><span class="ag-now-t">now ${M.fmtH(now % 24)}</span><span class="ag-now-l"></span><span class="sch-bead ag-bead"></span></div>`;
    items.forEach((x, i) => {
      if (!nowDone && now >= 0 && now < 30 && x.h > now) { rows += nowRow(); nowDone = true; }
      const past = x.h + x.d <= now, isNow = x.h <= now && x.h + x.d > now, fl = M.flashed('s:' + x.id) || M.flashed('c:' + x.id);
      const tap = iso === TODAY ? (x.session ? `data-action="session.toggle" data-id="${x.id}"` : `data-action="sched.toggle" data-id="${x.id}"`) : `data-action="cal.task" data-date="${iso}" data-id="${x.id}"`;
      const g = x.kind === 'task' || x.session ? `<button class="ag-g ag-tap" ${tap} aria-label="Mark done">${x.kind === 'task' ? boxIc(x.done, fl) : `<span class="${cx('ag-loop', x.done && 'done')}">${U.glyph('habit', 12)}</span>`}</button>` : `<span class="ag-g">${U.glyph(x.kind, 11)}</span>`;
      const open = x.routine && iso === TODAY ? `data-sheet="routine" data-id="${x.routine}"` : iso === TODAY && S().schedule.includes(x) ? `data-sheet="item" data-id="${x.id}"` : `data-sheet="cal-item" data-date="${iso}" data-id="${x.id}"`;
      const state = x.done ? `<span class="pencil ag-st">done</span>` : isNow ? `<span class="pencil ag-st now-left">${M.fmtDur(x.h + x.d - now)} left</span>` : past && iso < TODAY && x.kind === 'habit' && x.session ? '<span class="ag-skip">skipped</span>' : iso > TODAY && x.kind === 'habit' ? '' : '';
      rows += `<div class="${cx('ag-row', fresh && 'ink', past && 'past', isNow && 'now', x.done && 'struck', fl && 'land')}" style="${fresh ? `animation-delay:${(0.1 + i * 0.05).toFixed(2)}s` : ''}"><span class="ag-time">${M.fmtH(x.h, true)}<small>${x.d >= 0.75 ? '–' + M.fmtH(x.h + x.d, true) : ''}</small></span>${g}<span class="ag-b" ${open}><span class="ag-t">${esc(x.title)}</span><span class="ag-s">${esc(x.sub || '')}</span></span>${state}</div>`;
    });
    if (!nowDone && now >= 0 && now < 30 && iso === TODAY) rows += nowRow();
    { const ut = tasksOn(iso).filter((t) => !t.moved); if (ut.length) rows = `<div class="ag-ut"><span class="k ag-utk">Any time</span>${ut.map((t) => `<div class="${cx('ag-row', t.done && 'struck', M.flashed('c:' + t.id) && 'land')}"><button class="ag-g ag-tap" data-action="${t.live ? 'task.toggle' : 'cal.task'}" data-id="${t.id}" data-date="${iso}" aria-label="Mark done">${boxIc(t.done, M.flashed('c:' + t.id) || M.flashed('t:' + t.id))}</button><span class="ag-b" data-sheet="cal-item" data-date="${iso}" data-id="${t.id}"><span class="ag-t">${esc(t.title)}</span></span></div>`).join('')}</div>` + rows; }
    const notes = miraNotes(iso).filter((n) => n.clash);
    return `<div class="agenda">${band ? `<div class="ag-band">${U.glyph('event', 9)} ${esc(band.title)} · ${M.fmtH(band.h)}–${M.fmtH(band.h + band.d)}</div>` : ''}${rows || '<p class="cal-empty hand">nothing on the calendar</p>'}${notes.map((n) => `<div class="ag-note ${fresh ? 'write' : ''}">${U.pencil(n.t, { arrow: true })}</div>`).join('')}</div>`;
  }
  function journal(ctx, iso) {
    const pg = pageOn(iso); if (!pg) return '';
    const lh = ctx.isPhone ? 44 : 50;
    return `<div class="cal-paper paper">${ctx.isPhone ? '' : '<span class="holes"><i></i><i></i><i></i></span>'}<div class="pl-line pl-head" style="height:${lh + 6}px"><div class="pl-ink"><span class="pl-hand pl-date-h">${pg.label}</span><span class="pl-hand pl-sub">· ${esc(pg.head)}</span></div></div>${pg.lines.map((l, i) => `<div class="pl-line" style="height:${lh}px"><div class="pl-ink ${ctx.fresh ? 'write' : ''}" style="${ctx.fresh ? `animation-delay:${0.1 + i * 0.1}s` : ''}"><span class="pl-hand hl">${esc(l.t)}</span><span class="pl-to">→ ${esc(l.to)}</span>${l.done ? `<span class="pl-chk">${U.icon('check', 14)}</span>` : ''}</div></div>`).join('')}<div class="pl-line" style="height:${lh}px"><div class="pl-ink"></div></div></div><p class="cal-foot"><button class="btn-link" data-action="${iso === TODAY ? 'today.planner' : 'cal.toNotebook'}">Open in Notebook →</button></p>`;
  }
  function mainCard(ctx, iso, v) {
    const cnt = iso === TODAY && M.sel ? M.sel.counts.today() : null;
    const nE = cnt ? cnt.events : itemsOn(iso).filter((x) => x.kind === 'event' && !x.band).length, nT = cnt ? cnt.tasks : tasksOn(iso).length + itemsOn(iso).filter((x) => x.kind === 'task').length;
    const t = v === 'journal' ? 'Journal' : v === 'time' ? 'Schedule' : 'Agenda';
    const hp = ctx.isPhone ? { hpx: 40, margin: false, gutter: 42, compact: true, fold: iso === TODAY } : ctx.isPadP ? { hpx: 42, marginW: 110, gutter: 52 } : { hpx: 42, marginW: 124 };
    const body = v === 'journal' ? journal(ctx, iso) : v === 'time' ? dayTimeline(ctx, iso, hp) : agenda(ctx, iso);
    if (v === 'journal') return `<div class="cal-journal">${body}</div>`;
    return `<section class="card cal-main">${U.head(t, [nE + spansOn(iso).length ? `${nE + spansOn(iso).length} event${nE + spansOn(iso).length === 1 ? '' : 's'}` : '', nT ? `${nT} task${nT === 1 ? '' : 's'}` : ''].filter(Boolean).join(' · '), U.btn('', { sheet: 'add', kind: 'link', icon: 'plus', title: 'Add', data: { kind: 'event', date: iso } }))}${strip(iso)}${body}</section>`;
  }
  /** Past: what was planned next to what was done */
  function plannedDone(ctx, iso) {
    const ts = tasksOn(iso), timedT = itemsOn(iso).filter((x) => x.kind === 'task');
    const all = ts.concat(timedT.map((x) => ({ id: x.id, title: x.title, done: x.done, doneAt: x.doneAt, timed: M.fmtH(x.h, true) })));
    const done = all.filter((t) => t.done);
    const hab = S().habits.map((hb) => habitOn(hb, iso)).filter((x) => x && x.st !== 'none');
    const pct = all.length ? done.length / all.length : 0;
    const left = all.map((t, i) => `<div class="${cx('pd-row', t.moved && 'moved', ctx.fresh && 'ink')}" style="${ctx.fresh ? `animation-delay:${0.1 + i * 0.06}s` : ''}">${U.glyph('task', 10)}<span class="pd-t">${esc(t.title)}</span>${t.timed ? `<span class="pd-m">${t.timed}</span>` : ''}${t.moved ? `<span class="pd-mv">${U.icon('undo', 11)} moved to ${t.moved === 'today' ? 'Today' : 'Anytime'}</span>` : ''}</div>`).join('') || '<p class="cal-empty">nothing was planned</p>';
    const right = done.map((t, i) => `<div class="${cx('pd-row', 'done', ctx.fresh && 'ink')}" style="${ctx.fresh ? `animation-delay:${0.3 + i * 0.08}s` : ''}"><span class="pd-ck">${U.icon('check', 12)}</span><span class="pd-t">${esc(t.title)}</span><span class="pd-m pencil">${esc(t.doneAt || '')}</span></div>`).join('') || '<p class="cal-empty">nothing checked off</p>';
    return `<section class="card cal-pd">${U.head('Planned and done', `${done.length} of ${all.length} done · ${hab.filter((h) => h.st === 'done').length} of ${hab.length} habits`)}<div class="pd-meter">${bar(pct, { cls: ctx.fresh ? 'grow' : '' })}</div><div class="pd-cols"><div><span class="k">Planned</span>${left}</div><div><span class="k">Done</span>${right}</div></div></section>`;
  }
  function futureTasks(ctx, iso) {
    const ts = tasksOn(iso), dl = deadlinesOn(iso).filter((x) => !ts.some((t) => t.title === x.title)), near = iso > add(TODAY, 30) ? DL().filter((d) => Math.abs(diff(iso, d.date)) <= 10 && d.date !== iso) : [];
    const rows = ts.map((t) => `<div class="${cx('trow', t.done && 'done', M.flashed('c:' + t.id) && 'land')}">${U.check(t.done, { action: t.live ? 'task.toggle' : 'cal.task', data: { id: t.id, date: iso }, flash: M.flashed('t:' + t.id) || M.flashed('c:' + t.id) })}<div class="trow-b" data-sheet="cal-item" data-id="${t.id}" data-date="${iso}"><span class="trow-t"><span class="trow-title">${esc(t.title)}</span>${t.due ? U.chip('due', { kind: 'due' }) : t.fromAny ? U.chip('planned') : ''}</span></div></div>`).join('');
    const dls = dl.concat(near).filter((d) => !d.ptask).map((d) => `<div class="dl-row"><span class="dl-t">${esc(d.ms ? `${projT(d.project)}: ${d.title}` : projT(d.project) || d.title)}</span><span class="pencil pl-due">due${d.kind === 'hard' && !d.ms ? ' · hard' : ''}${d.date !== iso ? ' ' + md(d.date) : ''}</span></div>`).join('');
    return `<section class="card">${U.head('Due', ts.length ? `${ts.length} task${ts.length > 1 ? 's' : ''}` : '', U.btn('+ Add', { sheet: 'add', kind: 'link', data: { kind: 'task', date: iso } }))}<div class="tlist">${rows}</div><form class="cal-addf" data-submit="cal.addTask"><input type="hidden" name="date" value="${iso}"/><span class="cal-addp">${U.icon('plus', 14)}</span><input class="cal-addi" name="t" placeholder="add to ${WD[dow(iso)]}…" autocomplete="off"/></form>${dls ? `<div class="dl-list">${dl.length ? '' : '<span class="k">Coming up</span>'}${dls}</div>` : ''}</section>`;
  }
  /** free stretches of at least an hour: outside work on workdays, the whole waking day when away */
  function freeGaps(iso) {
    const all = itemsOn(iso), band = all.find((x) => x.band), away = C().spans.some((x) => x.away && x.from <= iso && x.to >= iso);
    const busy = all.filter((x) => !x.band && x.kind !== 'routine').map((x) => [x.h, x.h + x.d]);
    if (band) busy.push([band.h, band.h + band.d]);
    busy.sort((p, q) => p[0] - q[0]);
    let cur = 8; const gaps = [];
    busy.forEach(([a, b]) => { if (b <= cur) return; if (a - cur >= 1) gaps.push([cur, Math.min(a, 22)]); cur = Math.max(cur, b); });
    if (22 - cur >= 1) gaps.push([cur, 22]);
    return { gaps: gaps.filter(([a, b]) => b - a >= 1), away };
  }
  function planRoom(ctx, iso) {
    const s = S(), any = s.anytime.filter((a) => !a.done), ib = s.inbox, fg = freeGaps(iso);
    if (fg.away) return '';
    const row = (a, src) => `<div class="cpr-row"><span class="cpr-t">${esc(a.title || a.text)}</span><button class="btn btn-sm btn-soft" data-action="cal.plan" data-id="${a.id}" data-src="${src}" data-date="${iso}">${U.icon('plus', 12)}<span>${WSH[dow(iso)]}</span></button></div>`;
    const meta = fg.gaps.slice(0, 3).map(([a, b]) => `${M.fmtH(a, true)}–${M.fmtH(b, true)}`).join(', ');
    return `<section class="card cal-plan">${U.head('Free time', meta)}<div class="cpr-grid"><div><span class="k">Anytime · ${any.length}</span>${any.slice(0, 5).map((a) => row(a, 'any')).join('')}${any.length > 5 ? `<button class="more" data-route="/vision/anytime">+${any.length - 5} more</button>` : ''}</div>${ib.length ? `<div><span class="k">Inbox · ${ib.length}</span>${ib.slice(0, 5).map((a) => row(a, 'inbox')).join('')}${ib.length > 5 ? `<button class="more" data-route="/inbox">+${ib.length - 5} more</button>` : ''}</div>` : ''}</div></section>`;
  }

  function habitsDay(ctx, iso) {
    const fut = iso > TODAY, sn = snapOn(iso);
    const meta = iso === TODAY ? '' : fut ? '' : sn && sn.none ? '—' : '';
    return `<section class="card cal-habits">${U.head('Habits', meta, U.btn('All', { route: '/vision/habits', kind: 'link' }))}${habitGrid(ctx, 'day', iso)}</section>`;
  }

  function snapCard(ctx, iso) {
    if (iso === TODAY) return `<section class="card trk-card">${U.head('Trackers', '')}${U.trackers(ctx, { cols: 2, only: ['mood', 'water', 'steps'], add: false })}</section>`;
    const sn = snapOn(iso); if (!sn) return '';
    if (sn.none) return `<section class="card snap none">${U.head('Trackers')}<p class="cal-empty">—</p></section>`;
    const m = M.MOODS.find((x) => x.id === sn.mood) || M.MOODS[6];
    const sp = Math.min(1, sn.steps / 15000), wp = sn.water / 8;
    return `<section class="card snap">${U.head('Trackers')}<div class="snap-g"><div class="sn sn-mood">${U.moodFace(m.id, 46)}<span><span class="k">Mood</span><b class="ttl">${m.label}</b></span></div><div class="sn sn-water"><span class="sn-glass"><i style="height:${(wp * 100).toFixed(0)}%"></i></span><span><span class="k" style="color:#5E97E0">Water</span><b class="num">${sn.water}<small> of 8</small></b></span></div><div class="sn sn-steps"><span class="k" style="color:#E06A9B">Steps</span><b class="num">${sn.steps.toLocaleString()}</b><span class="sn-bar"><i style="width:${(sp * 100).toFixed(0)}%"></i></span></div><div class="sn sn-sleep"><span class="k" style="color:#8776C9">Sleep</span><b class="num">${sn.sleep}</b></div></div></section>`;
  }
  function notesCard(ctx, iso) {
    const ns = notesOn(iso); if (!ns.length) return '';
    return `<section class="card">${U.head('Written this day', ns.length + ' note' + (ns.length > 1 ? 's' : ''))}${ns.map((n) => `<button class="cal-note" data-route="/library/note" data-p-id="${n.id}"><span class="k">${esc(n.topic)}</span><span class="ttl">${esc(n.title)}</span><span class="hand">${esc(n.text)}</span></button>`).join('')}</section>`;
  }
  /** what she wrote that day: page excerpt (serif) linking to Journal, plus filed notes */
  function writtenCard(ctx, iso) {
    const pg = pageOn(iso), ns = notesOn(iso); if (!pg && !ns.length) return '';
    const lines = pg ? pg.lines.slice(0, 3).map((l) => `<div class="wr-l">${esc(l.t.replace(/[!?]+$/, ''))}</div>`).join('') : '';
    return `<section class="card cal-written">${U.head('Written', pg ? esc(pg.head) : '', pg ? `<button class="btn-link" data-action="cal.openJournal" data-date="${iso}">Journal →</button>` : '')}${lines}${pg && pg.lines.length > 3 ? `<button class="more" data-action="cal.openJournal" data-date="${iso}">+${pg.lines.length - 3} more</button>` : ''}${ns.map((n) => `<button class="cal-note" data-route="/library/note" data-p-id="${n.id}"><span class="k">${esc(n.topic)}</span><span class="ttl">${esc(n.title)}</span></button>`).join('')}</section>`;
  }
  function renderDay(ctx) {
    const iso = dateOf(ctx, 'day'), v = curView('day', iso), past = iso < TODAY, isT = iso === TODAY, ph = ctx.isPhone;
    const plan = isT && ctx.phase === 'pm' ? `<button class="btn-link cal-plantm" data-route="/calendar/day" data-p-date="${add(TODAY, 1)}">Plan tomorrow →</button>` : '';
    const side1 = isT ? '' : past ? plannedDone(ctx, iso) : futureTasks(ctx, iso);
    const side2 = !isT && !past ? planRoom(ctx, iso) : '';
    const hab = habitsDay(ctx, iso), snap = isT ? '' : snapCard(ctx, iso), wr = writtenCard(ctx, iso);
    const links = isT ? `<section class="card cal-links"><button class="cl-row" data-route="/today"><span class="ttl">Open Today</span><span class="meta">tasks, rituals, trackers</span>${U.icon('chevR', 14)}</button><button class="cl-row" data-route="/calendar/day" data-p-date="${add(TODAY, 1)}"><span class="ttl">Plan tomorrow</span><span class="meta">${dayShort(add(TODAY, 1))}</span>${U.icon('chevR', 14)}</button></section>` : '';
    if (ph) {
      const pv = phView('day', iso);
      const body = pv === 'todo' ? (isT ? U.tasksCard(ctx) : side1 + side2) : pv === 'habits' ? hab + snap : mainCard(ctx, iso, pv) + (plan ? `<div class="cal-todaylink">${plan}</div>` : '');
      return head(ctx, 'day', iso) + `<div class="ph-sec" data-key="${pv}">${body}</div>`;
    }
    const H = head(ctx, 'day', iso, plan);
    if (ctx.isMac) {
      if (isT) return H + `<div class="cal-g3"><div class="col">${mainCard(ctx, iso, v)}</div><div class="col">${hab}</div><div class="col">${links}${wr}</div></div>`;
      return H + `<div class="cal-g3"><div class="col">${mainCard(ctx, iso, v)}</div><div class="col">${side1}${side2}</div><div class="col">${hab}${wr}${snap}</div></div>`;
    }
    return H + `<div class="cal-g2 ${ctx.isPadP ? 'p' : ''}"><div class="col">${mainCard(ctx, iso, v)}</div><div class="col">${links}${side1}${hab}${wr}${snap}${side2}</div></div>`;
  }


  /* ================================================================ WEEK */
  const H0 = 7, H1 = 23;
  function lanes(items) {
    const it = items.slice().sort((a, b) => a.h - b.h), ends = [];
    it.forEach((x) => { let l = ends.findIndex((e) => e <= x.h + 0.01); if (l < 0) { l = ends.length; ends.push(0); } ends[l] = x.h + x.d; x._lane = l; });
    it.forEach((x) => { x._n = it.filter((y) => y.h < x.h + x.d && y.h + y.d > x.h).reduce((m, y) => Math.max(m, y._lane + 1), x._lane + 1); });
    return it;
  }
  function weekGrid(ctx, iso, o) {
    const days = (o && o.days) || weekDays(iso), N = days.length, L = days[N - 1], hpx = ctx.isPadP || ctx.isPhone ? 44 : 52, H = (H1 - H0) * hpx, fresh = ctx.fresh, colW = ctx.isMac ? 184 : ctx.isPadL ? 138 : ctx.isPhone ? 96 : 100;
    const headRow = days.map((d) => `<button class="${cx('wk-dh', d === TODAY && 'today', d < TODAY && 'past')}" data-route="/calendar/day" data-p-date="${d}"><span>${WSH[dow(d)]}</span><b class="num">${Dd(d)}</b></button>`).join('');
    // all-day strip: spans placed across columns
    const spans = C().spans.filter((x) => x.to >= days[0] && x.from <= L && visible(x));
    const singles = []; days.forEach((d, i) => allDayOn(d).filter((x) => !x.span).forEach((x) => singles.push([i, x])));
    const allday = spans.map((x) => { const a = Math.max(0, diff(days[0], x.from)), b = Math.min(N - 1, diff(days[0], x.to)); return `<span class="wk-span ${x.from < days[0] ? 'cont-l' : ''} ${x.to > L ? 'cont-r' : ''}" style="grid-column:${a + 1}/${b + 2}">${esc(x.title)}${x.to > L && !ctx.isPhone ? ` <em>continues to ${md(x.to)} →</em>` : ''}</span>`; }).join('') + singles.map(([i, x]) => `<span class="wk-span plain" style="grid-column:${i + 1}/${i + 2}">${esc(x.title)}</span>`).join('');
    const untimed = days.map((d) => {
      const ts = tasksOn(d).filter((t) => !t.moved), open = ts.filter((t) => !t.done), done = ts.length - open.length;
      const dls = deadlinesOn(d).filter((x) => !ts.some((t) => t.title === x.title));
      const cl = miraNotes(d).find((n) => n.clash);
      return `<div class="wk-ut ${d === TODAY ? 'today' : ''}" data-drop="day" data-date="${d}">${dls.map((x) => `<span class="wk-dl ${x.kind}" title="${dlLabel(x)}"><i></i>${esc(x.title)}</span>`).join('')}${open.slice(0, 3).map((t) => `<span class="${cx('wk-chip', M.flashed('c:' + t.id) && 'land')}" draggable="true" data-drag="task" data-id="${t.id}" data-date="${d}" data-sheet="cal-item" title="${esc(t.title)}">${esc(t.title)}</span>`).join('')}${open.length > 3 ? `<button class="more" data-route="/calendar/day" data-p-date="${d}">+${open.length - 3} more</button>` : ''}${done ? `<button class="wk-done" data-route="/calendar/day" data-p-date="${d}">${U.icon('check', 11)} ${done} done</button>` : ''}</div>`;
    }).join('');
    const hours = Array.from({ length: H1 - H0 + 1 }, (_, i) => { const hr = H0 + i; return `<div class="wk-hr" style="top:${i * hpx}px"><span>${((hr + 11) % 12) + 1}<small>${hr < 12 ? 'AM' : 'PM'}</small></span></div>`; }).join('');
    const now = ctx.now;
    const cols = days.map((d, ci) => {
      const its = itemsOn(d), band = its.find((x) => x.band), list = lanes(its.filter((x) => !x.band && x.kind !== 'routine' && x.h >= H0));
      const past = d < TODAY, isT = d === TODAY;
      const blocks = list.map((x, j) => {
        const nextH = Math.min(H1, ...list.filter((y) => y !== x && y.h > x.h + 0.01).map((y) => y.h)), room = (nextH - x.h) * hpx - 3, top = (x.h - H0) * hpx, ht = Math.max(x.d * hpx - 2, x._n > 1 ? 40 : Math.min(colW < 130 ? 52 : 38, Math.max(room, 22))), fin = past || (isT && x.h + x.d <= now) || x.done, isNow = isT && x.h <= now && x.h + x.d > now;
        const fill = isNow ? ((now - x.h) / x.d * 100).toFixed(0) : fin ? 100 : 0;
        const side = true, w = 100 / x._n, fl = M.flashed('c:' + x.id) || M.flashed('s:' + x.id);
        return `<div class="${cx('wk-b', fin && 'fin', isNow && 'now', x.done && 'struck', x.kind === 'task' && 'task', fresh && 'ink', fl && 'land', ht < 30 && 'short', x._n > 1 && !side && 'stack')}" title="${esc(x.title)} · ${M.fmtH(x.h, true)}" draggable="true" data-drag="block" data-id="${x.id}" data-date="${d}" data-sheet="${isT && S().schedule.includes(x) ? 'item' : 'cal-item'}" style="top:${top}px;height:${ht}px;${side ? `left:calc(${x._lane * w}% + 3px);width:calc(${w}% - 6px)` : `left:${3 + x._lane * 18}px;right:3px;z-index:${3 + x._lane}`}${fresh ? `;animation-delay:${(0.05 + ci * 0.05 + j * 0.03).toFixed(2)}s` : ''}"><span class="wk-br"><i style="height:${fill}%"></i></span><span class="wk-bt">${x.kind === 'task' ? U.glyph('task', 8) : x.session || x.kind === 'habit' ? U.glyph('habit', 8) : ''}${esc(x.title)}</span>${((colW >= 130 && ht >= 36) || ht >= 50) && !(x._n > 1 && ht < 50) ? `<span class="wk-bs">${M.fmtH(x.h)}${x.d >= 1 ? '–' + M.fmtH(x.h + x.d) : ''}</span>` : ''}</div>`;
      }).join('');
      const bandH = band ? `<div class="wk-band" style="top:${(band.h - H0) * hpx}px;height:${band.d * hpx}px">${ci === 0 || (ci > 0 && !itemsOn(days[ci - 1]).some((y) => y.band)) ? `<span>${esc(band.title)}</span>` : ''}</div>` : '';
      const cln = miraNotes(d).find((n) => n.clash), clash = cln ? `<span class="wk-clash ${fresh ? 'write' : ''}" style="top:${(cln.h - H0) * hpx + Math.max(40, 0.5 * hpx) + 2}px">${U.pencil('clash', { size: 15 })}</span>` : '';
      const nowL = isT && now >= H0 && now < H1 ? `<div class="wk-now" style="top:${(now - H0) * hpx}px"><span class="sch-bead"></span></div>` : '';
      return `<div class="${cx('wk-col', isT && 'today', past && 'past')}" data-drop="time" data-date="${d}" data-hpx="${hpx}">${bandH}${blocks}${clash}${nowL}</div>`;
    }).join('');
    const gc = `grid-template-columns:${ctx.isPhone ? 40 : 52}px repeat(${N}, minmax(0, 1fr))`, gc2 = `grid-template-columns:repeat(${N}, minmax(0, 1fr))`;
    return `<section class="card wk-card ${N < 7 ? 'wk-n' : ''}"><div class="wk-grid" style="${gc}"><div class="wk-gut"></div>${headRow}<div class="wk-lab">all day</div><div class="wk-allday" style="${gc2}">${allday}</div><div class="wk-lab">no time</div>${untimed}<div class="wk-body" style="height:${H}px;${gc}"><div class="wk-hours">${hours}</div><div class="wk-cols" style="${gc2}">${cols}</div></div></div></section>`;
  }
  function dayList(ctx, d, o) {
    const pg = pageOn(d), its = itemsOn(d).filter((x) => !x.band && x.kind !== 'routine').sort((a, b) => a.h - b.h), ts = tasksOn(d), isT = d === TODAY, past = d < TODAY;
    const fromPg = {}; (pg ? pg.lines : []).forEach((l) => { if (l.item) fromPg[l.item] = l.t; });
    const loose = (pg ? pg.lines : []).filter((l) => !l.item);
    const rows = [];
    allDayOn(d).forEach((x) => rows.push(x.span ? `<div class="pl-r pl-ad" data-sheet="cal-span" data-id="${x.span.id}" data-date="${d}"><span class="pl-rt">${esc(x.title)}</span><span class="pl-rm">day ${diff(x.span.from, d) + 1} of ${diff(x.span.from, x.span.to) + 1}</span></div>` : `<div class="pl-r pl-ad plain"><span class="pl-rt">${esc(x.title)}</span></div>`));
    deadlinesOn(d).filter((x) => !ts.some((t) => t.title === x.title) && !x.ptask).forEach((x) => rows.push(`<div class="pl-r dl"><span class="pl-rt">${esc(x.ms ? `${projT(x.project)}: ${x.title}` : projT(x.project) || x.title)}</span><span class="pencil pl-due">due${x.kind === 'hard' && !x.ms ? ' · hard' : ''}</span></div>`));
    ts.forEach((t) => rows.push(`<div class="${cx('pl-r', t.done && 'done', t.moved && 'moved', M.flashed('c:' + t.id) && 'land')}">${t.moved ? `<span class="pl-mv">${U.icon('undo', 11)}</span>` : U.check(t.done, { action: t.live ? 'task.toggle' : 'cal.task', data: { id: t.id, date: d }, size: 16, flash: M.flashed('t:' + t.id) || M.flashed('c:' + t.id) })}<span class="${'pl-rt'}" data-sheet="cal-item" data-id="${t.id}" data-date="${d}">${esc(t.title)}</span>${t.moved ? `<span class="pl-rm">moved to ${t.moved === 'today' ? 'Today' : 'Anytime'}</span>` : ''}</div>`));
    its.forEach((x) => { const fin = past || (isT && x.h + x.d <= ctx.now), now = isT && x.h <= ctx.now && x.h + x.d > ctx.now; rows.push(`<div class="${cx('pl-r', fin && 'fin', now && 'now', x.done && 'done')}"><span class="pl-rtime">${M.fmtH(x.h)}</span><span class="${'pl-rt'}">${esc(x.title)}</span>${now ? '<span class="pencil pl-nowp">now</span>' : ''}</div>`); });
    loose.forEach((l) => rows.push(`<div class="pl-r wrote"><span class="pl-pen">${U.icon('pencil', 11)}</span><span class="pl-rt">${esc(l.t.replace(/[!?]+$/, ''))}</span></div>`));
    const max = (o && o.max) || 7;
    return `<section class="${cx('card', 'pl-day', isT && 'today', past && 'past')}"><header class="pl-dh" data-route="/calendar/day" data-p-date="${d}"><span class="k">${WSH[dow(d)]}</span><b class="num">${Dd(d)}</b>${isT ? U.chip('today', { kind: 'due' }) : ''}${pg ? `<span class="pl-wrote">${U.icon('pencil', 11)} wrote</span>` : ''}</header>${rows.slice(0, max).join('') || '<p class="cal-empty hand">open</p>'}${rows.length > max ? `<button class="more" data-route="/calendar/day" data-p-date="${d}">+${rows.length - max} more</button>` : ''}</section>`;
  }
  const weekList = (ctx, iso) => `<div class="wk-list">${weekDays(iso).map((d) => dayList(ctx, d)).join('')}${weekNoteCard(ctx, iso)}</div>`;
  function weekNoteCard(ctx, iso) {
    const wp = C().weekPage[wkStart(iso)] || C().weekPage[add(wkStart(iso), 1)];
    if (!wp) return '';
    return `<section class="card pl-day wk-note"><header class="pl-dh"><span class="k">Week page</span><span class="pl-wrote">${U.icon('pencil', 11)} wrote</span></header>${wp.lines.map((l) => `<div class="pl-r wrote"><span class="pl-rt">${esc(l)}</span></div>`).join('')}</section>`;
  }
  function weekSpread(ctx, iso) {
    const days = weekDays(iso), wp = C().weekPage[days[0]] || C().weekPage[add(days[0], 1)];
    const any = days.some(pageOn) || wp;
    if (!any) return `<section class="card"><p class="cal-empty hand">Nothing written this week.</p></section>`;
    const dayBlock = (d, i) => { const pg = pageOn(d); return `<div class="sp-day ${d === TODAY ? 'today' : ''}"><button class="sp-dh hand" data-route="/calendar/day" data-p-date="${d}">${WSH[dow(d)].toLowerCase()} ${Dd(d)}${pg ? ` <em>· ${esc(pg.head)}</em>` : ''}</button>${pg ? pg.lines.slice(0, 5).map((l, j) => `<div class="sp-l hand ${ctx.fresh ? 'write' : ''}" style="${ctx.fresh ? `animation-delay:${0.2 + i * 0.15 + j * 0.08}s` : ''}">${esc(l.t)}${l.done ? ` <span class="pl-chk">${U.icon('check', 12)}</span>` : ''}</div>`).join('') + (pg.lines.length > 5 ? `<button class="more" data-route="/calendar/day" data-p-date="${d}">+${pg.lines.length - 5} more lines</button>` : '') : '<div class="sp-l blank"></div>'}</div>`; };
    const left = (wp ? `<div class="sp-wk"><span class="sp-wh hand">${esc(wp.head)}</span>${wp.lines.map((l) => `<div class="sp-l hand">${esc(l)}</div>`).join('')}</div>` : '') + days.slice(0, 3).map(dayBlock).join('');
    const right = days.slice(3).map((d, i) => dayBlock(d, i + 3)).join('');
    return `<div class="spread"><div class="sp-page l">${left}</div><div class="sp-gutter"></div><div class="sp-page r">${right}</div></div>`;
  }
  function weekProgress(ctx, iso, o) {
    const s = S(), days = weekDays(iso), upto = days.filter((d) => d <= TODAY), fresh = ctx.fresh;
    const isCur = days.includes(TODAY);
    const moods = days.map((d) => { const m = d === TODAY ? s.trackers.mood : (snapOn(d) || {}).mood; return `<span class="wm ${d === TODAY ? 'today' : ''}">${m ? U.moodFace(m, ctx.isPhone ? 30 : 34) : '<i class="wm-empty"></i>'}<em>${WSH[dow(d)][0]}</em></span>`; }).join('');
    const stepsV = days.map((d) => d === TODAY ? s.trackers.steps : (snapOn(d) || {}).steps || 0), mx = 18000;
    const steps = days.map((d, i) => `<span class="ws ${d === TODAY ? 'today' : ''}"><i style="height:${(stepsV[i] / mx * 100).toFixed(0)}%"></i><em>${WSH[dow(d)][0]}</em></span>`).join('');
    const cols = (o && o.cols) || 3;
    const habSec = o && o.noHabits ? '' : `<section class="card wk-hab">${U.head('Habits this week', '', U.btn('All', { route: '/vision/habits', kind: 'link' }))}${habitGrid(ctx, 'week', iso)}</section>`;
    return `${habSec}<div class="wk-prog" style="--pc:${cols === 1 ? 1 : 2}">${focusCard(ctx, 'Focus this week')}<section class="card wk-wid">${U.head('This week')}<div class="wm-row">${moods}</div><div class="ws-row"><span class="k" style="color:#E06A9B">Steps</span><div class="ws-bars ${fresh ? 'grow' : ''}">${steps}<span class="ws-goal" style="bottom:${(15000 / mx * 100).toFixed(0)}%"></span></div></div>${U.tracker('countdown', ctx)}</section></div>`;
  }
  function resetSection(ctx, iso) {
    const c = C(), days = weekDays(iso); if (!days.includes(TODAY)) return '';
    const rd = c.resetDay, isDay = dow(TODAY) === rd || days.some((d) => d <= TODAY && dow(d) === rd);
    const steps = ['Look back', 'Move what\u2019s open', 'Check focus', 'Plan the week'];
    if (c.resetDone) return `<div class="reset-done">${U.icon('check', 13)} Weekly reset done · see you ${WD[rd]}</div>`;
    if (!isDay || c.resetDismissed) return `<div class="reset-quiet">${U.icon('loop', 13)}<span>Weekly reset · ${WD[rd]}</span><button class="btn-link" data-sheet="weekly-reset">Start early</button></div>`;
    const st = M.view.resetStep || 0;
    return `<section class="card reset-pin ${ctx.fresh ? 'rise' : ''}"><div class="rp-glow"></div><header class="card-h"><h3 class="ttl">Weekly reset</h3><span class="card-h-r">${U.btn('', { action: 'reset.dismiss', icon: 'close', kind: 'link', title: 'Dismiss' })}</span></header><div class="rp-steps">${steps.map((t, i) => `<span class="${cx('rp-s', i < st && 'done', i === st && 'cur')}"><b class="num">${i + 1}</b>${t}</span>`).join('')}</div><div class="rp-acts">${U.btn(st ? 'Continue' : 'Start the reset', { sheet: 'weekly-reset', kind: 'dark' })}<span class="pencil">${s2(ctx)}</span></div></section>`;
  }
  const s2 = () => { const open = S().tasks.filter((t) => !t.done).length; return `${open} open · inbox to sort`; };
  function phoneStrip(ctx, iso, sel, range) {
    return `<div class="wk-strip">${weekDays(iso).map((d) => { const n = itemsOn(d).filter((x) => !x.band && x.kind !== 'routine').length + tasksOn(d).length; return `<button class="${cx('wks', (range ? range.includes(d) : d === sel) && 'on', range && range[0] === d && 'ra', range && range[range.length - 1] === d && 'rb', d === TODAY && 'today', d < TODAY && 'past')}" data-action="cal.phDay" data-date="${d}" data-drop="day"><span>${WSH[dow(d)][0]}</span><b class="num">${Dd(d)}</b><i class="wks-dots">${'<em></em>'.repeat(Math.min(4, n))}</i></button>`; }).join('')}</div>`;
  }
  function tray(ctx, iso, o) {
    const s = S(), open = M.view.calTray, any = s.anytime.filter((a) => !a.done), inline = o && o.inline;
    if (inline && ctx.isPhone && !open) return '';
    const chip = (a, src) => `<span class="tr-chip" draggable="true" data-drag="${src}" data-id="${a.id}"><span>${esc(a.title || a.text)}</span><button class="tr-mv" data-sheet="cal-move" data-id="${a.id}" data-src="${src}" data-date="${iso}">Move to</button></span>`;
    return `<div class="${cx('tray', open && 'open', inline && 'inline')}"><button class="tray-h" data-action="cal.tray"><span class="tray-grab"></span><span class="ttl">Anytime · ${any.length}</span><span class="ttl">Inbox · ${s.inbox.length}</span><span class="meta">${ctx.touch ? '' : ''}</span><span class="any-chev ${open ? '' : 'up'}">${U.icon('chev', 15)}</span></button>${open ? `<div class="tray-b"><div class="tray-row"><span class="k">Anytime</span>${any.slice(0, ctx.isPhone ? 4 : 9).map((a) => chip(a, 'any')).join('')}${any.length > (ctx.isPhone ? 4 : 9) ? `<button class="more" data-route="/vision/anytime">+${any.length - (ctx.isPhone ? 4 : 9)} more</button>` : ''}</div>${s.inbox.length ? `<div class="tray-row"><span class="k">Inbox</span>${s.inbox.slice(0, ctx.isPhone ? 3 : 8).map((a) => chip(a, 'inbox')).join('')}${s.inbox.length > (ctx.isPhone ? 3 : 8) ? `<button class="more" data-route="/inbox">+${s.inbox.length - (ctx.isPhone ? 3 : 8)} more</button>` : ''}</div>` : ''}</div>` : ''}</div>`;
  }
  function renderWeek(ctx) {
    const iso = dateOf(ctx, 'week'), v = curView('week', iso), days = weekDays(iso);
    if (ctx.isPhone) {
      const pv = phView('week', iso);
      const sel = M.view.calWeekDay && days.includes(M.view.calWeekDay) ? M.view.calWeekDay : days.includes(iso) ? iso : days.includes(TODAY) ? TODAY : days[0];
      const nA = S().anytime.filter((a) => !a.done).length, nI = S().inbox.length;
      const trayBtn = `<button class="${cx('cal-traybtn', M.view.calTray && 'on')}" data-action="cal.tray">Anytime ${nA} · Inbox ${nI}${U.icon(M.view.calTray ? 'chev' : 'chevR', 12)}</button>`;
      let body;
      if (pv === 'list') body = `<div class="wk-ph-day">${trayBtn}</div>` + tray(ctx, iso, { inline: true }) + `<div class="wk-plist">${days.map((d) => dayList(ctx, d, { max: 4 })).join('')}</div>`;
      else if (pv === 'time') { const i0 = Math.min(Math.max(0, days.indexOf(sel)), 4), three = days.slice(i0, i0 + 3); body = phoneStrip(ctx, iso, sel, three) + weekGrid(ctx, iso, { days: three }); }
      else if (pv === 'journal') body = phoneStrip(ctx, iso, sel) + (pageOn(sel) ? journal(ctx, sel) : `<p class="cal-empty hand">nothing written on ${WD[dow(sel)]}</p>`);
      else if (pv === 'habits') body = `<section class="card wk-hab">${U.head('Habits this week', '', U.btn('All', { route: '/vision/habits', kind: 'link' }))}${habitGrid(ctx, 'week', iso)}</section>`;
      else body = resetSection(ctx, iso) + weekProgress(ctx, iso, { cols: 1, noHabits: true });
      return head(ctx, 'week', iso) + `<div class="ph-sec" data-key="${pv}">${body}</div>`;
    }
    const main = v === 'time' ? weekGrid(ctx, iso) : v === 'list' ? weekList(ctx, iso) : weekSpread(ctx, iso);
    if (ctx.isPadP) return head(ctx, 'week', iso) + resetSection(ctx, iso) + (v === 'journal' ? '' : tray(ctx, iso, { inline: true })) + main + weekProgress(ctx, iso, { cols: 1 });
    return head(ctx, 'week', iso) + resetSection(ctx, iso) + main + weekProgress(ctx, iso, { cols: 3 }) + (v === 'journal' ? '' : tray(ctx, iso) + '<div class="tray-space"></div>');
  }

  /* ================================================================ MONTH */
  function monthCells(iso) {
    const y = Y(iso), m = Mo(iso), first = `${y}-${String(m).padStart(2, '0')}-01`, start = wkStart(first), n = dim(y, m);
    const last = `${y}-${String(m).padStart(2, '0')}-${n}`, end = add(wkStart(last), 6), out = [];
    for (let d = start; d <= end; d = add(d, 1)) out.push(d);
    return out;
  }
  const evCount = (d) => itemsOn(d).filter((x) => x.kind === 'event' && !x.band && !x.rep).length;
  function monthGrid(ctx, iso, o) {
    const cells = monthCells(iso), m = Mo(iso), compact = o && o.compact, sel = o && o.sel, fresh = ctx.fresh;
    const heads = weekDays(cells[0]).map((d) => `<span class="mg-wd">${compact ? WSH[dow(d)][0] : WSH[dow(d)]}</span>`).join('');
    const cell = (d, i) => {
      const out = Mo(d) !== m, isT = d === TODAY, past = d < TODAY;
      const sp = spansOn(d), ad = allDayOn(d).filter((x) => !x.span), dl = deadlinesOn(d);
      const evs = itemsOn(d).filter((x) => x.kind === 'event' && !x.band && !x.rep).sort((a, b) => a.h - b.h);
      const nt = tasksOn(d).filter((t) => !t.moved).length + itemsOn(d).filter((x) => x.kind === 'task').length;
      if (compact) {
        const dots = evs.length || dl.length || nt || ad.length ? '<em></em>' : '';
        const x0 = sp[0], sa = x0 && (x0.from === d || dow(d) === ws()), sb = x0 && (x0.to === d || dow(d) === (ws() + 6) % 7);
        const band = x0 ? `<span class="${cx('mc-band', x0.from === d && 'a', x0.to === d && 'b')}" data-sheet="cal-span" data-id="${x0.id}" data-date="${d}">${sa ? esc(x0.title) : '&nbsp;'}</span>` : '<span class="mc-band none"></span>';
        return `<button class="${cx('mc', out && 'out', isT && 'today', past && 'past', sel === d && 'on', sb && !sa && 'mc-wb')}" data-action="cal.mSel" data-date="${d}"><b class="num">${Dd(d)}</b><i class="mc-dots">${dots}</i>${band}</button>`;
      }
      const lines = [];
      sp.forEach((x) => lines.push(`<span data-sheet="cal-span" data-id="${x.id}" data-date="${d}" class="${cx('mg-span', x.from === d && 'a', x.to === d && 'b')}">${x.from === d || dow(d) === ws() ? esc(x.title) : '&nbsp;'}</span>`));
      ad.forEach((x) => lines.push(`<span class="mg-ad">${esc(x.title)}</span>`));
      dl.filter((x) => !x.ptask).forEach((x) => lines.push(`<span class="mg-dl">${esc(x.ms ? `${projT(x.project)}: ${x.title}` : projT(x.project) || x.title)} <em class="pencil">due</em></span>`));
      evs.forEach((x) => lines.push(ctx.isPad ? `<span class="mg-ev dot"><i></i>${esc(x.title)}</span>` : `<span class="mg-ev"><b>${M.fmtH(x.h)}</b> ${esc(x.title)}</span>`));
      const max = ctx.isPad ? 2 : 3;
      let rec = '';
      if (past && !out) { const sn = snapOn(d), dn = tasksOn(d).filter((t) => t.done).length + itemsOn(d).filter((x) => x.kind === 'task' && x.done).length + (hash(d + 'dn') * 4 | 0), hk = S().habits.filter((h) => hv(h, d) === 1).length; rec = sn && sn.none ? '' : `<span class="mg-rec">${sn && sn.mood ? U.moodFace(sn.mood, 18) : ''}${dn ? `<span class="pencil">${dn} done</span>` : ''}</span>`; }
      return `<button class="${cx('mg-c', out && 'out', isT && 'today', past && 'past', fresh && 'ink')}" data-route="/calendar/day" data-p-date="${d}" style="${fresh ? `animation-delay:${(i * 0.012).toFixed(3)}s` : ''}"><span class="mg-n num">${Dd(d)}</span>${isT ? '<span class="mg-tl">today</span>' : ''}<span class="mg-ls">${lines.slice(0, max).join('')}${lines.length > max ? `<span class="mg-more">+${lines.length - max} more</span>` : ''}</span>${rec}${nt && !past ? `<span class="mg-tc">${nt} task${nt > 1 ? 's' : ''}</span>` : ''}</button>`;
    };
    return `<div class="${cx('mg', compact && 'mg-compact')}">${heads}${cells.map(cell).join('')}</div>`;
  }
  function dueList(ctx, iso) {
    const s = S(), key = iso.slice(0, 7), c = C(), ph = ctx.isPhone;
    const mo = c.monthOnly.filter((x) => x.month === key);
    const rows = [];
    DL().filter((d) => d.date.slice(0, 7) === key).forEach((d) => rows.push({ date: d.date, t: d.title, kind: d.ms ? 'milestone' : 'deadline', label: dlLabel(d), hard: d.kind === 'hard', proj: d.project }));
    c.tasks.concat((s.calTasks || []).filter((t) => !c.tasks.some((x) => x.id === t.id))).filter((t) => t.date.slice(0, 7) === key && !t.moved && !t.ref).forEach((t) => rows.push({ date: t.date, t: t.title, kind: 'task', id: t.id, done: t.done, proj: t.project }));
    if (key === TODAY.slice(0, 7)) s.tasks.filter((t) => t.chip === 'today' || t.chip === 'from yesterday').forEach((t) => rows.push({ date: TODAY, t: t.title, kind: 'task', id: t.id, done: t.done, live: true }));
    rows.sort((a, b) => a.date < b.date ? -1 : 1);
    const ahead = rows.filter((r) => r.date >= TODAY), earlier = rows.filter((r) => r.date < TODAY);
    const open = M.view.calDueEarlier;
    const row = (r, i) => { const past = r.date < TODAY; return `<div class="${cx('due-r', past && 'past', r.date === TODAY && 'today', r.done && 'done', ctx.fresh && 'ink')}" style="${ctx.fresh ? `animation-delay:${0.05 + i * 0.04}s` : ''}"><button class="due-d" data-route="/calendar/day" data-p-date="${r.date}"><b class="num">${Dd(r.date)}</b><span>${WSH[dow(r.date)]}</span></button>${r.kind === 'task' ? U.check(r.done, { action: r.live ? 'task.toggle' : 'cal.task', data: { id: r.id, date: r.date }, size: 18, flash: M.flashed('t:' + r.id) || M.flashed('c:' + r.id) }) : `<span class="dl-mk ${r.hard ? 'hard' : 'soft'}"></span>`}<span class="due-b"><span class="due-t">${esc(r.t)}</span>${r.proj ? `<span class="due-p">${esc(projT(r.proj))}</span>` : ''}</span>${r.label ? `<span class="due-l">${r.label}</span>` : ''}<span class="due-rel">${r.date >= TODAY ? rel(r.date) : ''}</span></div>`; };
    const moRows = mo.length ? `<div class="due-sec"><span class="k">Sometime in ${MON[Mo(iso) - 1]}</span>${mo.map((x) => `<div class="${cx('due-r', 'mo', x.done && 'done')}"><span class="due-d"></span>${U.check(x.done, { action: 'cal.mo', data: { id: x.id }, size: 18, flash: M.flashed('c:' + x.id) })}<span class="due-b"><span class="due-t">${esc(x.title)}</span></span></div>`).join('')}</div>` : '';
    const aheadRows = ahead.length ? `<div class="due-sec">${key === TODAY.slice(0, 7) ? '<span class="k">Coming up</span>' : ''}${ahead.map(row).join('')}</div>` : '';
    const ear = earlier.length ? `<div class="due-sec"><button class="due-fold" data-action="cal.dueEarlier">${U.icon(open ? 'chev' : 'chevR', 13)}<span>${earlier.length} earlier this month</span></button>${open ? earlier.map(row).join('') : ''}</div>` : '';
    const body = moRows + aheadRows + ear || '<p class="cal-empty hand">nothing due</p>';
    const n = ahead.filter((r) => !r.done).length + mo.filter((x) => !x.done).length;
    if (ph) return `<div class="due-flat"><div class="due-h"><span class="ttl">Due this month</span><span class="meta">${n}</span></div>${body}</div>`;
    return `<section class="card due-card">${U.head('Due this month', String(n))}${body}</section>`;
  }

  function monthSpread(ctx, iso) {
    const key = iso.slice(0, 7), mp = C().monthPage[key], pages = S().pages.filter((p) => p.date.slice(0, 7) === key).slice().sort((a, b) => (a.date < b.date ? -1 : a.date > b.date ? 1 : 0));
    if (!mp && !pages.length) return `<section class="card"><p class="cal-empty hand">Nothing written in ${MON[Mo(iso) - 1]}.</p></section>`;
    return `<div class="spread"><div class="sp-page l"><div class="sp-wk"><span class="sp-wh hand sp-month">${esc(mp ? mp.head : MON[Mo(iso) - 1].toLowerCase())}</span>${(mp ? mp.lines : []).map((l, i) => `<div class="sp-l hand ${ctx.fresh ? 'write' : ''}" style="${ctx.fresh ? `animation-delay:${0.2 + i * 0.15}s` : ''}">${esc(l)}</div>`).join('')}</div></div><div class="sp-gutter"></div><div class="sp-page r"><span class="k">Pages written in ${MON[Mo(iso) - 1]}</span><div class="sp-thumbs">${pages.map((p) => `<button class="sp-th" data-action="cal.openJournal" data-date="${p.date}"><span class="hand sp-th-d">${esc(p.label)}</span><span class="hand sp-th-h">${esc(p.head)}</span>${p.lines.slice(0, 3).map((l) => `<span class="sp-th-l"></span>`).join('')}<em>${p.lines.length} lines</em></button>`).join('')}</div></div></div>`;
  }
  /** focus projects, read from the store: progress, next step, next milestone date, deadline */
  function focusCard(ctx, title) {
    const fresh = ctx.fresh, list = M.sel ? M.sel.projects({ focus: true }).filter((p) => p.status !== 'done') : [];
    const rows = list.map((p) => {
      const ms = (p.milestones || []).find((m) => m.current) || (p.milestones || []).find((m) => !m.done);
      const msl = ms ? `${esc(ms.t)}${ms.due ? ' by ' + md(ms.due) : ''}` : '';
      const dl = p.deadline ? `${esc(p.deadline.label)} · ${p.deadline.kind}` : '';
      return `<button class="cfp" data-route="/vision/project" data-p-id="${p.id}"><span class="fp-top"><span class="ttl">${esc(p.title)}</span><span class="fp-n num">${p.done}<small>/${p.total}</small></span></span>${bar(p.pct, { cls: fresh ? 'grow' : '' })}${p.nextTitle ? `<span class="fp-s">next: ${esc(p.nextTitle)}</span>` : ''}${msl || dl ? `<span class="fp-dl">${msl}${msl && dl ? ' · ' : ''}${p.deadline ? `due ${esc(p.deadline.label)}${p.deadline.kind === 'hard' ? ' <b>hard</b>' : ''}` : ''}</span>` : ''}</button>`;
    }).join('');
    return `<section class="card">${U.head(title, '')}<div class="fps">${rows}</div></section>`;
  }

  function monthProgress(ctx, iso, o) {
    const cur = iso.slice(0, 7) === TODAY.slice(0, 7);
    return `<div class="mo-prog" style="--pc:${(o && o.cols) || 1}">${o && o.noHabits || iso.slice(0, 7) > TODAY.slice(0, 7) ? '' : `<section class="card mo-hab">${U.head(`Habits in ${MON[Mo(iso) - 1]}`, cur ? `${Dd(TODAY)} days in` : iso > TODAY ? 'ahead' : 'as it went', U.btn('All', { route: '/vision/habits', kind: 'link' }))}${habitGrid(ctx, 'month', iso)}</section>`}${focusCard(ctx, 'Focus this month')}<section class="card mo-wid">${U.head('This month')}<div class="trk" style="--cols:1">${['reading', 'countdown'].map((k) => `<div class="trk-c">${U.tracker(k, ctx)}</div>`).join('')}</div></section></div>`;
  }

  function renderMonth(ctx) {
    const iso = dateOf(ctx, 'month'), v = curView('month', iso);
    if (ctx.isPhone) {
      const pv = phView('month', iso);
      const sel = M.view.calMSel && M.view.calMSel.slice(0, 7) === iso.slice(0, 7) ? M.view.calMSel : iso.slice(0, 7) === TODAY.slice(0, 7) ? TODAY : iso.slice(0, 7) + '-01';
      const body = pv === 'due' ? dueList(ctx, iso) : pv === 'spread' ? monthSpread(ctx, iso) : pv === 'habits' ? `<section class="card mo-hab">${U.head(`Habits in ${MON[Mo(iso) - 1]}`, '', U.btn('All', { route: '/vision/habits', kind: 'link' }))}${habitGrid(ctx, 'month', iso)}</section>` : pv === 'focus' ? monthProgress(ctx, iso, { noHabits: true }) : `<div class="mg-flat">${monthGrid(ctx, iso, { compact: true, sel })}</div><div class="mg-day">${dayList(ctx, sel, { max: 6, flat: true })}</div>`;
      return head(ctx, 'month', iso) + `<div class="ph-sec" data-key="${pv}">${body}</div>`;
    }
    const main = v === 'due' ? dueList(ctx, iso) : v === 'spread' ? monthSpread(ctx, iso) : `<section class="card mg-card">${monthGrid(ctx, iso)}</section>`;
    if (ctx.isPad) return head(ctx, 'month', iso) + main + `<div class="mo-below">${monthProgress(ctx, iso, { cols: ctx.isPadL ? 3 : 2 })}</div>`;
    return head(ctx, 'month', iso) + `<div class="mo-g"><div class="col">${main}</div><div class="col">${monthProgress(ctx, iso)}</div></div>`;
  }

  /* ================================================================ YEAR */
  function yearMarks(y) {
    const c = C(), m = {};
    const put = (d, k, t) => { (m[d] = m[d] || []).push([k, t]); };
    c.events.filter((e) => Y(e.date) === y).forEach((e) => put(e.date, 'ev', e.title));
    DL().filter((e) => Y(e.date) === y).forEach((e) => put(e.date, e.kind === 'hard' ? 'hard' : 'soft', e.title));
    c.spans.forEach((sp) => { for (let d = sp.from; d <= sp.to; d = add(d, 1)) if (Y(d) === y) put(d, 'span', sp.title); });
    c.bdays.forEach(([d, p]) => put(y + d.slice(4), 'ev', p + '\u2019s birthday'));
    Object.entries(HOL).forEach(([d, t]) => { if (Y(d) === y) put(d, 'ev', t); });
    return m;
  }
  function yearGlance(ctx, y, o) {
    const mk = yearMarks(y), compact = o && o.compact, fresh = ctx.fresh;
    const months = MON.map((name, i) => {
      if (o && o.q != null && Math.floor(i / 3) !== +o.q) return '';
      const first = `${y}-${String(i + 1).padStart(2, '0')}-01`, cells = monthCells(first), cur = first.slice(0, 7) === TODAY.slice(0, 7);
      const count = Object.keys(mk).filter((d) => d.slice(0, 7) === first.slice(0, 7) && mk[d].some(([k]) => k !== 'span')).length;
      const days = cells.map((d) => {
        if (Mo(d) !== i + 1) return '<span class="yd out"></span>';
        const ks = (mk[d] || []).map(([k]) => k), t = (mk[d] || []).map(([, t]) => t).join(' · ');
        const trip = ks.includes('span');
        return `<span class="${cx('yd', d === TODAY && 'today', d < TODAY && 'past', trip && 'multi', trip && (!(mk[add(d, -1)] || []).some(([k]) => k === 'span') || dow(d) === ws()) && 'ta', trip && (!(mk[add(d, 1)] || []).some(([k]) => k === 'span') || dow(d) === (ws() + 6) % 7) && 'tb', ks.includes('hard') && 'hard', ks.includes('soft') && 'soft', ks.includes('ev') && 'ev')}" ${compact ? '' : `data-route="/calendar/day" data-p-date="${d}"`} ${t ? `title="${esc(md(d) + ' · ' + t)}"` : ''}>${Dd(d)}</span>`;
      }).join('');
      return `<div class="${cx('ym', cur && 'cur', fresh && 'rise')}" style="${fresh ? `animation-delay:${(i * 0.04).toFixed(2)}s` : ''}" ${compact ? `data-route="/calendar/month" data-p-date="${first}"` : ''}><button class="ym-h" data-route="/calendar/month" data-p-date="${first}"><span class="ttl">${compact ? name.slice(0, 3) : name}</span></button><div class="ym-g">${compact ? '' : weekDays(first).map((d) => `<span class="yw">${WSH[dow(d)][0]}</span>`).join('')}${days}</div></div>`;
    }).join('');
    return `<div class="${cx('yg', compact && 'yg-compact')}">${months}</div>`;
  }
  function masterLists(ctx) {
    const s = S(), editing = M.view.calListEdit;
    const card = (l, i) => `<section class="ml ${ctx.fresh ? 'rise' : ''} ${M.flashed('ml:' + l.id) ? 'land' : ''}" style="${ctx.fresh ? `animation-delay:${i * 0.06}s` : ''}"><form data-submit="ml.rename" class="ml-hf"><input type="hidden" name="id" value="${l.id}"/><input class="ml-title ttl" name="title" value="${esc(l.title)}" placeholder="name this list" ${!l.title ? 'autofocus' : ''} autocomplete="off"/></form>${l.lines.map((t, j) => `<div class="ml-l" data-key="${l.id}:${j}:${esc(t)}"><form data-submit="ml.edit" class="ml-ef"><input type="hidden" name="id" value="${l.id}"/><input type="hidden" name="i" value="${j}"/><input class="hand ml-li" name="t" value="${esc(t)}" data-ml="${l.id}" data-mi="${j}" aria-label="Edit line" autocomplete="off"/></form><button class="ml-any" data-action="ml.anytime" data-id="${l.id}" data-i="${j}" title="Send to Anytime">→ Anytime</button><button class="ml-x" data-action="ml.del" data-id="${l.id}" data-i="${j}" aria-label="Delete line">×</button></div>`).join('')}<form data-submit="ml.add" class="ml-add"><input type="hidden" name="id" value="${l.id}"/><input class="hand" name="t" placeholder="write a line…" autocomplete="off"/></form></section>`;
    return `<div class="mls">${s.masterLists.map(card).join('')}<button class="ml ml-new" data-action="ml.new"><span>+</span><em>New list</em><small>you name it</small></button></div>`;
  }
  function timeline(ctx, y) {
    const roll = y === Y(TODAY) || y === Y(TODAY) + 1, c = C(), from = roll ? TODAY : `${y}-01-01`, to = roll ? add(TODAY, 380) : `${y}-12-31`, ev = [];
    c.spans.forEach((x) => { if (x.from >= from && x.from <= to) ev.push({ d: x.from, t: x.title, k: 'span', sub: 'multi-day · ' +  `${md(x.from)} – ${md(x.to)}` }); });
    DL().forEach((x) => { if (x.date >= from && x.date <= to) ev.push({ d: x.date, t: x.title, k: x.kind, sub: dlLabel(x) + (x.project ? ' · ' + projT(x.project) : '') }); });
    c.bdays.forEach(([d, p]) => { [y, y + 1].forEach((yy) => { const dd = yy + d.slice(4); if (dd >= from && dd <= to) ev.push({ d: dd, t: `${p}\u2019s birthday`, k: 'ev', sub: 'Birthdays' }); }); });
    c.events.filter((e) => (e.big || e.id === 'e-yr') && e.date >= from && e.date <= to).forEach((e) => ev.push({ d: e.date, t: e.title, k: 'ev', sub: esc(e.sub) }));
    Object.entries(HOL).forEach(([d, t]) => { if (d >= from && d <= to && (d.endsWith('12-25') || d.endsWith('01-01') || d.endsWith('11-25'))) ev.push({ d, t, k: 'ev', sub: 'US holidays' }); });
    ev.sort((a, b) => a.d < b.d ? -1 : 1);
    const cap = ctx.isPhone && !M.view.calAheadAll ? 8 : 999, more = ev.length - cap;
    ev.splice(cap);
    const notes = { "mom\u2019s birthday": 'gift is in Anytime', 'Puerto Rico': 'packing list not started', 'venue deposit': 'shortlist first, Feb 15' };
    let lastM = '';
    const rows = ev.map((e, i) => {
      const mo = e.d.slice(0, 7), mh = mo !== lastM ? `<div class="tl-m"><span class="ttl">${MON[Mo(e.d) - 1]}</span>${Y(e.d) !== 2026 && lastM.slice(0, 4) !== mo.slice(0, 4) ? `<em>${Y(e.d)}</em>` : ''}</div>` : ''; lastM = mo;
      const n = diff(TODAY, e.d), soon = n >= 0 && n <= 30, note = notes[e.t] && soon ? notes[e.t] : notes[e.t] && e.k === 'hard' && n <= 40 ? notes[e.t] : '';
      return `${mh}<button class="${cx('tl-r', soon && 'soon', ctx.fresh && 'ink')}" data-route="/calendar/day" data-p-date="${e.d}" style="${ctx.fresh ? `animation-delay:${0.1 + i * 0.05}s` : ''}"><span class="tl-d"><b class="num">${Dd(e.d)}</b><em>${WSH[dow(e.d)]}</em></span><span class="tl-mk ${e.k}"></span><span class="tl-b"><span class="tl-t">${esc(e.t)}</span><span class="tl-s">${e.sub}</span></span><span class="tl-rel">${rel(e.d)}</span>${note ? `<span class="tl-note ${ctx.fresh ? 'write' : ''}">${U.pencil(note, { arrow: true })}</span>` : ''}</button>`;
    }).join('');
    return `<section class="card tl-card"><div class="tl">${y <= Y(TODAY) + 1 ? `<div class="tl-now"><span class="sch-bead"></span><span class="tl-nowt">today · ${md(TODAY)}</span></div>` : ''}${rows || '<p class="cal-empty hand">nothing coming up yet</p>'}${more > 0 ? `<button class="more tl-more" data-action="cal.aheadAll">+${more} more</button>` : ''}<div class="tl-margin"></div></div></section>`;
  }
  function renderYear(ctx) {
    const iso = dateOf(ctx, 'year'), y = Y(iso), v = curView('year', iso);
    const nudge = false && y === 2026 ? `<button class="cal-nudge" data-route="/calendar/year" data-p-date="2027-01-01">${U.pencil('2027 starts in ' + diff(TODAY, '2027-01-01') + ' days →')}</button>` : '';
    const legend = v === 'glance' ? `<div class="y-legend"><span><i class="lg ev"></i>event</span><span><i class="lg soft"></i>soft target</span><span><i class="lg hard"></i>hard deadline</span><span><i class="lg multi"></i>multi-day</span></div>` : '';
    if (ctx.isPhone) {
      const pv = phView('year', iso);
      const body = pv === 'lists' ? masterLists(ctx) : pv === 'line' ? timeline(ctx, y) : legend + yearGlance(ctx, y, { compact: true });
      return head(ctx, 'year', iso) + `<div class="ph-sec" data-key="${pv}">${body}</div>`;
    }
    const body = v === 'lists' ? masterLists(ctx) : v === 'line' ? timeline(ctx, y) : yearGlance(ctx, y);
    return head(ctx, 'year', iso, legend + nudge) + body;
  }


  /* ================================================================ register pages */
  const pg = (title, render) => ({ title, ownTabs: true, render });
  M.register('/calendar/day', pg('Day', renderDay));
  M.register('/calendar/week', pg('Week', renderWeek));
  M.register('/calendar/month', pg('Month', renderMonth));
  M.register('/calendar/year', pg('Year', renderYear));
  ['/calendar/day', '/calendar/week', '/calendar/month', '/calendar/year'].forEach((p) => { M.pages[p].mount = mountDnD; });
  M.pages['/calendar/year'].mount = (el, ctx) => { mountDnD(el); if (ctx.fresh && ctx.isPhone) { const c = el.querySelector('.ym.cur'), sc = el.closest('.m-scroll'); if (c && sc) setTimeout(() => { sc.scrollTop = Math.max(0, c.offsetTop - 140); }, 30); } };

  /* ================================================================ drag and drop (week grid, untimed lane, strip, tray) */
  function mountDnD(el) {
    if (el._calDnD) return; el._calDnD = true;
    el.addEventListener('dragstart', (ev) => {
      const t = ev.target.closest('[data-drag]'); if (!t) return;
      ev.dataTransfer.setData('text/plain', JSON.stringify({ k: t.dataset.drag, id: t.dataset.id, date: t.dataset.date }));
      ev.dataTransfer.effectAllowed = 'move'; t.classList.add('dragging'); M.view.calDragging = true;
      const tr = el.querySelector('.tray'); if (tr) tr.classList.add('peek');
    });
    el.addEventListener('dragend', (ev) => { const t = ev.target.closest('[data-drag]'); if (t) t.classList.remove('dragging'); el.querySelectorAll('.cal-over').forEach((x) => x.classList.remove('cal-over')); M.view.calDragging = false; const tr = el.querySelector('.tray'); if (tr) tr.classList.remove('peek'); });
    el.addEventListener('dragover', (ev) => { const z = ev.target.closest('[data-drop]'); if (!z) return; ev.preventDefault(); el.querySelectorAll('.cal-over').forEach((x) => x !== z && x.classList.remove('cal-over')); z.classList.add('cal-over'); });
    el.addEventListener('dragleave', (ev) => { const z = ev.target.closest('[data-drop]'); if (z && !z.contains(ev.relatedTarget)) z.classList.remove('cal-over'); });
    el.addEventListener('drop', (ev) => {
      const z = ev.target.closest('[data-drop]'); if (!z) return; ev.preventDefault(); z.classList.remove('cal-over');
      let d; try { d = JSON.parse(ev.dataTransfer.getData('text/plain')); } catch (e) { return; }
      let h = null;
      if (z.dataset.drop === 'time') { const r = z.getBoundingClientRect(), scale = r.height / z.offsetHeight || 1; h = H0 + Math.round(((ev.clientY - r.top) / scale / +z.dataset.hpx) * 4) / 4; }
      moveThing(d.k, d.id, d.date, z.dataset.date, h);
    });
  }
  /** Move anything (block, dated task, Anytime, Inbox) to a date and optional hour. Always offers undo. */
  function moveThing(kind, id, from, to, h, dur) {
    const DUR = dur || 1;
    const s = S(), c = C();
    const snap = JSON.stringify({ c, sch: s.schedule, any: s.anytime, ib: s.inbox, tasks: s.tasks });
    const undo = () => M.store.set(() => { const o = JSON.parse(snap); s.cal = o.c; s.schedule = o.sch; s.anytime = o.any; s.inbox = o.ib; s.tasks = o.tasks; });
    let title = '';
    M.store.set(() => {
      if (kind === 'any' || kind === 'inbox') {
        const arr = kind === 'any' ? s.anytime : s.inbox, i = arr.findIndex((x) => x.id === id); if (i < 0) return; const a = arr.splice(i, 1)[0]; title = a.title || a.text;
        if (to === TODAY && h == null) s.tasks.push({ id: a.id, title, chip: 'today', done: false });
        else if (to === TODAY) s.schedule.push({ id: a.id, h, d: DUR, title, sub: 'planned', kind: 'task' });
        else c.tasks.push(Object.assign({ id: a.id, date: to, title, done: false, fromAny: true }, h != null ? { h, d: DUR } : {}));
        M.flash('c:' + a.id); M.flash('s:' + a.id);
        return;
      }
      // a dated task or block
      let x = c.tasks.find((t) => t.id === id) || (s.calTasks || []).find((t) => t.id === id) || c.events.find((e) => e.id === id);
      if (x) { title = x.title; x.date = to; if (h != null) { x.h = h; x.d = dur || x.d || 1; } M.flash('c:' + id); return; }
      const si = s.schedule.findIndex((e) => e.id === id);
      if (si >= 0) { x = s.schedule[si]; title = x.title; if (to === TODAY) { if (h != null) { x.h = h; if (dur) x.d = dur; } M.flash('s:' + id); return; } s.schedule.splice(si, 1); c.events.push(Object.assign({}, x, { date: to, h: h != null ? h : x.h })); M.flash('c:' + id); return; }
      const ti = s.tasks.findIndex((t) => t.id === id);
      if (ti >= 0) { x = s.tasks.splice(ti, 1)[0]; title = x.title; c.tasks.push(Object.assign({ id, date: to, title, done: x.done }, h != null ? { h, d: DUR } : {})); M.flash('c:' + id); return; }
      // a repeat: this one occurrence moves
      const rep = itemsOn(from).find((e) => e.id === id); if (!rep) return; title = rep.title;
      c.exc[id] = true; const nid = id.split('@')[0] + '-m' + M.uid(); c.events.push(Object.assign({}, rep, { id: nid, rep: false, date: to, h: h != null ? h : rep.h, sub: 'moved · ' + (rep.sub || '') })); M.flash('c:' + nid);
    });
    if (title) M.toast(`${title} · ${to === TODAY ? 'today' : dayShort(to)}${h != null ? ' at ' + M.fmtH(h, true) : ''}`, undo);
  }

  /* ================================================================ actions */
  M.action('cal.view', (d) => { M.view.calV[d.scale] = d.id; M.view.fresh = true; if (M.view.sheet === 'cal-views') M.sheet.close(); M.render(false); });
  M.action('cal.dayTab', (d) => { M.view.calDayTab = d.id; M.view.fresh = true; M.render(false); });
  M.action('cal.weekTab', (d) => { M.view.calWeekTab = d.id; M.view.fresh = true; M.render(false); });
  M.action('cal.monthTab', (d) => { M.view.calMonthTab = d.id; M.view.fresh = true; M.render(false); });
  M.action('cal.phDay', (d) => { M.view.calWeekDay = d.date; M.view.fresh = true; M.render(false); });
  M.action('cal.aheadAll', () => { M.view.calAheadAll = true; M.store.set({}); });
  M.action('cal.dueEarlier', () => { M.view.calDueEarlier = !M.view.calDueEarlier; M.store.set({}); });
  M.action('cal.pv', (d) => { M.view.calPV[d.scale] = d.id; if (['agenda', 'time', 'journal', 'list', 'grid', 'due', 'spread', 'glance', 'lists', 'line'].includes(d.id)) M.view.calV[d.scale] = d.id; M.view.fresh = true; if (M.view.sheet === 'cal-views') M.sheet.close(); M.render(false); const sc = document.querySelector('.m-scroll'); if (sc) sc.scrollTop = 0; });
  M.action('cal.addTask', (d) => { const t = (d.t || '').trim(); if (!t) return; const id = 'ct-' + M.uid(); M.flash('c:' + id); M.store.set(() => { C().tasks.push({ id, date: d.date, title: t, done: false }); }); M.toast(`${t} · ${dayShort(d.date)}`, () => M.store.set(() => { C().tasks = C().tasks.filter((x) => x.id !== id); })); setTimeout(() => { const i = document.querySelector('.cal-addi'); if (i) i.focus(); }, 40); });
  M.action('cal.rename', (d) => { const k = CL().find((x) => x.id === d.id), n = (d.name || '').trim(); if (!k || !n) { M.renderSheet(); return; } M.store.set(() => { k.name = n; }); M.renderSheet(); });
  M.action('cal.newCal', (d) => { const n = (d.name || '').trim(); if (!n) return; const id = 'cal-' + M.uid(); M.store.set(() => { C().cals = CL(); C().cals.push({ id, name: n, src: 'on this device' }); }); M.renderSheet(); M.toast(`${n} added`, () => { M.store.set(() => { C().cals = C().cals.filter((x) => x.id !== id); }); M.renderSheet(); }); });
  M.action('cal.q', (d) => { M.view.calQ = +d.id; M.view.fresh = true; M.render(false); });
  M.registerSheet('cal-views', {
    size: 'sm',
    render(d) {
      const sc = d.scale, iso = d.date || TODAY, ph = M.ctx().isPhone, cv = ph ? phView(sc, iso) : curView(sc, iso);
      const what = { agenda: 'a list by time', time: 'the day on the hours', journal: 'the page you wrote', list: 'each day as a list', spread: 'your notebook pages', todo: 'tasks for the day', habits: 'each habit\u2019s progress', focus: 'projects in focus', grid: 'the month as a calendar', due: 'deadlines and dated tasks', glance: 'all twelve months', lists: 'lists you name', line: 'what\u2019s coming up' };
      return `<h2 class="ttl sheet-title">View</h2><div class="cv-list">${(ph ? PVIEWS[sc](iso) : VIEWS[sc](iso)).map((o) => `<button class="${cx('cv-row', o.id === cv && 'on')}" data-action="${ph ? 'cal.pv' : 'cal.view'}" data-scale="${sc}" data-id="${o.id}"><span class="cv-t">${o.label}</span><span class="cv-s">${what[o.id] || ''}</span>${o.id === cv ? U.icon('check', 16) : ''}</button>`).join('')}</div><button class="cv-set" data-sheet="calendar-settings">${U.icon('gear', 15)}<span>Calendars and week start</span>${U.icon('chevR', 14)}</button>`;
    }
  });
  M.action('cal.mSel', (d) => { M.view.calMSel = d.date; M.store.set({}); });
  M.action('cal.tray', () => { M.view.calTray = !M.view.calTray; M.store.set({}); });
  M.action('cal.openJournal', (d) => { M.view.calV.day = 'journal'; M.route('/calendar/day', { date: d.date }); });
  M.action('cal.toNotebook', () => M.toast('Older pages open in the Notebook on iPad'));
  M.action('cal.task', (d) => {
    const c = C(), t = c.tasks.find((x) => x.id === d.id) || (S().calTasks || []).find((x) => x.id === d.id);
    M.flash('c:' + d.id);
    if (t) { const was = t.done; M.store.set(() => { t.done = !was; t.doneAt = !was ? (d.date < TODAY ? `${M.fmtH(M.now() % 24, true)} on Dec 17` : M.fmtH(M.now() % 24, true)) : null; }); if (!was && d.date < TODAY) M.toast('Checked off', () => M.store.set(() => { t.done = false; })); return; }
    const x = itemsOn(d.date).find((i) => i.id === d.id); if (!x) return;
    M.store.set(() => { c.done[d.id] = !x.done; });
  });
  M.action('cal.mo', (d) => { const x = C().monthOnly.find((m) => m.id === d.id); M.flash('c:' + d.id); M.store.set(() => { x.done = !x.done; }); });
  M.action('cal.plan', (d) => moveThing(d.src, d.id, null, d.date, null));
  M.action('cal.hide', (d) => { const c = C(); M.store.set(() => { c.hidden = c.hidden.includes(d.id) ? c.hidden.filter((x) => x !== d.id) : c.hidden.concat(d.id); }); M.renderSheet(); });
  M.action('cal.ws', (d) => { if (M.setWeekStart) M.setWeekStart(WSH[+d.id]); else M.store.set(() => { S().prefs = Object.assign(S().prefs || {}, { weekStart: WSH[+d.id] }); }); M.renderSheet(); M.toast(`Weeks start on ${WD[+d.id]}`); });
  M.action('cal.rd', (d) => { M.store.set(() => { const c = C(); c.resetDay = +d.id; c.resetDismissed = false; c.resetDone = false; }); M.view.fresh = true; M.renderSheet(); });
  M.action('reset.dismiss', () => { M.store.set(() => { C().resetDismissed = true; }); M.toast('Reset dismissed for this week', () => M.store.set(() => { C().resetDismissed = false; })); });
  M.action('reset.go', (d) => { M.view.resetStep = +d.i; M.renderSheet(); M.rerender(); });
  M.action('reset.finish', () => { M.view.resetStep = 0; M.store.set(() => { C().resetDone = true; }); M.sheet.close(); M.toast('Weekly reset done. Next week is set.'); });
  M.action('reset.open', (d) => {
    const s = S(), i = s.tasks.findIndex((t) => t.id === d.id); if (i < 0) return; const t = s.tasks[i];
    M.store.set(() => { s.tasks.splice(i, 1); if (d.to === 'anytime') s.anytime.unshift({ id: t.id, title: t.title, done: false }); else if (d.to === 'next') C().tasks.push({ id: t.id, date: '2026-12-21', title: t.title, done: false }); });
    M.renderSheet(); M.toast(`${t.title} · ${d.to === 'next' ? 'Mon, Dec 21' : d.to === 'anytime' ? 'Anytime' : 'let go'}`, () => { M.store.set(() => { s.tasks.splice(i, 0, t); s.anytime = s.anytime.filter((a) => a.id !== t.id); C().tasks = C().tasks.filter((x) => x.id !== t.id || x.date !== '2026-12-21'); }); M.renderSheet(); });
  });
  M.action('reset.focus', (d) => { const p = S().projects.find((x) => x.id === d.id); M.store.set(() => { p.focus = !p.focus; }); M.renderSheet(); });
  M.action('reset.pick', (d) => { const a = S().anytime.find((x) => x.id === d.id); if (!a) return; moveThing('any', a.id, null, d.date, null); M.renderSheet(); });
  M.action('ml.new', () => { const id = 'ml-' + M.uid(); M.flash('ml:' + id); M.store.set((s) => { s.masterLists.push({ id, title: '', lines: [] }); }); setTimeout(() => { const i = document.querySelector('.ml:last-of-type .ml-title, .mls .ml-title[value=""]'); const all = document.querySelectorAll('.ml-title'); const last = all[all.length - 1]; if (last) last.focus(); }, 80); });
  M.action('ml.rename', (d) => { const l = S().masterLists.find((x) => x.id === d.id); if (!l) return; M.store.set(() => { l.title = (d.title || '').trim(); }); });
  M.action('ml.add', (d) => { const l = S().masterLists.find((x) => x.id === d.id); const t = (d.t || '').trim(); if (!l || !t) return; M.store.set(() => { l.lines.push(t); }); setTimeout(() => { const f = document.querySelector(`.ml-add input[name=id][value="${d.id}"]`); if (f) { const i = f.parentElement.querySelector('input[name=t]'); i.value = ''; i.focus(); } }, 30); });
  const mlEdit = (id, i, v) => { const l = S().masterLists.find((x) => x.id === id); if (!l || l.lines[i] == null) return; const t = (v || '').trim(), prev = l.lines[i]; if (t === prev) return;
    if (!t) { M.store.set(() => { l.lines.splice(i, 1); }); M.toast('Line removed', () => M.store.set(() => { l.lines.splice(i, 0, prev); })); return; }
    M.store.set(() => { l.lines[i] = t; }); };
  M.action('ml.edit', (d) => { mlEdit(d.id, +d.i, d.t); const a = document.activeElement; if (a && a.blur) a.blur(); });
  M.action('ml.del', (d) => { const l = S().masterLists.find((x) => x.id === d.id); if (!l) return; const i = +d.i, prev = l.lines[i]; M.store.set(() => { l.lines.splice(i, 1); }); M.toast('Line removed', () => M.store.set(() => { l.lines.splice(i, 0, prev); })); });
  document.addEventListener('focusout', (e) => { const el = e.target; if (el && el.classList && el.classList.contains('ml-li')) mlEdit(el.dataset.ml, +el.dataset.mi, el.value); });
  M.action('ml.anytime', (d) => { const l = S().masterLists.find((x) => x.id === d.id), t = l.lines[+d.i]; const id = 'a-' + M.uid(); M.store.set((s) => { s.anytime.unshift({ id, title: t.toLowerCase(), done: false }); }); M.toast(`${t} · sent to Anytime`, () => M.store.set((s) => { s.anytime = s.anytime.filter((a) => a.id !== id); })); });
  M.action('jump.m', (d) => { M.view.jumpM = addM(M.view.jumpM, +d.n); M.renderSheet(); });
  M.action('jump.scale', (d) => { M.view.jumpScale = d.id; M.renderSheet(); });
  M.pvHooks.jumpD = (st) => { if (st.value && M.view.sheet === 'day-jump') { const v = st.value; delete M.view.pv.jumpD; setTimeout(() => M.act('jump.go', { date: v }), 0); } };
  M.action('jump.go', (d) => { if (M.view.pv) delete M.view.pv.jumpD; const sc = M.view.jumpScale || 'day'; M.sheet.close(); M.route('/calendar/' + sc, { date: sc === 'year' ? d.date.slice(0, 4) + '-01-01' : d.date }); });
  M.action('move.go', (d) => { const tv = (M.view.pv && M.view.pv.mvT) || {}; M.sheet.close(); moveThing(d.src, d.id, d.from, d.date, tv.h == null ? null : +tv.h, tv.h == null ? null : +tv.d || 1); if (M.view.pv) { delete M.view.pv.mvT; delete M.view.pv.mvD; } });

  /* Mac: arrows step to the previous / next period */
  document.addEventListener('keydown', (ev) => {
    if (!M.view.path.startsWith('/calendar') || M.view.sheet || /INPUT|TEXTAREA/.test((ev.target || {}).tagName || '')) return;
    if (ev.key !== 'ArrowLeft' && ev.key !== 'ArrowRight') return;
    const b = document.querySelector(`.cal-nb[data-key="${ev.key === 'ArrowLeft' ? 'prev' : 'next'}"]`); if (b) { ev.preventDefault(); b.click(); }
  });

  /* ================================================================ sheets */
  M.registerSheet('day-jump', {
    size: 'sm',
    render(d, ctx) {
      if (M.view.sheetFresh || !M.view.jumpM) { M.view.jumpM = (d.date || TODAY).slice(0, 7) + '-01'; M.view.jumpScale = d.scale || 'day'; }
      const m = M.view.jumpM, cells = monthCells(m), sc = M.view.jumpScale, cur = d.date || TODAY;
      const lim = add(TODAY, 120), q0 = [['Today', TODAY], ['Tomorrow', add(TODAY, 1)], ['Next week', add(wkStart(TODAY), 7)]];
      const bd = C().bdays.map(([d0, pp]) => { let d1 = Y(TODAY) + d0.slice(4); if (d1 < TODAY) d1 = (Y(TODAY) + 1) + d0.slice(4); return [`${pp[0].toUpperCase() + pp.slice(1)}\u2019s birthday`, d1]; }).filter(([, d1]) => d1 <= add(TODAY, 60));
      const sp = C().spans.filter((x) => x.from > TODAY && x.from <= lim).map((x) => [x.title, x.from]);
      const dls = DL().filter((x) => x.date > TODAY && x.date <= lim && !x.ptask).map((x) => [x.ms ? `${projT(x.project)}: ${x.title}` : projT(x.project) || x.title, x.date]);
      const hol = Object.entries(HOL).filter(([d1]) => d1 > TODAY && d1 <= add(TODAY, 30)).map(([d1, t]) => [t[0].toUpperCase() + t.slice(1), d1]);
      const seen = new Set(); const quick = q0.concat(hol.concat(bd, sp, dls).sort((a1, b1) => (a1[1] < b1[1] ? -1 : 1))).filter(([l]) => !seen.has(l) && seen.add(l)).slice(0, 9);
      if (M.view.sheetFresh && M.view.pv) delete M.view.pv.jumpD;
      M.pv('jumpD', { value: null, month: (d.date || TODAY).slice(0, 7) + '-01', open: true, text: '', err: false });
      return `<h2 class="ttl sheet-title">Jump to a date</h2><div class="jp-sc">${U.seg([{ id: 'day', label: 'Day' }, { id: 'week', label: 'Week' }, { id: 'month', label: 'Month' }, { id: 'year', label: 'Year' }], sc, { action: 'jump.scale', cls: 'seg-sm' })}</div><div class="jp-q">${quick.map(([l, q]) => `<button class="chip jp-chip" data-action="jump.go" data-date="${q}">${l}</button>`).join('')}</div>${U.datePicker('jumpD', { none: false, past: true, open: true })}`;
    }
  });
  M.registerSheet('calendar-settings', {
    size: 'sm',
    render() {
      const c = C(), cnt = (id) => { let n = 0; weekDays(TODAY).forEach((d) => { n += itemsOn(d).filter((x) => x.cal === id).length; }); return n; };
      const hiddenNow = c.hidden.slice(); c.hidden = []; const counts = Object.fromEntries(CL().map((k) => [k.id, cnt(k.id)])); c.hidden = hiddenNow;
      return `<h2 class="ttl sheet-title">Calendars</h2><p class="sheet-sub">Hide a calendar to quiet a busy week.</p><div class="cs-list">${CL().map((k) => { const on = !c.hidden.includes(k.id); return `<div class="${cx('cs-row', on && 'on')}"><span class="cs-b"><input class="cs-in" value="${esc(k.name)}" aria-label="Calendar name" onchange="Mira.act('cal.rename',{id:'${k.id}',name:this.value})"/><span class="cs-s">${esc(k.src || '')}${counts[k.id] ? ` · ${counts[k.id]} this week` : ''}</span></span><button class="tog ${on ? 'on' : ''}" data-action="cal.hide" data-id="${k.id}" aria-label="${on ? 'Hide' : 'Show'} ${esc(k.name)}"><i></i></button></div>`; }).join('')}<form class="cs-add" data-submit="cal.newCal"><span class="cal-addp">${U.icon('plus', 14)}</span><input name="name" placeholder="New calendar" autocomplete="off"/></form></div><div class="cs-sec"><span class="k">Week starts on</span>${U.seg([{ id: '0', label: 'Sunday' }, { id: '1', label: 'Monday' }], String(ws()), { action: 'cal.ws', cls: 'seg-sm' })}</div><div class="cs-sec"><span class="k">Weekly reset day</span><div class="cs-days">${WSH.map((w, i) => `<button class="${cx('cs-day', c.resetDay === i && 'on', i === 4 && 'tod')}" data-action="cal.rd" data-id="${i}">${w}</button>`).join('')}</div></div><div class="sheet-acts"><button class="btn btn-dark" data-close-sheet>Done</button></div>`;
    }
  });
  M.registerSheet('weekly-reset', {
    size: 'md',
    render(d, ctx) {
      const s = S(), st = M.view.resetStep || 0, open = s.tasks.filter((t) => !t.done), names = ['Look back', 'Move what\u2019s open', 'Check focus', 'Plan the week'];
      const dots = `<div class="wr-dots">${names.map((n, i) => `<button class="${cx('wr-dot', i < st && 'done', i === st && 'cur')}" data-action="reset.go" data-i="${i}"><i></i><span>${n}</span></button>`).join('')}</div>`;
      let body = '';
      if (st === 0) {
        const done = s.tasks.filter((t) => t.done).length + C().tasks.filter((t) => t.done && weekDays(TODAY).includes(t.date)).length;
        body = `<div class="wr-stats"><div><b class="num">${done}</b><span>things done</span></div><div><b class="num">${S().habits.filter((h) => hSpan(h, weekDays(TODAY), 'week').pct >= 0.5).length}</b><span>habits on pace</span></div><div><b class="num">${S().pages.length}</b><span>pages written</span></div></div><div class="wr-moods">${weekDays(TODAY).filter((x) => x <= TODAY).map((x) => { const m = x === TODAY ? s.trackers.mood : (snapOn(x) || {}).mood; return m ? `<span>${U.moodFace(m, 36)}<em>${WSH[dow(x)]}</em></span>` : ''; }).join('')}</div><label class="wr-q"><span class="k">What worked, what didn\u2019t?</span><input class="rit-in hand" placeholder="one line…" value="${esc(C().resetLook)}" oninput="Mira.store.state.cal.resetLook=this.value"/></label>`;
      } else if (st === 1) {
        body = `<div class="wr-open">${open.map((t) => `<div class="close-row"><span>${esc(t.title)}</span><span class="close-acts">${U.btn('Next week', { action: 'reset.open', data: { id: t.id, to: 'next' }, kind: 'soft', size: 'sm' })}${U.btn('Anytime', { action: 'reset.open', data: { id: t.id, to: 'anytime' }, kind: 'ghost', size: 'sm' })}${U.btn('Let go', { action: 'reset.open', data: { id: t.id, to: 'go' }, kind: 'danger', size: 'sm' })}</span></div>`).join('') || '<p class="cal-empty hand">nothing left open</p>'}</div>${s.inbox.length ? `<div class="wr-inbox"><span class="k">Inbox</span>${s.inbox.map((i) => `<div class="close-row"><span>${esc(i.text)}</span><span class="meta">${esc(i.guess)}</span></div>`).join('')}<button class="btn-link" data-route="/inbox">Sort the Inbox →</button></div>` : ''}`;
      } else if (st === 2) {
        body = `<div class="wr-focus">${(M.sel ? M.sel.projects({ status: 'active' }) : s.projects).map((p) => `<div class="wr-p ${p.focus ? 'on' : ''}"><span class="wr-pb"><span class="ttl">${esc(p.title)}</span><span class="meta">${p.nextTitle ? `next: ${esc(p.nextTitle)} · ` : ''}${p.done}/${p.total}</span>${bar(p.pct || 0)}</span><button class="${cx('chip', p.focus && 'chip--on')}" data-action="reset.focus" data-id="${p.id}">${p.focus ? 'in focus' : 'not in focus'}</button></div>`).join('')}</div>${s.projects.find((p) => p.id === 'p-pvl' && !p.focus) ? `<p class="wr-mira">${U.pencil('paused 3 weeks. keep it paused?', { arrow: true })}</p>` : ''}`;
      } else {
        const nxt = Array.from({ length: 7 }, (_, i) => add('2026-12-21', i));
        body = `<div class="wr-next">${nxt.map((x) => `<div class="wr-nd"><span class="k">${WSH[dow(x)]} ${Dd(x)}</span>${itemsOn(x).filter((i) => !i.rep && !i.band).concat(tasksOn(x)).slice(0, 2).map((i) => `<span class="wr-ni">${esc(i.title)}</span>`).join('')}${allDayOn(x).slice(0, 1).map((a) => `<span class="wr-ni sp">${esc(a.title)}</span>`).join('')}</div>`).join('')}</div><span class="k">Pick a few from Anytime for next week</span><div class="wr-pick">${s.anytime.filter((a) => !a.done).slice(0, 6).map((a) => `<button class="chip" data-action="reset.pick" data-id="${a.id}" data-date="2026-12-21">+ ${esc(a.title)}</button>`).join('')}</div>`;
      }
      const nav = `<div class="sheet-acts">${st > 0 ? U.btn('Back', { action: 'reset.go', data: { i: st - 1 }, kind: 'ghost' }) : ''}${st < 3 ? U.btn('Next', { action: 'reset.go', data: { i: st + 1 }, kind: 'dark' }) + U.btn('Skip this step', { action: 'reset.go', data: { i: st + 1 }, kind: 'link' }) : U.btn('Finish the reset', { action: 'reset.finish', kind: 'dark' })}</div>`;
      return `<h2 class="ttl sheet-title">Weekly reset</h2><p class="sheet-sub">${weekLabel(TODAY)} · step ${st + 1} of 4 · ${names[st]}</p>${dots}<div class="wr-body" data-key="${st}">${body}</div>${nav}`;
    }
  });
  M.calFind = (id, date) => findAny(id, date);
  function findAny(id, date) {
    const c = C(); return c.tasks.find((t) => t.id === id) || (S().calTasks || []).find((t) => t.id === id) || c.events.find((e) => e.id === id) || (date ? itemsOn(date).find((x) => x.id === id) : null) || M.store.find(id);
  }
  M.registerSheet('cal-item', {
    size: 'sm',
    render(d) {
      const x = findAny(d.id, d.date); if (!x) return '<h2 class="ttl sheet-title">Not found</h2>';
      const date = x.date || d.date || TODAY, kind = x.kind || 'task', past = date < TODAY, cal = CL().find((k) => k.id === (x.cal || 'personal'));
      const rows = [['When', `${dayShort(date)}${x.h != null ? ` · ${M.fmtH(x.h, true)} – ${M.fmtH(x.h + (x.d || 1), true)}` : ''}`]];
      if (cal && kind !== 'task') rows.push(['Calendar', esc(cal.name)]);
      if (x.rep) rows.push(['Repeats', repText(x, date)]);
      if (x.project) rows.push(['Project', `<button class="btn-link" data-route="/vision/project" data-p-id="${x.project}">${esc(projT(x.project))} →</button>`]);
      if (x.moved) rows.push(['Now', `<button class="btn-link" data-route="${x.moved === 'today' ? '/today' : '/vision/anytime'}">On ${x.moved === 'today' ? 'Today' : 'Anytime'} →</button>`]);
      if (x.done && x.doneAt) rows.push(['Done', esc(x.doneAt)]);
      const acts = (kind === 'task' && !x.moved ? U.btn(x.done ? 'Mark not done' : past ? 'Check off late' : 'Mark done', { action: 'cal.task', data: { id: x.id, date }, kind: 'dark' }) : '') + (!past ? U.btn('Move to', { sheet: 'cal-move', data: { id: x.id, src: 'block', date }, kind: 'ghost' }) : '') + U.btn('Open the day', { route: '/calendar/day', data: { pDate: date }, kind: 'ghost' });
      const live = S().schedule.includes(x) || S().tasks.includes(x);
      const ed = U.btn('Edit', { sheet: 'edit', data: { id: x.id, date }, kind: 'ghost', icon: 'pencil' });
      return `<h2 class="ttl sheet-title ${x.done ? 'struck' : ''}">${esc(x.title)}</h2>${x.sub ? `<p class="sheet-sub">${esc(x.sub)}</p>` : ''}<dl class="item-dl">${rows.map(([k, v]) => `<dt>${k}</dt><dd>${v}</dd>`).join('')}</dl><div class="sheet-acts">${acts}${ed}<button class="btn btn-danger" data-action="cal.del" data-id="${x.id}" data-date="${date}">Delete</button></div>`;
    }
  });
  const tpCenter = () => requestAnimationFrame(() => document.querySelectorAll('.tp-col').forEach((c) => { const o = c.querySelector('.tp-v.on'); if (o) c.scrollTop = o.offsetTop - c.clientHeight / 2 + o.offsetHeight / 2; }));
  const REP = { morning: 'Every day', night: 'Every day', work: 'Weekdays', standup: 'Weekdays', muay: 'Every Monday', spanish: 'Every Wednesday', bible: 'Every Thursday', church: 'Every Sunday', reset: 'Every Sunday', walk: 'Tue to Fri' };
  const repText = (x) => REP[String(x.id).split('@')[0]] || 'Repeats';
  /** remove anything calendar-side; returns an undo */
  function removeItem(id, date, span) {
    const s = S(), c = C(), snap = JSON.stringify({ c, sch: s.schedule, tasks: s.tasks, ct: s.calTasks || [] });
    let title = '';
    M.store.set(() => {
      if (span) { const i = c.spans.findIndex((x) => x.id === id); if (i >= 0) title = c.spans.splice(i, 1)[0].title; return; }
      for (const arr of [c.tasks, c.events, s.calTasks || [], s.schedule, s.tasks]) { const i = arr.findIndex((x) => x.id === id); if (i >= 0) { title = arr[i].title; arr.splice(i, 1); return; } }
      const rep = itemsOn(date).find((x) => x.id === id); if (rep) { title = rep.title; c.exc[id] = true; }
    });
    return [title, () => M.store.set(() => { const o = JSON.parse(snap); s.cal = o.c; s.schedule = o.sch; s.tasks = o.tasks; s.calTasks = o.ct; })];
  }
  M.action('cal.del', (d) => {
    const x = d.span ? C().spans.find((y) => y.id === d.id) : findAny(d.id, d.date); if (!x) return;
    const one = x.rep ? ' on ' + dayShort(d.date) : '';
    M.confirmDanger({ title: `Delete “${x.title}”${one}?`, body: x.rep ? 'Only this day. The rest of the series stays.' : '', label: 'Delete', onConfirm: () => { const [t, undo] = removeItem(d.id, d.date, d.span); M.toast(`Deleted ${t}`, undo); } });
  });

  /* ---------------- span-edit: a multi-day event (title, first and last day, calendar) */
  M.registerSheet('span-edit', {
    size: 'md',
    enter: 'span.save',
    init(d) { const x = C().spans.find((y) => y.id === d.id); if (!x) return; M.view.spd = { id: x.id, title: x.title, cal: x.cal || 'personal', err: false }; M.pvReset('spF', { value: x.from, month: x.from.slice(0, 7) + '-01', open: false, text: '', err: false }); M.pvReset('spT', { value: x.to, month: x.to.slice(0, 7) + '-01', open: false, text: '', err: false }); },
    render(d) {
      const f = M.view.spd; if (!f || f.id !== d.id) { this.init(d); } const g = M.view.spd; if (!g) return '<h2 class="ttl sheet-title">Not found</h2>';
      const a = (M.view.pv.spF || {}).value, b = (M.view.pv.spT || {}).value, bad = a && b && b < a;
      return `<input class="ed-title ttl ced-title ${g.err ? 'bad' : ''}" value="${esc(g.title)}" aria-label="Title" oninput="Mira.view.spd.title=this.value" autofocus/>${g.err ? '<span class="v-hint">Give it a name</span>' : ''}
<div class="ced-row ced-col"><span class="k">First day</span>${U.datePicker('spF', { none: false, past: true })}</div>
<div class="ced-row ced-col"><span class="k">Last day</span>${U.datePicker('spT', { none: false, past: true })}${bad ? '<span class="v-hint">Ends before it starts</span>' : a && b ? `<span class="meta">${diff(a, b) + 1} days</span>` : ''}</div>
<div class="ced-row"><span class="k">Calendar</span><div class="ed-chips">${CL().map((k) => U.chip(k.name, { kind: k.id === g.cal ? 'on' : 'neutral', action: 'span.cal', data: { id: k.id } })).join('')}</div></div>
<div class="sheet-acts"><button class="btn btn-dark" data-action="span.save">Save</button><button class="btn btn-ghost" data-close-sheet>Cancel</button><button class="btn btn-danger" data-action="cal.del" data-id="${g.id}" data-span="1">Delete</button></div>`;
    }
  });
  M.action('span.cal', (d) => { M.view.spd.cal = d.id; M.renderSheet(); });
  M.action('span.save', () => {
    const g = M.view.spd, a = M.view.pv.spF.value, b = M.view.pv.spT.value, title = (g.title || '').trim();
    if (!title) { g.err = true; M.renderSheet(); return; }
    if (!a || !b || b < a) { M.renderSheet(); return; }
    const x = C().spans.find((y) => y.id === g.id), old = Object.assign({}, x);
    M.store.set(() => { Object.assign(x, { title, from: a, to: b, cal: g.cal }); });
    M.sheet.close(); M.toast(`Saved · ${dayShort(a)} – ${dayShort(b)}`, () => M.store.set(() => { Object.assign(x, old); }));
  });

  M.registerSheet('cal-span', {
    size: 'sm',
    render(d) {
      const x = C().spans.find((y) => y.id === d.id); if (!x) return '<h2 class="ttl sheet-title">Not found</h2>';
      const n = diff(x.from, x.to) + 1, cal = CL().find((k) => k.id === (x.cal || 'personal'));
      const rows = [['When', `${dayShort(x.from)} – ${dayShort(x.to)} · ${n} days`]];
      if (cal) rows.push(['Calendar', esc(cal.name)]);
      if (x.project) rows.push(['Project', `<button class="btn-link" data-route="/vision/project" data-p-id="${x.project}">${esc(projT(x.project))} →</button>`]);
      return `<h2 class="ttl sheet-title">${esc(x.title)}</h2>${d.date ? `<p class="sheet-sub">day ${diff(x.from, d.date) + 1} of ${n}</p>` : ''}<dl class="item-dl">${rows.map(([k, v]) => `<dt>${k}</dt><dd>${v}</dd>`).join('')}</dl><div class="sheet-acts">${U.btn('Open the first day', { route: '/calendar/day', data: { pDate: x.from }, kind: 'ghost' })}${U.btn('Edit', { sheet: 'span-edit', data: { id: x.id }, kind: 'ghost', icon: 'pencil' })}<button class="btn btn-danger" data-action="cal.del" data-id="${x.id}" data-span="1">Delete</button></div>`;
    }
  });
  M.registerSheet('cal-move', {
    size: 'sm',
    init(d) { const x = d.src === 'any' ? S().anytime.find((a) => a.id === d.id) : d.src === 'inbox' ? S().inbox.find((a) => a.id === d.id) : findAny(d.id, d.date); M.pvReset('mvT', { h: x && x.h != null ? x.h : null, d: x && x.d ? x.d : 1, open: false, text: '', err: false }); M.pvReset('mvD', { value: null, month: TODAY.slice(0, 7) + '-01', open: true, text: '', err: false }); M.view.moveCtx = d; },
    render(d) {
      const x = d.src === 'any' ? S().anytime.find((a) => a.id === d.id) : d.src === 'inbox' ? S().inbox.find((a) => a.id === d.id) : findAny(d.id, d.date);
      const t = x ? x.title || x.text : '';
      if (!M.view.pv.mvT) this.init(d);
      M.view.moveCtx = d;
      const base = d.date && d.date >= TODAY ? d.date : TODAY, days = Array.from({ length: 7 }, (_, i) => add(base > TODAY ? wkStart(base) : TODAY, i)).filter((q) => q >= TODAY);
      const time = U.timePicker('mvT', { dur: true, none: 'No time' });
      const date = U.datePicker('mvD', { none: false, quick: false, open: true, past: false });
      return `<h2 class="ttl sheet-title">Move to</h2><p class="sheet-sub">${esc(t)}</p><div class="mv-time">${time}</div><div class="mv-days">${days.map((q) => `<button class="mv-d ${q === TODAY ? 'today' : ''}" data-action="move.go" data-id="${d.id}" data-src="${d.src}" data-from="${d.date || ''}" data-date="${q}"><span class="k">${q === TODAY ? 'today' : WSH[dow(q)]}</span><b class="num">${Dd(q)}</b><span class="mv-n">${((n) => n ? n + (n === 1 ? ' thing' : ' things') : '')(itemsOn(q).filter((i) => !i.band && !i.rep).length + tasksOn(q).length)}</span></button>`).join('')}</div><div class="mv-other"><span class="k">Another day</span>${date}</div><div class="sheet-acts"><button class="btn btn-ghost" data-close-sheet>Cancel</button></div>`;
    }
  });
  M.pvHooks.mvD = (st) => { const d = M.view.moveCtx; if (!st.value || !d || M.view.sheet !== 'cal-move') return; const iso = st.value; setTimeout(() => M.act('move.go', { id: d.id, src: d.src, from: d.date || '', date: iso }), 0); };
  M.action('move.m', (d) => { M.view.moveM = addM(M.view.moveM, +d.n); M.renderSheet(); });
  M.action('move.h', (d) => { M.view.moveH = d.h; M.view.movePick = false; if (d.h) M.view.moveD = M.view.moveD || 1; M.renderSheet(); });
  M.action('move.pick', () => { M.view.movePick = !M.view.movePick; if (M.view.moveH === '') M.view.moveH = '9'; M.renderSheet(); });
  const setT = (h12, mi, pm) => { const h = (h12 % 12) + (pm ? 12 : 0); M.view.moveH = String(h + mi / 60); M.renderSheet(); };
  const cur = () => { const H = +M.view.moveH || 9, hh = Math.floor(H); return { h12: ((hh + 11) % 12) + 1, mi: Math.round((H - hh) * 60), pm: hh >= 12 }; };
  M.action('move.th', (d) => { const c = cur(); setT(+d.v, c.mi, c.pm); });
  M.action('move.tm', (d) => { const c = cur(); setT(c.h12, +d.v, c.pm); });
  M.action('move.ap', (d) => { const c = cur(); setT(c.h12, c.mi, d.v === 'pm'); });
  M.action('move.dur', (d) => { const v = +d.v; if (v > 0) M.view.moveD = v; M.renderSheet(); });
})(window.Mira);
