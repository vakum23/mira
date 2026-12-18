/* Mira prototype · reusable render helpers. All return HTML strings. Interactions use data-action / data-sheet / data-route.
   Signatures are documented in CONTRACT.md. */
(function (M) {
  'use strict';
  const h = M.h, esc = M.esc, cx = M.cx;
  const U = (M.ui = M.ui || {});

  /* ------------------------------------------------------------------ icons (stroke, 1.6) */
  const IC = {
    search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
    inbox: '<path d="M4 13l2.2-7.2A2 2 0 0 1 8.1 4.4h7.8a2 2 0 0 1 1.9 1.4L20 13v5a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2z"/><path d="M4 13h4.5l1.2 2.4h4.6L15.5 13H20"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    pencil: '<path d="M4 20l1-4L16.5 4.5a2.1 2.1 0 0 1 3 3L8 19z"/><path d="M14.5 6.5l3 3"/>',
    chev: '<path d="M6 9l6 6 6-6"/>', chevL: '<path d="M15 6l-6 6 6 6"/>', chevR: '<path d="M9 6l6 6-6 6"/>',
    close: '<path d="M6 6l12 12M18 6L6 18"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    mic: '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21"/>',
    camera: '<path d="M4 8h3l2-2.5h6L17 8h3v11H4z"/><circle cx="12" cy="13" r="3.5"/>',
    sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>',
    moon: '<path d="M19 14.5A7.5 7.5 0 0 1 9.5 5a7.5 7.5 0 1 0 9.5 9.5z"/>',
    fog: '<path d="M6.5 14a4 4 0 0 1 .3-8 5 5 0 0 1 9.6 1.4A3.2 3.2 0 0 1 17 14"/><path d="M4 17h16M7 20.5h10"/>',
    gear: '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.6 1.6 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.6 1.6 0 0 0-2.7 1.1V21a2 2 0 1 1-4 0v-.1a1.6 1.6 0 0 0-2.7-1.1l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1A1.6 1.6 0 0 0 3.6 15H3a2 2 0 1 1 0-4h.1a1.6 1.6 0 0 0 1.1-2.7l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1A1.6 1.6 0 0 0 9 4.6V3a2 2 0 1 1 4 0v.1a1.6 1.6 0 0 0 2.7 1.1l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.6 1.6 0 0 0 1.1 2.7H21a2 2 0 1 1 0 4h-.1a1.6 1.6 0 0 0-1.5 1.3z"/>',
    book: '<path d="M4 5.5A2.5 2.5 0 0 1 6.5 3H20v15H6.5A2.5 2.5 0 0 0 4 20.5z"/><path d="M4 20.5A2.5 2.5 0 0 0 6.5 23H20v-5"/>',
    loop: '<path d="M19 12a7 7 0 1 1-2.1-5M19 4v4h-4"/>',
    undo: '<path d="M9 14L4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
    dots: '<circle cx="6" cy="12" r="1.2"/><circle cx="12" cy="12" r="1.2"/><circle cx="18" cy="12" r="1.2"/>'
  };
  /** icon(name, size=16, cls) */
  U.icon = (n, s, cls) => `<svg class="${cls || 'ic'}" width="${s || 16}" height="${s || 16}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${IC[n] || ''}</svg>`;

  /** Small ink glyph per kind: ● event, ▢ task, loop habit, ≡ routine */
  U.glyph = (kind, s) => {
    s = s || 10;
    if (kind === 'event') return `<svg class="gl" width="${s}" height="${s}" viewBox="0 0 10 10" aria-hidden="true"><circle cx="5" cy="5" r="3.2" fill="currentColor"/></svg>`;
    if (kind === 'task') return `<svg class="gl" width="${s + 1}" height="${s + 1}" viewBox="0 0 11 11" aria-hidden="true"><rect x="1" y="1" width="9" height="9" rx="2.2" fill="none" stroke="currentColor" stroke-width="1.3"/></svg>`;
    if (kind === 'habit') return `<svg class="gl" width="${s + 1}" height="${s + 1}" viewBox="0 0 12 12" aria-hidden="true"><path d="M10 6a4 4 0 1 1-1.2-2.85M10 1.6v2.6H7.4" fill="none" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
    return `<svg class="gl" width="${s + 1}" height="${s + 1}" viewBox="0 0 12 12" aria-hidden="true"><path d="M2 3h8M2 6h8M2 9h5" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/></svg>`;
  };

  /* ------------------------------------------------------------------ basics */
  const dataAttrs = (o) => Object.entries(o || {}).map(([k, v]) => `data-${k.replace(/[A-Z]/g, (c) => '-' + c.toLowerCase())}="${esc(v)}"`).join(' ');
  U.data = dataAttrs;
  /** btn(label, {action|sheet|route, data, kind:'dark'|'ghost'|'soft'|'acc'|'link', icon, size:'sm'|'md', cls, title}) */
  U.btn = (label, o) => {
    o = o || {};
    const a = o.action ? `data-action="${o.action}"` : o.sheet ? `data-sheet="${o.sheet}"` : o.route ? `data-route="${o.route}"` : '';
    return `<button class="${cx('btn', 'btn-' + (o.kind || 'ghost'), o.size && 'btn-' + o.size, o.cls)}" ${a} ${dataAttrs(o.data)} ${o.title ? `aria-label="${esc(o.title)}"` : ''}>${o.icon ? U.icon(o.icon, o.size === 'sm' ? 13 : 15) : ''}${label ? `<span>${label}</span>` : ''}</button>`;
  };
  /** chip(label, {kind:'neutral'|'suggested'|'on'|'due', icon, action, data}) — the only four chips.
      suggested = dashed, Mira's guesses only · on = selected filter · due = amber, time/state only. (Old kinds: acc→due, carried→neutral.) */
  U.CHIP_KIND = { neutral: '', suggested: 'chip--suggested', on: 'chip--on', due: 'chip--due', acc: 'chip--due', carried: '' };
  U.chip = (label, o) => {
    if (!label) return ''; o = o || {};
    const tag = o.action ? 'button' : 'span', act = o.action ? `data-action="${o.action}" ${U.data(o.data)}` : '';
    return `<${tag} class="${cx('chip', U.CHIP_KIND[o.kind || 'neutral'])}" ${act}>${o.icon ? U.icon(o.icon, 11) : ''}${esc(label)}</${tag}>`;
  };
  /** seg(options:[{id,label,icon?,orb?}], active, {action, cls}) — segmented switch; click → action with data-id */
  U.seg = (opts, active, o) => `<div class="${cx('seg', o && o.cls)}" role="tablist">${opts.map((x) => `<button role="tab" class="${cx('seg-b', x.id === active && 'on')}" data-action="${o.action}" data-id="${x.id}" ${dataAttrs(o.data)}>${x.orb ? '<span class="orb-dot"></span>' : x.icon ? U.icon(x.icon, 14) : ''}${x.label}</button>`).join('')}</div>`;
  /** tabs(items:[[id,label]], active, {action|route:true}) — serif section words with the highlighter on the current one */
  U.tabs = (items, active, o) => `<nav class="tabs">${items.map(([id, label]) => `<button class="${cx('tab', id === active && 'on')}" ${o && o.route ? `data-route="${id}"` : `data-action="${o.action}" data-id="${id}"`}>${label}</button>`).join('')}</nav>`;
  /** card(inner, {cls, pad}) */
  U.card = (inner, o) => `<section class="${cx('card', o && o.cls)}">${inner}</section>`;
  /** head(title, meta, right) — serif italic card title */
  U.head = (title, meta, right) => `<header class="card-h"><h3 class="ttl">${title}</h3>${meta ? `<span class="meta">${meta}</span>` : ''}${right ? `<span class="card-h-r">${right}</span>` : ''}</header>`;
  /** pencil(text, {arrow, size}) — Mira's pencil note in Caveat */
  U.pencil = (t, o) => `<span class="${cx('pencil', o && o.cls)}" ${o && o.size ? `style="font-size:${o.size}px"` : ''}>${o && o.arrow ? '<svg class="pencil-arrow" width="20" height="11" viewBox="0 0 30 16" aria-hidden="true"><path d="M29 5 C 19 3, 11 6, 3 9 M3 9 l6 -2.5 M3 9 l5 3" fill="none" stroke="currentColor" stroke-opacity=".7" stroke-width="1.6" stroke-linecap="round"/></svg>' : ''}${esc(t)}</span>`;
  U.orb = (s, cls) => `<span class="${cx('orb', cls)}" style="width:${s}px;height:${s}px"></span>`;
  /** placeholder(title, desc) — tasteful stub for pages other agents will build */
  /**
   * pageHead(ctx, {title, sub, actions, tabs, back}) — the one page header (Cohesion v2).
   *  tabs:   section tabs for this place (default: true when the place has sections). Pages using pageHead set ownTabs: true.
   *  title:  an H1 only when it adds information (never repeat the active tab word). sub: grey Inter, one line.
   *  actions: html for the right-aligned cluster (use U.btn). back: '‹ Today' link on touch devices for Inbox/Search/Settings (default auto).
   */
  U.pageHead = (ctx, o) => {
    o = o || {};
    const secs = M.SECTIONS[ctx.place], showTabs = o.tabs !== false && secs;
    const sp = M.sectionOf(ctx.path), active = secs && secs.find(([p]) => sp === p || sp.startsWith(p + '/'));
    const noBar = ['/inbox', '/search', '/settings'].includes(ctx.path);
    const back = (o.back != null ? o.back : noBar && ctx.touch) ? `<button class="ph-back" data-action="nav.back">${U.icon('chevL', 15)}<span>${esc(M.view.prevTitle || 'Today')}</span></button>` : '';
    const tabs = showTabs ? (ctx.isPhone ? U.phoneTabs(ctx, secs, active ? active[0] : '', { route: true }) : U.tabs(secs, active ? active[0] : '', { route: true })) : '';
    const right = o.actions ? `<div class="pagehead-act">${o.actions}</div>` : '';
    const title = o.title ? `<h1 class="ttl pagehead-t">${o.title}</h1>` : '';
    const sub = o.sub ? `<p class="pagehead-sub">${o.sub}</p>` : '';
    if (tabs) return `<header class="pagehead">${back}<div class="pagehead-row">${tabs}${title ? '' : right}</div>${title || sub ? `<div class="pagehead-row pagehead-2"><div>${title}${sub}</div>${title ? right : ''}</div>` : ''}</header>`;
    return `<header class="pagehead">${back}<div class="pagehead-row"><div>${title}${sub}</div>${right}</div></header>`;
  };
  /**
   * phoneTabs(ctx, items:[[id,label]], active, {action}|{route:true}) — iPhone named sections, sticky under the top bar.
   * Rule: each tab's content fits in about 1.5 screens (≈1,100 px at 393 wide). More than that → another tab, a "+N more" link, or a sheet.
   */
  U.phoneTabs = (ctx, items, active, o) => `<div class="ph-tabs">${U.tabs(items, active, o)}</div>`;
  /** doneAt(time) — the quiet pencil stamp that goes with the ink check */
  U.doneAt = (t) => (t ? `<span class="done-at">${U.pencil('done at ' + t)}</span>` : '');
  /** confirmDanger({title, body, label, onConfirm}) — destructive actions: confirm sheet, then the caller shows an undo toast */
  M.confirmDanger = (o) => { M.view.confirm = o; M.sheet.open('confirm'); };
  U.placeholder = (title, desc, ctx) => `<div class="m-placeholder"><div class="m-placeholder-orb">${U.orb(46, 'breathe')}</div><h2 class="ttl">${title}</h2><p>${desc || ''}</p></div>`;

  /* ------------------------------------------------------------------ sky chip */
  U.skyChip = (ctx, o) => {
    const s = ctx.state, now = ctx.now, w = s.weather;
    const left = M.SUNSET - now;
    const light = now < M.SUNRISE ? 'Sunrise 7:19' : left > 0 ? `<b>Sunset 4:53</b> · ${M.fmtDurShort(left)} of light left` : '<b>Sunrise 7:19</b> tomorrow';
    const pos = M.clamp((now - M.SUNRISE) / (M.SUNSET - M.SUNRISE), 0, 1) * 100;
    const night = now >= M.SUNSET;
    return `<div class="${cx('sky', night && 'sky-night', o && o.cls)}"><span class="sky-ic">${U.icon(night ? 'moon' : w.icon === 'sun' ? 'sun' : w.icon === 'moon' ? 'moon' : 'fog', 18)}</span><span class="sky-t">${w.t}°</span>${o && o.short ? '' : `<span class="sky-d">${night && w.icon === 'sun' ? 'Clear evening' : w.d}</span>`}<span class="sky-sep"></span><span class="sky-l">${light}</span><span class="sky-sun" style="left:${pos}%"></span></div>`;
  };

  /* ------------------------------------------------------------------ check + task row */
  /** check(done, {action, data, size, flash:bool, asSpan:bool}) — THE done mark (tasks, habits' steps, routine steps, milestones): an ink disc whose tick draws itself. Pair it with U.doneAt(time). asSpan renders <span role=checkbox> for use inside a clickable <button> row */
  U.check = (done, o) => {
    o = o || {}; const s = o.size || 20;
    const tag = o.asSpan ? 'span' : 'button', role = o.asSpan ? `role="checkbox" tabindex="0" aria-checked="${done ? 'true' : 'false'}"` : '';
    return `<${tag} class="${cx('chk', done && 'done', o.flash && 'draw')}" ${role} data-action="${o.action}" ${dataAttrs(o.data)} aria-label="${done ? 'Mark not done' : 'Mark done'}" style="width:${s}px;height:${s}px"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10" class="chk-ring"/><path d="M6.5 12.5l3.6 3.6L17.8 8" class="chk-tick" pathLength="24"/></svg></${tag}>`;
  };
  /** taskRow(task, ctx, {showNote=true}) */
  U.STATE_CHIPS = ['today', 'tomorrow', 'due Fri', 'from yesterday'];
  U.taskRow = (t, ctx, o) => {
    o = o || {}; const fl = M.flashed('t:' + t.id);
    const chip = U.STATE_CHIPS.indexOf(t.chip) >= 0 && !(t.chip === 'today' && ctx.path === '/today') ? t.chip : '';
    const chipKind = chip === 'today' || chip === 'due Fri' ? 'due' : 'neutral';
    const proj = t.project && ctx.state.projects.find((p) => p.id === t.project);
    const note = o.showNote !== false && t.note && !t.done && M.view.marks !== false ? `<span class="trow-n">${U.pencil(t.note)}</span>` : '';
    return `<div class="${cx('trow', t.done && 'done')}">${U.check(t.done, { action: 'task.toggle', data: { id: t.id }, flash: fl })}<div class="trow-b" data-sheet="item" data-id="${t.id}"><span class="trow-t"><span class="trow-title">${esc(t.title)}</span>${t.done ? '' : U.chip(chip, { kind: chipKind, icon: chip === 'from yesterday' ? 'undo' : null })}</span>${proj && !t.done ? `<span class="trow-p">${esc(proj.title)}</span>` : ''}${note}${t.done && t.doneAt ? U.doneAt(t.doneAt) : ''}</div></div>`;
  };

  /* ------------------------------------------------------------------ habit ring */
  /** habitProgress(habit) → {pct, done, sub} for today — a thin view over M.sel.habitStats */
  U.habitProgress = (hb) => { const st = M.sel.habitStats(hb, 'today'); return { pct: st.pct, done: st.todayState === 'done', sub: st.sub }; };
  /** habitRing(habit, ctx, {size, asSpan}) — ring fills; tap logs (auto habits explain their source instead) */
  U.habitRing = (hb, ctx, o) => {
    const s = (o && o.size) || 38, p = U.habitProgress(hb, ctx.state), C = 2 * Math.PI * 15, fl = M.flashed('h:' + hb.id);
    const ring = `<svg width="${s}" height="${s}" viewBox="0 0 38 38" aria-hidden="true"><circle cx="19" cy="19" r="15" class="hr-track"/><circle cx="19" cy="19" r="15" class="hr-fill" style="opacity:${p.pct > 0 ? 1 : 0}" stroke-dasharray="${(p.pct * C).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 19 19)"/>${p.done ? `<circle cx="19" cy="19" r="12" class="hr-disc ${fl ? 'pop' : ''}"/><path d="M13.5 19.5l3.6 3.6 7.4-7.6" class="hr-tick ${fl ? 'draw' : ''}" pathLength="24"/>` : hb.auto ? `<path d="${hb.id === 'h-steps' ? 'M15 24l2-4 3 2 3-6' : 'M14 14h10v11H14z M17 17h4'}" class="hr-auto"/>` : ''}</svg>`;
    const tag = o && o.asSpan ? 'span' : 'button', role = o && o.asSpan ? 'role="checkbox" tabindex="0" aria-checked="' + p.done + '"' : '';
    return `<${tag} class="${cx('habit', p.done && 'done')}" ${role} data-action="habit.log" data-id="${hb.id}" aria-label="Log ${esc(hb.title)}">${ring}<span class="habit-b"><span class="habit-t">${esc(hb.title)}</span><span class="habit-s">${p.sub}</span></span></${tag}>`;
  };

  /* ------------------------------------------------------------------ cover art */
  /** cover(item, w, h, {title:true}) */
  U.cover = (it, w, hh, o) => {
    const motif = it.cover.motif === 'moon' ? '<span class="cv-moon"></span>' : it.cover.motif === 'sun' ? '<span class="cv-sun"></span>' : '';
    return `<span class="cover" style="width:${w}px;height:${hh}px;background:${it.cover.g}">${motif}<span class="cv-spine"></span>${o && o.title === false ? '' : `<span class="cv-t" style="font-size:${Math.max(8.5, Math.round(w * 0.15))}px">${esc(it.title)}</span>`}</span>`;
  };
  U.findItem = (s, id) => { for (const c of s.collections) { const x = c.items.find((i) => i.id === id); if (x) return x; } return null; };

  /* ------------------------------------------------------------------ mood face */
  let gid = 0;
  /** moodFace(moodId, size) — the orb face sticker */
  U.moodFace = (id, size) => {
    const m = M.MOODS.find((x) => x.id === id) || M.MOODS[6]; const g = 'mg' + (++gid);
    return `<svg width="${size}" height="${size}" viewBox="0 0 120 120" aria-hidden="true" style="overflow:visible"><defs><radialGradient id="${g}" cx="38%" cy="28%" r="78%"><stop offset="0" stop-color="${m.top}"/><stop offset=".5" stop-color="${m.mid}"/><stop offset="1" stop-color="${m.bot}"/></radialGradient></defs><ellipse cx="60" cy="113" rx="32" ry="4.5" fill="${m.bot}" fill-opacity=".28"/><circle cx="60" cy="60" r="50" fill="url(#${g})"/><circle cx="60" cy="60" r="48.5" fill="none" stroke="#FFFFFF" stroke-opacity=".6" stroke-width="2.4"/><path d="M27 50 A35 35 0 0 1 58 18" stroke="#FFFFFF" stroke-opacity=".9" stroke-width="7" stroke-linecap="round" fill="none"/><circle cx="72" cy="20" r="3.2" fill="#FFFFFF" fill-opacity=".95"/>${m.bl ? `<path d="${m.bl}" fill="${m.blush}" fill-opacity=".42"/>` : ''}<g class="mf-eyes">${m.eS ? `<path d="${m.eS}" fill="none" stroke="${m.ink}" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>` : ''}${m.eF ? `<path d="${m.eF}" fill="${m.ec}"/>` : ''}${m.c ? `<path d="${m.c}" fill="#FFFFFF"/>` : ''}</g>${m.mS ? `<path d="${m.mS}" fill="none" stroke="${m.ink}" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>` : ''}${m.mF ? `<path d="${m.mF}" fill="${m.ink}"/>` : ''}<g class="mf-acc">${m.x ? `<path d="${m.x}" fill="${m.xFill}"/>` : ''}${m.xs ? `<path d="${m.xs}" fill="none" stroke="${m.xc}" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>` : ''}</g></svg>`;
  };

  /* ------------------------------------------------------------------ trackers (living widgets) */
  const TR = {};
  TR.mood = (s, o) => {
    const m = M.MOODS.find((x) => x.id === s.trackers.mood); const fl = M.flashed('mood');
    return `<button class="tr tr-mood" data-sheet="mood"><span class="${cx('tr-face', fl && 'pop')}">${U.moodFace(m.id, o.big ? 72 : 58)}${fl ? '<span class="ringfx"></span>' : ''}</span><span class="tr-b"><span class="k" style="color:#C98A3A">Mood</span><span class="ttl tr-big">${m.label}</span></span></button>`;
  };
  TR.water = (s, o) => {
    const v = s.trackers.water, g = s.trackers.waterGoal, y = 14 + (1 - Math.min(1, v / g)) * 146, id = 'wc' + (++gid);
    return `<div class="tr tr-water"><svg class="tr-glass" height="${o.big ? 88 : 72}" viewBox="0 0 120 170" aria-label="Glass of water, ${v} of ${g}" role="img"><defs><clipPath id="${id}"><path d="M18 12 L102 12 L91 150 Q90 160 80 160 L40 160 Q30 160 29 150 Z"/></clipPath></defs><path d="M18 12 L102 12 L91 150 Q90 160 80 160 L40 160 Q30 160 29 150 Z" fill="rgba(244,248,254,.9)"/><g clip-path="url(#${id})"><g class="wlevel" style="transform:translateY(${y.toFixed(1)}px)"><g class="wave2"><path d="M-60 4 q15 -6 30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 V200 H-60 Z" fill="#B9D7F7" opacity=".55"/></g><g class="wave"><path d="M-60 6 q15 -7 30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 V200 H-60 Z" fill="#7DB0EA"/></g><circle class="bub" cx="48" cy="120" r="2.5" fill="#fff" fill-opacity=".8"/><circle class="bub" cx="70" cy="130" r="2" fill="#fff" fill-opacity=".8" style="animation-delay:1.2s"/></g></g><path d="M18 12 L102 12 L91 150 Q90 160 80 160 L40 160 Q30 160 29 150 Z" fill="none" stroke="#9DB8DC" stroke-width="2.4"/><path d="M28 24 L36 140" stroke="#fff" stroke-width="4" stroke-linecap="round" opacity=".7"/></svg><span class="tr-b"><span class="k" style="color:#5E97E0">Water</span><span class="num tr-big">${v}<small> of ${g}</small></span><button class="btn btn-sm tr-btn" style="background:#5E97E0" data-action="tracker.water">+ Glass</button></span></div>`;
  };
  TR.steps = (s, o) => {
    const v = s.trackers.steps, g = s.trackers.stepsGoal, p = Math.min(1, v / g), fl = M.flashed('steps');
    return `<div class="tr tr-steps"><div class="tr-row"><span class="k" style="color:#E06A9B">Steps</span></div><svg class="steps-svg" viewBox="-6 -6 416 200" aria-hidden="true" data-pct="${p}"><path d="M20 160 C 80 160, 70 100, 140 105 S 230 150, 270 100 S 330 30, 380 40" fill="none" stroke="#F3D7E2" stroke-width="11" stroke-linecap="round"/><path class="steps-line" d="M20 160 C 80 160, 70 100, 140 105 S 230 150, 270 100 S 330 30, 380 40" fill="none" stroke="#E06A9B" stroke-width="5" stroke-linecap="round" pathLength="100" stroke-dasharray="${(p * 100).toFixed(1)} 100"/><path d="M380 40 V6" stroke="#B8476F" stroke-width="3" stroke-linecap="round"/><path d="M380 6 L404 14 L380 22Z" fill="${p >= 1 ? '#E06A9B' : '#F7D3E0'}"/><g class="steps-walker"><g class="walker"><circle r="19" fill="#fff" style="filter:drop-shadow(0 6px 8px rgba(224,106,155,.45))"/><ellipse cx="-4.5" cy="-5" rx="3.6" ry="5.4" fill="#E06A9B"/><ellipse cx="4.5" cy="4" rx="3.6" ry="5.4" fill="#E06A9B"/></g></g></svg><div class="tr-row"><span class="steps-n"><span class="num tr-big">${v.toLocaleString()}</span><span class="tr-s">${p >= 1 ? 'goal reached' : (g - v).toLocaleString() + ' to go'}</span></span><button class="btn btn-sm tr-btn" style="background:#E06A9B" data-action="tracker.steps">+1,500</button></div>${fl && p >= 1 ? U.confetti() : ''}</div>`;
  };
  TR.sleep = (s, o) => `<div class="tr tr-sleep"><span class="sleep-ring"><svg width="${o.big ? 80 : 66}" height="${o.big ? 80 : 66}" viewBox="0 0 170 170" aria-hidden="true"><circle cx="85" cy="85" r="72" fill="none" stroke="#E2DBF6" stroke-width="11"/><circle class="sleep-arc" cx="85" cy="85" r="72" fill="none" stroke="#8776C9" stroke-width="11" stroke-linecap="round" stroke-dasharray="452" stroke-dashoffset="81" transform="rotate(-90 85 85)"/><circle class="tw" cx="38" cy="34" r="2.6" fill="#8776C9"/><circle class="tw" cx="134" cy="38" r="2" fill="#8776C9" style="animation-delay:.8s"/><circle class="tw" cx="142" cy="130" r="2.6" fill="#8776C9" style="animation-delay:1.6s"/></svg><span class="sleep-c"><span class="num">${s.trackers.sleep.score}</span><span>sleep score</span></span></span><span class="tr-b"><span class="k" style="color:#8776C9">Sleep</span><span class="num tr-big">${s.trackers.sleep.h}</span><span class="tr-s">goal ${s.trackers.sleep.goal} · rested</span></span></div>`;
  TR.mindful = (s, o) => { const v = s.trackers.mindful, g = s.trackers.mindfulGoal; return `<button class="tr tr-mindful" data-action="tracker.mindful"><span class="mind-orb${v >= g ? ' full' : ''}"></span><span class="tr-b"><span class="k" style="color:#4C9E90">Mindful</span><span class="num tr-big">${v}<small> of ${g}m</small></span><span class="tr-s">${v >= g ? 'done today' : '+2 min'}</span></span></button>`; };
  TR.reading = (s, o) => {
    const r = s.trackers.reading, it = U.findItem(s, r.item), pct = r.page / r.pages * 100, left = Math.round((r.pages - r.page) / 40);
    return `<div class="tr tr-reading"><span data-sheet="collection-item" data-id="${it.id}" class="tr-cover"><span class="cv-mini">${U.cover(it, 112, 164)}</span></span><span class="tr-b"><span class="k" style="color:#4FA87E">Reading</span><span class="ttl tr-title">${esc(it.title)}</span><span class="tr-s2">p. ${r.page} of ${r.pages} · about ${left}h left</span><span class="bar"><span style="width:${pct.toFixed(1)}%;background:#4FA87E"></span></span><span class="tr-row"><button class="btn btn-sm tr-btn" style="background:#4FA87E" data-action="tracker.pages">+10 pages</button><span class="tr-s">${r.page - r.startPage ? r.page - r.startPage + ' pages today' : r.yesterday + ' pages yesterday'}</span></span></span></div>`;
  };
  TR.watching = (s, o) => {
    const w = s.trackers.watching, it = U.findItem(s, w.item);
    const pips = Array.from({ length: w.eps }, (_, i) => `<span style="background:${i < w.ep ? '#C2577A' : '#F1D3DD'}"></span>`).join('');
    return `<div class="tr tr-watching"><span data-sheet="collection-item" data-id="${it.id}" class="tr-cover"><span class="cv-mini">${U.cover(it, 112, 164)}</span></span><span class="tr-b"><span class="k" style="color:#C2577A">Watching</span><span class="ttl tr-title">${esc(it.title)}</span><span class="tr-s2">${w.ep >= w.eps ? 'Season finished' : `Up next · ep. ${w.ep + 1}, ${w.next} · ${w.len} min`}</span><span class="pips">${pips}</span><button class="btn btn-sm tr-btn" style="background:#C2577A" data-action="tracker.ep">${w.ep >= w.eps ? 'Finished' : 'Watched it'}</button></span></div>`;
  };
  TR.countdown = (s) => `<div class="tr tr-count"><span class="tr-b"><span class="k" style="color:var(--acc)">Countdown</span><span class="num count-n">${s.trackers.countdown.n}</span><span class="tr-s2">days until ${s.trackers.countdown.of}</span></span></div>`;
  U.TRACKERS = TR;
  /** tracker(kind, ctx, {big}) */
  U.tracker = (kind, ctx, o) => TR[kind](ctx.state, o || {});
  /** trackers(ctx, {cols, only:[kinds], big, edit}) — the grid; steps/reading/watching span both columns when cols=2 */
  U.trackers = (ctx, o) => {
    o = o || {}; const kinds = o.only || ctx.state.widgets;
    return `<div class="trk" style="--cols:${o.cols || 2}">${kinds.map((k) => `<div class="trk-c trk-${k}">${TR[k](ctx.state, o)}</div>`).join('')}${o.add === false ? '' : '<button class="trk-c trk-add" data-sheet="tracker-library"><span>+</span><em>Add a tracker</em></button>'}</div>`;
  };
  U.confetti = () => { const cs = ['#E06A9B', '#F2B65E', '#7DB0EA', '#4FA87E', '#9B87C9']; return `<span class="confetti">${Array.from({ length: 18 }, (_, i) => `<i style="left:${(i * 5.7) % 100}%;background:${cs[i % 5]};animation-delay:${(i % 6) * 0.06}s;animation-name:${['fallA', 'fallB', 'fallC'][i % 3]}"></i>`).join('')}</span>`; };

  /* ------------------------------------------------------------------ the Stationery schedule (alive) */
  const DUSK = M.SUNSET;
  /** daylight gradient for a column spanning h0..h1 */
  U.daylight = (h0, h1) => 'none'; /* Vera: the schedule stays clean paper (no day-light colouring). Old gradient kept below for reference. */
  U.daylightTint = (h0, h1) => {
    const p = (x) => ((x - h0) / (h1 - h0) * 100).toFixed(2) + '%';
    if (M.view.theme === 'dark') return `linear-gradient(180deg, rgba(150,110,70,.22) ${p(7)}, rgba(120,95,70,.12) ${p(7.6)}, rgba(0,0,0,0) ${p(10)}, rgba(0,0,0,0) ${p(14.5)}, rgba(170,110,50,.16) ${p(16.1)}, rgba(170,95,85,.22) ${p(DUSK)}, rgba(120,95,160,.20) ${p(17.8)}, rgba(80,80,150,.22) ${p(19.5)}, rgba(50,55,120,.26) ${p(23)})`;
    return `linear-gradient(180deg, rgba(246,214,170,.32) ${p(7)}, rgba(250,232,205,.22) ${p(7.6)}, rgba(255,250,240,0) ${p(10)}, rgba(255,250,240,0) ${p(14.5)}, rgba(246,206,150,.18) ${p(16.1)}, rgba(236,170,140,.24) ${p(DUSK)}, rgba(190,170,210,.20) ${p(17.8)}, rgba(130,125,175,.16) ${p(19.5)}, rgba(90,90,140,.16) ${p(23)})`;
  };
  /**
   * schedule(ctx, opts) — the printed planner day page.
   * opts: { items (defaults to state.schedule), date (ISO: shows state.planned items for that day as untimed tasks above the page), from=7, to=23, hpx=46, margin:[{h,t}] | false, marginW=138, live=true, compact, gutter=58, fold:bool (phone: earlier folds into one line) }
   * Past entries fade to pencil; the current hour is lit; a breathing now marker; time left / time until; free gaps in pencil.
   */
  U.schedule = (ctx, o) => {
    o = Object.assign({ from: 7, to: 23, hpx: 46, marginW: 138, gutter: 58, live: true }, o || {});
    if (o.inlineNotes) o.margin = false;
    if (o.margin !== false) o.marginW = Math.max(120, o.marginW); // never clip Mira's pencil
    const s = ctx.state, now = ctx.now, items = (o.items || s.schedule).slice().sort((a, b) => a.h - b.h);
    const band = items.find((x) => x.band), list = items.filter((x) => !x.band);
    let h0 = o.from; const h1 = o.to;
    let folded = [];
    if (o.fold || o.foldBefore != null) { const startH = o.foldBefore != null ? Math.max(o.from, o.foldBefore) : Math.max(o.from, Math.floor(now) - 1); folded = list.filter((x) => x.h + x.d <= startH); if (folded.length && !M.view.unfold) h0 = Math.min(startH, ...list.filter((x) => x.h + x.d > startH).map((x) => Math.floor(x.h))); }
    const span = h1 - h0, H = span * o.hpx, P = (x) => ((x - h0) / span * 100).toFixed(3) + '%', HT = (d) => (d / span * 100).toFixed(3) + '%';
    const vis = list.filter((x) => x.h >= h0 - 0.01);
    const nextI = vis.findIndex((x) => x.h > now);
    const right = o.margin === false ? 8 : o.marginW + 14, tx = o.gutter + 22;
    const fresh = ctx.fresh;
    let out = '';
    // daylight
    out += `<div class="sch-light" style="left:${o.gutter}px;right:${right}px;background:${U.daylight(h0, h1)}"></div>`;
    // past wash
    if (now > h0) out += `<div class="sch-past" style="left:${o.gutter}px;right:${right}px;height:${P(Math.min(now, h1))}"></div>`;
    // lit hour
    if (now >= h0 && now < h1) out += `<div class="sch-lit" style="left:${o.gutter}px;right:${right}px;top:${P(Math.floor(now))};height:${HT(1)}"></div>`;
    // hours
    for (let hr = Math.ceil(h0); hr <= h1; hr++) {
      const H12 = ((hr + 11) % 12) + 1, ap = hr < 12 || hr >= 24 ? 'AM' : 'PM';
      out += `<div class="sch-hr${hr < Math.floor(now) ? ' past' : ''}" style="top:${P(hr)};right:${right}px"><span class="sch-n" style="width:${o.gutter - 10}px">${H12}<small>${ap}</small></span><span class="sch-rule" style="left:${o.gutter}px"></span>${hr < h1 ? `<span class="sch-half" style="left:${tx}px;top:${o.hpx / 2}px"></span>` : ''}</div>`;
    }
    // work band + labels
    if (band && band.h + band.d > h0) {
      out += `<div class="sch-band" style="left:${o.gutter}px;right:${right}px;top:${P(Math.max(band.h, h0))};height:${HT(band.h + band.d - Math.max(band.h, h0))}"></div>`;
      if (band.h >= h0) out += `<div class="sch-lab" style="right:${right + 8}px;top:${P(band.h)}">WORK · 9 TO 5</div>`;
      const we = band.h + band.d, nearNow = o.live && Math.abs(now - we) < 24 / o.hpx;
      out += `<div class="sch-workend" style="left:${tx}px;right:${right}px;top:${P(we)}">${nearNow ? '' : '<span>WORK ENDS</span>'}</div>`;
    }
    // the right lane: work label, gap notes, sunset and night share one lane and never collide
    const vEnd = (x) => x.h + Math.max(x.d, ((x.d >= 0.74 || x.h <= now + 3) ? 40 : 24) / o.hpx);
    const lane = []; const take = (y, hgt) => lane.push([y, y + hgt]);
    const free = (y, hgt) => lane.every(([a, b]) => y + hgt <= a || y >= b);
    if (band && band.h >= h0) take(band.h, 0.36);
    if (o.live && now >= h0 && now < h1) take(now - 14 / o.hpx, 28 / o.hpx);
    let cur = vis.length ? vis[0].h : h0, prevEnd = vis.length ? vEnd(vis[0]) : h0;
    vis.forEach((x, i) => {
      if (i > 0) { const g = x.h - cur; if (g >= 0.99 && !(s.suggestions || []).some((sg) => sg.h >= cur && sg.h < x.h && sg.h > now)) {
        const hgt = 20 / o.hpx + 0.05; let at = Math.max(x.h - hgt - 0.08, prevEnd);
        if (!free(at, hgt)) { const alt = [at + 0.4, at - 0.4].find((y) => y >= prevEnd && y + hgt <= x.h && free(y, hgt)); at = alt != null ? alt : null; }
        if (at != null && at + hgt <= x.h + 0.01) { take(at, hgt); out += `<div class="sch-gap ${fresh ? 'ink' : ''}" style="right:${right + 10}px;top:${P(at)}${fresh ? ';animation-delay:1.1s' : ''}">${U.pencil('free · ' + M.fmtDurShort(g))}</div>`; } } }
      cur = Math.max(cur, x.h + x.d); prevEnd = Math.max(prevEnd, vEnd(x));
    });
    if (!o.compact) {
      const sh = 18 / o.hpx; const sy = [DUSK - 0.05, DUSK - 0.4, DUSK + 0.3, DUSK - 0.7, DUSK + 0.6].find((y) => y >= h0 && free(y, sh));
      if (sy != null) { take(sy, sh); out += `<div class="sch-sky" style="right:${right + 8}px;top:${P(sy)}"><span class="sun-dot"></span>sunset 4:53</div>`; }
    }
    // lanes: overlapping entries sit side by side (an entry takes at least 30 min of visual room)
    const laneOf = new Map(); { let cluster = [], end = -1;
      const flush = () => { const ends = []; cluster.forEach((x) => { let l = ends.findIndex((e) => e <= x.h + 1e-6); if (l < 0) { l = ends.length; ends.push(0); } ends[l] = x.h + Math.max(x.d, 0.5); laneOf.set(x, l); }); cluster.forEach((x) => laneOf.set(x, [laneOf.get(x), ends.length])); cluster = []; };
      vis.forEach((x) => { if (x.h >= end - 1e-6 && cluster.length) flush(); cluster.push(x); end = Math.max(end, x.h + Math.max(x.d, 0.5)); }); if (cluster.length) flush(); }
    const laneBox = (x) => { const [l, n] = laneOf.get(x) || [0, 1]; if (n < 2) return `left:${tx}px;right:${right + 6}px`;
      if (o.compact) return `left:${tx + l * 22}px;right:${right + 6}px`; /* narrow: indent the later entry instead of splitting the width */
      const W = `(100% - ${tx + right + 6}px)`; return `left:calc(${tx}px + ${W} * ${l} / ${n});width:calc(${W} / ${n} - 8px)`; };
    // inline pencil (iPhone): each margin note rides on the nearest entry's second line
    const inl = new Map();
    if (o.inlineNotes && M.view.marks !== false) (o.marginNotes || s.margin || []).filter((m) => m.h >= h0).forEach((m) => {
      let best = null, bd = 9; vis.forEach((x) => { const dd = Math.abs(x.h - m.h) + (x.h > m.h + 0.3 ? 0.5 : 0); if (dd < bd) { bd = dd; best = x; } });
      if (best) inl.set(best, (inl.get(best) || []).concat(m.t));
    });
    // entries
    vis.forEach((x, i) => {
      const past = x.h + x.d <= now, isNow = x.h <= now && x.h + x.d > now, isNext = i === nextI;
      const fin = past || x.done; const long = x.d >= 0.74;
      const fill = past ? 100 : isNow ? (now - x.h) / x.d * 100 : 0;
      const fl = M.flashed('s:' + x.id);
      const ln = (laneOf.get(x) || [0, 1]);
      if (long) out += `<div class="${cx('sch-br', fin && 'fin')}" style="left:${o.gutter + 8 + ln[0] * 9}px;top:${P(x.h)};height:${HT(x.d)}"><span class="br-v"></span><span class="br-fill" style="height:calc(${fill.toFixed(1)}% - 6px)"></span><span class="br-t"></span><span class="br-b"></span></div>`;
      let g;
      if (x.kind === 'task') g = `<button class="${cx('sch-box', x.done && 'done', fl && 'draw')}" data-action="sched.toggle" data-id="${x.id}" aria-label="Mark ${esc(x.title)} done"><svg width="15" height="15" viewBox="0 0 14 14" aria-hidden="true"><rect x="1.5" y="1.5" width="11" height="11" rx="2.6" fill="none" stroke="currentColor" stroke-width="1.4"/><path class="tick" d="M3.6 7.4l2.4 2.4L11.6 3" pathLength="24"/></svg></button>`;
      else if (x.session && x.done) g = `<button class="sch-loopdone" data-action="session.toggle" data-id="${x.id}" aria-label="Undo ${esc(x.title)}">${U.check(true, { asSpan: true, size: 16, flash: fl })}</button>`;
      else if (x.session) g = `<button class="${cx('sch-loop', x.done && 'done', fl && 'draw')}" data-action="session.toggle" data-id="${x.id}" aria-label="Log ${esc(x.title)}"><svg width="17" height="17" viewBox="0 0 16 16" aria-hidden="true"><circle class="loop-fill" cx="8" cy="8" r="3.4" pathLength="100" transform="rotate(-90 8 8)"/><path d="M13 8a5 5 0 1 1-1.5-3.6M13 2.2v3h-3" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/></svg></button>`;
      else g = `<span class="sch-g">${U.glyph(x.kind)}</span>`;
      const notes = (x.movedTo ? `<span class="pencil">→ ${x.movedTo}</span>` : '') + (isNow ? `<span class="pencil now-left">${M.fmtDur(x.h + x.d - now)} left</span>` : '') + (isNext && !(o.compact && inl.get(x)) ? `<span class="pencil next-in">in ${M.fmtDurShort(x.h - now)}</span>` : '') ; let inote = (inl.get(x) || []).map((t) => `<span class="pencil sch-inote ${fresh ? 'write' : ''}">${esc(t)}</span>`).join('');
      let notes2 = notes, l1note = '';
      const nxt = vis[i + 1], room = nxt ? (nxt.h - x.h) * o.hpx : 99;
      if (long || room >= 38 || inote) { notes2 = notes + inote; inote = ''; } else { l1note = notes; notes2 = ''; }
      const open = x.routine ? `data-sheet="routine" data-id="${x.routine}"` : `data-sheet="item" data-id="${x.id}"`;
      out += `<div class="${cx('sch-e', fresh && 'ink', past && 'past', fin && 'fin', isNow && 'now', x.done && 'struck', ln[1] > 1 && (o.compact ? 'lane-i' : 'lane'))}" style="${laneBox(x)};top:${P(x.h)}${fresh ? `;animation-delay:${(0.15 + i * 0.08).toFixed(2)}s` : ''}">
<div class="sch-l1"><span class="sch-time">${M.fmtH(x.h)}</span>${g}<span class="sch-title" ${open}>${esc(x.title)}</span>${l1note ? `<span class="sch-l1n">${l1note}</span>` : ''}${inote || (l1note && o.compact ? '' : `<span class="sch-sub">${esc(x.sub || '')}</span>`)}</div>
${long ? `<div class="sch-l2"><span class="sch-range">${M.fmtH(x.h)}–${M.fmtH(x.h + x.d)}</span>${notes2}</div>` : notes2 ? `<div class="sch-l2">${notes2}</div>` : ''}</div>`;
    });
    // suggestions (Mira's ghost blocks in open time)
    (s.suggestions || []).filter((g) => g.h >= h0 && g.h > now).forEach((g) => {
      out += `<div class="sch-ghost" style="left:${tx}px;right:${right + 6}px;top:${P(g.h)};height:${HT(g.d)}"><span class="pencil">${esc(g.title)}?</span><span class="ghost-b"><button class="btn btn-sm btn-soft" data-action="suggest.add" data-id="${g.id}">Add</button><button class="ghost-x" data-action="suggest.dismiss" data-id="${g.id}" aria-label="Not today">${U.icon('close', 13)}</button></span></div>`;
    });
    // margin notes
    if (o.margin !== false) {
      out += `<div class="sch-margin" style="width:${o.marginW}px"></div>`;
      // keep notes clear of the now tag and of each other
      const fs = o.compact ? 17 : 20, cw = fs * 0.42, lh = fs * 1.05, wpx = o.marginW - 16;
      let floor = -1;
      (M.view.marks === false ? [] : (o.marginNotes || s.margin || [])).filter((m) => m.h >= h0).forEach((m, i) => {
        let px = (m.h - h0) * o.hpx;
        const nowPx = (now - h0) * o.hpx;
        const hgt = Math.ceil(m.t.length * cw / wpx) * lh;
        px = Math.max(px, floor);
        if (o.live && now >= h0 && px < nowPx + 14 && px + hgt > nowPx - 12) px = nowPx + 14;
        floor = px + hgt + 8;
        out += `<div class="${cx('sch-note', fresh && 'write')}" style="right:0;width:${wpx}px;top:${px.toFixed(1)}px${fresh ? `;animation-delay:${(1.2 + i * 0.35).toFixed(2)}s` : ''}">${U.pencil(m.t, { arrow: true })}</div>`;
      });
    }
    // now marker
    if (o.live && now >= h0 && now < h1) {
      out += `<div class="sch-now" style="left:${o.gutter}px;right:${o.margin === false ? 0 : o.marginW}px;top:${P(now)}"><svg width="100%" height="6" preserveAspectRatio="none" viewBox="0 0 1000 6" aria-hidden="true"><path class="${fresh ? 'drawline' : ''}" d="M0 3 C 200 2, 400 4, 600 2.6 S 900 3.4, 1000 3" fill="none" stroke="var(--acc)" stroke-width="1.6" vector-effect="non-scaling-stroke" stroke-linecap="round"/></svg></div>`;
      out += `<span class="sch-bead" style="left:${o.gutter + 7}px;top:${P(now)}"></span>`;
      const pillRight = o.margin === false;
      out += `<div class="${cx('sch-pill', pillRight && 'in')}" style="${pillRight ? 'right:4px' : `left:calc(100% - ${o.marginW + 1}px)`};top:${P(now)}"><svg width="11" height="11" viewBox="0 0 12 12" aria-hidden="true"><circle cx="6" cy="6" r="5" fill="none" stroke="rgba(255,255,255,.45)" stroke-width="1.4"/><path class="sweep" d="M6 6V2" stroke="#fff" stroke-width="1.4" stroke-linecap="round"/></svg><span>now ${M.fmtH(now % 24).replace(':', '<i>:</i>')}</span></div>`;
    }
    // items planned for this date with no time (from Anytime): pass opts.date (ISO) to show them
    let untimed = '';
    if (o.date) {
      const day = +o.date.slice(8, 10), pl = (s.planned || []).filter((x) => x.d === day && !(o.date === s.date.iso && s.tasks.some((t) => t.id === x.id)));
      if (pl.length) untimed = `<div class="sch-untimed"><span class="k">Any time</span>${pl.map((x) => `<span class="sch-ut ${x.done ? 'done' : ''}" data-sheet="item" data-id="${x.id}">${U.glyph('task', 9)} ${esc(x.title)}</span>`).join('')}</div>`;
    }
    const foldLine = folded.length ? `<button class="sch-fold" data-action="sched.unfold">${U.icon(M.view.unfold ? 'chev' : 'check', 12)}<b>${M.view.unfold ? 'Hide earlier' : 'Earlier'}</b><i>${folded.map((x) => esc(x.title)).join(' · ')}</i></button>` : '';
    return `${untimed}${foldLine}<div class="${cx('sch', o.compact && 'sch-compact', fresh && 'fresh')}" style="height:${H}px;--gut:${o.gutter}px;--hpx:${o.hpx}px">${out}</div>`;
  };

  /* ------------------------------------------------------------------ rituals */
  /** startCard(ctx) — Start the day (morning) */
  U.startCard = (ctx) => {
    const s = ctx.state, cn = M.sel.counts.today(), ev = cn.events, tk = cn.tasks;
    const top = s.tasks.filter((t) => !t.done).slice(0, 3), carried = s.tasks.filter((t) => t.chip === 'from yesterday');
    return `<section class="card ritual ritual-start ${ctx.fresh ? 'rise' : ''}"><div class="rit-sun"></div><header class="card-h"><h3 class="ttl">Start the day</h3><span class="meta">Thursday · 8:10</span><span class="card-h-r">${U.btn('', { action: 'ritual.dismissStart', icon: 'close', title: 'Dismiss', kind: 'link' })}</span></header>
<div class="rit-grid"><div class="rit-cell"><span class="k">Slept</span><span class="num rit-n">7h 12m</span><span class="rit-s">score 82 · rested</span></div><div class="rit-cell"><span class="k">The day</span><span class="num rit-n">${ev} events</span><span class="rit-s">${tk} tasks</span></div></div>
${ctx.isPhone ? '' : `<div class="rit-list"><span class="k">Top three</span>${top.map((t) => `<span class="rit-li">${U.glyph('task')} ${esc(t.title)}</span>`).join('')}</div>`}
${carried.length && !ctx.isPhone ? `<div class="rit-carried">${U.chip('from yesterday', { kind: 'carried', icon: 'undo' })} ${carried.map((t) => esc(t.title)).join(', ')}</div>` : ''}
<form class="rit-form" data-submit="ritual.start"><input name="intention" class="rit-in hand" placeholder="one line for today…" autocomplete="off"/><button class="btn btn-dark">Start</button></form></section>`;
  };
  /** intentLine(ctx) — slim intention line once the day has started */
  U.intentLine = (ctx) => { const r = ctx.state.ritual; return `<section class="intent"><span class="intent-ic">${U.icon('sun', 15)}</span><span class="intent-k">Started ${r.startedAt}</span><span class="intent-q hand">${r.intention ? '\u201c' + esc(r.intention) + '\u201d' : 'no intention today'}</span></section>`; };
  /** closeCard(ctx) — Close out the night */
  U.closeCard = (ctx) => {
    const s = ctx.state, r = s.ritual;
    if (r.closed) return `<section class="card ritual ritual-closed"><div class="closed-h">${U.check(true, { asSpan: true, size: 22 })}<h3 class="ttl">Day closed</h3></div><p class="rit-s">${r.closeNote ? '\u201c' + esc(r.closeNote) + '\u201d' : 'Sleep well.'}</p>${(s.closedMoved || []).length ? `<p class="closed-moved">${U.pencil(`${s.closedMoved.length} moved to Fri: ${s.closedMoved.map((m) => m.title).join(', ')}`)}</p>` : ''}<div class="closed-acts">${U.btn('Plan tomorrow →', { route: '/calendar/day', data: { pDate: '2026-12-18' }, kind: 'soft', size: 'sm' })}${U.btn('Reopen', { action: 'ritual.reopen', kind: 'link', size: 'sm' })}</div></section>`;
    const done = s.tasks.filter((t) => t.done), open = s.tasks.filter((t) => !t.done).concat(s.schedule.filter((x) => x.kind === 'task' && !x.done && !x.movedTo));
    const ht = M.sel.habitsToday(), habDone = ht.done;
    return `<section class="card ritual ritual-close ${ctx.fresh ? 'rise' : ''}"><header class="card-h"><h3 class="ttl">Close out</h3><span class="meta">${done.length} of ${s.tasks.length} done · ${habDone} of ${ht.total} habits</span></header>
<div class="close-done">${done.map((t) => `<span class="close-d">${U.icon('check', 12)} ${esc(t.title)}</span>`).join('')}</div>
<div class="rit-list"><span class="k">Moves to tomorrow</span>${open.map((t) => `<div class="close-row"><span>${esc(t.title)}</span><span class="close-acts">${U.btn('Tomorrow', { action: 'task.tomorrow', data: { id: t.id }, kind: 'soft', size: 'sm' })}${U.btn('Let go', { action: 'task.letgo', data: { id: t.id }, kind: 'link', size: 'sm' })}</span></div>`).join('') || '<span class="rit-s">Nothing left open.</span>'}</div>
<div class="close-pg">${U.icon('pencil', 13)} 1 new page · ${U.btn('File it', { action: 'notebook.parse', kind: 'link', size: 'sm' })}</div>
<div class="close-tmr">${U.icon('chevR', 13)}<span>${esc(M.sel.tomorrowLine().replace(/\.$/, ''))}</span>${U.btn('Plan tomorrow', { route: '/calendar/day', data: { pDate: '2026-12-18' }, kind: 'link', size: 'sm' })}</div><form class="rit-form" data-submit="ritual.close"><input name="note" class="rit-in hand" placeholder="one line about today…" autocomplete="off"/><button class="btn btn-dark">Close the day</button></form></section>`;
  };
  /** ritual(ctx) — picks the right card for the time of day */
  U.ritual = (ctx) => {
    const r = ctx.state.ritual, sys = M.view.sys || {};
    const startOn = sys.startOn !== false, closeOn = sys.closeOn !== false, closeAt = sys.close != null ? sys.close : 21;
    if (startOn && ctx.phase === 'am' && !r.started && !r.dismissedStart) return U.startCard(ctx);
    const lastEv = Math.max(...ctx.state.schedule.filter((x) => x.kind === 'event' && !x.band).map((x) => x.h + x.d));
    if (closeOn && (ctx.now >= closeAt || (ctx.phase === 'pm' && ctx.now >= lastEv) || r.closed)) return U.closeCard(ctx);
    if (!closeOn && ctx.now >= 17) return '';
    return ctx.now >= 17 ? '' : U.intentLine(ctx);
  };

  /* ------------------------------------------------------------------ Anytime fold */
  U.anytimeFold = (ctx, o) => {
    const s = ctx.state, open = M.view.anyOpen, left = s.anytime.filter((a) => !a.done);
    const shown = open ? s.anytime.slice(0, (o && o.max) || 6) : [];
    return `<div class="any"><button class="any-h" data-action="anytime.toggle"><span class="ttl">Anytime · ${left.length}</span><span class="any-chev ${open ? 'up' : ''}">${U.icon('chev', 15)}</span></button>${open ? `<div class="any-list">${shown.map((a) => `<div class="${cx('trow', 'trow-sm', a.done && 'done')}">${U.check(a.done, { action: 'anytime.toggle1', data: { id: a.id }, size: 18, flash: M.flashed('a:' + a.id) })}<span class="trow-title any-open" data-sheet="edit" data-id="${a.id}">${esc(a.title)}</span>${a.done ? '' : `<button class="btn btn-sm btn-link any-today" data-action="anytime.today" data-id="${a.id}">Today</button>`}</div>`).join('')}${s.anytime.length > shown.length ? `<button class="more" data-route="/vision/anytime">+${s.anytime.length - shown.length} more</button>` : ''}</div>` : ''}</div>`;
  };

  /* ------------------------------------------------------------------ From your page */
  U.fromPage = (ctx, o) => {
    const pg = ctx.state.pages[0], lines = pg.lines.slice(0, (o && o.max) || 4);
    return `<section class="frompage"><header class="fp-h"><span class="k">From your page</span><button class="btn-link fp-open" data-action="today.planner">Open in Planner →</button></header>${lines.map((l, i) => `<div class="fp-line ${ctx.fresh ? 'write' : ''}" style="${ctx.fresh ? `animation-delay:${0.4 + i * 0.25}s` : ''}"><span class="hand fp-t">${esc(l.t)}</span>${l.done ? `<span class="fp-done">${U.icon('check', 12)}</span>` : ''}</div>`).join('')}</section>`;
  };

  /* ------------------------------------------------------------------ section helpers */
  /** tasksCard(ctx) — Today's tasks with the Anytime fold */
  U.tasksCard = (ctx) => {
    const s = ctx.state, c = M.sel.counts.today();
    const all = c.tasks > 0 && c.tasksDone === c.tasks, cel = all && M.flashed('daydone');
    return U.card(U.head('Today', `${c.tasksDone} of ${c.tasks} done`, U.btn('+ Add', { sheet: 'add', kind: 'link', data: { kind: 'task' } })) + (all ? `<div class="day-done ${cel ? 'pop' : ''}">${U.icon('check', 15)}<span>Today’s list, cleared.</span></div>` : '') + `<div class="tlist">${s.tasks.map((t) => U.taskRow(t, ctx)).join('')}</div>` + U.anytimeFold(ctx) + (cel ? U.confetti() : ''), { cls: 'tasks-card' });
  };
  /** habitsCard(ctx, {cols}) */
  U.habitsCard = (ctx, o) => {
    const t = M.sel.habitsToday();
    return U.card(U.head('Habits', `${t.done} of ${t.total} today`, U.btn('All', { route: '/vision/habits', kind: 'link' })) + `<div class="hgrid" style="--hcols:${(o && o.cols) || 2}">${t.list.map((hb) => U.habitRing(hb, ctx)).join('')}</div>`, { cls: 'habits-card' });
  };
})(window.Mira);
