/* Mira prototype · shared pickers (core). Paper-styled, no native selects, spinners or time inputs.
   Each picker is a controlled widget bound to a state slot M.view.pv[key]. Read the value back from M.pv(key).
   Changing a picker re-renders the open sheet (or the page) and calls M.pvHooks[key](value) if registered.

   U.datePicker(key, {value:ISO|null, none:'Anytime'|false, quick:true, open:false, noYear:false})  → value: ISO date or null (noYear: birthdays — "Aug 21" label, no quick chips, any day; ignore the ISO year)
   U.timePicker(key, {h:decimal|null, d:hours, dur:true, none:'No time'|false, open:false}) → value: {h, d}
   U.repeatPicker(key, {rule})                                                            → value: rule
     rule = {freq:'none'|'daily'|'weekdays'|'weekly'|'monthly'|'custom', every:n, unit:'day'|'week'|'month', days:[0..6 Mon=0], until:ISO|null}
   M.parseDate(text, todayISO) / M.parseTime(text) / U.repeatLabel(rule) / U.dateLabel(iso) are exported helpers. */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx;
  const TODAY = '2026-12-17';
  const iso = (dt) => `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, '0')}-${String(dt.getDate()).padStart(2, '0')}`;
  const toDate = (s) => { const [y, m, d] = s.split('-').map(Number); return new Date(y, m - 1, d); };
  const addDays = (s, n) => { const d = toDate(s); d.setDate(d.getDate() + n); return iso(d); };
  const MONTHS = ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august', 'september', 'october', 'november', 'december'];
  const DAYS = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];
  const DOW = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']; // rule.days index: Mon = 0

  M.view.pv = M.view.pv || {};
  M.pvHooks = M.pvHooks || {};
  /** M.pv(key, init?) — the picker's state; init seeds it once */
  M.pv = (key, init) => { if (!M.view.pv[key] && init) M.view.pv[key] = JSON.parse(JSON.stringify(init)); return M.view.pv[key]; };
  M.pvReset = (key, init) => { M.view.pv[key] = JSON.parse(JSON.stringify(init)); return M.view.pv[key]; };
  const changed = (key) => { const h = M.pvHooks[key]; if (h) h(M.view.pv[key]); if (M.view.sheet) M.renderSheet(); else M.rerender(); };

  /* ------------------------------------------------------------------ parsing */
  /** parseDate("next fri" | "june" | "dec 24" | "24" | "3/14" | "tomorrow" | "in 3 days" | "next week") → ISO or null */
  M.parseDate = (text, today) => {
    today = today || TODAY; const t = String(text || '').trim().toLowerCase().replace(/[.,]/g, ' ').replace(/\s+/g, ' '); if (!t) return null;
    const base = toDate(today);
    if (t === 'today' || t === 'tonight') return today;
    if (t === 'tomorrow' || t === 'tmrw' || t === 'tmr') return addDays(today, 1);
    if (t === 'next week') return addDays(today, ((1 - base.getDay() + 7) % 7) || 7);
    if (t === 'next month') return iso(new Date(base.getFullYear(), base.getMonth() + 1, 1));
    let m = t.match(/^in (\d+) (day|days|week|weeks|month|months)$/); if (m) { const n = +m[1]; if (/day/.test(m[2])) return addDays(today, n); if (/week/.test(m[2])) return addDays(today, n * 7); return iso(new Date(base.getFullYear(), base.getMonth() + n, base.getDate())); }
    m = t.match(/^(next |this )?([a-z]+)$/); if (m) { const di = DAYS.findIndex((d) => d.startsWith(m[2]) && m[2].length >= 2); if (di >= 0) { let n = (di - base.getDay() + 7) % 7 || 7; if (m[1] === 'next ' && n < 7) n += 0; return addDays(today, n); } }
    const mon = (w) => MONTHS.findIndex((x) => x.startsWith(w) && w.length >= 3);
    m = t.match(/^([a-z]+)(?: (\d{1,2}))?(?: (\d{4}))?$/); if (m && mon(m[1]) >= 0) { const mi = mon(m[1]); let y = m[3] ? +m[3] : base.getFullYear(); const d = m[2] ? +m[2] : 1; let dt = new Date(y, mi, d); if (!m[3] && iso(dt) < today) dt = new Date(y + 1, mi, d); return dt.getMonth() === mi ? iso(dt) : null; }
    m = t.match(/^(\d{1,2}) ([a-z]+)$/); if (m && mon(m[2]) >= 0) return M.parseDate(m[2] + ' ' + m[1], today);
    m = t.match(/^(\d{1,2})\/(\d{1,2})(?:\/(\d{2,4}))?$/); if (m) { let y = m[3] ? (+m[3] < 100 ? 2000 + +m[3] : +m[3]) : base.getFullYear(); let dt = new Date(y, +m[1] - 1, +m[2]); if (!m[3] && iso(dt) < today) dt = new Date(y + 1, +m[1] - 1, +m[2]); return dt.getDate() === +m[2] ? iso(dt) : null; }
    m = t.match(/^(\d{4})-(\d{2})-(\d{2})$/); if (m) return t;
    m = t.match(/^(\d{1,2})(st|nd|rd|th)?$/); if (m) { const d = +m[1]; let dt = new Date(base.getFullYear(), base.getMonth(), d); if (iso(dt) < today) dt = new Date(base.getFullYear(), base.getMonth() + 1, d); return dt.getDate() === d ? iso(dt) : null; }
    return null;
  };
  /** parseTime("6:40pm" | "18:40" | "6pm" | "noon" | "7") → decimal hours or null */
  M.parseTime = (text) => {
    const t = String(text || '').trim().toLowerCase().replace(/\s+/g, ''); if (!t) return null;
    if (t === 'noon') return 12; if (t === 'midnight') return 0;
    const m = t.match(/^(\d{1,2})(?::?(\d{2}))?(am|pm|a|p)?$/); if (!m) return null;
    let h = +m[1]; const mi = m[2] ? +m[2] : 0; if (mi > 59 || h > 23) return null;
    const ap = m[3] ? m[3][0] : null;
    if (ap === 'p' && h < 12) h += 12; if (ap === 'a' && h === 12) h = 0;
    if (!ap && h >= 1 && h <= 6) h += 12; // "5" means 5 PM in a planner
    return h + mi / 60;
  };
  U.dateLabel = (s) => { if (!s) return ''; if (s === TODAY) return 'Today'; if (s === addDays(TODAY, 1)) return 'Tomorrow'; const d = toDate(s); return d.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric', year: d.getFullYear() !== 2026 ? 'numeric' : undefined }); };
  U.repeatLabel = (r) => {
    if (!r || r.freq === 'none') return 'Once';
    const until = r.until ? ' until ' + U.dateLabel(r.until) : '';
    if (r.freq === 'daily') return 'Every day' + until; if (r.freq === 'weekdays') return 'Weekdays' + until; if (r.freq === 'monthly') return 'Every month' + until;
    const days = (r.days || []).slice().sort().map((i) => DOW[i]).join(', ');
    if (r.freq === 'weekly') return 'Every ' + (days || 'week') + until;
    const n = r.every || 1, unit = r.unit || 'week';
    if (n === 1 && unit === 'week' && days) return 'Every ' + days + until;
    return `Every ${n > 1 ? n + ' ' + unit + 's' : unit}${unit === 'week' && days ? ' on ' + days : ''}${until}`;
  };

  /* ------------------------------------------------------------------ date picker */
  U.datePicker = (key, o) => {
    o = o || {};
    if (o.noYear) { o = Object.assign({ none: false }, o, { quick: false, past: true }); }
    const lbl = (d) => (o.noYear ? toDate(d).toLocaleDateString('en-US', { month: 'short', day: 'numeric' }) : U.dateLabel(d));
    const st = M.pv(key, { value: o.value === undefined ? TODAY : o.value, month: ((o.value || TODAY).slice(0, 7)) + '-01', open: !!o.open, text: '', err: false });
    const v = st.value, mm = toDate(st.month), ws = M.sel && M.sel.weekStart ? M.sel.weekStart().jsDay : 1;
    const lead = (mm.getDay() - ws + 7) % 7, dim = new Date(mm.getFullYear(), mm.getMonth() + 1, 0).getDate();
    const heads = Array.from({ length: 7 }, (_, i) => ['S', 'M', 'T', 'W', 'T', 'F', 'S'][(ws + i) % 7]);
    const cells = Array.from({ length: lead }, () => '<span></span>').concat(Array.from({ length: dim }, (_, i) => { const d = iso(new Date(mm.getFullYear(), mm.getMonth(), i + 1)); return `<button type="button" class="${cx('pk-d', d === v && 'on', d === TODAY && !o.noYear && 'today', d < TODAY && !o.past && 'past')}" data-action="pk.date" data-k="${key}" data-v="${d}" ${d < TODAY && !o.past ? 'disabled' : ''}>${i + 1}</button>`; }));
    const quick = o.quick === false ? '' : [[TODAY, 'Today'], [addDays(TODAY, 1), 'Tomorrow']].map(([d, l]) => U.chip(l, { kind: v === d ? 'on' : 'neutral', action: 'pk.date', data: { k: key, v: d } })).join('') + (o.none !== false ? U.chip(o.none || 'Anytime', { kind: v === null ? 'on' : 'neutral', action: 'pk.date', data: { k: key, v: '' } }) : '');
    const cur = v && (o.noYear || ![TODAY, addDays(TODAY, 1)].includes(v)) ? U.chip(lbl(v), { kind: 'on', action: 'pk.dopen', data: { k: key } }) : '';
    const grid = st.open ? `<div class="pk-cal"><div class="pk-mh"><button type="button" class="pk-arr" data-action="pk.month" data-k="${key}" data-n="-1" aria-label="Previous month">‹</button><span class="ttl">${mm.toLocaleDateString('en-US', o.noYear ? { month: 'long' } : { month: 'long', year: 'numeric' })}</span><button type="button" class="pk-arr" data-action="pk.month" data-k="${key}" data-n="1" aria-label="Next month">›</button></div><div class="pk-g">${heads.map((h) => `<i>${h}</i>`).join('')}${cells.join('')}</div></div>` : '';
    return `<div class="pk pk-date" data-pk="${key}"><div class="pk-row">${quick}${cur}<button type="button" class="${cx('chip', st.open && 'chip--on')}" data-action="pk.dopen" data-k="${key}">${U.icon('chev', 11)} Pick a date</button></div><input class="${cx('fld', 'pk-type', st.err && 'invalid')}" data-pk-date="${key}" placeholder="${o.noYear ? 'or type: aug 21' : 'or type: next fri, jan 9, june…'}" value="${esc(st.text || '')}" autocomplete="off" data-noenter/>${st.err ? '<span class="pk-hint">Try “next fri” or “jan 9”.</span>' : ''}${grid}</div>`;
  };
  M.action('pk.date', (d) => { const st = M.view.pv[d.k]; st.value = d.v || null; st.err = false; st.text = ''; if (d.v) st.month = d.v.slice(0, 7) + '-01'; changed(d.k); });
  M.action('pk.dopen', (d) => { const st = M.view.pv[d.k]; st.open = !st.open; changed(d.k); });
  M.action('pk.month', (d) => { const st = M.view.pv[d.k], m = toDate(st.month); st.month = iso(new Date(m.getFullYear(), m.getMonth() + (+d.n), 1)); changed(d.k); });
  const commitDate = (el) => { const k = el.dataset.pkDate, st = M.view.pv[k]; if (!st) return; st.text = el.value; if (!el.value.trim()) { st.err = false; return; } const v = M.parseDate(el.value); if (v) { st.value = v; st.month = v.slice(0, 7) + '-01'; st.err = false; st.text = ''; st.open = true; } else st.err = true; changed(k); };
  document.addEventListener('keydown', (e) => { const el = e.target.closest && e.target.closest('[data-pk-date],[data-pk-time]'); if (!el || e.key !== 'Enter') return; e.preventDefault(); e.stopPropagation(); el.dataset.pkDate ? commitDate(el) : commitTime(el); }, true);
  document.addEventListener('change', (e) => { const el = e.target.closest && e.target.closest('[data-pk-date],[data-pk-time]'); if (!el) return; el.dataset.pkDate ? commitDate(el) : commitTime(el); });

  /* ------------------------------------------------------------------ time picker */
  U.timePicker = (key, o) => {
    o = o || {};
    const st = M.pv(key, { h: o.h == null ? null : o.h, d: o.d || 1, open: !!o.open, text: '', err: false });
    const H = st.h == null ? 9 : st.h, hh = Math.floor(H), mi = Math.round((H - hh) * 60), h12 = ((hh + 11) % 12) + 1, pm = hh >= 12;
    const col = (vals, cur, f, fmt) => `<div class="pk-col">${vals.map((v) => `<button type="button" class="${cx('pk-v', st.h != null && v === cur && 'on')}" data-action="pk.time" data-k="${key}" data-f="${f}" data-v="${v}">${fmt(v)}</button>`).join('')}</div>`;
    const presets = [[9, '9 AM'], [13, '1 PM'], [19, '7 PM']];
    const isPreset = presets.some(([h]) => h === st.h);
    const chips = (o.none !== false ? U.chip(o.none || 'No time', { kind: st.h == null ? 'on' : 'neutral', action: 'pk.time', data: { k: key, f: 'none', v: 1 } }) : '') + presets.map(([h, l]) => U.chip(l, { kind: st.h === h ? 'on' : 'neutral', action: 'pk.time', data: { k: key, f: 'set', v: h } })).join('') + `<button type="button" class="${cx('chip', (st.open || (st.h != null && !isPreset)) && 'chip--on')}" data-action="pk.topen" data-k="${key}">${st.h != null && !isPreset ? M.fmtH(st.h, true) : 'Pick a time…'}</button>`;
    const cols = st.open ? `<div class="pk-tp"><div class="pk-cols">${col([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], h12, 'h', (v) => v)}<span class="pk-sep">:</span>${col([0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55], mi - (mi % 5), 'm', (v) => String(v).padStart(2, '0'))}<div class="pk-ap"><button type="button" class="${cx('pk-w', st.h != null && !pm && 'on')}" data-action="pk.time" data-k="${key}" data-f="ap" data-v="am">AM</button><button type="button" class="${cx('pk-w', st.h != null && pm && 'on')}" data-action="pk.time" data-k="${key}" data-f="ap" data-v="pm">PM</button></div></div><input class="${cx('fld', 'pk-type', st.err && 'invalid')}" data-pk-time="${key}" placeholder="or type: 6:40pm" value="${esc(st.text || '')}" autocomplete="off" data-noenter/>${st.err ? '<span class="pk-hint">Try “6:40pm”.</span>' : ''}</div>` : '';
    const durs = [[0.25, '15m'], [0.5, '30m'], [0.75, '45m'], [1, '1h'], [1.5, '1h 30m'], [2, '2h']];
    const dur = o.dur !== false && st.h != null ? `<div class="pk-row pk-dur"><span class="k">For</span>${durs.map(([v, l]) => U.chip(l, { kind: Math.abs(st.d - v) < 0.01 ? 'on' : 'neutral', action: 'pk.time', data: { k: key, f: 'd', v } })).join('')}<span class="pk-step"><button type="button" data-action="pk.time" data-k="${key}" data-f="dstep" data-v="-0.25" aria-label="Shorter">−</button><b>${M.fmtDurShort(st.d)}</b><button type="button" data-action="pk.time" data-k="${key}" data-f="dstep" data-v="0.25" aria-label="Longer">+</button></span></div>` : '';
    return `<div class="pk pk-time" data-pk="${key}"><div class="pk-row">${chips}</div>${cols}${dur}</div>`;
  };
  M.action('pk.time', (d) => {
    const st = M.view.pv[d.k]; const H = st.h == null ? 9 : st.h, hh = Math.floor(H), mi = Math.round((H - hh) * 60), pm = hh >= 12;
    if (d.f === 'none') st.h = null;
    else if (d.f === 'set') st.h = +d.v;
    else if (d.f === 'h') st.h = (+d.v % 12) + (pm ? 12 : 0) + mi / 60;
    else if (d.f === 'm') st.h = hh + +d.v / 60;
    else if (d.f === 'ap') st.h = (hh % 12) + (d.v === 'pm' ? 12 : 0) + mi / 60;
    else if (d.f === 'd') st.d = +d.v;
    else if (d.f === 'dstep') st.d = M.clamp(st.d + +d.v, 0.25, 12);
    st.err = false; changed(d.k);
  });
  M.action('pk.topen', (d) => { const st = M.view.pv[d.k]; st.open = !st.open; if (st.open && st.h == null) st.h = 9; changed(d.k); });
  const commitTime = (el) => { const k = el.dataset.pkTime, st = M.view.pv[k]; if (!st) return; st.text = el.value; if (!el.value.trim()) return; const h = M.parseTime(el.value); if (h != null) { st.h = h; st.err = false; st.text = ''; } else st.err = true; changed(k); };

  /* ------------------------------------------------------------------ repeat picker */
  U.repeatPicker = (key, o) => {
    o = o || {};
    const st = M.pv(key, Object.assign({ freq: 'none', every: 1, unit: 'week', days: [], until: null, untilOn: false }, o.rule || {}));
    const presets = [['none', 'Once'], ['daily', 'Every day'], ['weekdays', 'Weekdays'], ['weekly', 'Weekly'], ['monthly', 'Monthly'], ['custom', 'Custom…']];
    const row = presets.map(([f, l]) => U.chip(l, { kind: st.freq === f ? 'on' : 'neutral', action: 'pk.rep', data: { k: key, f: 'freq', v: f } })).join('');
    const dots = `<span class="pk-dots">${DOW.map((n, i) => `<button type="button" class="${cx('pk-dot', st.days.includes(i) && 'on')}" data-action="pk.rep" data-k="${key}" data-f="day" data-v="${i}" aria-label="${n}">${n[0]}</button>`).join('')}</span>`;
    const custom = st.freq === 'custom' ? `<div class="pk-rc"><span class="meta">Every</span><span class="pk-step"><button type="button" data-action="pk.rep" data-k="${key}" data-f="every" data-v="-1" aria-label="Fewer">−</button><b>${st.every}</b><button type="button" data-action="pk.rep" data-k="${key}" data-f="every" data-v="1" aria-label="More">+</button></span>${['day', 'week', 'month'].map((u) => U.chip(u + (st.every > 1 ? 's' : ''), { kind: st.unit === u ? 'on' : 'neutral', action: 'pk.rep', data: { k: key, f: 'unit', v: u } })).join('')}${st.unit === 'week' ? `<span class="meta">on</span>${dots}` : ''}</div>` : st.freq === 'weekly' ? `<div class="pk-rc"><span class="meta">On</span>${dots}</div>` : '';
    const until = st.freq !== 'none' ? `<div class="pk-rc"><button type="button" class="${cx('chip', st.untilOn && 'chip--on')}" data-action="pk.rep" data-k="${key}" data-f="untilOn" data-v="1">${st.untilOn && st.until ? 'Until ' + U.dateLabel(st.until) : 'Ends…'}</button></div>${st.untilOn ? U.datePicker(key + ':until', { value: st.until || addDays(TODAY, 30), none: false, quick: false, open: true }) : ''}` : '';
    return `<div class="pk pk-rep" data-pk="${key}"><div class="pk-row">${row}</div>${custom}${until}${st.freq === 'none' ? '' : `<span class="pk-sum">${esc(U.repeatLabel(M.pvValue(key)))}</span>`}</div>`;
  };
  M.action('pk.rep', (d) => {
    const st = M.view.pv[d.k];
    if (d.f === 'freq') { st.freq = d.v; if ((d.v === 'weekly' || d.v === 'custom') && !st.days.length) st.days = [3]; }
    else if (d.f === 'day') { const i = +d.v; st.days = st.days.includes(i) ? st.days.filter((x) => x !== i) : st.days.concat(i).sort(); }
    else if (d.f === 'every') st.every = M.clamp(st.every + +d.v, 1, 30);
    else if (d.f === 'unit') st.unit = d.v;
    else if (d.f === 'untilOn') { st.untilOn = !st.untilOn; if (!st.untilOn) st.until = null; }
    changed(d.k);
  });
  /** pvValue(key) → the clean value of any picker: date → ISO|null, time → {h,d}, repeat → rule */
  M.pvValue = (key) => {
    const st = M.view.pv[key]; if (!st) return null;
    if ('freq' in st) { const u = M.view.pv[key + ':until']; const until = st.untilOn ? ((u && u.value) || st.until) : null; if (st.untilOn && u) st.until = u.value; return { freq: st.freq, every: st.every, unit: st.unit, days: st.days.slice(), until }; }
    if ('h' in st) return { h: st.h, d: st.d };
    return st.value;
  };
})(window.Mira);
