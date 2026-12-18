/* Mira prototype · device stage, frames and per-device navigation shells. */
(function (M) {
  'use strict';
  const U = M.ui, cx = M.cx, esc = M.esc;

  /* ---------------------------------------------------------------- stage toolbar (outside the device) */
  function toolbar() {
    const v = M.view;
    const dev = Object.entries(M.DEVICES).map(([id, d]) => `<button class="${cx('tb-b', v.device === id && 'on')}" data-action="stage.device" data-id="${id}">${d.label}</button>`).join('');
    const times = [['am', '8:10 AM'], ['mid', '2:20 PM'], ['pm', '9:05 PM'], ['live', 'Live']].map(([id, l]) => `<button class="${cx('tb-b', v.time === id && 'on')}" data-action="stage.time" data-id="${id}">${id === 'live' ? '<span class="live-dot"></span>' : ''}${l}</button>`).join('');
    return `<div class="tb-l"><span class="tb-mark">mira</span><span class="tb-tag">prototype · Thursday, Dec 17</span></div>
<div class="tb-g">${dev}</div><div class="tb-g">${times}</div>
<div class="tb-r"><button class="tb-b" data-action="stage.theme">${v.theme === 'dark' ? 'Light' : 'Dark'}</button><button class="tb-b" data-action="stage.reset" title="Reset the mock data">Reset</button></div>`;
  }

  /* ---------------------------------------------------------------- nav pieces */
  const placeOn = (id) => M.placeOf(M.view.path) === id || (id === 'today' && M.view.path === '/notebook' && M.view.device !== 'mac');
  function wordBar(ctx) {
    const inbox = M.sel.inboxWaiting().length;
    return `<nav class="wordbar">${M.PLACES.map((p) => p.orb ? `<button class="${cx('wb-w', 'wb-mira', placeOn('ask') && 'on')}" data-route="/ask">${U.orb(14, 'breathe')}<span>Mira</span></button>` : `<button class="${cx('wb-w', placeOn(p.id) && 'on')}" data-route="${p.path}">${p.word}</button>`).join('')}</nav>`;
  }
  function toolsPill(ctx, o) {
    const n = M.sel.inboxWaiting().length;
    return `<div class="pill ${o && o.cls || ''}"><button class="pill-b ${ctx.path === '/search' ? 'on' : ''}" data-sheet="search" aria-label="Search">${U.icon('search', 17)}</button><button class="pill-b ${ctx.path === '/inbox' ? 'on' : ''}" data-route="/inbox" aria-label="Inbox">${U.icon('inbox', 17)}${n ? `<span class="badge">${n}</span>` : ''}</button><button class="pill-b pill-plus" data-sheet="add" aria-label="Add">${U.icon('plus', 17)}</button></div>`;
  }
  const mono = (s) => `<button class="mono ${M.view.path === '/settings' ? 'on' : ''}" data-route="/settings" aria-label="Settings" style="width:${s}px;height:${s}px">V</button>`;
  function statusBar(ctx, dark) {
    const t = M.fmtH(ctx.now % 24);
    return `<div class="statusbar ${dark ? 'dark' : ''}"><span class="sb-t">${t}</span>${ctx.isPhone ? '<span class="island"></span>' : `<span class="sb-mid">Thu Dec 17</span>`}<span class="sb-r"><svg width="18" height="11" viewBox="0 0 18 11"><rect x="0" y="7" width="3" height="4" rx="1" fill="currentColor"/><rect x="5" y="5" width="3" height="6" rx="1" fill="currentColor"/><rect x="10" y="2.5" width="3" height="8.5" rx="1" fill="currentColor"/><rect x="15" y="0" width="3" height="11" rx="1" fill="currentColor"/></svg><svg width="25" height="12" viewBox="0 0 25 12"><rect x=".5" y=".5" width="21" height="11" rx="3.5" fill="none" stroke="currentColor" opacity=".4"/><rect x="2" y="2" width="15" height="8" rx="2" fill="currentColor"/><rect x="23" y="4" width="1.6" height="4" rx=".8" fill="currentColor" opacity=".4"/></svg></span></div>`;
  }
  function sectionTabs(ctx, page) {
    const secs = M.SECTIONS[ctx.place];
    if (!secs || page.ownTabs) return '';
    const sp = M.sectionOf(ctx.path), active = secs.find(([p]) => sp === p || sp.startsWith(p + '/')); return `<div class="place-tabs">${U.tabs(secs, active ? active[0] : '', { route: true })}</div>`;
  }
  const notebookSwitch = (ctx) => U.seg([{ id: 'notebook', label: 'Notebook', icon: 'pencil' }, { id: 'mira', label: 'Mira', orb: true }], ctx.path === '/notebook' ? 'notebook' : 'mira', { action: 'nav.half', cls: 'seg-app' });

  /* ---------------------------------------------------------------- page body */
  function pageHTML(ctx) {
    const page = M.pages[ctx.path] || M.pages['/today'];
    let body;
    try { body = ctx.isWatch && page.watch ? page.watch(ctx) : ctx.isWatch ? M.pages['/watch'].render(ctx) : page.render(ctx); }
    catch (e) { console.error(e); body = `<div class="m-placeholder"><h2 class="ttl">Something broke</h2><p>${esc(e.message)}</p></div>`; }
    return (ctx.isWatch ? '' : sectionTabs(ctx, page)) + body;
  }

  /* ---------------------------------------------------------------- per-device app */
  function app(ctx) {
    const page = M.pages[ctx.path] || {};
    let center = ''; try { center = page.center ? page.center(ctx) : ''; } catch (e) { console.error(e); }
    if (!center && ctx.isPhone && ctx.path === '/notebook') center = U.seg([{ id: 'planner', label: 'Planner', icon: 'pencil' }, { id: 'mira', label: 'Mira', orb: true }], 'planner', { action: 'nb.back', cls: 'seg-sm' });
    const d = ctx.device;
    if (d === 'mac') {
      const words = [['/notebook', 'Notebook', 'notebook'], ['/today', 'Today', 'today'], ['/calendar/day', 'Calendar', 'calendar'], ['/ask', 'Mira', 'ask'], ['/vision/projects', 'Vision', 'vision'], ['/library/notebook', 'Library', 'library']];
      const n = M.sel.inboxWaiting().length;
      return `<div class="mac-win"><header class="mac-tb"><span class="lights"><i></i><i></i><i></i></span><span class="mac-mark">mira</span><nav class="mac-words">${words.map(([p, w, id]) => `<button class="${cx('mw', (id === 'notebook' ? ctx.path === '/notebook' : placeOn(id)) && 'on')}" data-route="${p}">${id === 'ask' ? U.orb(12, 'breathe') : ''}${w}</button>`).join('')}</nav><div class="mac-c">${center}</div><div class="mac-r"><button class="mac-search ${ctx.path === '/search' || M.view.sheet === 'search' ? 'on' : ''}" data-sheet="search">${U.orb(14)}<span>Ask or search</span><kbd>⌘K</kbd></button><button class="mac-inbox ${ctx.path === '/inbox' ? 'on' : ''}" data-route="/inbox">Inbox${n ? `<span class="badge">${n}</span>` : ''}</button><button class="btn btn-dark mac-add" data-sheet="add">${U.icon('plus', 14)}<span>Add</span></button>${mono(30)}</div></header><main class="m-scroll"><div class="m-page pg-${ctx.place}">${pageHTML(ctx)}</div></main></div>`;
    }
    if (d === 'padL' || d === 'padP') {
      const rail = d === 'padL' && ctx.path !== '/notebook' ? `<nav class="rail">${M.PLACES.map((p) => p.orb ? `<button class="rail-w rail-orb ${placeOn('ask') ? 'on' : ''}" data-route="/ask" aria-label="Ask Mira">${U.orb(15, 'breathe')}<span>Mira</span></button>` : `<button class="${cx('rail-w', placeOn(p.id) && 'on')}" data-route="${p.path}">${p.word}</button>`).join('')}<span class="rail-sp"></span><button class="rail-w rail-tool ${ctx.path === '/search' ? 'on' : ''}" data-route="/search">Search</button><button class="rail-w rail-inbox ${ctx.path === '/inbox' ? 'on' : ''}" data-route="/inbox">Inbox <b>${M.sel.inboxWaiting().length || ''}</b></button><button class="rail-w rail-tool ${ctx.path === '/settings' ? 'on' : ''}" data-route="/settings">Settings</button></nav>` : '';
      return `${statusBar(ctx)}<header class="pad-tb">${mono(34)}<div class="pad-c">${notebookSwitch(ctx)}</div>${d === 'padL' && ctx.path !== '/notebook' ? `<button class="pill-b pill-plus pill-solo" data-sheet="add" aria-label="Add">${U.icon('plus', 17)}</button>` : toolsPill(ctx)}</header><div class="pad-body">${rail}<main class="m-scroll"><div class="m-page pg-${ctx.place}">${center ? `<div class="pad-center">${center}</div>` : ''}${pageHTML(ctx)}</div></main></div>${d === 'padP' && ctx.path !== '/notebook' ? wordBar(ctx) : ''}<span class="homebar"></span>`;
    }
    if (d === 'phone') {
      return `${statusBar(ctx)}<header class="ph-tb">${mono(32)}<div class="ph-c">${center}</div>${toolsPill(ctx, { cls: 'pill-sm' })}</header><main class="m-scroll"><div class="m-page pg-${ctx.place}">${pageHTML(ctx)}</div></main>${wordBar(ctx)}<span class="homebar"></span>`;
    }
    // watch
    return `<div class="w-time">${M.fmtH(ctx.now % 24)}</div><main class="m-scroll w-scroll"><div class="m-page">${pageHTML(ctx)}</div></main>`;
  }

  /* ---------------------------------------------------------------- frame + scale */
  function frame(d) {
    const D = M.DEVICES[d];
    const chrome = { mac: 'frame-mac', padL: 'frame-pad', padP: 'frame-pad', phone: 'frame-phone', watch: 'frame-watch' }[d];
    return `<div class="dev ${chrome}" style="--w:${D.w}px;--h:${D.h}px">${d === 'watch' ? '<span class="crown"></span><span class="side-btn"></span>' : ''}<div class="m-screen dev-${d}" data-device="${d}"></div></div>`;
  }
  function fit() {
    const stage = document.querySelector('.stage'), dev = stage && stage.querySelector('.dev'); if (!dev) return;
    const r = stage.getBoundingClientRect(), pad = r.width < 700 ? 16 : 40;
    const bw = dev.offsetWidth, bh = dev.offsetHeight; if (!bw || !bh) return;
    const max = M.view.device === 'watch' ? 2.2 : M.view.device === 'phone' ? 1.15 : 1;
    const s = Math.max(0.1, Math.min((r.width - pad) / bw, (r.height - pad) / bh, max));
    // centred on the stage by its real box: translate from the stage centre, then scale about the frame's centre
    dev.style.transform = `translate(-50%, -50%) scale(${s})`;
  }
  if (window.ResizeObserver) new ResizeObserver(() => fit()).observe(document.querySelector('.stage') || document.body);
  document.fonts && document.fonts.ready.then(() => fit());
  window.addEventListener('resize', fit);

  /* ---------------------------------------------------------------- hydrate: positions that need layout */
  function hydrate(root) {
    root.querySelectorAll('.steps-svg').forEach((svg) => {
      const line = svg.querySelector('.steps-line'), w = svg.querySelector('.steps-walker'); if (!line || !w) return;
      const p = +svg.dataset.pct, L = line.getTotalLength(), pt = line.getPointAtLength(L * Math.max(0.001, p));
      w.style.transform = `translate(${pt.x}px, ${pt.y}px)`;
    });
  }

  /* ---------------------------------------------------------------- render */
  let lastDevice = null;
  M.shell = {
    render(full) {
      const v = M.view, ctx = M.ctx();
      document.documentElement.setAttribute('data-theme', v.theme);
      const bar = document.querySelector('.stage-bar'); M.morph(bar, toolbar());
      const stage = document.querySelector('.stage-in');
      if (lastDevice !== v.device || !stage.querySelector('.m-screen')) { stage.innerHTML = frame(v.device); lastDevice = v.device; full = true; }
      const screen = stage.querySelector('.m-screen');
      screen.setAttribute('data-theme', v.theme);
      screen.classList.toggle('is-fresh', !!ctx.fresh);
      let html; try { html = app(ctx); } catch (e) { console.error(e); html = `<div class="m-scroll"><div class="m-page"><div class="m-placeholder"><h2 class="ttl">This page hit a snag</h2><p>${esc(e.message)}</p>${U.btn('Back to Today', { route: '/today', kind: 'ghost' })}</div></div></div>`; }
      if (full) {
        screen.innerHTML = html;
        const sc = screen.querySelector('.m-scroll'); if (sc) sc.scrollTop = 0;
      } else {
        // keep the sheet layer and toast; morph the rest
        const keep = Array.from(screen.querySelectorAll(':scope > .m-sheet-layer, :scope > .m-toast'));
        keep.forEach((k) => k.remove());
        M.morph(screen, html);
        keep.forEach((k) => screen.appendChild(k));
      }
      const page = M.pages[ctx.path];
      if (page && page.mount) { try { page.mount(screen.querySelector('.m-page'), ctx); } catch (e) { console.error(e); } }
      hydrate(screen);
      fit();
      M.view.flashNext = null;
    },
    renderSheet() {
      const screen = document.querySelector('.m-screen'); if (!screen) return;
      let layer = screen.querySelector('.m-sheet-layer');
      const name = M.view.sheet;
      screen.classList.toggle('sheet-open', !!name);
      if (!name) { if (layer) layer.remove(); return; }
      const def = M.sheets[name], ctx = M.ctx();
      const size = def.size || 'md';
      const fresh = M.view.sheetFresh; M.view.sheetFresh = false;
      if (fresh && def.init) def.init(M.view.sheetData || {}, ctx);
      let inner;
      try { inner = def.render(M.view.sheetData || {}, ctx); } catch (e) { console.error(e); inner = `<p>${esc(e.message)}</p>`; }
      const kind = ctx.isPhone ? 'bottom' : ctx.isWatch ? 'full' : 'center';
      const html = `<div class="m-sheet-scrim" data-close-sheet></div><div class="m-sheet sheet-${kind} size-${size}" role="dialog">${kind === 'bottom' ? '<span class="grabber"></span>' : ''}<button class="sheet-x" data-close-sheet aria-label="Close">${U.icon('close', 16)}</button><div class="sheet-body">${inner}</div></div>`;
      if (!layer) { layer = document.createElement('div'); layer.className = 'm-sheet-layer'; layer.innerHTML = html; screen.appendChild(layer); }
      else { layer.className = 'm-sheet-layer'; M.morph(layer, html); }
      if (fresh && def.mount) def.mount(layer.querySelector('.sheet-body'), M.view.sheetData, ctx);
      if (fresh) { const f = layer.querySelector('[autofocus]'); if (f && !ctx.touch) setTimeout(() => f.focus(), 60); }
      hydrate(layer);
    },
    fit
  };

  /* ---------------------------------------------------------------- stage + nav actions */
  M.action('stage.device', (d) => { M.view.device = d.id; M.view.sheet = null; M.view.fresh = true; M.writeHash(); M.render(true); });
  M.action('stage.time', (d) => { M.view.time = d.id; M.store.state = M.seed(M.phase()); M.view.fresh = true; M.view.sheet = null; M.writeHash(); M.render(true); });
  M.action('stage.theme', () => { M.view.theme = M.view.theme === 'dark' ? 'light' : 'dark'; M.writeHash(); M.render(false); });
  M.action('stage.reset', () => { M.store.state = M.seed(M.phase()); M.view.fresh = true; M.render(true); M.toast('Mock data reset'); });
  M.action('nav.half', (d) => { if (d.id === 'notebook') { M.view.lastMira = M.view.path !== '/notebook' ? M.view.path : M.view.lastMira; M.route('/notebook'); } else M.route(M.view.lastMira || '/today'); });
})(window.Mira);
