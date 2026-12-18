/* Mira prototype · Watch: one crown-scrolled stack. Now and next, tasks, habits, capture. */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx;
  function stack(ctx) {
    const s = ctx.state, now = ctx.now, list = s.schedule.filter((x) => !x.band).sort((a, b) => a.h - b.h);
    const cur = list.find((x) => x.h <= now && x.h + x.d > now), next = list.find((x) => x.h > now);
    const nowCard = `<section class="w-card w-now"><span class="w-k">${cur ? 'Now' : 'Next'}</span>${cur ? `<b class="w-t">${esc(cur.title)}</b><span class="w-s pencil">${M.fmtDur(cur.h + cur.d - now)} left</span><span class="w-bar"><i style="width:${((now - cur.h) / cur.d * 100).toFixed(0)}%"></i></span>` : ''}${next ? `${cur ? '<span class="w-k w-k2">Next</span>' : ''}<b class="w-t ${cur ? 'sm' : ''}">${esc(next.title)}</b><span class="w-s">${M.fmtH(next.h, true)} · <span class="pencil">in ${M.fmtDurShort(next.h - now)}</span></span>` : '<span class="w-s">Nothing else today</span>'}</section>`;
    const tasks = `<section class="w-card"><span class="w-k">To do · ${s.tasks.filter((t) => !t.done).length}</span>${s.tasks.slice(0, 5).map((t) => `<div class="${cx('w-task', t.done && 'done')}">${U.check(t.done, { action: 'task.toggle', data: { id: t.id }, size: 20, flash: M.flashed('t:' + t.id) })}<span>${esc(t.title)}</span></div>`).join('')}</section>`;
    const habits = `<section class="w-card"><span class="w-k">Habits · ${M.sel.habitsToday().done}/${M.sel.habitsToday().total}</span><div class="w-rings">${M.sel.habitsToday().list.map((hb) => { const p = U.habitProgress(hb, s), C = 2 * Math.PI * 15; return `<button class="w-ring ${p.done ? 'done' : ''}" data-action="habit.log" data-id="${hb.id}"><svg width="40" height="40" viewBox="0 0 38 38"><circle cx="19" cy="19" r="15" class="hr-track"/><circle cx="19" cy="19" r="15" class="hr-fill" stroke-dasharray="${(p.pct * C).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 19 19)"/>${p.done ? '<path d="M13.5 19.5l3.6 3.6 7.4-7.6" class="hr-tick" pathLength="24"/>' : ''}</svg><span>${esc(hb.title.split(' ')[0])}</span></button>`; }).join('')}</div></section>`;
    const capture = `<section class="w-card w-cap"><button class="w-mic" data-action="watch.voice">${U.icon('mic', 22)}</button><span class="w-s">Hold to add by voice</span><button class="w-mood" data-sheet="mood">${U.moodFace(s.trackers.mood, 34)}<span>Mood</span></button></section>`;
    return `<div class="w-stack">${nowCard}${tasks}${habits}${capture}</div>`;
  }
  M.register('/watch', { title: 'Watch', render: stack, watch: stack });
  M.action('watch.voice', () => M.sheet.open('capture-voice'));
  M.watchStack = stack;
})(window.Mira);
