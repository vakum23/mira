/* Mira prototype · the shared model (C-1, C-2). Loaded right after data.js.
   data.js + this file are the single source of truth for projects (milestones → tasks, deadlines) and habit history.
   Every count on every page comes from M.sel.* — never store or hard-code a done/total/streak elsewhere. */
(function (M) {
  'use strict';
  const TODAY = '2026-12-17', TODAY_D = 17;
  const iso = (d) => '2026-12-' + String(d).padStart(2, '0');
  const dowOf = (d) => (d - 14 + 70) % 7; // December 2026: Mon = 0 (Dec 14 is a Monday)
  M.MODEL = { TODAY, iso, dowOf };

  /* ------------------------------------------------------------------ seed: projects and habit history */
  /* Applied by main.js AFTER every page's seed wrapper, so these counts always win over any local copy. */
  M.applyModel = function (s, phase) {
    s.prefs = Object.assign({ weekStart: 'Mon' }, s.prefs || {});
    let n = 0;
    // a project task. ref = the id of the same task on Today / Anytime / schedule, so done state is shared
    const T = (t, done, o) => Object.assign({ id: 'pt-' + (++n), t, done: !!done }, o || {});
    const P = (id) => s.projects.find((p) => p.id === id);
    s.areas = ['Writing', 'Side projects'];

    Object.assign(P('p-club'), {
      title: 'social club', area: 'Side projects', status: 'active', focus: true,
      deadline: 'Mar 31', deadlineKind: 'hard', due: '2027-03-31',
      milestones: [
        { id: 'm-c1', t: 'name and concept', due: '2026-12-11', tasks: [T('pick a name', 1), T('write the one-pager', 1, { subs: [{ t: 'who it is for', done: true }, { t: 'first three meetups', done: true }] }), T('ask zoya to co-host', 0, { ref: 't-zoya' })] },
        { id: 'm-c2', t: 'find a venue', due: '2027-02-15', tasks: [T('visit three venues', 0, { subs: [{ t: 'The Loft on 9th', done: true }, { t: 'Garden Room', done: true }, { t: 'Mercer Hall · Mon 6 PM', done: false }] }), T('venue shortlist', 0, { ref: 't-venue' }), T('compare capacity and dates', 0)] },
        { id: 'm-c3', t: 'founding members', due: '2027-03-01', tasks: [T('list 40 people to invite', 0), T('interest form', 0, { subs: [{ t: 'draft the questions', done: true }, { t: 'test it with zoya', done: false }] }), T('send the invites', 0)] },
        { id: 'm-c4', t: 'first event', due: '2027-03-31', tasks: [T('pay the venue deposit', 0, { date: '2027-03-01' }), T('plan the book swap night', 0), T('run of show', 0)] }
      ]
    });
    Object.assign(P('p-stars'), {
      area: 'Writing', status: 'active', focus: true,
      deadline: 'June 30', deadlineKind: 'soft', due: '2027-06-30',
      milestones: [
        { id: 'm-s1', t: 'act one · chapters 1 to 6', tasks: [T('chapters 1 to 3', 1), T('chapters 4 and 5', 1), T('chapter 6 · 2,400 words', 1)] },
        { id: 'm-s2', t: 'act two · chapters 7 to 12', due: '2027-02-28', tasks: [T('draft ch 7', 0, { ref: 's-ch7', subs: [{ t: 'arrival at the observatory', done: true }, { t: 'the protector lies', done: false }, { t: 'end on the second star', done: false }] }), T('ch 8 beats', 1), T('draft ch 8', 0), T('chapters 9 to 12', 0)] },
        { id: 'm-s3', t: 'act three · chapters 13 to 24', due: '2027-05-31', tasks: [T('outline the ending', 0), T('chapters 13 to 18', 0), T('chapters 19 to 24', 0)] },
        { id: 'm-s4', t: 'read-through', due: '2027-06-30', tasks: [T('print and read it once', 0), T('notes for the revision', 0)] }
      ]
    });
    Object.assign(P('p-pvl'), { area: 'Writing', status: 'paused', focus: false, deadline: null, deadlineKind: null, due: null,
      milestones: [{ id: 'm-v1', t: 'act one', tasks: [T('chapters 1 to 3', 1), T('outline act two', 0)] }] });
    Object.assign(P('p-pr'), { area: null, status: 'active', focus: true,
      deadline: 'Jan 12', deadlineKind: 'hard', due: '2027-01-12',
      milestones: [
        { id: 'm-p1', t: 'flights', tasks: [T('book flights', 1), T('passport still valid', 1)] },
        { id: 'm-p2', t: 'stay', due: '2026-12-31', tasks: [T('confirm puerto rico airbnb', 0, { ref: 'a-1' })] },
        { id: 'm-p3', t: 'packing list', due: '2027-01-10', tasks: [T('sunscreen and snorkel', 0), T('download offline maps', 0)] }
      ] });
    Object.assign(P('p-mira'), { area: 'Side projects', status: 'active', focus: false, deadline: null, deadlineKind: null, due: null,
      milestones: [
        { id: 'm-m1', t: 'Today design', tasks: [T('Studio direction', 1), T('Stationery schedule', 1)] },
        { id: 'm-m2', t: 'prototype', tasks: [T('Vision pages', 0), T('design review prep', 0, { ref: 's-review' })] }
      ] });
    const upsert = (list, x) => { const i = list.findIndex((y) => y.id === x.id); if (i < 0) list.push(x); else list[i] = Object.assign(list[i], x); };
    [
      { id: 'p-dj', title: 'learn to DJ', area: 'Side projects', status: 'someday', focus: false, deadline: null, deadlineKind: null, due: null, milestones: [] },
      { id: 'p-cards', title: 'holiday cards', area: null, status: 'done', focus: false, deadline: 'Dec 12', deadlineKind: 'soft', due: '2026-12-12',
        milestones: [{ id: 'm-h1', t: 'cards', tasks: [T('pick the card', 1), T('write 24 cards', 1), T('post them', 1)] }] }
    ].forEach((x) => upsert(s.projects, x));
    // done / total / next are live getters over the selector, so even old code reading p.done gets the one true number
    s.projects.forEach((p) => {
      ['done', 'total', 'next', 'pct'].forEach((k) => { delete p[k]; Object.defineProperty(p, k, { configurable: true, enumerable: false, get: () => { const c = sel.project(p); return k === 'next' ? c.nextTitle : c[k]; }, set() {} }); });
    });

    /* habits: rhythm + December log. log[i] is Dec (i+1). 1/0 = done/missed, null = not scheduled, number = amount.
       Today (Dec 17) is never stored in the log: it is derived live from doneToday or the trackers. */
    const H = (id) => s.habits.find((h) => h.id === id);
    const rnd = (seed) => { let x = seed; return () => { x = (x * 9301 + 49297) % 233280; return x / 233280; }; };
    const hist = (seed, rate, days) => { const r = rnd(seed); return Array.from({ length: 16 }, (_, i) => (days && !days.includes(dowOf(i + 1)) ? null : r() < rate ? 1 : 0)); };
    Object.assign(H('h-spanish'), { kind: 'days', days: [0, 1, 2, 3, 4, 5, 6], log: Array(16).fill(1), streakBefore: 7, rhythm: 'every day' });
    Object.assign(H('h-vitamins'), { kind: 'days', days: [0, 1, 2, 3, 4, 5, 6], log: hist(7, 0.92).map((v, i) => (i >= 12 ? 1 : v)), streakBefore: 0, rhythm: 'every morning', via: 'morning routine' });
    Object.assign(H('h-bible'), { kind: 'week', per: 3, log: [0, 1, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 0, 1, 0], rhythm: '3 times a week' });
    Object.assign(H('h-steps'), { kind: 'amount', amount: 15000, unit: 'steps', log: [16200, 12100, 15800, 9400, 15300, 17800, 11000, 15600, 15100, 13900, 18200, 15400, 16100, 14800, 15900, 15200], rhythm: '15,000 a day' });
    Object.assign(H('h-reading'), { kind: 'amount', amount: 20, unit: 'pages', log: [22, 20, 31, 12, 20, 40, 25, 20, 8, 20, 22, 26, 20, 18, 24, 24], rhythm: '20 pages a day' });
    const muay = hist(3, 0.85, [0, 2, 5]); muay[13] = 1; muay[15] = 1;
    [
      { id: 'h-muay', title: 'muay thai', rhythm: 'Mon, Wed, Sat', kind: 'days', days: [0, 2, 5], doneToday: false, log: muay },
      { id: 'h-dj', title: 'practice djing', rhythm: '4 times a month', kind: 'month', per: 4, doneToday: false, log: [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0] }
    ].forEach((x) => upsert(s.habits, x));
    s.habits.forEach((h) => { delete h.streak; delete h.count; delete h.week; delete h.target; h.hist = h.log; if (h.kind === 'amount') h.amounts = h.log; /* legacy aliases */ });
    return s;
  };

  /* ------------------------------------------------------------------ selectors */
  const S = () => M.store.state;
  const sel = (M.sel = {});

  /** Is a project task done? Follows ref to the live task on Today / Anytime / schedule. */
  sel.taskDone = (t) => { if (t.ref) { const r = M.store.find(t.ref); if (r) return !!r.done; } return !!t.done; };

  /** project(id) → the project with everything computed:
      { ...p, tasks:[{...t, done, milestone}], done, total, pct, next:{task, milestone}|null, nextTitle,
        milestones:[{...m, done, total, doneN, current}], deadline:{date,kind,label}|null, daysLeft } */
  sel.project = (id) => {
    const p = typeof id === 'string' ? S().projects.find((x) => x.id === id) : id; if (!p) return null;
    const ms = (p.milestones || []).map((m) => { const ts = (m.tasks || []).map((t) => Object.assign({}, t, { done: sel.taskDone(t), milestone: m.id })); const d = ts.filter((t) => t.done).length; return Object.assign({}, m, { tasks: ts, doneN: d, total: ts.length, done: ts.length ? d === ts.length : !!m.done }); });
    const tasks = ms.flatMap((m) => m.tasks), done = tasks.filter((t) => t.done).length;
    let next = null; for (const m of ms) { const t = m.tasks.find((x) => !x.done); if (t) { next = { task: t, milestone: m }; break; } }
    const cur = next ? next.milestone.id : null; ms.forEach((m) => { m.current = m.id === cur; });
    const dl = p.due ? { date: p.due, kind: p.deadlineKind || 'soft', label: p.deadline || p.due } : null, daysLeft = dl ? Math.round((new Date(dl.date) - new Date(TODAY)) / 864e5) : null;
    return Object.assign({}, p, { milestones: ms, tasks, done, total: tasks.length, pct: tasks.length ? done / tasks.length : p.status === 'done' ? 1 : 0, next, nextTitle: next ? next.task.t : '', deadline: dl, daysLeft });
  };
  /** projects({status, focus}) → computed projects, in focus first */
  sel.projects = (f) => S().projects.filter((p) => (!f || ((f.status == null || p.status === f.status) && (f.focus == null || !!p.focus === f.focus)))).map((p) => sel.project(p)).sort((a, b) => (b.focus ? 1 : 0) - (a.focus ? 1 : 0));
  /** deadlines(from, to) → [{date, kind, label, title, project, milestone?}] across projects (milestone due dates included, labelled as milestones) */
  sel.deadlines = (from, to) => {
    const out = [];
    S().projects.forEach((p) => {
      const pd = sel.project(p).deadline; if (pd) out.push({ date: pd.date, kind: pd.kind, label: pd.label, title: p.title, project: p.id });
      (p.milestones || []).forEach((m) => { if (m.due && m.due !== (pd || {}).date) out.push({ date: m.due, kind: 'milestone', title: m.t, project: p.id, milestone: m.id }); (m.tasks || []).forEach((t) => { if (t.date) out.push({ date: t.date, kind: 'task', title: t.t, project: p.id }); }); });
    });
    return out.filter((d) => (!from || d.date >= from) && (!to || d.date <= to)).sort((a, b) => (a.date < b.date ? -1 : 1));
  };

  /* habits */
  const todayVal = (h) => {
    const s = S();
    if (h.id === 'h-steps') return s.trackers.steps;
    if (h.id === 'h-reading') return s.trackers.reading.page - s.trackers.reading.startPage;
    return h.doneToday ? 1 : 0;
  };
  const metOn = (h, v) => (v == null ? null : h.kind === 'amount' ? v >= h.amount : v === 1);
  /** day(h, d) → { iso, d, dow, v, state:'done'|'missed'|'open'|'off'|'future' } for Dec d */
  sel.habitDay = (h, d) => {
    if (typeof h === 'string') h = S().habits.find((x) => x.id === h);
    const sched = h.kind !== 'days' || h.days.includes(dowOf(d));
    if (d > TODAY_D) return { iso: iso(d), d, dow: dowOf(d), v: null, state: sched ? 'future' : 'off' };
    const v = d === TODAY_D ? todayVal(h) : h.log[d - 1];
    const met = metOn(h, v);
    let state = met ? 'done' : !sched ? 'off' : d === TODAY_D ? 'open' : h.kind === 'week' || h.kind === 'month' ? 'off' : 'missed';
    if (h.kind === 'amount' && d === TODAY_D && !met) state = 'open';
    return { iso: iso(d), d, dow: dowOf(d), v, state };
  };
  /** Is the habit due today? days: scheduled today · week/month: period target not met yet · amount: always */
  sel.habitDueToday = (h) => {
    if (typeof h === 'string') h = S().habits.find((x) => x.id === h);
    if (h.kind === 'days') return h.days.includes(dowOf(TODAY_D));
    if (h.kind === 'week' || h.kind === 'month') return periodDone(h) < h.per || sel.habitDay(h, TODAY_D).state === 'done';
    return true;
  };
  /**
   * habitStats(id, range) — range: 'today' | 'week' (Mon 14 – Sun 20) | 'month' (December) | {from:d, to:d}
   * → { done, due, pct, goal, value, unit, streak, streakLabel, sub, days:[habitDay…] }
   *   done  = days met in range (week/month kinds: sessions in range)
   *   due   = scheduled days in range up to today, or the period target for week/month kinds
   *   streak= consecutive met days ending today (or yesterday if today is still open); periods met for week/month kinds
   */
  const countIn = (h, a, b) => { let c = 0; for (let d = a; d <= Math.min(b, TODAY_D); d++) if (sel.habitDay(h, d).state === 'done') c++; return c; };
  const periodDone = (h) => (h.kind === 'week' ? countIn(h, 14, 20) : countIn(h, 1, 31));
  sel.habitStats = (id, range) => {
    const h = typeof id === 'string' ? S().habits.find((x) => x.id === id) : id; if (!h) return null;
    const r = range === 'today' ? { from: TODAY_D, to: TODAY_D } : range === 'week' ? { from: 14, to: 20 } : range === 'month' || !range ? { from: 1, to: 31 } : range;
    const days = []; for (let d = r.from; d <= r.to; d++) days.push(sel.habitDay(h, d));
    const past = days.filter((x) => x.d <= TODAY_D);
    const done = past.filter((x) => x.state === 'done').length;
    let due;
    if (h.kind === 'week') due = range === 'month' ? Math.ceil(31 / 7) * h.per : h.per;
    else if (h.kind === 'month') due = h.per;
    else due = past.filter((x) => x.state !== 'off').length;
    // streak
    let streak = 0;
    if (h.kind === 'week' || h.kind === 'month') {
      streak = h.kind === 'week' ? [[1, 6], [7, 13]].filter(([a, b]) => { let c = 0; for (let d = a; d <= b; d++) if (sel.habitDay(h, d).state === 'done') c++; return c >= h.per; }).length : 0;
    } else {
      let d = TODAY_D; if (sel.habitDay(h, d).state !== 'done') d--;
      for (; d >= 1; d--) { const st = sel.habitDay(h, d).state; if (st === 'off') continue; if (st !== 'done') break; streak++; }
      if (d === 0) streak += h.streakBefore || 0;
    }
    const today = sel.habitDay(h, TODAY_D);
    const value = h.kind === 'amount' ? today.v : null;
    const pct = range === 'today' ? (h.kind === 'amount' ? Math.min(1, value / h.amount) : h.kind === 'week' || h.kind === 'month' ? Math.min(1, periodDone(h) / h.per) : today.state === 'done' ? 1 : 0) : due ? Math.min(1, done / due) : 0;
    let sub;
    if (h.kind === 'amount') sub = value >= h.amount ? (h.unit === 'pages' ? value + ' pages today' : 'closed for today') : h.unit === 'pages' ? `${value} of ${h.amount} pages` : (h.amount - value).toLocaleString() + ' to go';
    else if (h.kind === 'week') sub = `${periodDone(h)} of ${h.per} this week`;
    else if (h.kind === 'month') sub = `${periodDone(h)} of ${h.per} this month`;
    else if (h.via) sub = h.via;
    else sub = streak ? streak + (streak === 1 ? ' day' : ' days') : '';
    return { id: h.id, done, due, pct, goal: h.amount || h.per || 1, value, unit: h.unit || '', streak, streakLabel: h.kind === 'week' ? streak + ' weeks met' : h.kind === 'month' ? streak + ' months met' : streak + ' days', sub, todayState: today.state, days };
  };
  /** habitsToday() → { list:[habit due today], done, total } — the one rule for "x of N today" */
  sel.habitsToday = () => { const list = S().habits.filter((h) => sel.habitDueToday(h)); return { list, done: list.filter((h) => sel.habitDay(h, TODAY_D).state === 'done').length, total: list.length }; };

  /** counts.today() → { events, tasks, tasksDone } — the one count for Today and Day(today) headers */
  sel.counts = { today: () => { const s = S(); const ev = s.schedule.filter((x) => x.kind === 'event' && !x.band).length; const all = s.tasks; return { events: ev, tasks: all.length, tasksDone: all.filter((t) => t.done).length }; } }; // the to-do list as rendered; timed tasks live on the schedule

  /* ---- preferences: week start (one setting, read everywhere) */
  const WD = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  /** weekStart() → { name:'Mon', jsDay:1, label:'Monday' } */
  sel.weekStart = () => { const n = (S().prefs || {}).weekStart || 'Mon', j = WD.indexOf(n); return { name: n, jsDay: j, label: ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'][j] }; };
  /** weekOf(isoDate) → [7 ISO dates] starting on the week-start day */
  sel.weekOf = (isoD) => { const [y, m, d] = (isoD || TODAY).split('-').map(Number); const dt = new Date(y, m - 1, d); const back = (dt.getDay() - sel.weekStart().jsDay + 7) % 7; dt.setDate(dt.getDate() - back); return Array.from({ length: 7 }, (_, i) => { const x = new Date(dt); x.setDate(dt.getDate() + i); return `${x.getFullYear()}-${String(x.getMonth() + 1).padStart(2, '0')}-${String(x.getDate()).padStart(2, '0')}`; }); };
  /** setWeekStart('Sun'|'Mon'|…) — the only writer. Keeps Calendar's and Settings' older copies in step. */
  M.setWeekStart = (name) => { M.store.set((s) => { s.prefs.weekStart = name; if (s.cal) s.cal.weekStart = WD.indexOf(name); if (M.view.sys) M.view.sys.weekStart = name; }); };
  /** placeOnDay(item, iso) — the one writer for "this now lives on another day". Untimed → s.calTasks; timed → s.cal.tasks at the same time. Returns an undo fn. */
  M.placeOnDay = (x, iso) => {
    const s = S(); s.calTasks = s.calTasks || [];
    if (((s.cal || {}).tasks || []).some((t) => t.date === iso && (t.ref === x.id || t.id === x.id))) return () => {}; // already lives on that day
    if (x.h != null) { const c = s.cal || (s.cal = { tasks: [] }); c.tasks = c.tasks || []; const t = { id: x.id + '@' + iso, date: iso, h: x.h, d: x.d || 1, title: x.title, sub: x.sub || '', done: false, project: x.project || null }; c.tasks.push(t); return () => { c.tasks = c.tasks.filter((y) => y !== t); }; }
    const t = { id: x.id, date: iso, title: x.title, done: false, project: x.project || null }; s.calTasks = s.calTasks.filter((y) => y.id !== x.id); s.calTasks.push(t); return () => { s.calTasks = s.calTasks.filter((y) => y !== t); };
  };
  /** inboxWaiting() → the items still waiting (the badge and the Waiting tab both use this) */
  sel.inboxWaiting = () => (S().inbox || []).filter((x) => !x.filed && !x.done && !(x.age >= 14)); // 14+ days old folds into Unsorted

  /** miraLine() → Mira's one line for Today, derived from what is actually open and happening now */
  /** tomorrow() → first timed event on Dec 18 (routines skipped) */
  sel.tomorrowFirst = () => { const ev = ((S().cal || {}).events || []).filter((e) => e.date === '2026-12-18' && e.kind !== 'routine' && e.h != null).sort((a, b) => a.h - b.h)[0]; return ev ? { title: ev.title, time: M.fmtH(ev.h).replace(':00', '') + (ev.h < 12 ? ' AM' : ' PM'), h: ev.h } : { title: 'standup', time: '10 AM', h: 10 }; };
  sel.tomorrowLine = () => { const f = sel.tomorrowFirst(); return `Tomorrow starts with ${/^[a-z]/.test(f.title) && !/^(call|lunch)/.test(f.title) ? 'the ' : ''}${f.title} at ${f.time.replace(' AM', '').replace(' PM', '')}.`; };
  sel.miraLine = () => {
    const s = S(), now = M.now(), ph = M.phaseOf(now);
    if (s.ritual && s.ritual.closed) return sel.tomorrowLine();
    const cur = s.schedule.find((x) => !x.band && x.h <= now && x.h + x.d > now && !x.done);
    if (cur && cur.session) return `${M.fmtDur(cur.h + cur.d - now)} left on your ${cur.title}.`;
    if (ph === 'pm') {
      const openT = s.tasks.filter((t) => !t.done).length;
      const ch = s.schedule.find((x) => x.id === 's-ch7' && !x.done);
      return openT ? `${openT} still open${ch ? ', then ch 7' : ''}. Lights out by 11.` : 'All done. Lights out by 11 for 8 hours.';
    }
    const walk = s.schedule.find((x) => x.session && !x.done);
    if (ph === 'mid') return walk && walk.h > now ? 'Walk at 5:30 closes your steps before bible study.' : 'Bible study at 6:15. Leave by 6:05.';
    return s.line;
  };

  /* keep the store free of duplicates if an older page seed pushes the same project/habit again */
  M.dedupe = (s) => { ['projects', 'habits'].forEach((k) => { const seen = new Map(); (s[k] || []).forEach((x) => seen.set(x.id, Object.assign(seen.get(x.id) || {}, x))); s[k] = Array.from(seen.values()); }); return s; };
})(window.Mira);
