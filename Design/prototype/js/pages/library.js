/* Mira prototype · Library group: the Notebook (writing page, Pencil tools, Parse), page overview + handwriting search,
   Notes, Collections, People, and their sheets. Owned by the library builder. Everything here is local to this file. */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx;
  const S = () => M.store.state;

  /* ================================================================ dates */
  const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const MONTH = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const WD = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  const TODAY = new Date(2026, 11, 17);
  const isoD = (iso) => { const [y, m, d] = iso.slice(0, 10).split('-').map(Number); return new Date(y, m - 1, d); };
  const fmtShort = (iso) => { const d = isoD(iso); return `${MON[d.getMonth()]} ${d.getDate()}`; };
  const fmtWd = (iso) => { const d = isoD(iso); return `${WD[d.getDay()]}, ${MON[d.getMonth()]} ${d.getDate()}`; };
  /** "Jan 9" -> days from Dec 17 2026 to the next one */
  const daysUntil = (md) => {
    if (!md) return null; const [m, d] = md.split(' '); const mi = MON.indexOf(m); if (mi < 0) return null;
    let t = new Date(2026, mi, +d); if (t < TODAY) t = new Date(2027, mi, +d);
    return Math.round((t - TODAY) / 864e5);
  };
  const initials = (n) => n.split(/\s+/).map((w) => w[0]).join('').slice(0, 2).toUpperCase();
  const cap = (s) => s ? s[0].toUpperCase() + s.slice(1) : s;

  /* ================================================================ mock data (wraps the seed) */
  const C = (g, motif) => ({ g, motif: motif || '' });
  const L = (t, to, mark, extra) => Object.assign({ t, to, mark: mark || '' }, extra || {});
  const base = M.seed;
  M.seed = (phase) => {
    const s = base(phase), am = phase === 'am';
    const P = (id, at, head, paper, lines, more) => Object.assign({ id, at, date: at.slice(0, 10), label: fmtWd(at), head, paper, parsed: 'yes', lines }, more || {});
    /* existing pages get a stamp + paper */
    s.pages.forEach((p) => { p.at = p.id === 'pg-17' ? '2026-12-17 07:52' : p.id === 'pg-16' ? '2026-12-16 21:31' : '2026-12-15 22:04'; p.paper = p.id === 'pg-16' ? 'dotted' : 'lined'; });
    /* page 2 of today: unparsed, so Parse has something to do */
    s.pages.push(P('pg-17b', am ? '2026-12-17 07:58' : '2026-12-17 13:48', 'club + odds and ends', 'lined', [
      L('ask maria which hotel for the wedding', 'task · today', 'linked to Maria', { res: { kind: 'task', title: 'ask maria about the wedding hotel', person: 'maria' } }),
      L('venue tour sat 2pm, the loft on 9th', 'event · Sat 2 PM', 'on Saturday · social club', { res: { kind: 'event', day: 'Sat', h: 14, title: 'venue tour · the loft', project: 'p-club' } }),
      L('finished ember year!!', 'books · finished', 'marked finished in Books', { res: { kind: 'finish', item: 'c-ember' } }),
      L('supper club thursdays w/ zoya', 'note · ideas', 'filed to social club', { res: { kind: 'note', title: 'Supper club Thursdays', topic: 'Ideas', project: 'p-club', person: 'zoya' } }),
      L('call mom sunday re: jan 9', 'task · Sun', 'her birthday is Jan 9', { res: { kind: 'task', title: 'call mom re: jan 9', person: 'mom', chip: 'Sun' } }),
      L('stretch every morning', 'habit · every morning', 'new habit', { res: { kind: 'habit', title: 'stretch', rhythm: 'every morning' } }),
      L('pricing??', 'Inbox', '', { res: { kind: 'inbox', guess: 'note · social club?' } })
    ], { parsed: null, doodles: true }));
    s.pages.push(
      P('pg-14', '2026-12-13 17:20', 'sunday reset', 'grid', [L('look back: 4 of 6 done', 'note', ''), L('this week: venue shortlist', 'task · social club', '3 venues saved'), L('ch 7 → the observatory', 'note · of all the stars', ''), L('mom gift: scarf? photo book?', 'note · lists', 'saved as Gift ideas for Mom')]),
      P('pg-11', '2026-12-11 08:40', 'friday', 'lined', [L('muay thai 6pm', 'event · 6 PM', ''), L('maria\u2019s wedding aug 22, book flights', 'task · anytime', 'wedding is Aug 22'), L('nebula vet in january', 'Inbox', ''), L('read 20 pages every day', 'habit · 20 pages a day', 'reading tracker counts it')]),
      P('pg-08', '2026-12-08 21:15', 'ch 7 night', 'blank', [L('ch 7: the protector lies', 'note · of all the stars', ''), L('end on the second star', 'note · of all the stars', ''), L('1,200 words tonight', 'project · of all the stars', 'logged')]),
      P('pg-03', '2026-12-03 19:02', 'club names', 'dotted', [L('club name ideas: third place, the common room', 'note · ideas', ''), L('a third place, not a party', 'note · social club', ''), L('zoya ran supper clubs!!', 'note · social club', 'linked to Zoya')]),
      P('pg-n28', '2026-11-28 11:30', 'after thanksgiving', 'lined', [L('jollof was a hit, save the recipe', 'recipes · finished', 'saved Smoky jollof'), L('thank-you card for kemi', 'task · anytime', ''), L('puerto rico in january?', 'project · Puerto Rico trip', 'new project')]),
      P('pg-n20', '2026-11-20 20:05', 'the club', 'grid', [L('start a social club by march 31', 'project · Mar 31', 'deadline Mar 31: soft or hard?'), L('venues: oakland, sf, berkeley', 'task · social club', ''), L('interest-based, not partying', 'note · social club', '')]),
      P('pg-n12', '2026-11-12 07:45', 'morning pages', 'lined', [L('spanish every day', 'habit · every day', ''), L('finished quiet hours \u2605\u2605\u2605\u2605\u2605', 'books · finished', 'rated 5'), L('more walks, less phone', 'note · reflections', '')]),
      P('pg-n04', '2026-11-04 22:10', 'tuesday', 'blank', [L('harbor lights ep 1, so good', 'shows · in progress', ''), L('back up phone photos', 'task · anytime', '')]),
      P('pg-o30', '2026-10-30 18:30', 'mira', 'dotted', [L('the planner i actually want', 'project · Mira app', ''), L('sketch the today page', 'task · Mira app', 'done Nov 3', { done: true })]),
      P('pg-o18', '2026-10-18 10:12', 'someday', 'lined', [L('lisbon someday', 'note · lists', ''), L('learn to dj', 'anytime', '')])
    );
    s.pages.forEach((p) => { if (!p.stamp) p.stamp = p.at; });

    /* notes: handwriting lines, page they came from */
    const N = (id, title, topic, iso, lines, more) => Object.assign({ id, title, topic, date: fmtShort(iso), iso, pinned: false, lines, text: lines.join('\n') }, more || {});
    const old = Object.fromEntries(s.notes.map((n) => [n.id, n]));
    s.noteTopics = ['Ideas', 'Reflections', 'Lists', 'Plans', 'Things to remember'];
    s.notes = [
      N('n-club', 'Social club one-pager', 'Plans', '2026-11-20', ['what: interest-based meetups,', '  not partying. a third place.', 'who: 25 to 35, new-ish in the bay', 'how: 2 nights a month', '  book swap · supper club · dj night', 'where: the loft on 9th, garden room,', '  mercer hall (pick 1)', 'co-host: zoya? she ran supper clubs', 'open by mar 31 (hard)', 'first night: book swap'], { project: 'p-club', person: 'zoya', pinned: true, page: 'pg-n20', places: ['c-loft', 'c-garden', 'c-hall'] }),
      N('n-1', old['n-1'].title, 'Ideas', '2026-12-15', ['club book swap night', 'everyone brings one book they loved', 'and leaves with another'], { project: 'p-club', pinned: true, page: 'pg-15' }),
      N('n-5', old['n-5'].title, 'Things to remember', '2026-12-16', ['zoya has run supper clubs before', 'ask her about thursdays'], { project: 'p-club', person: 'zoya', pinned: true, page: 'pg-16' }),
      N('n-2', old['n-2'].title, 'Plans', '2026-12-08', ['arrival at the observatory', 'the protector lies', 'end on the second star'], { project: 'p-stars', page: 'pg-08' }),
      N('n-3', old['n-3'].title, 'Reflections', '2026-12-13', ['walks every day', 'one long writing night', 'phone off by 10'], { page: 'pg-14' }),
      N('n-4', old['n-4'].title, 'Lists', '2026-12-12', ['sunscreen', 'linen shirt', 'snorkel', 'a book for the beach'], { project: 'p-pr', typed: 'typed on iPhone' }),
      N('n-gift', 'Gift ideas for Mom', 'Lists', '2026-12-14', ['a soft scarf', 'photo book of this year', 'that tea she likes'], { person: 'mom', page: 'pg-14' }),
      N('n-names', 'Club name ideas', 'Ideas', '2026-12-03', ['third place', 'the common room', 'thursday people'], { project: 'p-club', page: 'pg-03' }),
      N('n-slow', 'Slow Sundays', 'Reflections', '2026-11-12', ['more walks, less phone', 'church, then nothing planned'], { page: 'pg-n12' }),
      N('n-vet', 'Nebula\u2019s vet', 'Things to remember', '2026-11-04', ['annual check in january', 'bring the vaccine card'], { typed: 'from Watch voice' })
    ];

    /* collections: tags, notes, dates; more items; a records library */
    const extra = {
      'c-salt': { tags: ['fiction', 'book club'], note: 'slow and lovely so far', added: '2026-11-20', started: '2026-12-09' },
      'c-glass': { tags: ['fiction'], note: 'the river chapters!', added: '2026-10-02', started: '2026-10-20', finished: '2026-11-18' },
      'c-ember': { tags: ['fantasy', 'research'], note: 'for the protector chapters', added: '2026-11-02', started: '2026-12-01' },
      'c-quiet': { tags: ['essays'], note: 'read it on the train', added: '2026-09-10', started: '2026-10-30', finished: '2026-11-12' },
      'c-harbor': { tags: ['drama'], added: '2026-11-01', started: '2026-11-04' },
      'c-north': { tags: ['drama', 'cozy'], added: '2026-12-02' },
      'c-paper': { tags: ['animation'], note: 'saw it with maria', added: '2026-08-01', finished: '2026-09-14' },
      'c-tide': { tags: ['mystery'], added: '2026-12-05' },
      'c-lantern': { tags: ['cozy', 'switch'], added: '2026-11-25', started: '2026-12-06' },
      'c-jollof': { tags: ['dinner', 'party'], note: 'double the pepper base', added: '2026-11-20', finished: '2026-11-27' },
      'c-bowl': { tags: ['lunch', 'anti-inflammatory'], added: '2026-12-10' },
      'c-loft': { tags: ['venue', 'oakland'], note: 'tour sat 2pm?', added: '2026-12-01' },
      'c-garden': { tags: ['venue', 'sf'], added: '2026-12-01' },
      'c-hall': { tags: ['venue', 'berkeley'], added: '2026-12-02' }
    };
    s.collections.forEach((c) => c.items.forEach((it) => Object.assign(it, { tags: [], note: '', rating: it.rating || 0 }, extra[it.id] || {})));
    const add = (cid, arr) => { const c = s.collections.find((x) => x.id === cid); c.items.push(...arr); };
    add('books', [
      { id: 'c-mango', title: 'Mango Season', by: 'Abena Ofori', status: 'finished', rating: 5, tags: ['fiction', 'ghana'], note: 'made me call mom', added: '2026-07-04', started: '2026-07-10', finished: '2026-08-02', cover: C('linear-gradient(160deg,#B8561E,#E8A23A 55%,#FCE3A6)') },
      { id: 'c-ninth', title: 'The Ninth Lantern', by: 'R. Saldana', status: 'want to', rating: 0, tags: ['fantasy'], note: '', added: '2026-12-11', cover: C('linear-gradient(165deg,#1B2B3A,#36566E 55%,#B9C9D2)', 'moon') },
      { id: 'c-river', title: 'What the River Keeps', by: 'June Hale', status: 'dropped', rating: 2, tags: ['mystery'], note: 'not for me right now', added: '2026-06-01', started: '2026-06-10', cover: C('linear-gradient(160deg,#3D4A3A,#7C8F6A 60%,#E4E6C9)') },
      { id: 'c-hollow', title: 'Hollow Bay', by: 'Mira Tan', status: 'finished', rating: 4, tags: ['fiction'], note: '', added: '2026-05-02', finished: '2026-06-20', cover: C('linear-gradient(160deg,#20304A,#5D7AA8 60%,#E9D6C0)') }
    ]);
    add('books', [
      { id: 'c-wren', title: 'Wren', by: 'Jo Hartley', status: 'want to', rating: 0, tags: ['fiction'], note: '', added: '2026-12-01', pages: 210, cover: C('') },
      { id: 'c-kitchen', title: 'The Long Kitchen', by: 'Efua Sarpong', status: 'finished', rating: 4, tags: ['essays', 'ghana'], note: '', added: '2026-03-01', finished: '2026-04-10', pages: 380, cover: C('') },
      { id: 'c-north2', title: 'North of Everything', by: 'Lise Dahl', status: 'want to', rating: 0, tags: ['travel'], note: '', added: '2026-11-11', pages: 290, cover: C('') },
      { id: 'c-small', title: 'Small Fires', by: 'Ray Okonjo', status: 'finished', rating: 5, tags: ['poetry'], note: '', added: '2026-02-01', finished: '2026-02-20', pages: 120, cover: C('') }
    ]);
    add('films', [{ id: 'c-saturn', title: 'Saturn Summer', by: '2024', status: 'finished', rating: 5, tags: ['romance'], note: '', added: '2026-04-01', finished: '2026-04-12', cover: C('linear-gradient(170deg,#3B1F3A,#B0567A 55%,#FFC9A0)', 'sun') }]);
    add('games', [
      { id: 'c-tiny', title: 'Tiny Orchard', by: 'Switch', status: 'finished', rating: 4, tags: ['cozy'], note: 'perfect sunday game', added: '2026-08-10', finished: '2026-09-30', cover: C('linear-gradient(160deg,#2F5A2A,#7FB35A 60%,#F2F0B0)') },
      { id: 'c-drift', title: 'Driftlight', by: 'PC', status: 'want to', rating: 0, tags: ['puzzle'], note: '', added: '2026-12-12', cover: C('linear-gradient(160deg,#13233F,#3C5FA0 60%,#A8E0F0)', 'moon') }
    ]);
    add('recipes', [{ id: 'c-plantain', title: 'Plantain + egg breakfast', by: '15 min', status: 'in progress', rating: 0, tags: ['breakfast'], note: 'testing the timing', added: '2026-12-13', started: '2026-12-14', cover: C('linear-gradient(160deg,#8A5A12,#E3B04A 60%,#FFF3C4)') }]);
    add('places', [{ id: 'c-sanjuan', title: 'Old San Juan', by: 'San Juan · Jan 12', status: 'want to', rating: 0, tags: ['puerto rico'], note: 'walk the blue streets', added: '2026-11-28', cover: C('linear-gradient(160deg,#1F5A7A,#4FA3C9 60%,#F6E1B0)', 'sun') }]);
    s.collections.splice(4, 0, { id: 'records', title: 'Records', style: 'record', items: [
      { id: 'r-slow', title: 'Slow Bloom', by: 'Ivory Lane', status: 'in progress', rating: 0, tags: ['r&b'], note: 'on repeat this week', added: '2026-12-10', started: '2026-12-10', cover: C('radial-gradient(circle at 30% 30%,#F7C9A8,#C0567A 55%,#3A1F3A)') },
      { id: 'r-gold', title: 'Gold Hours', by: 'The Marlowes', status: 'finished', rating: 5, tags: ['oldies', 'soul'], note: 'sunday cleaning record', added: '2026-09-01', finished: '2026-09-02', cover: C('radial-gradient(circle at 70% 30%,#FFE8A8,#D99A2B 50%,#5A3A10)') },
      { id: 'r-neon', title: 'Neon Weather', by: 'Paper Kites Club', status: 'want to', rating: 0, tags: ['indie pop'], note: '', added: '2026-12-14', cover: C('linear-gradient(135deg,#1E2A5A,#5B7BE0 50%,#B8F0E0)') }
    ] });
    s.collections.forEach((c) => c.items.forEach((it) => { if (!it.added) it.added = '2026-10-01'; if (it.cover) it.cover.motif = ''; }));

    /* people */
    const pe = Object.fromEntries(s.people.map((p) => [p.id, p]));
    s.people = [
      Object.assign(pe.mom, { about: 'calls on Sundays', src: 'Contacts', since: 'Oct 2026' }),
      Object.assign(pe.zoya, { about: 'friend · maybe co-hosting the club. ran supper clubs before', src: 'Contacts', since: 'Nov 2026' }),
      { id: 'kemi', name: 'Kemi', about: 'friend · dinner saturday', birthday: 'Feb 14', src: 'typed', since: 'Nov 2026' },
      Object.assign(pe.maria, { about: 'friend from work · wedding Aug 22', src: 'Contacts', since: 'Oct 2026' })
    ];
    return s;
  };

  /* ================================================================ view state */
  const V = (M.view.nb = M.view.nb || { page: null, tool: 'fountain', color: '#2E3A5A', size: 2, strokes: {}, redo: {}, marks: {}, seen: {}, mode: {}, defMode: 'flip', review: false, pop: null, chip: null });
  const INKS = [['#2E3A5A', 'Navy'], ['#1F1B18', 'Black'], ['#8A4B22', 'Sepia'], ['#2F6B4F', 'Green'], ['#B5452F', 'Red'], ['#6A4FA0', 'Violet']];
  const TOOLS = [['fountain', 'Fountain pen'], ['ballpoint', 'Ballpoint'], ['brush', 'Brush'], ['highlighter', 'Highlighter'], ['eraser', 'Eraser'], ['lasso', 'Lasso'], ['text', 'Text']];
  const PAPERS = [['blank', 'Blank'], ['lined', 'Lined'], ['dotted', 'Dotted'], ['grid', 'Grid']];

  const pagesSorted = (s) => s.pages.slice().sort((a, b) => (b.at > a.at ? 1 : -1));
  const curPage = (ctx) => { const s = ctx.state, ps = pagesSorted(s); return s.pages.find((p) => p.id === (ctx.params.id || V.page)) || ps[0]; };
  const stampOf = (pg) => { const d = isoD(pg.at); const [hh, mm] = pg.at.slice(11, 16).split(':').map(Number); return `${WD[d.getDay()]} ${MON[d.getMonth()]} ${d.getDate()} · ${M.fmtH(hh + mm / 60, true)}`; };
  const isParsed = (l, pg) => l.res ? !!l.done_ : (l.typed ? !!l.parsedT : !!pg.parsed);
  const unparsedCount = (pg) => pg.lines.filter((l) => !l.skip && !isParsed(l, pg)).length + (V.strokes[pg.id] || []).filter((k) => !k.parsed && k.tool !== 'highlighter' && k.tool !== 'eraser').length;
  const pageMode = (pg) => V.mode[pg.id] || V.defMode;
  const LH = (ctx) => (ctx.isPhone ? 44 : ctx.isPadP ? 52 : 54);

  /* ================================================================ pen icons (a little pencil case) */
  function penSVG(tool, color) {
    const c = color || '#2E3A5A';
    const body = (fill, tip) => `<svg width="22" height="46" viewBox="0 0 22 46" aria-hidden="true"><rect x="5" y="14" width="12" height="30" rx="3" fill="${fill}"/><rect x="5" y="14" width="12" height="5" fill="rgba(255,255,255,.35)"/>${tip}</svg>`;
    if (tool === 'fountain') return body('#2B2622', `<path d="M6 15 L11 1 L16 15Z" fill="#D6B46A"/><path d="M11 4 V12" stroke="#7A5A1E" stroke-width="1"/><circle cx="11" cy="3" r="1.4" fill="${c}"/>`);
    if (tool === 'ballpoint') return body('#EDE6DA', `<path d="M6 15 L11 3 L16 15Z" fill="#CFC5B6"/><circle cx="11" cy="3" r="1.6" fill="${c}"/><rect x="5" y="26" width="12" height="3" fill="${c}"/>`);
    if (tool === 'brush') return body('#7A5232', `<path d="M7 15 Q11 -2 15 15Z" fill="${c}"/><rect x="6" y="13" width="10" height="4" fill="#C9C1B4"/>`);
    if (tool === 'highlighter') return body('#F4D35E', `<path d="M6 15 L8 5 L16 5 L16 15Z" fill="#F7E08A"/><rect x="8" y="3" width="8" height="3" fill="#E9C33A"/>`);
    if (tool === 'eraser') return `<svg width="22" height="46" viewBox="0 0 22 46" aria-hidden="true"><rect x="4" y="10" width="14" height="34" rx="3" fill="#EAE3D8"/><rect x="4" y="4" width="14" height="12" rx="3" fill="#F0A9A0"/></svg>`;
    if (tool === 'lasso') return `<svg width="22" height="46" viewBox="0 0 22 46" aria-hidden="true"><path d="M11 6 C 20 6, 21 18, 12 19 C 3 20, 1 8, 11 6Z" fill="none" stroke="#8A8178" stroke-width="1.6" stroke-dasharray="3 2.4"/><path d="M12 19 C 12 26, 8 28, 10 36" fill="none" stroke="#8A8178" stroke-width="1.6" stroke-linecap="round"/></svg>`;
    return `<svg width="22" height="46" viewBox="0 0 22 46" aria-hidden="true"><text x="11" y="22" text-anchor="middle" font-family="Fraunces, serif" font-style="italic" font-size="20" fill="#5A5148">T</text><path d="M5 30 H17" stroke="#CFC6B8" stroke-width="1.6"/></svg>`;
  }

  /* ================================================================ Notebook: the page */
  /* fine-line tool glyphs (20 px, ink grey) */
  const TG = {
    fountain: '<path d="M12 3c2.6 3 4.6 5.6 4.6 8.6L12 21l-4.6-9.4C7.4 8.6 9.4 6 12 3z"/><path d="M12 11.5v4.5"/><circle cx="12" cy="10" r=".9"/>',
    ballpoint: '<path d="M5 19l2.4-.7L18.6 7.1a1.9 1.9 0 0 0-2.7-2.7L4.7 15.6z"/><path d="M14.6 5.9l3.5 3.5"/>',
    brush: '<path d="M14.5 4l5.5 5.5-7 7-5.5-5.5z"/><path d="M7.5 11c-2.2.2-3 1.8-3 3.6 0 1.6-.8 2.7-1.5 3.4 3.2.6 6.6-.4 7.4-3.3"/>',
    highlighter: '<path d="M9.2 13.8L16.6 6.4l3 3-7.4 7.4"/><path d="M9.2 13.8l-2.7 2.7v2.5h2.6l3.1-2.2"/><path d="M4 21h8" opacity=".55"/>',
    eraser: '<path d="M9 19.5h11"/><path d="M4.7 14.7l9-9a2 2 0 0 1 2.8 0l2.8 2.8a2 2 0 0 1 0 2.8L12.4 18.2a2 2 0 0 1-1.4.6H9.2a2 2 0 0 1-1.4-.6l-3.1-3.1a1 1 0 0 1 0-1.4z"/><path d="M9.3 10.2l5 5"/>',
    lasso: '<path d="M5 9.8C5 6.7 8.1 4.3 12 4.3s7 2.4 7 5.5-3.1 5.4-7 5.4c-1.2 0-2.3-.2-3.3-.6" stroke-dasharray="2.4 2.4"/><path d="M8.6 14.7c-1.6 1-1.2 3.3.8 3.8 1.5.4 1.4 1.9.2 2.4"/>',
    text: '<path d="M6 6.5h12M12 6.5V19M9.6 19h4.8"/>',
    redo: '<path d="M15 14l5-5-5-5"/><path d="M20 9H10a6 6 0 0 0 0 12h3"/>',
    marks: '<path d="M4 20l1-4L15.5 5.5a2.1 2.1 0 0 1 3 3L8 19z"/><path d="M13.5 7.5l3 3"/>',
    type: '<rect x="3" y="6" width="18" height="12" rx="2.5"/><path d="M7 10h.01M10.5 10h.01M14 10h.01M17 10h.01M8 14h8"/>'
  };
  const tg = (n, s) => `<svg class="nbt-g" width="${s || 20}" height="${s || 20}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${TG[n]}</svg>`;
  const BAR_TOOLS = [['fountain', 'Fountain pen'], ['ballpoint', 'Ballpoint'], ['highlighter', 'Highlighter'], ['eraser', 'Eraser'], ['lasso', 'Lasso'], ['text', 'Text']];
  const HILITES = ['#F2CF55', '#9BD3A4', '#F2A6BE', '#9CC4EE'];
  const PENS = ['#2E3A5A', '#1F1B18', '#B5452F', '#2F6B4F', '#8A4B22', '#6A4FA0', '#2B6F9E', '#7A7068'];
  const quick = () => (V.tool === 'highlighter' ? HILITES.slice(0, 3) : [V.color].concat(['#2E3A5A', '#1F1B18', '#B5452F'].filter((c) => c !== V.color)).slice(0, 3));
  const curColor = () => (V.tool === 'highlighter' ? V.hl || HILITES[0] : V.color);
  function nbBar(ctx, pg, list) {
    const n = list.length - list.indexOf(pg), un = unparsedCount(pg), marks = M.view.marks !== false;
    const prev = list[list.indexOf(pg) + 1], next = list[list.indexOf(pg) - 1];
    const tm = pg.at.slice(11, 16).split(':').map(Number);
    const left = `<div class="nbt-l"><button class="nbt-b sm" data-action="nb.flip" data-dir="prev" ${prev ? '' : 'disabled'} aria-label="Previous page">${U.icon('chevL', 16)}</button><button class="nbt-title" data-route="/library/notebook" title="All pages"><b>${ctx.isPhone ? fmtShort(pg.at) : fmtWd(pg.at)}</b><small>page ${n}</small></button><button class="nbt-b sm" data-action="nb.flip" data-dir="next" ${next ? '' : 'disabled'} aria-label="Next page">${U.icon('chevR', 16)}</button></div>`;
    const parse = `<button class="${cx('nbt-parse', !un && 'done')}" data-action="nb.parse" ${un ? '' : 'disabled'} title="${un ? 'Parse what is new' : 'Nothing new to parse'}">${un ? '<i class="nb-dot"></i>' : U.icon('check', 13)}<span>${un ? 'Parse' : 'Parsed'}</span></button>`;
    const marksB = `<button class="${cx('nbt-b', !marks && 'on')}" data-action="nb.marks" aria-label="${marks ? 'Hide' : 'Show'} Mira's marks" title="${marks ? 'Hide' : 'Show'} Mira's marks">${tg('marks')}${marks ? '' : '<i class="nbt-slash"></i>'}</button>`;
    const more = `<button class="nbt-b" data-sheet="nb-more" aria-label="More" title="More">${U.icon('dots', 20)}</button>`;
    if (!ctx.isPad) {
      const type = `<button class="nbt-b" data-action="nb.focusType" aria-label="Type a line" title="Type a line">${tg('type')}</button>`;
      const mic = ctx.isPhone ? `<button class="nbt-b" data-action="nb.voice" aria-label="Speak a line">${U.icon('mic', 19)}</button>` : '';
      return `<div class="nbt nbt-lite">${left}<div class="nbt-r">${type}${mic}${ctx.isPhone ? '' : marksB}${parse}${more}</div></div>`;
    }
    const tools = BAR_TOOLS.map(([id, label]) => `<button class="${cx('nbt-b', V.tool === id && 'on')}" data-action="nb.tool" data-id="${id}" aria-label="${label}" title="${label}${V.tool === id ? ' · tap again for colours' : ''}">${tg(id === 'fountain' && V.brush ? 'brush' : id)}</button>`).join('');
    const pen = !['eraser', 'lasso'].includes(V.tool);
    const opts = pen ? `<span class="nbt-hr"></span><div class="nbt-opts">${quick().map((c) => `<button class="${cx('nbt-dot', curColor() === c && 'on')}" data-action="nb.color" data-c="${c}" style="--c:${c}" aria-label="Colour"></button>`).join('')}${V.tool === 'text' ? '' : `<span class="nbt-hr sm"></span>${[1, 2, 3].map((z) => `<button class="${cx('nbt-size', V.size === z && 'on')}" data-action="nb.size" data-z="${z}" aria-label="Size ${z}"><i style="width:${3 + z * 2.5}px;height:${3 + z * 2.5}px"></i></button>`).join('')}`}</div>` : '';
    const st = V.strokes[V.page] || [], rd = V.redo[V.page] || [];
    const ur = `<button class="nbt-b" data-action="nb.undo" ${st.length ? '' : 'disabled'} aria-label="Undo">${U.icon('undo', 19)}</button><button class="nbt-b" data-action="nb.redo" ${rd.length ? '' : 'disabled'} aria-label="Redo">${tg('redo', 19)}</button>`;
    const pop = V.toolPop ? toolPop() : '';
    return `<div class="nbt">${left}<div class="nbt-c">${tools}${opts}${pop}</div><div class="nbt-r">${ur}<span class="nbt-hr"></span>${ctx.isPadP ? '' : marksB}${parse}${more}</div></div>`;
  }
  /* a custom ink: hue strip plus four shades; picked colours join the palette */
  const shades = (h) => [`hsl(${h},42%,24%)`, `hsl(${h},48%,36%)`, `hsl(${h},52%,48%)`, `hsl(${h},58%,64%)`].map(hsl2hex);
  function hsl2hex(x) { const [h, sl, l] = x.match(/[\d.]+/g).map(Number), S2 = sl / 100, L2 = l / 100, a = S2 * Math.min(L2, 1 - L2), f = (n) => { const k = (n + h / 30) % 12, c = L2 - a * Math.max(-1, Math.min(k - 3, 9 - k, 1)); return Math.round(c * 255).toString(16).padStart(2, '0'); }; return '#' + f(0) + f(8) + f(4); }
  const inkPicker = () => V.pick ? `<div class="nbt-pick" data-key="pick"><input type="range" min="0" max="360" value="${V.hue || 200}" class="nbt-hue" data-input="nb.hue" aria-label="Hue"/><div class="nbt-shades">${shades(V.hue || 200).map((c) => `<button class="nbt-dot" data-action="nb.addInk" data-c="${c}" style="--c:${c}" aria-label="Add this colour"></button>`).join('')}</div></div>` : '';
  const plusDot = () => `<button class="${cx('nbt-dot nbt-plus', V.pick && 'on')}" data-action="nb.pick" aria-label="Custom colour">${U.icon('plus', 11)}</button>`;
  document.addEventListener('input', (e) => { const r = e.target.closest('[data-input="nb.hue"]'); if (!r) return; V.hue = +r.value; const box = r.parentElement.querySelector('.nbt-shades'); shades(V.hue).forEach((c, i) => { const b = box.children[i]; b.style.setProperty('--c', c); b.dataset.c = c; }); });
  M.action('nb.pick', () => { V.pick = !V.pick; V.toolPop = V.toolPop || !M.view.sheet; M.store.set({}); M.renderSheet(); });
  M.action('nb.addInk', (d) => { V.customInks = (V.customInks || []).filter((c) => c !== d.c).concat(d.c).slice(-6); V.pick = false; M.act('nb.color', { c: d.c }); });
  function toolPop() {
    const hl = V.tool === 'highlighter', cols = hl ? HILITES : PENS.concat(V.customInks || []);
    const kinds = V.tool === 'fountain' || V.brush ? `<div class="nbt-pk">${[['fountain', 'Fountain'], ['brush', 'Brush']].map(([id, l]) => `<button class="${cx('nbt-kind', (id === 'brush') === !!V.brush && 'on')}" data-action="nb.brush" data-v="${id === 'brush' ? 1 : 0}">${tg(id, 18)}<span>${l}</span></button>`).join('')}</div>` : '';
    return `<div class="nbt-pop" data-key="tpop">${kinds}<div class="nbt-pc">${cols.map((c) => `<button class="${cx('nbt-dot', curColor() === c && 'on')}" data-action="nb.color" data-c="${c}" style="--c:${c}"></button>`).join('')}${hl ? '' : plusDot()}</div>${hl ? '' : inkPicker()}${V.tool === 'text' ? '' : `<div class="nbt-ps">${[1, 2, 3].map((z) => `<button class="${cx('nbt-size', V.size === z && 'on')}" data-action="nb.size" data-z="${z}"><i style="width:${3 + z * 2.5}px;height:${3 + z * 2.5}px"></i></button>`).join('')}<span class="nbt-pv"><svg viewBox="0 0 120 20" width="120" height="20"><path d="M4 14 C 30 2, 50 18, 70 9 S 105 6, 116 11" fill="none" stroke="${hl ? curColor() : V.color}" stroke-opacity="${hl ? 0.55 : 1}" stroke-width="${(hl ? 7 : 1.2) * (0.7 + V.size * 0.45)}" stroke-linecap="round"/></svg></span></div>`}</div>`;
  }
  function lineHTML(ctx, pg, l, i, o) {
    const marks = M.view.marks !== false, parsed = isParsed(l, pg), fl = M.flashed('nb:' + pg.id + ':' + i);
    const inbox = parsed && (l.res ? l.res.kind === 'inbox' : l.to === 'Inbox');
    const showMk = marks && parsed && !l.skip;
    const q = o.q, hl = q && l.t.toLowerCase().includes(q);
    let hand = esc(l.t);
    if (hl) { const at = l.t.toLowerCase().indexOf(q); hand = esc(l.t.slice(0, at)) + `<mark class="nb-hit">${esc(l.t.slice(at, at + q.length))}</mark>` + esc(l.t.slice(at + q.length)); }
    const write = o.writeIn ? `style="animation-delay:${(0.12 + i * 0.16).toFixed(2)}s"` : '';
    const mk = showMk ? `<button class="${cx('nb-mk', fl && 'mk-new', inbox && 'mk-q')}" data-action="nb.pop" data-pid="${pg.id}" data-i="${i}" ${fl ? 'style="animation-delay:.05s"' : ''}>${inbox ? '? Inbox' : '→ ' + esc(l.to)}${l.done || (l.item && (M.store.find(l.item) || {}).done) ? `<span class="nb-done">${U.icon('check', 13)}</span>` : ''}</button>` : '';
    const dot = !parsed && !l.skip ? '<i class="nb-ldot" title="Not parsed yet"></i>' : '';
    const inMargin = !ctx.isPhone && showMk && l.mark && !inbox;
    return `<div class="nb-row" data-key="r${i}"><div class="nb-ink-area">${dot}<span class="${cx('nb-hand', l.typed && 'nb-typed', o.writeIn && 'write', showMk && !inbox && 'hl', inbox && marks && 'nb-unsure', hl && 'hit-row')}" ${write}>${hand}</span>${mk}${ctx.isPhone && showMk && l.mark && !inbox ? `<span class="${cx('nb-mk-in pencil', fl && 'mk-new')}">${esc(l.mark)}</span>` : ''}</div>${ctx.isPhone ? '' : `<div class="nb-margin">${inMargin ? `<span class="${cx('pencil nb-mnote', (fl || o.writeIn) && 'write')}" style="animation-delay:${fl ? '.25s' : (0.9 + i * 0.15).toFixed(2) + 's'}">${esc(l.mark)}</span>` : ''}</div>`}</div>`;
  }
  function popHTML(ctx, pg) {
    const p = V.pop; if (!p || p.pid !== pg.id) return '';
    const l = pg.lines[p.i]; if (!l) return '';
    const kind = (l.res && l.res.kind) || (l.to.split(' · ')[0] || 'note').toLowerCase();
    const kinds = [['task', 'Task'], ['event', 'Event'], ['note', 'Note'], ['inbox', 'Inbox']];
    const whens = ['Today', 'Tomorrow', 'Sat', 'Anytime'];
    const projs = [['p-club', 'social club'], ['p-stars', 'Of All the Stars'], ['p-pr', 'Puerto Rico'], ['p-mira', 'Mira app']];
    const top = (p.i + 2) * LH(ctx) + (ctx.isPhone ? 18 : 26);
    return `<div class="nb-pop" style="top:${top}px" data-key="pop"><div class="nb-pop-h"><span class="hand">${esc(l.t)}</span><button class="sheet-x nb-pop-x" data-action="nb.popClose" aria-label="Close">${U.icon('close', 14)}</button></div>
<div class="nb-pop-r"><span class="k">As</span><div class="nb-chips">${kinds.map(([k, lab]) => `<button class="${cx('chip', kind === k && 'chip--on')}" data-action="nb.re" data-f="kind" data-v="${k}">${lab}</button>`).join('')}</div></div>
<div class="nb-pop-r"><span class="k">When</span><div class="nb-chips">${whens.map((w) => `<button class="${cx('chip', (l.to.includes(w) || (w === 'Today' && l.to.includes('today'))) && 'chip--on')}" data-action="nb.re" data-f="when" data-v="${w}">${w}</button>`).join('')}</div></div>
<div class="nb-pop-r"><span class="k">Project</span><div class="nb-chips">${projs.map(([id, lab]) => `<button class="${cx('chip', ((l.res && l.res.project) || '') === id && 'chip--on')}" data-action="nb.re" data-f="project" data-v="${((l.res && l.res.project) || '') === id ? '' : id}">${lab}</button>`).join('')}</div></div>
<div class="nb-pop-a">${l.item ? U.btn('Open', { sheet: 'item', data: { id: l.item }, kind: 'soft', size: 'sm' }) : ''}${U.btn('Undo', { action: 'nb.undoLine', kind: 'ghost', size: 'sm', icon: 'undo' })}${U.btn('Not a task', { action: 'nb.notTask', kind: 'link', size: 'sm' })}</div></div>`;
  }
  function paperHTML(ctx, pg, o) {
    o = o || {};
    const lh = LH(ctx), mode = pageMode(pg), marks = M.view.marks !== false;
    const writeIn = o.writeIn;
    const rows = pg.lines.map((l, i) => lineHTML(ctx, pg, l, i, { writeIn, q: o.q })).join('');
    const typing = !ctx.isPad || V.tool === 'text';
    const typeRow = typing && o.editable !== false ? `<div class="nb-row nb-typerow" data-key="type"><form class="nb-ink-area" data-submit="nb.type"><input name="t" class="nb-type-in" placeholder="${ctx.isPad ? 'Type a line…' : 'Type a line onto the page…'}" autocomplete="off"/></form>${ctx.isPhone ? '' : '<div class="nb-margin"></div>'}</div>` : '';
    const fill = mode === 'scroll' ? 22 : Math.max(0, (o.rows || 12) - pg.lines.length - (typeRow ? 1 : 0));
    const blanks = Array.from({ length: fill }, (_, i) => `<div class="nb-row" data-key="b${i}"><div class="nb-ink-area"></div>${ctx.isPhone ? '' : '<div class="nb-margin"></div>'}</div>`).join('');
    const filedN = pg.lines.filter((l) => isParsed(l, pg) && !l.skip && !(l.res ? l.res.kind === 'inbox' : l.to === 'Inbox')).length;
    const head = `<div class="nb-row nb-headrow" data-key="h"><div class="nb-ink-area"><span class="${cx('nb-hand nb-head', writeIn && 'write')}">${esc(pg.head)}</span></div>${ctx.isPhone ? '' : `<div class="nb-margin">${marks && filedN && !unparsedCount(pg) ? `<span class="pencil nb-mnote nb-mhead">${filedN} filed</span>` : ''}</div>`}</div>`;
    const sm = (V.marks[pg.id] || []).filter(() => marks).map((m) => `<span class="pencil nb-smark ${m.fresh ? 'write' : ''}" style="left:${m.x}px;top:${m.y}px">? in Inbox</span>`).join('');
    const chip = V.chip && V.chip.pid === pg.id && Date.now() - V.chip.t < 5200 ? `<div class="nb-chip" data-key="chip">${U.orb(11)}<span>${esc(V.chip.text)}</span><button class="nb-chip-u" data-action="nb.undoParse">Undo</button></div>` : '';
    const flip = o.flip ? 'flip-' + o.flip : '';
    return `<div class="${cx('nb-sheet', 'p-' + (pg.paper || 'lined'), 'm-' + mode, flip, ctx.isPad && 'can-draw', 'tool-' + V.tool)}" data-key="sheet-${pg.id}" style="--lh:${lh}px">
${ctx.isPhone ? '' : '<span class="holes"><i></i><i></i><i></i><i></i><i></i></span>'}<span class="nb-stamp">${stampOf(pg)}</span>
<div class="nb-lines">${head}${rows}${typeRow}${blanks}</div>
${ctx.isPhone ? '' : '<span class="nb-rule"></span>'}
<canvas class="nb-canvas" data-morph-skip data-key="cv-${pg.id}" data-pid="${pg.id}"></canvas>
<div class="nb-selmenu" hidden><button class="btn btn-sm btn-danger-solid" data-action="nb.lassoDel">Delete</button><button class="btn btn-sm btn-ghost" data-action="nb.lassoDone">Done</button></div>
${sm}${popHTML(ctx, pg)}${chip}
${mode === 'flip' ? `<span class="nb-curl" data-action="nb.flip" data-dir="next" aria-hidden="true"></span>` : ''}
</div>`;
  }
  function notebookPage(ctx) {
    const s = ctx.state, list = pagesSorted(s), pg = curPage(ctx);
    V.page = pg.id;
    const writeIn = !V.seen[pg.id]; V.seen[pg.id] = true;
    const flip = V.flipNow; V.flipNow = null;
    const q = (ctx.params.q || '').toLowerCase();
    const rows = ctx.isPhone ? 13 : ctx.isPadP ? 17 : ctx.isPadL ? 12 : 13;
    const tip = '';
    const glance = ctx.isPadL || ctx.isMac;
    return `${nbBar(ctx, pg, list)}<div class="${cx('nb', 'nb-' + ctx.device)}"><div class="nb-stage">${paperHTML(ctx, pg, { writeIn, flip, q, rows })}</div>${tip}${glance ? '' : ''}</div>`;
  }

  /* ================================================================ drawing (pointer events on a canvas) */
  function strokeWidth(tool, z) { return ({ fountain: 1.4, ballpoint: 1.2, brush: 2.2, highlighter: 9, text: 1 })[tool] * (0.7 + z * 0.45); }
  function drawStroke(g, k, upto) {
    const pts = k.pts, n = upto == null ? pts.length : upto; if (!n) return;
    if (k.tool === 'text') { g.fillStyle = k.c; g.font = `500 ${k.fs || 20}px Inter, sans-serif`; g.fillText(k.t, pts[0][0], pts[0][1]); return; }
    g.save();
    g.lineCap = k.tool === 'highlighter' ? 'butt' : 'round'; g.lineJoin = 'round';
    if (k.tool === 'highlighter') g.globalAlpha = 0.45;
    g.strokeStyle = k.c || '#F2CF55';
    if (k.tool === 'highlighter') g.globalCompositeOperation = 'multiply';
    if (k.sel) { g.shadowColor = 'rgba(209,138,38,.8)'; g.shadowBlur = 6; }
    const base = strokeWidth(k.tool, k.z);
    if (k.tool === 'highlighter' || k.tool === 'ballpoint') {
      g.lineWidth = base * (k.tool === 'ballpoint' ? 1 : 1); g.beginPath(); g.moveTo(pts[0][0], pts[0][1]);
      for (let i = 1; i < n - 1; i++) { const mx = (pts[i][0] + pts[i + 1][0]) / 2, my = (pts[i][1] + pts[i + 1][1]) / 2; g.quadraticCurveTo(pts[i][0], pts[i][1], mx, my); }
      if (n > 1) g.lineTo(pts[n - 1][0], pts[n - 1][1]); g.stroke();
    } else {
      // variable width: slower strokes lay down more ink (fountain + brush)
      for (let i = 1; i < n; i++) {
        const a = pts[i - 1], b = pts[i], v = Math.hypot(b[0] - a[0], b[1] - a[1]);
        const w = k.tool === 'brush' ? M.clamp(base * 2.6 - v * 0.28, base * 0.6, base * 3.2) : M.clamp(base * 1.7 - v * 0.08, base * 0.75, base * 1.9);
        g.lineWidth = w; g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(b[0], b[1]); g.stroke();
      }
    }
    g.restore();
  }
  /** seeded doodles on today's page 2: an underline and a little star, drawn in ink on first open */
  function seedDoodles(pid, el, ctx) {
    if (V.strokes[pid]) return;
    const r0 = el.getBoundingClientRect(), sc = r0.width / el.clientWidth || 1;
    const box = (sel) => { const n = el.querySelector(sel); if (!n) return null; const r = n.getBoundingClientRect(); return { x: (r.left - r0.left) / sc, y: (r.top - r0.top) / sc, w: r.width / sc, h: r.height / sc }; };
    const hd = box('.nb-headrow .nb-hand'), ln = box('.nb-row[data-key="r3"] .nb-hand'); if (!hd || !ln) return;
    const ul = []; for (let x = 0; x <= hd.w + 10; x += 6) ul.push([hd.x - 2 + x, hd.y + hd.h + 3 + Math.sin(x / 26) * 1.5 + x * 0.012]);
    const cxs = ln.x + ln.w + 150, cy = ln.y + ln.h * 0.45;
    const star = []; for (let i = 0; i <= 10; i++) { const a = -Math.PI / 2 + i * Math.PI * 4 / 5; star.push([cxs + Math.cos(a) * 11, cy + Math.sin(a) * 11]); }
    V.strokes[pid] = [{ tool: 'fountain', c: '#9A6420', z: 2, pts: ul, parsed: true, seed: true }, { tool: 'fountain', c: '#B5452F', z: 1, pts: star, parsed: true, seed: true }];
    V.animSeed = pid;
  }
  function mountCanvas(root, ctx) {
    const cv = root.querySelector('.nb-canvas'); if (!cv) return;
    const sheet = cv.parentElement, pid = cv.dataset.pid, pg = S().pages.find((p) => p.id === pid);
    if (pg && pg.doodles) seedDoodles(pid, sheet, ctx);
    const dpr = window.devicePixelRatio || 1, W = sheet.clientWidth, H = sheet.clientHeight;
    const g = cv.getContext('2d');
    const paint = () => { g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, W, H); (V.strokes[pid] || []).forEach((k) => drawStroke(g, k)); };
    if (cv.width !== Math.round(W * dpr) || cv.height !== Math.round(H * dpr)) { cv.width = Math.round(W * dpr); cv.height = Math.round(H * dpr); cv.style.width = W + 'px'; cv.style.height = H + 'px'; }
    if (V.animSeed === pid) {
      V.animSeed = null; const ks = V.strokes[pid]; let f = 0; const total = 46;
      const step = () => { g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, W, H); ks.forEach((k, j) => { const p = M.clamp((f - 18 - j * 14) / 18, 0, 1); drawStroke(g, k, Math.ceil(p * k.pts.length)); }); if (++f <= total + 20) requestAnimationFrame(step); };
      setTimeout(() => requestAnimationFrame(step), 0);
    } else paint();
    cv._paint = paint;
    if (cv._wired || !ctx.isPad) return; cv._wired = true;
    let cur = null, lasso = null;
    const pos = (e) => { const r = cv.getBoundingClientRect(), sc = r.width / W; return [(e.clientX - r.left) / sc, (e.clientY - r.top) / sc]; };
    cv.addEventListener('pointerdown', (e) => {
      const tool = V.tool; const p = pos(e); e.preventDefault(); hideSel();
      if (tool === 'text') { textAt(sheet, p, pid); return; }
      cv.setPointerCapture(e.pointerId);
      if (tool === 'eraser') { cur = { erase: true }; eraseAt(pid, p); cv._paint(); return; }
      if (tool === 'lasso') { lasso = [p]; (V.strokes[pid] || []).forEach((k) => (k.sel = false)); return; }
      cur = { tool: tool === 'fountain' && V.brush ? 'brush' : tool, c: tool === 'highlighter' ? (V.hl || '#F2CF55') : V.color, z: V.size, pts: [p] }; if (V.toolPop) { V.toolPop = false; M.store.set({}); } (V.strokes[pid] = V.strokes[pid] || []).push(cur); V.redo[pid] = [];
    });
    cv.addEventListener('pointermove', (e) => {
      if (lasso) { lasso.push(pos(e)); cv._paint(); g.save(); g.setLineDash([5, 4]); g.strokeStyle = '#D18A26'; g.lineWidth = 1.4; g.beginPath(); lasso.forEach((q, i) => (i ? g.lineTo(q[0], q[1]) : g.moveTo(q[0], q[1]))); g.stroke(); g.restore(); return; }
      if (!cur) return; const p = pos(e);
      if (cur.erase) { if (eraseAt(pid, p)) cv._paint(); return; }
      const last = cur.pts[cur.pts.length - 1]; if (Math.hypot(p[0] - last[0], p[1] - last[1]) < 1.2) return;
      cur.pts.push(p);
      if (cur.tool === 'highlighter') cv._paint(); else { g.setTransform(dpr, 0, 0, dpr, 0, 0); drawStroke(g, { tool: cur.tool, c: cur.c, z: cur.z, pts: cur.pts.slice(-3) }); }
    });
    const end = () => {
      if (lasso) {
        const poly = lasso; lasso = null; let n = 0;
        (V.strokes[pid] || []).forEach((k) => { k.sel = k.pts.some((q) => inPoly(q, poly)); if (k.sel) n++; });
        cv._paint(); const menu = sheet.querySelector('.nb-selmenu');
        if (n && menu) { const b = poly.reduce((a, q) => [Math.min(a[0], q[0]), Math.max(a[1], q[1])], [1e9, -1e9]); menu.hidden = false; menu.style.left = b[0] + 'px'; menu.style.top = (b[1] + 8) + 'px'; }
        return;
      }
      if (!cur) return; const was = cur; cur = null;
      if (was.erase) { M.store.set({}); return; }
      if (was.pts.length < 2) was.pts.push([was.pts[0][0] + 0.5, was.pts[0][1] + 0.5]);
      cv._paint(); M.store.set({}); // updates the amber dot on Parse
    };
    cv.addEventListener('pointerup', end); cv.addEventListener('pointercancel', end);
  }
  function inPoly(p, poly) { let c = false; for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) { const a = poly[i], b = poly[j]; if ((a[1] > p[1]) !== (b[1] > p[1]) && p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]) c = !c; } return c; }
  function eraseAt(pid, p) {
    const ks = V.strokes[pid] || []; const i = ks.findIndex((k) => !k.seed && k.pts.some((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) < 12));
    if (i < 0) return false; (V.redo[pid] = V.redo[pid] || []).push(ks.splice(i, 1)[0]); return true;
  }
  function textAt(sheet, p, pid) {
    const old = sheet.querySelector('.nb-textin'); if (old) old.remove();
    const inp = document.createElement('input'); inp.className = 'nb-textin'; inp.placeholder = 'Type…'; inp.style.left = p[0] + 'px'; inp.style.top = (p[1] - 16) + 'px';
    sheet.appendChild(inp); setTimeout(() => inp.focus(), 20);
    const done = () => { const t = inp.value.trim(); inp.remove(); if (!t) return; (V.strokes[pid] = V.strokes[pid] || []).push({ tool: 'text', t, c: V.color, z: V.size, fs: 18 + V.size * 2, pts: [[p[0], p[1] + 6]] }); M.store.set({}); };
    inp.addEventListener('keydown', (e) => { if (e.key === 'Enter') done(); if (e.key === 'Escape') inp.remove(); });
    inp.addEventListener('blur', done);
  }

  /* ================================================================ parsing */
  function classify(t) {
    const x = t.toLowerCase();
    if (/\?\?$|^\W*$/.test(x)) return { kind: 'inbox', guess: 'unsure' };
    if (/every|daily|mon wed|each day/.test(x)) return { kind: 'habit', title: x.replace(/every.*$/, '').trim() || x, rhythm: 'every day' };
    const tm = x.match(/\b(\d{1,2})(:(\d{2}))?\s?(am|pm)\b/);
    if (tm) { const h = (+tm[1] % 12) + (tm[4] === 'pm' ? 12 : 0) + (tm[3] ? +tm[3] / 60 : 0); return { kind: 'event', h, title: x.replace(tm[0], '').trim(), day: /sat/.test(x) ? 'Sat' : /fri/.test(x) ? 'Fri' : 'Thu' }; }
    if (/^(idea|note|remember)|:/.test(x)) return { kind: 'note', title: cap(x.replace(/^(idea|note|remember):?\s*/, '')), topic: 'Ideas' };
    return { kind: 'task', title: x };
  }
  const toLabel = (r) => r.kind === 'task' ? 'task · ' + (r.chip || 'today') : r.kind === 'event' ? `event · ${r.day && r.day !== 'Thu' ? r.day + ' ' : ''}${M.fmtH(r.h, true)}` : r.kind === 'habit' ? 'habit · ' + r.rhythm : r.kind === 'note' ? 'note · ' + (r.topic || 'ideas').toLowerCase() : r.kind === 'finish' ? 'books · finished' : 'Inbox';
  /** file one line into the structure; returns an undo fn */
  function fileLine(s, pg, l) {
    if (l.item && M.store.find(l.item)) return () => {}; // already filed: match, never duplicate
    const r = l.res || (l.res = classify(l.t));
    if (l.typed && !l.to) l.to = toLabel(r);
    const id = 'nb-' + M.uid();
    if (r.kind === 'task') { s.tasks.push({ id, title: r.title, chip: r.chip || 'today', done: false, person: r.person, project: r.project, note: r.person ? 'from your page' : '' }); l.item = id; return () => { s.tasks = s.tasks.filter((x) => x.id !== id); }; }
    if (r.kind === 'event') { if (r.day && r.day !== 'Thu') { const d = s.week.find((w) => w.day === r.day); d && d.items.push({ h: r.h, t: r.title, id }); return () => { d && (d.items = d.items.filter((x) => x.id !== id)); }; } s.schedule.push({ id, h: r.h, d: 1, title: r.title, sub: 'from your page', kind: 'event' }); l.item = id; return () => { s.schedule = s.schedule.filter((x) => x.id !== id); }; }
    if (r.kind === 'note') { s.notes.unshift({ id, title: r.title, topic: r.topic || 'Ideas', date: 'Dec 17', iso: '2026-12-17', project: r.project, person: r.person, pinned: false, lines: [l.t], text: l.t, page: pg.id }); return () => { s.notes = s.notes.filter((x) => x.id !== id); }; }
    if (r.kind === 'habit') { s.habits.push({ id, title: r.title, rhythm: r.rhythm, kind: 'days', days: [0, 1, 2, 3, 4, 5, 6], doneToday: false, streakBefore: 0, log: Array(16).fill(null) }); return () => { s.habits = s.habits.filter((x) => x.id !== id); }; }
    if (r.kind === 'finish') { const it = U.findItem(s, r.item); if (it) { const was = { status: it.status, finished: it.finished }; it.status = 'finished'; it.finished = '2026-12-17'; return () => Object.assign(it, was); } return () => {}; }
    s.inbox.push({ id, text: l.t, guess: r.guess || 'unsure', source: 'notebook · ' + fmtShort(pg.at) }); return () => { s.inbox = s.inbox.filter((x) => x.id !== id); };
  }
  function runParse(pid, overrides) {
    const s = S(), pg = s.pages.find((p) => p.id === pid); if (!pg) return;
    const todo = pg.lines.map((l, i) => [l, i]).filter(([l]) => !l.skip && !isParsed(l, pg));
    const strokes = (V.strokes[pid] || []).filter((k) => !k.parsed && k.tool !== 'highlighter');
    if (!todo.length && !strokes.length) { M.toast('Nothing new to parse'); return; }
    V.pop = null; const undos = []; let filed = 0, inbox = 0;
    if (overrides) todo.forEach(([l, i]) => { if (overrides[i]) l.res = Object.assign({}, l.res || classify(l.t), { kind: overrides[i] }); if (overrides[i]) l.to = toLabel(l.res); });
    // marks appear line by line as Mira files them. No spinner.
    todo.forEach(([l, i], n) => setTimeout(() => {
      M.flash('nb:' + pid + ':' + i);
      M.store.set(() => { undos.push(fileLine(s, pg, l)); if (l.res) l.done_ = true; l.parsedT = true; });
      (l.res && l.res.kind === 'inbox') ? inbox++ : filed++;
    }, 260 + n * 420));
    const tEnd = 260 + todo.length * 420;
    setTimeout(() => {
      if (strokes.length) {
        // ink Mira cannot read yet goes to the Inbox as an image to identify
        const b = strokes.reduce((a, k) => { k.pts.forEach((q) => { a[0] = Math.min(a[0], q[0]); a[1] = Math.max(a[1], q[0]); a[2] = Math.min(a[2], q[1]); }); return a; }, [1e9, -1e9, 1e9]);
        strokes.forEach((k) => (k.parsed = true)); inbox++;
        const id = 'nb-' + M.uid(); s.inbox.push({ id, text: 'handwriting to identify', guess: 'image · from your page', source: 'notebook · ' + fmtShort(pg.at) });
        (V.marks[pid] = V.marks[pid] || []).push({ x: Math.min(b[1] + 10, 560), y: Math.max(4, b[2] - 6), fresh: true });
        undos.push(() => { s.inbox = s.inbox.filter((x) => x.id !== id); V.marks[pid] = []; strokes.forEach((k) => (k.parsed = false)); });
      }
      pg.parsed = M.fmtH(M.now() % 24, true);
      V.chip = { pid, t: Date.now(), text: `Filed ${filed}${inbox ? ` · ${inbox} in Inbox` : ''}` };
      M.store.set({});
      setTimeout(() => { (V.marks[pid] || []).forEach((m) => (m.fresh = false)); M.store.set({}); }, 5400);
    }, tEnd + 120);
    V.undoParse = () => M.store.set(() => { undos.reverse().forEach((f) => f()); todo.forEach(([l]) => { l.done_ = false; l.parsedT = false; }); pg.parsed = null; V.chip = null; });
  }

  /* ================================================================ Notebook actions */
  M.action('nb.parse', () => { const pid = V.page; if (V.review) { M.sheet.open('parse-review', { pid }); return; } runParse(pid); });
  M.action('nb.undoParse', () => { const f = V.undoParse; V.undoParse = null; if (f) { f(); M.toast('Parse undone'); } });
  M.action('nb.marks', () => { M.view.marks = M.view.marks === false; M.store.set({}); });
  M.action('nb.tool', (d) => { if (V.tool === d.id && d.id !== 'eraser' && d.id !== 'lasso') { V.toolPop = !V.toolPop; M.store.set({}); return; } V.tool = d.id; V.toolPop = false; M.store.set({}); });
  M.action('nb.brush', (d) => { V.brush = d.v === '1'; V.tool = 'fountain'; M.store.set({}); });
  M.action('nb.focusType', () => { const i = document.querySelector('.nb-type-in'); if (i) { i.scrollIntoView({ block: 'center', behavior: 'smooth' }); setTimeout(() => i.focus(), 250); } });
  document.addEventListener('pointerdown', (e) => { if (V.toolPop && !e.target.closest('.nbt-pop, .nbt-c')) { V.toolPop = false; M.store.set({}); } }, true);
  M.action('nb.color', (d) => { if (V.tool === 'highlighter') V.hl = d.c; else { V.color = d.c; if (['eraser', 'lasso'].includes(V.tool)) V.tool = 'fountain'; } M.store.set({}); M.renderSheet(); });
  M.action('nb.size', (d) => { V.size = +d.z; M.store.set({}); M.renderSheet(); });
  M.action('nb.undo', () => { const ks = V.strokes[V.page] || []; const k = ks.pop(); if (!k) return; (V.redo[V.page] = V.redo[V.page] || []).push(k); M.store.set({}); repaint(); });
  M.action('nb.redo', () => { const r = V.redo[V.page] || []; const k = r.pop(); if (!k) return; (V.strokes[V.page] = V.strokes[V.page] || []).push(k); M.store.set({}); repaint(); });
  M.action('nb.lassoDel', () => { const ks = V.strokes[V.page] || []; const gone = ks.filter((k) => k.sel); V.strokes[V.page] = ks.filter((k) => !k.sel); M.store.set({}); repaint(); hideSel(); M.toast(`Deleted ${gone.length} stroke${gone.length === 1 ? '' : 's'}`, () => { V.strokes[V.page].push(...gone.map((k) => Object.assign(k, { sel: false }))); M.store.set({}); repaint(); }); });
  M.action('nb.lassoDone', () => { (V.strokes[V.page] || []).forEach((k) => (k.sel = false)); repaint(); hideSel(); });
  const hideSel = () => { const m = document.querySelector('.nb-selmenu'); if (m) m.hidden = true; };
  const repaint = () => { const cv = document.querySelector('.nb-canvas'); if (cv && cv._paint) cv._paint(); };
  M.action('nb.flip', (d) => {
    const list = pagesSorted(S()), i = list.findIndex((p) => p.id === V.page), to = list[d.dir === 'next' ? i - 1 : i + 1];
    if (!to) { if (d.dir === 'next') M.act('nb.new'); return; }
    V.flipNow = d.dir; V.pop = null; M.route('/notebook', { id: to.id });
  });
  M.action('nb.new', () => {
    const s = S(), id = 'pg-' + M.uid(), hh = Math.floor(M.now() % 24), mm = Math.round((M.now() % 1) * 60);
    const at = `2026-12-17 ${String(hh).padStart(2, '0')}:${String(mm).padStart(2, '0')}`;
    s.pages.push({ id, at, date: '2026-12-17', label: 'Thu, Dec 17', head: '', paper: (S().pages.find((p) => p.id === V.page) || {}).paper || 'lined', parsed: null, lines: [] });
    V.flipNow = 'next'; V.seen[id] = true; M.route('/notebook', { id });
    M.toast('New page', () => { s.pages = s.pages.filter((p) => p.id !== id); M.route('/notebook', {}); });
  });
  M.action('nb.type', (d, form) => {
    const t = (d.t || '').trim(); if (!t) return; const pg = S().pages.find((p) => p.id === V.page);
    M.store.set(() => { if (!pg.head && !pg.lines.length) pg.head = t; else pg.lines.push({ t, to: '', mark: '', typed: true }); });
    const i = document.querySelector('.nb-type-in'); if (i) { i.value = ''; i.focus(); }
  });
  M.action('nb.voice', () => { const pg = S().pages.find((p) => p.id === V.page); M.store.set(() => pg.lines.push({ t: 'remember to water the monstera', to: '', mark: '', typed: true })); M.toast('Heard: remember to water the monstera'); });
  M.action('nb.pop', (d) => { V.pop = V.pop && V.pop.pid === d.pid && V.pop.i === +d.i ? null : { pid: d.pid, i: +d.i }; M.store.set({}); });
  M.action('nb.popClose', () => { V.pop = null; M.store.set({}); });
  M.action('nb.re', (d) => {
    const pg = S().pages.find((p) => p.id === V.pop.pid), l = pg.lines[V.pop.i]; const old = l.to;
    const parts = l.to.split(' · ');
    if (d.f === 'kind') { if (!l.res) l.res = classify(l.t); l.res.kind = d.v; l.to = d.v === 'inbox' ? 'Inbox' : d.v + (parts[1] ? ' · ' + parts[1] : ''); }
    if (d.f === 'when') l.to = (parts[0] === 'Inbox' ? 'task' : parts[0]) + ' · ' + d.v;
    if (d.f === 'project') { if (!l.res) l.res = classify(l.t); l.res.project = d.v; const pr = S().projects.find((p) => p.id === d.v); l.mark = pr ? 'filed to ' + pr.title : ''; }
    M.flash('nb:' + pg.id + ':' + V.pop.i); M.store.set({});
    M.toast('Changed to ' + l.to.replace('Inbox', 'the Inbox'), () => M.store.set(() => { l.to = old; }));
  });
  M.action('nb.undoLine', () => {
    const pg = S().pages.find((p) => p.id === V.pop.pid), l = pg.lines[V.pop.i]; V.pop = null;
    const s = S(); if (l.item) { s.tasks = s.tasks.filter((x) => x.id !== l.item); }
    M.store.set(() => { l.skip = true; });
    M.toast('Undone. Your ink stays.', () => M.store.set(() => { l.skip = false; }));
  });
  M.action('nb.notTask', () => {
    const pg = S().pages.find((p) => p.id === V.pop.pid), i = V.pop.i, l = pg.lines[i], old = l.to; V.pop = null;
    M.flash('nb:' + pg.id + ':' + i); M.store.set(() => { l.to = 'note'; l.mark = ''; if (l.res) l.res.kind = 'note'; });
    M.toast('Kept as a note', () => M.store.set(() => { l.to = old; }));
  });

  M.register('/notebook', {
    title: 'Notebook',
    render: (ctx) => notebookPage(ctx),
    mount(el, ctx) { mountCanvas(el, ctx); if (V.chip && Date.now() - V.chip.t < 5200 && !V.chipT) { V.chipT = setTimeout(() => { V.chipT = null; M.store.set({}); }, 5300); } },
    watch(ctx) {
      const pg = pagesSorted(ctx.state)[0], un = unparsedCount(pg);
      return `<div class="w-stack"><div class="w-card"><span class="w-k">Notebook</span><span class="w-t sm">${fmtWd(pg.at)}</span><span class="w-s">${pg.lines.length} lines${un ? ` · ${un} not parsed` : ' · parsed'}</span>${pg.lines.slice(-2).map((l) => `<span class="hand lb-w-hand">${esc(l.t)}</span>`).join('')}</div><div class="w-card w-cap"><span class="w-k">Speak onto the page</span><button class="w-mic" data-action="nb.voice" aria-label="Speak">${U.icon('mic', 26)}</button></div></div>`;
    }
  });

  /** her actual lines: one ruled line per thing she wrote */
  const noteLines = (n) => (n.lines && n.lines.length ? n.lines : String(n.text || '').split(/\n+/)).map((l) => String(l)).filter((l, i, a) => l.trim() || a.length === 1);
  const noteIso = (n) => n.iso || (() => { const [m, d] = (n.date || '').split(' '); const mi = MON.indexOf(m); return mi < 0 ? '' : `2026-${String(mi + 1).padStart(2, '0')}-${String(+d).padStart(2, '0')}`; })();
  /** send to Trash in the core shape: { item, list, index } (list is the store path), plus what the Trash sheet shows */
  const toTrash = (item, list, index, kind, arr) => {
    const title = item.title || item.name || item.head || 'page';
    let rec;
    if (M.trashPut) { rec = arr ? M.trashPut(item, 'project', index, arr) : M.trashPut(item, list, index); rec.kind = kind; rec.title = title; }
    else { const s = M.store.state; s.trash = s.trash || []; rec = { id: 'tr-' + M.uid(), item, list, index, title, kind, when: 'Dec 17', arr: arr || null }; s.trash.unshift(rec); }
    return () => { const s = M.store.state; s.trash = (s.trash || []).filter((x) => x !== rec); };
  };
  M.LIB = { inkPicker, plusDot, toTrash, noteLines, noteIso, pen: penSVG, drawStroke, V, pagesSorted, stampOf, fmtShort, fmtWd, isoD, daysUntil, initials, paperHTML, unparsedCount, runParse, classify, toLabel, isParsed, MON, MONTH, LH };
})(window.Mira);

/* ================================================================ Library part 2: notebook sheets + page overview */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx, S = () => M.store.state, X = M.LIB, V = X.V;
  const curPg = () => S().pages.find((p) => p.id === V.page) || X.pagesSorted(S())[0];
  /** index pages: the shared page head; on iPhone the actions sit on their own row under the tabs */
  X.head = (ctx, o) => ctx.isPhone ? `${U.pageHead(ctx, {})}<div class="${cx('lb-phrow', String(o.sub).replace(/<[^>]+>/g, '').length > 16 && 'wrap')}">${o.sub ? `<p class="pagehead-sub">${o.sub}</p>` : ''}<div class="pagehead-act">${o.actions}</div></div>` : U.pageHead(ctx, o);
  const sw = (on, action, data) => `<button class="${cx('lb-sw', on && 'on')}" data-action="${action}" ${U.data(data || {})} aria-pressed="${on}"></button>`;

  /* ---------------- paper + page mode */
  M.registerSheet('paper', {
    size: 'sm',
    render(d, ctx) {
      const pg = curPg(), mode = V.mode[pg.id] || V.defMode;
      return `<div class="nbm"><p class="nbm-k">Paper for this page</p><div class="nbm-paper">${[['blank', 'Blank'], ['lined', 'Lined'], ['dotted', 'Dotted'], ['grid', 'Grid']].map(([id, l]) => `<button class="${cx('lb-paper', pg.paper === id && 'on')}" data-action="nb.paper" data-id="${id}"><i class="p-${id}"></i>${l}</button>`).join('')}</div>
<div class="nbm-row"><span>Pages</span>${U.seg([{ id: 'scroll', label: 'Scroll' }, { id: 'flip', label: 'Flip' }], mode, { action: 'nb.mode', cls: 'seg-sm' })}</div>
<div class="nbm-row"><span>Default for new pages</span>${sw(V.defPaper === pg.paper && V.defMode === mode, 'nb.def')}</div></div>`;
    }
  });
  M.action('nb.paper', (d) => { curPg().paper = d.id; M.store.set({}); M.renderSheet(); });
  M.action('nb.mode', (d) => { V.mode[curPg().id] = d.id; M.store.set({}); M.renderSheet(); });
  M.action('nb.def', () => { const pg = curPg(); V.defPaper = pg.paper; V.defMode = V.mode[pg.id] || V.defMode; M.renderSheet(); M.toast('Default paper saved'); });

  /* ---------------- pen palette */
  M.registerSheet('pen', {
    size: 'sm',
    render(d, ctx) {
      const inks = ['#2E3A5A', '#1F1B18', '#8A4B22', '#2F6B4F', '#B5452F', '#6A4FA0', '#2B6F9E', '#C2577A', '#7A7068', '#D18A26'];
      const tools = [['fountain', 'Fountain'], ['ballpoint', 'Ballpoint'], ['brush', 'Brush'], ['highlighter', 'Highlighter'], ['eraser', 'Eraser'], ['lasso', 'Lasso'], ['text', 'Text']];
      return `<div class="nbm"><p class="nbm-k">Pen</p><div class="nbt-pc">${inks.concat(V.customInks || []).map((c) => `<button class="${cx('nbt-dot', V.color === c && 'on')}" data-action="nb.color" data-c="${c}" style="--c:${c}"></button>`).join('')}${X.plusDot()}</div>${X.inkPicker()}<div class="nbt-ps">${[1, 2, 3].map((z) => `<button class="${cx('nbt-size', V.size === z && 'on')}" data-action="nb.size" data-z="${z}"><i style="width:${3 + z * 2.5}px;height:${3 + z * 2.5}px"></i></button>`).join('')}</div><canvas class="lb-preview"></canvas></div>`;
    },
    mount(el) { drawPreview(el); }
  });
  function drawPreview(el) {
    const cv = el.querySelector('.lb-preview'); if (!cv) return; const W = cv.clientWidth, H = 70, dpr = devicePixelRatio || 1; cv.width = W * dpr; cv.height = H * dpr;
    const g = cv.getContext('2d'); g.scale(dpr, dpr); const pts = []; for (let x = 20; x < W - 20; x += 3) pts.push([x, 35 + Math.sin(x / 18) * 14 * Math.sin(x / 90)]);
    M.LIB.drawStroke(g, { tool: V.tool === 'eraser' || V.tool === 'lasso' || V.tool === 'text' ? 'fountain' : V.tool, c: V.color, z: V.size, pts });
  }
  M.action('nb.toolS', (d) => { V.tool = d.id; M.store.set({}); M.renderSheet(); const b = document.querySelector('.sheet-body'); if (b) drawPreview(b); });

  /* ---------------- more: review mode, export, template, delete */
  M.registerSheet('nb-more', {
    size: 'sm',
    render(d, ctx) {
      const pg = curPg(), mode = V.mode[pg.id] || V.defMode, marks = M.view.marks !== false;
      return `<div class="nbm"><p class="nbm-k">Written ${esc(X.stampOf(pg))}</p>
<div class="lb-menu">
<button class="lb-mi" data-sheet="paper"><i class="lb-pthumb p-${pg.paper}"></i><span>Paper</span><span class="meta lb-mr">${esc(cap1(pg.paper))} · ${mode === 'flip' ? 'Flip' : 'Scroll'} ›</span></button>
<button class="lb-mi" data-action="nb.newS">${U.icon('plus', 17)}<span>New page</span></button>
<div class="lb-mi" role="group">${U.icon('pencil', 17)}<span>Mira's marks</span>${sw(marks, 'nb.marksS')}</div>
<div class="lb-mi" role="group">${U.icon('check', 17)}<span>First-week review</span>${sw(V.review, 'nb.review')}</div>
<button class="lb-mi" data-route="/library/notebook">${U.icon('book', 17)}<span>All pages and search</span></button>
<button class="lb-mi" data-action="nb.pdf">${U.icon('inbox', 17)}<span>Export as PDF</span></button>
<button class="lb-mi nbm-del" data-sheet="nb-delete"><span class="btn-danger">Delete page</span></button>
</div></div>`;
    }
  });
  const cap1 = (x) => (x ? x[0].toUpperCase() + x.slice(1) : '');
  M.action('nb.newS', () => { M.sheet.close(); setTimeout(() => M.act('nb.new'), 200); });
  M.action('nb.marksS', () => { M.view.marks = M.view.marks === false; M.store.set({}); M.renderSheet(); });
  M.action('nb.review', () => { V.review = !V.review; M.renderSheet(); });
  M.action('nb.pdf', () => { M.sheet.close(); M.toast('PDF of this page is ready to share'); });
  M.registerSheet('nb-delete', {
    size: 'sm',
    render() {
      const pg = curPg(), n = pg.lines.filter((l) => X.isParsed(l, pg) && !l.skip).length;
      if (S().pages.length < 2) return `<h2 class="ttl sheet-title">Your only page</h2><div class="sheet-acts"><button class="btn btn-dark" data-close-sheet>OK</button></div>`;
      return `<h2 class="ttl sheet-title">Delete this page?</h2><p class="sheet-sub">${n ? `${n} item${n === 1 ? '' : 's'} came from this page.` : ''}</p><div class="sheet-acts">${n ? `<button class="btn btn-danger-solid" data-action="nb.del" data-keep="1">Delete page, keep items</button><button class="btn-danger" data-action="nb.del" data-keep="0">Delete items too</button>` : `<button class="btn btn-danger-solid" data-action="nb.del" data-keep="1">Delete page</button>`}<button class="btn btn-ghost" data-close-sheet>Cancel</button></div>`;
    }
  });
  M.action('nb.del', (d) => {
    const s = S(), pg = curPg(), i = s.pages.indexOf(pg); if (s.pages.length < 2) return;
    const killed = []; if (d.keep === '0') pg.lines.forEach((l) => { if (l.item) { const t = s.tasks.find((x) => x.id === l.item); if (t) { killed.push(t); s.tasks = s.tasks.filter((x) => x !== t); } } });
    const un = X.toTrash(pg, 'pages', i, 'page');
    s.pages.splice(i, 1); M.sheet.close(); V.page = null; M.route('/notebook', {});
    M.toast(d.keep === '0' ? 'Page and its items deleted' : 'Page deleted · items kept', () => { un(); s.pages.splice(i, 0, pg); s.tasks.push(...killed); V.page = pg.id; M.route('/notebook', { id: pg.id }); });
  });

  /* ---------------- first-week parse review */
  M.registerSheet('parse-review', {
    size: 'md',
    render(d, ctx) {
      const pg = S().pages.find((p) => p.id === (d.pid || V.page)) || curPg();
      const todo = pg.lines.map((l, i) => [l, i]).filter(([l]) => !l.skip && !X.isParsed(l, pg));
      const R = (V.rv = V.rv && V.rv.pid === pg.id ? V.rv : { pid: pg.id, k: {}, off: {}, w: {}, p: {} });
      const kinds = [['task', 'Task'], ['event', 'Event'], ['note', 'Note'], ['habit', 'Habit'], ['inbox', 'Inbox']];
      const on = todo.filter(([, i]) => !R.off[i]).length;
      return `<h2 class="ttl sheet-title">Review before filing</h2>
<div class="pr-list">${todo.map(([l, i]) => { const r = l.res || X.classify(l.t), k = R.k[i] || (r.kind === 'finish' ? 'note' : r.kind); return `<div class="${cx('pr-row', R.off[i] && 'off')}">${U.check(!R.off[i], { action: 'pr.toggle', data: { i }, size: 22 })}<span class="hand">${esc(l.t)}</span><div class="nb-chips">${r.kind === 'finish' ? `<span class="chip chip--on">Books · finished</span>` : kinds.map(([id, lab]) => `<button class="${cx('chip', k === id && 'chip--on')}" data-action="pr.kind" data-i="${i}" data-k="${id}">${lab}</button>`).join('')}</div>${r.kind === 'finish' || R.off[i] ? '' : `<div class="nb-chips pr-sub">${['Today', 'Tomorrow', 'Sat', 'Anytime'].map((w) => `<button class="${cx('chip', (R.w[i] || '') === w && 'chip--on')}" data-action="pr.w" data-i="${i}" data-v="${w}">${w}</button>`).join('')}<span class="pr-sep"></span>${[['p-club', 'social club'], ['p-stars', 'Of All the Stars'], ['p-pr', 'Puerto Rico'], ['p-mira', 'Mira app']].map(([id, lb]) => `<button class="${cx('chip', (R.p[i] || (r.project || '')) === id && 'chip--on')}" data-action="pr.p" data-i="${i}" data-v="${id}">${lb}</button>`).join('')}</div>`}</div>`; }).join('') || '<p class="sheet-sub">Nothing new on this page.</p>'}</div>
<div class="sheet-acts">${U.btn(`File ${on}`, { action: 'pr.file', kind: 'dark' })}${U.btn('Send all to Inbox', { action: 'pr.inbox', kind: 'ghost' })}</div>`;
    }
  });
  M.action('pr.toggle', (d) => { V.rv.off[d.i] = !V.rv.off[d.i]; M.renderSheet(); });
  M.action('pr.kind', (d) => { V.rv.k[d.i] = d.k; V.rv.off[d.i] = false; M.renderSheet(); });
  M.action('pr.w', (d) => { V.rv.w[d.i] = V.rv.w[d.i] === d.v ? '' : d.v; M.renderSheet(); });
  M.action('pr.p', (d) => { V.rv.p[d.i] = V.rv.p[d.i] === d.v ? '' : d.v; M.renderSheet(); });
  M.action('pr.file', () => {
    const pg = S().pages.find((p) => p.id === V.rv.pid); const ov = {};
    pg.lines.forEach((l, i) => {
      if (V.rv.off[i]) { l.skip = true; return; } if (V.rv.k[i]) ov[i] = V.rv.k[i];
      const w = V.rv.w[i], pj = V.rv.p[i];
      if (w || pj) { l.res = Object.assign({}, l.res || X.classify(l.t)); if (w) { l.res.chip = w === 'Today' ? 'today' : w; if (w === 'Anytime') l.res.kind = 'task'; } if (pj) l.res.project = pj; if (!ov[i]) ov[i] = l.res.kind; }
    });
    V.rv = null; M.sheet.close(); setTimeout(() => X.runParse(pg.id, ov), 250);
  });
  M.action('pr.inbox', () => { const pg = S().pages.find((p) => p.id === V.rv.pid); const ov = {}; pg.lines.forEach((l, i) => { if (!X.isParsed(l, pg)) ov[i] = 'inbox'; }); V.rv = null; M.sheet.close(); setTimeout(() => X.runParse(pg.id, ov), 250); });

  /* ================================================================ page overview + handwriting search */
  function thumb(ctx, pg, i, q) {
    const un = X.unparsedCount(pg), lines = [pg.head].concat(pg.lines.map((l) => l.t)).filter(Boolean).slice(0, 8);
    const hit = (t) => { if (!q) return esc(t); const at = t.toLowerCase().indexOf(q); return at < 0 ? esc(t) : esc(t.slice(0, at)) + `<mark>${esc(t.slice(at, at + q.length))}</mark>` + esc(t.slice(at + q.length)); };
    const tm = pg.at.slice(11, 16).split(':').map(Number);
    const parse = un ? `<button class="ov-parse" data-action="nb.parseFrom" data-id="${pg.id}"><i class="ov-dot"></i>${ctx.isPhone ? '' : 'not parsed · '}<b>Parse</b></button>` : '';
    const paper = `<span class="${cx('ov-paper', 'p-' + (pg.paper || 'lined'))}">${lines.map((t, j) => `<span class="${cx('ov-l', j === 0 && 'ov-h')}">${hit(t)}</span>`).join('')}${(V.strokes[pg.id] || []).length ? '<span class="ov-ink"></span>' : ''}</span>`;
    const go = `data-route="/notebook" data-p-id="${pg.id}" ${q ? `data-p-q="${esc(q)}"` : ''}`;
    if (ctx.isPhone && !q) return `<div class="${cx('ov-row', ctx.fresh && 'rise')}" style="${ctx.fresh ? `animation-delay:${Math.min(i, 12) * 0.04}s` : ''}"><button class="ov-rb" ${go}>${paper}<span class="ov-rt"><b>${X.fmtWd(pg.at)} · ${M.fmtH(tm[0] + tm[1] / 60, true)}</b><span class="hand">${esc(pg.head || (pg.lines[0] || {}).t || 'blank page')}</span></span></button>${parse}</div>`;
    return `<div class="${cx('ov-t', ctx.fresh && 'rise')}" style="${ctx.fresh ? `animation-delay:${Math.min(i, 12) * 0.04}s` : ''}"><button class="ov-pb" ${go}>${paper}</button><span class="ov-cap"><button class="ov-cb" ${go}><b>${X.fmtWd(pg.at)}</b><span>${M.fmtH(tm[0] + tm[1] / 60, true)} · ${pg.lines.length} line${pg.lines.length === 1 ? '' : 's'}</span></button>${parse}</span></div>`;
  }
  function overview(ctx) {
    const s = ctx.state, list = X.pagesSorted(s), q = (M.view.nbQ || '').trim().toLowerCase();
    const groups = []; list.forEach((p) => { const k = p.at.slice(0, 7); let g = groups.find((x) => x.k === k); if (!g) groups.push((g = { k, pages: [] })); g.pages.push(p); });
    const un = list.filter((p) => X.unparsedCount(p)).length;
    const head = `${X.head(ctx, { sub: `${list.length} pages${un ? ` · <span class="lb-acc">${un} not parsed</span>` : ''}`, actions: `${U.btn('New page', { action: 'nb.new', kind: 'ghost', icon: 'plus' })}${U.btn('Open notebook', { route: '/notebook', kind: 'dark', icon: 'pencil' })}` })}`;
    const search = `<label class="lb-search">${U.icon('search', 17)}<input data-input="nb.q" placeholder="Search your handwriting" value="${esc(M.view.nbQ || '')}" autocomplete="off"/>${q ? `<button class="lb-clear" data-action="nb.qclear" aria-label="Clear">${U.icon('close', 13)}</button>` : ''}</label>`;
    let body;
    if (q) {
      const hits = []; list.forEach((p) => [p.head].concat(p.lines.map((l) => l.t)).forEach((t) => { if (t && t.toLowerCase().includes(q)) hits.push([p, t]); }));
      const pages = list.filter((p) => hits.some((h) => h[0] === p));
      body = `<div class="ov-res"><p class="k">${hits.length} match${hits.length === 1 ? '' : 'es'} in your ink</p>${hits.slice(0, 8).map(([p, t]) => { const at = t.toLowerCase().indexOf(q); return `<button class="ov-hit" data-route="/notebook" data-p-id="${p.id}" data-p-q="${esc(q)}"><span class="hand">${esc(t.slice(0, at))}<mark>${esc(t.slice(at, at + q.length))}</mark>${esc(t.slice(at + q.length))}</span><span class="meta">${X.fmtWd(p.at)} →</span></button>`; }).join('') || `<p class="sheet-sub">Nothing in your handwriting matches “${esc(q)}”.</p>`}</div>${pages.length ? `<div class="ov-grid">${pages.map((p, i) => thumb(ctx, p, i, q)).join('')}</div>` : ''}`;
    } else {
      body = groups.map((g) => `<section class="ov-g"><h2 class="ov-gh"><span class="ttl">${X.MONTH[+g.k.slice(5) - 1]}</span><span class="meta">${g.k.slice(0, 4)} · ${g.pages.length} page${g.pages.length === 1 ? '' : 's'}</span></h2><div class="${ctx.isPhone ? 'ov-list' : 'ov-grid'}">${g.pages.map((p, i) => thumb(ctx, p, i)).join('')}</div></section>`).join('');
    }
    return `<div class="lb lb-ov">${head}${search}${body}</div>`;
  }
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="nb.q"]'); if (!el) return; M.view.nbQ = el.value; M.store.set({}); });
  M.action('nb.parseFrom', (d) => { M.route('/notebook', { id: d.id }); setTimeout(() => X.runParse(d.id), 700); });
  M.action('nb.qclear', () => { M.view.nbQ = ''; M.store.set({}); });
  M.action('nb.ovm', (d) => { M.view.ovMonth = d.id; M.store.set({}); });
  M.register('/library/notebook', { title: 'Notebook pages', ownTabs: true, render: overview });
})(window.Mira);

/* ================================================================ Library part 3: Notes */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx, S = () => M.store.state, X = M.LIB;
  const proj = (id) => S().projects.find((p) => p.id === id);
  const person = (id) => S().people.find((p) => p.id === id);
  const subTabs = (active) => `<div class="place-tabs lb-ptabs">${U.tabs(M.SECTIONS.library, active, { route: true })}</div>`;
  X.subTabs = subTabs;
  const linkChips = (n) => [n.project && proj(n.project) ? `<span class="chip">${esc(proj(n.project).title)}</span>` : '', n.person && person(n.person) ? `<span class="chip">@${esc(person(n.person).name.toLowerCase())}</span>` : ''].join('');
  function noteCard(ctx, n, i, o) {
    o = o || {};
    return `<button class="${cx('nt-card', n.pinned && 'pinned', o.big && 'big', ctx.fresh && 'rise')}" style="${ctx.fresh ? `animation-delay:${(i * 0.05).toFixed(2)}s;` : ''}--tilt:${((i % 3) - 1) * 0.6}deg" data-route="/library/note" data-p-id="${n.id}">${n.pinned ? '<span class="nt-pin" aria-label="Pinned"><svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 3h6l-1 6 4 4H6l4-4z"/><path d="M12 13v8"/></svg></span>' : ''}<span class="nt-t">${esc(n.title)}</span><span class="nt-hand">${X.noteLines(n).slice(0, o.big ? 4 : 2).map((l) => esc(l.trim())).join('<br>')}</span><span class="nt-foot"><span class="meta">${esc(n.date)}${o.topic ? ' · ' + esc(n.topic) : ''}</span>${linkChips(n)}</span></button>`;
  }
  function notesPage(ctx) {
    const s = ctx.state, pinned = s.notes.filter((n) => n.pinned);
    let by = M.view.ntBy || (ctx.isPhone ? 'date' : 'topic'); if (by === 'pinned') by = 'date';
    const head = `${X.head(ctx, { sub: `${s.notes.length} notes`, actions: `${ctx.isPhone ? U.btn('', { action: 'nt.new', kind: 'dark', icon: 'plus', title: 'New note', cls: 'nb-ic' }) : U.seg([{ id: 'topic', label: 'By topic' }, { id: 'date', label: 'By date' }], by, { action: 'nt.by' })}${ctx.isPhone ? '' : U.btn('New note', { action: 'nt.new', kind: 'dark', icon: 'plus' })}` })}`;
    const pin = `<section class="nt-pinned"><h2 class="k">Pinned</h2><div class="nt-prow">${pinned.map((n, i) => noteCard(ctx, n, i, { big: !ctx.isPhone, topic: true })).join('')}</div></section>`;
    let body;
    if (by === 'topic') {
      body = `<div class="nt-topics">${s.noteTopics.concat([...new Set(s.notes.map((n) => n.topic))].filter((t) => t && !s.noteTopics.includes(t))).map((t, ti) => { const ns = s.notes.filter((n) => n.topic === t).sort((a, b) => b.pinned - a.pinned); const ed = M.view.ntEdit === t; return `<section class="card nt-topic"><header class="card-h">${ed ? `<form data-submit="nt.rename" class="nt-ren"><input name="name" value="${esc(t)}" autofocus autocomplete="off"/><input type="hidden" name="old" value="${esc(t)}"/><button class="btn btn-sm btn-dark">Save</button></form><div class="nt-topacts"><button class="nbt-b sm" data-action="nt.mvTopic" data-t="${esc(t)}" data-dir="-1" aria-label="Move up">${U.icon('chevL', 14)}</button><button class="nbt-b sm" data-action="nt.mvTopic" data-t="${esc(t)}" data-dir="1" aria-label="Move down">${U.icon('chevR', 14)}</button><button class="btn-danger" data-action="nt.delTopic" data-t="${esc(t)}">Delete</button></div>` : `<h3 class="ttl">${esc(t)}</h3><span class="meta">${s.notes.filter((n) => n.topic === t).length}</span><span class="card-h-r"><button class="nt-ed" data-action="nt.edit" data-t="${esc(t)}" aria-label="Edit ${esc(t)}">${U.icon('pencil', 13)}</button></span>`}</header>${ns.slice(0, 5).map((n) => `<button class="nt-row" data-route="/library/note" data-p-id="${n.id}"><span class="nt-rt">${esc(n.title)}</span><span class="nt-rh hand">${esc(X.noteLines(n)[0])}</span><span class="nt-rm">${esc(n.date)}${linkChips(n)}</span></button>`).join('') || `<p class="nt-empty"></p>`}${ns.length > 5 ? `<span class="more">+${ns.length - 5} more</span>` : ''}</section>`; }).join('')}<button class="nt-addtopic" data-action="nt.addTopic">${U.icon('plus', 15)}<span>Add a topic</span></button></div>`;
    } else {
      const groups = [['This week', (n) => X.noteIso(n) >= '2026-12-14'], ['Earlier in December', (n) => X.noteIso(n) >= '2026-12-01' && X.noteIso(n) < '2026-12-14'], ['November', (n) => X.noteIso(n) < '2026-12-01']];
      body = groups.map(([g, f]) => { const ns = s.notes.filter((n) => f(n) && !(ctx.isPhone && n.pinned)).sort((a, b) => (X.noteIso(b) > X.noteIso(a) ? 1 : -1)); return ns.length ? `<section class="nt-dg"><h2 class="ov-gh"><span class="ttl">${g}</span><span class="meta">${ns.length}</span></h2><div class="nt-grid">${ns.map((n, i) => noteCard(ctx, n, i, { topic: true })).join('')}</div></section>` : ''; }).join('');
    }
    if (ctx.isPhone) { const tabs = U.phoneTabs(ctx, [['date', 'All'], ['topic', 'Topics']], by, { action: 'nt.by' }); return `<div class="lb lb-notes">${head}${tabs}${by === 'date' ? pin : ''}${body}</div>`; }
    return `<div class="lb lb-notes">${head}${pin}${body}</div>`;
  }
  M.action('nt.by', (d) => { M.view.ntBy = d.id; M.view.fresh = true; M.render(false); });
  M.action('nt.edit', (d) => { M.view.ntEdit = d.t; M.store.set({}); setTimeout(() => { const i = document.querySelector('.nt-ren input'); if (i) { i.focus(); i.select(); } }, 30); });
  M.action('nt.rename', (d) => { const s = S(), name = (d.name || '').trim(); M.view.ntEdit = null; if (!name || name === d.old) { M.store.set({}); return; } M.store.set(() => { s.noteTopics = s.noteTopics.map((t) => (t === d.old ? name : t)); s.notes.forEach((n) => { if (n.topic === d.old) n.topic = name; }); }); M.toast(`Renamed to ${name}`, () => M.store.set(() => { s.noteTopics = s.noteTopics.map((t) => (t === name ? d.old : t)); s.notes.forEach((n) => { if (n.topic === name) n.topic = d.old; }); })); });
  M.action('nt.mvTopic', (d) => { const s = S(); if (!s.noteTopics.includes(d.t)) s.noteTopics.push(d.t); const i = s.noteTopics.indexOf(d.t), j = i + +d.dir; if (j < 0 || j >= s.noteTopics.length) return; M.store.set(() => { [s.noteTopics[i], s.noteTopics[j]] = [s.noteTopics[j], s.noteTopics[i]]; }); });
  M.action('nt.delTopic', (d) => {
    const s = S(), t = d.t, ns = s.notes.filter((n) => n.topic === t), to = s.noteTopics.find((x) => x !== t) || 'Ideas';
    const go = () => { const i = s.noteTopics.indexOf(t); M.view.ntEdit = null; M.store.set(() => { s.noteTopics = s.noteTopics.filter((x) => x !== t); ns.forEach((n) => { n.topic = to; }); }); M.toast(`${t} deleted`, () => M.store.set(() => { if (i >= 0) s.noteTopics.splice(i, 0, t); ns.forEach((n) => { n.topic = t; }); })); };
    if (!ns.length) { go(); return; }
    M.confirmDanger({ title: `Delete ${t}?`, body: `Its ${ns.length} note${ns.length === 1 ? '' : 's'} move to ${to}.`, label: 'Delete topic', onConfirm: go });
  });
  M.action('nt.addTopic', () => { const s = S(); let n = 'New topic', k = 2; while (s.noteTopics.includes(n)) n = 'New topic ' + k++; M.store.set(() => s.noteTopics.push(n)); M.act('nt.edit', { t: n }); });
  M.action('nt.new', () => { const s = S(), id = 'n-' + M.uid(); s.notes.unshift({ id, title: 'Untitled note', topic: 'Ideas', date: 'Dec 17', iso: '2026-12-17', pinned: false, lines: ['write here…'], text: '', typed: 'typed on ' + (M.ctx().isMac ? 'Mac' : M.ctx().isPhone ? 'iPhone' : 'iPad') }); M.view.ntMode = 'text'; M.route('/library/note', { id }); });

  /* ---------------- one note */
  function notePage(ctx) {
    const s = ctx.state, n = s.notes.find((x) => x.id === ctx.params.id) || s.notes[0];
    const mode = M.view.ntMode || 'hand', pg = n.page && s.pages.find((p) => p.id === n.page);
    const links = [];
    if (n.project && proj(n.project)) links.push(`<button class="nt-link" data-route="/vision/project" data-p-id="${n.project}">${U.glyph('task', 11)}<span><small>Project</small>${esc(proj(n.project).title)}</span></button>`);
    if (n.person && person(n.person)) { const p = person(n.person); links.push(`<button class="nt-link" data-route="/library/person" data-p-id="${p.id}"><span class="pp-av sm">${X.initials(p.name)}</span><span><small>Person</small>${esc(p.name)}</span></button>`); }
    (n.places || []).forEach((id) => { const it = U.findItem(s, id); if (it) links.push(`<button class="nt-link" data-sheet="collection-item" data-id="${id}">${U.cover(it, 26, 34, { title: false })}<span><small>${(n.places || []).length === 1 ? 'Place' : 'Places'}</small>${esc(it.title)}</span></button>`); });
    const from = pg ? `<button class="nt-from" data-route="/notebook" data-p-id="${pg.id}"><span class="${cx('ov-paper', 'p-' + pg.paper)}">${[pg.head].concat(pg.lines.map((l) => l.t)).slice(0, 6).map((t, j) => `<span class="${cx('ov-l', j === 0 && 'ov-h')}">${esc(t)}</span>`).join('')}</span><span><small class="k">From your page</small><b>${X.fmtWd(pg.at)}</b><span class="meta">Open the page →</span></span></button>` : '';
    const paper = mode === 'hand'
      ? `<div class="nt-paper ${ctx.fresh ? 'fresh' : ''}">${X.noteLines(n).map((l, i) => `<div class="nt-line"><span class="hand ${ctx.fresh ? 'write' : ''}" style="padding-left:${(l.match(/^\s*/)[0].length) * 14}px;${ctx.fresh ? `animation-delay:${(0.1 + i * 0.11).toFixed(2)}s` : ''}">${esc(l.trim())}</span></div>`).join('')}<div class="nt-line"></div><div class="nt-line"></div></div>`
      : `<div class="nt-text"><textarea class="nt-ta" data-input="nt.text" data-id="${n.id}" rows="${Math.max(6, X.noteLines(n).length + 2)}">${esc(X.noteLines(n).map((l) => l.trim()).join('\n'))}</textarea><div class="nt-tacts">${U.btn('Copy text', { action: 'nt.copy', data: { id: n.id }, kind: 'soft', size: 'sm', icon: 'check' })}</div></div>`;
    const tools = `<div class="nt-bar">${U.seg([{ id: 'hand', label: 'Handwriting', icon: 'pencil' }, { id: 'text', label: 'Text' }], mode, { action: 'nt.mode', cls: 'seg-sm' })}<span class="nt-acts"><button class="cl-pill" data-sheet="note-topic" data-id="${n.id}"><span>Topic</span><b>${esc(n.topic)}</b>${U.icon('chev', 12)}</button>${U.btn(n.pinned ? 'Pinned' : 'Pin', { action: 'nt.pin', data: { id: n.id }, kind: n.pinned ? 'soft' : 'ghost', size: 'sm' })}<button class="btn-danger" data-action="nt.del" data-id="${n.id}">Delete</button></span></div>`;
    const side = `<aside class="nt-side">${links.length ? `<section class="card"><h3 class="k">Links</h3><div class="nt-links">${links.join('')}</div></section>` : ''}${pg ? `<section class="card">${from}</section>` : ''}</aside>`;
    const titleEd = M.view.ntTitleEd === n.id;
    return `<div class="lb lb-note"><div class="nt-head">${U.pageHead(ctx, { back: true, title: titleEd ? `<form data-submit="nt.title" class="nt-ren big"><input name="t" value="${esc(n.title)}" autofocus/><input type="hidden" name="id" value="${n.id}"/><button class="btn btn-sm btn-dark">Save</button></form>` : `<span class="nt-title" data-action="nt.titleEd" data-id="${n.id}" title="Rename">${esc(n.title)}<span class="nt-ed">${U.icon('pencil', 14)}</span></span>`, sub: `${esc(n.topic)} · ${esc(n.date)}` })}</div><div class="nt-layout"><div class="nt-main">${tools}${paper}</div>${side}</div></div>`;
  }
  M.action('nt.mode', (d) => { M.view.ntMode = d.id; M.view.fresh = d.id === 'hand'; M.render(false); });
  M.action('nt.pin', (d) => { const n = S().notes.find((x) => x.id === d.id); M.store.set(() => { n.pinned = !n.pinned; }); M.toast(n.pinned ? 'Pinned to the top of Notes' : 'Unpinned'); });
  M.action('nt.copy', (d) => { const n = S().notes.find((x) => x.id === d.id); try { navigator.clipboard.writeText(X.noteLines(n).map((l) => l.trim()).join('\n')); } catch (e) { /* prototype */ } M.toast('Text copied'); });
  M.action('nt.titleEd', (d) => { M.view.ntTitleEd = d.id; M.store.set({}); });
  M.action('nt.title', (d) => { const n = S().notes.find((x) => x.id === d.id); M.view.ntTitleEd = null; M.store.set(() => { if (d.t.trim()) n.title = d.t.trim(); }); });
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="nt.text"]'); if (!el) return; const n = S().notes.find((x) => x.id === el.dataset.id); if (n) { n.lines = el.value.split('\n'); n.text = el.value; } });
  M.register('/library/notes', { title: 'Notes', ownTabs: true, render: notesPage });
  M.register('/library/note', { title: 'Note', ownTabs: true, render: notePage });
  M.registerSheet('note', {
    size: 'md',
    render(d) {
      const n = S().notes.find((x) => x.id === d.id) || S().notes[0], mode = M.view.ntMode || 'hand';
      return `<div class="k">${esc(n.topic)} · ${esc(n.date)}</div><h2 class="ttl sheet-title">${esc(n.title)}</h2><div class="nt-bar" style="margin-top:12px">${U.seg([{ id: 'hand', label: 'Handwriting', icon: 'pencil' }, { id: 'text', label: 'Text' }], mode, { action: 'nt.modeS', cls: 'seg-sm' })}</div>${mode === 'hand' ? `<div class="nt-paper">${X.noteLines(n).map((l) => `<div class="nt-line"><span class="hand">${esc(l.trim())}</span></div>`).join('')}</div>` : `<div class="nt-text-ro">${X.noteLines(n).map((l) => `<p>${esc(l.trim())}</p>`).join('')}</div>`}<div class="sheet-acts">${U.btn('Open note', { route: '/library/note', data: { pId: n.id }, kind: 'dark' })}<button class="cl-pill" data-sheet="note-topic" data-id="${n.id}"><span>Topic</span><b>${esc(n.topic)}</b>${U.icon('chev', 12)}</button>${U.btn('Copy text', { action: 'nt.copy', data: { id: n.id }, kind: 'ghost' })}<button class="btn-danger ci-rm" data-action="nt.del" data-id="${n.id}">Delete</button></div>`;
    }
  });
  /* topic picker: her topics, plus a new one */
  M.registerSheet('note-topic', {
    size: 'sm',
    render(d) {
      const s = S(), n = s.notes.find((x) => x.id === d.id); if (!n) return '';
      return `<h2 class="ttl sheet-title">Topic</h2><div class="nb-chips nt-tpick">${s.noteTopics.map((t) => `<button class="${cx('chip', n.topic === t && 'chip--on')}" data-action="nt.setTopic" data-id="${n.id}" data-t="${esc(t)}">${esc(t)}</button>`).join('')}</div><form data-submit="nt.newTopic" class="nt-ren nt-tnew"><input type="hidden" name="id" value="${n.id}"/><input name="t" placeholder="New topic" autocomplete="off"/><button class="btn btn-sm btn-soft">Add</button></form>`;
    }
  });
  M.action('nt.setTopic', (d) => { const n = S().notes.find((x) => x.id === d.id), was = n.topic; M.store.set(() => { n.topic = d.t; }); M.sheet.close(); M.toast(`Moved to ${d.t}`, () => M.store.set(() => { n.topic = was; })); });
  M.action('nt.newTopic', (d) => { const s = S(), t = (d.t || '').trim(); if (!t) { const i = document.querySelector('.nt-tnew input[name=t]'); if (i) i.classList.add('invalid'); return; } if (!s.noteTopics.includes(t)) s.noteTopics.push(t); M.act('nt.setTopic', { id: d.id, t }); });
  M.action('nt.del', (d) => {
    const s = S(), n = s.notes.find((x) => x.id === d.id);
    M.confirmDanger({ title: `Delete ${n.title}?`, body: 'It goes to Trash.', label: 'Delete note', onConfirm: () => {
      const i = s.notes.indexOf(n), un = X.toTrash(n, 'notes', i, 'note'); s.notes.splice(i, 1); M.sheet.close(); M.route('/library/notes');
      M.toast('Note deleted', () => { un(); s.notes.splice(i, 0, n); M.route('/library/note', { id: n.id }); });
    } });
  });
  M.action('nt.modeS', (d) => { M.view.ntMode = d.id; M.renderSheet(); });
})(window.Mira);

/* ================================================================ Library part 4: Collections */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx, S = () => M.store.state, X = M.LIB;
  const cap = (x) => x ? x[0].toUpperCase() + x.slice(1) : x;
  const STAT = [['want to', 'Want to'], ['in progress', 'In progress'], ['finished', 'Finished'], ['dropped', 'Dropped']];
  /** statuses, main action and rating, by what the collection holds. Only the statuses that apply are ever shown. */
  const KINDS = {
    books: { st: [['want to', 'Want to read'], ['in progress', 'Reading'], ['finished', 'Read'], ['dropped', 'Stopped']], act: 'Mark read', rate: true },
    shows: { st: [['want to', 'Want to watch'], ['in progress', 'Watching'], ['finished', 'Watched'], ['dropped', 'Stopped']], act: 'Mark watched', rate: true },
    films: { st: [['want to', 'Want to watch'], ['finished', 'Watched']], act: 'Mark watched', rate: true },
    games: { st: [['want to', 'Want to play'], ['in progress', 'Playing'], ['finished', 'Played'], ['dropped', 'Stopped']], act: 'Mark played', rate: true },
    records: { st: [['want to', 'Want to hear'], ['in progress', 'Listening'], ['finished', 'Loved']], act: 'Mark loved', rate: true },
    recipes: { st: [['want to', 'Want to try'], ['finished', 'Made it']], act: 'Made it', rate: false, count: true },
    places: { st: [['want to', 'Want to go'], ['finished', 'Been']], act: 'Mark been', rate: true }
  };
  const BY_STYLE = { shelf: 'books', poster: 'shows', box: 'games', record: 'records', card: 'recipes', stamp: 'places' };
  const kindOf = (c) => c.statuses ? { st: c.statuses.map((x) => [x.id, x.label]), act: (c.statuses[c.statuses.length - 1] || {}).label || 'Done', rate: c.rate != null ? c.rate : (KINDS[c.id] || KINDS[BY_STYLE[c.style]] || {}).rate, count: (KINDS[c.id] || {}).count } : KINDS[c.id] || (c.labels ? { st: [['want to', c.labels[0]], ['finished', c.labels[1]]], act: c.labels[1], rate: false } : KINDS[BY_STYLE[c.style]] || { st: [['want to', 'Want to'], ['finished', 'Done']], act: 'Done', rate: false });
  const fitStatus = (c, v) => (kindOf(c).st.some(([id]) => id === v) ? v : 'want to');
  const lab = (c, v) => (kindOf(c).st.find(([id]) => id === fitStatus(c, v)) || [v, v])[1];
  X.kindOf = kindOf;
  /** places follow the project: a venue visited there is Been here (read live from the store) */
  const VISITED = { 'c-loft': '2026-12-10', 'c-garden': '2026-12-12', 'c-hall': '2026-12-21' };
  function syncPlaces(st) {
    const club = (st.projects || []).find((p) => p.id === 'p-club'); if (!club) return;
    const subs = (club.milestones || []).flatMap((m) => (m.tasks || []).flatMap((t) => t.subs || []));
    (st.collections.find((c) => c.id === 'places') || { items: [] }).items.forEach((it) => {
      const v = (club.venues || []).find((x) => x.id === it.id), sub = subs.find((x) => x.t && x.t.toLowerCase().startsWith(it.title.toLowerCase()));
      const been = (v && v.state === 'visited') || (sub && sub.done);
      if (it.manual || (!v && !sub)) return;
      if (been && it.status !== 'finished') { it.status = 'finished'; it.finished = it.finished || VISITED[it.id] || '2026-12-17'; }
      if (!been && it.status === 'finished') { it.status = 'want to'; it.finished = null; }
    });
  }
  X.syncPlaces = syncPlaces;
  const seed4 = M.seed;
  M.seed = (ph) => {
    const st = seed4(ph);
    st.collections.forEach((c) => c.items.forEach((it) => { it.status = fitStatus(c, it.status); if (it.status !== 'finished') it.finished = null; }));
    const g = U.findItem(st, 'c-garden'); if (g) g.rating = 4;
    syncPlaces(st);
    const j = U.findItem(st, 'c-jollof'); if (j) j.made = 3;
    return st;
  };
  const STYLES = [['shelf', 'Book shelf'], ['poster', 'Poster wall'], ['box', 'Box art'], ['record', 'Records'], ['card', 'Recipe cards'], ['stamp', 'Stamps']];
  const stars = (r, o) => `<span class="cl-stars ${o && o.big ? 'big' : ''}">${[1, 2, 3, 4, 5].map((i) => o && o.action ? `<button class="${cx('cl-star', i <= r && 'on')}" data-action="${o.action}" data-id="${o.id}" data-r="${i}" aria-label="${i} stars">★</button>` : `<i class="${i <= r ? 'on' : ''}">★</i>`).join('')}</span>`;
  const colOf = (id) => S().collections.find((c) => c.items.some((i) => i.id === id));
  const hash = (s) => [...s].reduce((a, c) => a + c.charCodeAt(0), 0);
  const f = (it) => (M.flashed('cl:' + it.id) ? ' just' : '');

  /* ---------------- generated covers: flat cloth, paper and leather tones, set like a small literary press */
  const MAT = [
    ['#6B2B2B', '#F1E6D2', '#C9A45C'], ['#2F4A3A', '#EDE4CF', '#D9B56A'], ['#C38B2E', '#2B2420', '#F3E7CC'], ['#22304A', '#EDE4D0', '#D97C5C'],
    ['#EDE4D0', '#2B2622', '#B5452F'], ['#C99A94', '#2E2622', '#F4EADB'], ['#34302D', '#EDE4D0', '#C9A45C'], ['#8A9A7E', '#22281F', '#F1E8D4'],
    ['#2E5A5C', '#F0E6D2', '#E3B25A'], ['#A2522E', '#F4E9D6', '#2B2420'], ['#4F3446', '#EFE3D6', '#D9A3A0'], ['#D8C7A4', '#2B2622', '#6B2B2B']
  ];
  const PICK = { 'c-salt': 1, 'c-glass': 3, 'c-ember': 9, 'c-quiet': 5, 'c-mango': 2, 'c-ninth': 6, 'c-river': 7, 'c-hollow': 4, 'c-harbor': 10, 'c-north': 8, 'c-paper': 3, 'c-tide': 11, 'c-saturn': 0, 'c-lantern': 2, 'c-tiny': 7, 'c-drift': 6, 'r-slow': 5, 'r-gold': 2, 'r-neon': 8, 'c-jollof': 9, 'c-bowl': 2, 'c-plantain': 11 };
  const mat = (it) => MAT[PICK[it.id] != null ? PICK[it.id] : hash(it.id + it.title) % MAT.length];
  const SHAPES = {
    sun: (a) => `<circle cx="50" cy="52" r="24" fill="${a}"/>`,
    arc: (a) => `<path d="M16 80 A34 34 0 0 1 84 80" fill="none" stroke="${a}" stroke-width="7"/><path d="M30 80 A20 20 0 0 1 70 80" fill="none" stroke="${a}" stroke-width="3" opacity=".7"/>`,
    lines: (a) => [26, 36, 46, 56, 66, 76].map((y, i) => `<path d="M${14 + i * 3} ${y}H${86 - i * 5}" stroke="${a}" stroke-width="2.4" stroke-linecap="round"/>`).join(''),
    band: (a) => `<rect x="0" y="38" width="100" height="22" fill="${a}"/><circle cx="72" cy="49" r="6" fill="none" stroke="currentColor" stroke-width="1.6"/>`,
    peak: (a) => `<path d="M6 86 L40 32 L56 56 L67 42 L94 86Z" fill="${a}"/>`,
    rings: (a) => `<circle cx="50" cy="52" r="30" fill="none" stroke="${a}" stroke-width="2"/><circle cx="50" cy="52" r="20" fill="none" stroke="${a}" stroke-width="2"/><circle cx="50" cy="52" r="10" fill="${a}"/>`,
    half: (a) => `<path d="M20 70 A30 30 0 0 1 80 70Z" fill="${a}"/><path d="M12 76H88" stroke="${a}" stroke-width="2.4"/>`,
    grid: (a) => [0, 1, 2].map((r) => [0, 1, 2].map((q) => `<circle cx="${30 + q * 20}" cy="${32 + r * 20}" r="${(r + q) % 2 ? 4 : 7}" fill="${a}"/>`).join('')).join('')
  };
  const SH = Object.keys(SHAPES);
  const shapeOf = (it) => SH[(hash(it.title) + (PICK[it.id] || 0)) % SH.length];
  const svgShape = (it, m) => `<svg class="cv2-s" viewBox="0 0 100 100" preserveAspectRatio="xMidYMid meet" aria-hidden="true" style="color:${m[1]}">${SHAPES[shapeOf(it)](m[2])}</svg>`;
  const surname = (by) => (by || '').split(/\s+/).pop();
  const vars = (m) => `--bg:${m[0]};--ink:${m[1]};--acc:${m[2]}`;
  /* scenes for posters and box art: one drawn moment, flat */
  const SCENES = {
    sea: (m) => `<rect width="100" height="100" fill="${m[0]}"/><circle cx="64" cy="46" r="14" fill="${m[2]}"/><rect y="58" width="100" height="42" fill="${m[1]}" opacity=".16"/>${[64, 72, 80, 88].map((y, i) => `<path d="M${8 + i * 6} ${y}H${92 - i * 6}" stroke="${m[1]}" stroke-width="1.4" opacity="${0.55 - i * 0.1}"/>`).join('')}<path d="M18 62l7-12 7 12z" fill="${m[1]}"/>`,
    city: (m) => `<rect width="100" height="100" fill="${m[0]}"/><circle cx="76" cy="26" r="7" fill="${m[2]}"/><path d="M0 100V62h10V48h9v14h7V38h12v24h6V54h10V30h11v32h8V50h12v12h15v38z" fill="${m[1]}" opacity=".9"/>${[[32, 44], [32, 52], [62, 40], [66, 50], [24, 56]].map(([x, y]) => `<rect x="${x}" y="${y}" width="2.4" height="3" fill="${m[2]}"/>`).join('')}`,
    field: (m) => `<rect width="100" height="100" fill="${m[0]}"/><path d="M0 64C24 58 60 60 100 54V100H0z" fill="${m[1]}" opacity=".18"/><path d="M0 76C30 70 66 74 100 68V100H0z" fill="${m[1]}" opacity=".28"/><circle cx="50" cy="38" r="2.6" fill="${m[1]}"/><path d="M50 41v12M50 46l-4 4M50 46l4 4M50 53l-3 7M50 53l3 7" stroke="${m[1]}" stroke-width="1.6" stroke-linecap="round"/><circle cx="24" cy="24" r="9" fill="none" stroke="${m[2]}" stroke-width="1.6"/>`,
    window: (m) => `<rect width="100" height="100" fill="${m[0]}"/><rect x="26" y="18" width="48" height="60" rx="24" fill="${m[2]}" opacity=".9"/><path d="M50 18v60M26 48h48" stroke="${m[0]}" stroke-width="2.4"/><circle cx="60" cy="34" r="4" fill="${m[0]}"/><rect x="18" y="78" width="64" height="4" fill="${m[1]}"/>`,
    road: (m) => `<rect width="100" height="100" fill="${m[0]}"/><rect y="0" width="100" height="50" fill="${m[2]}" opacity=".35"/><path d="M0 50H100" stroke="${m[1]}" stroke-width="1"/><path d="M38 100L49 50h2l11 50z" fill="${m[1]}" opacity=".85"/><path d="M50 58v6M50 72v8M50 88v10" stroke="${m[0]}" stroke-width="1.6"/>`,
    lantern: (m) => `<rect width="100" height="100" fill="${m[0]}"/><circle cx="50" cy="50" r="30" fill="${m[2]}" opacity=".16"/><path d="M50 18v8" stroke="${m[1]}" stroke-width="1.6"/><path d="M40 30h20l-3 30H43z" fill="${m[2]}"/><path d="M38 30h24M40 60h20" stroke="${m[1]}" stroke-width="2"/><path d="M14 82h72" stroke="${m[1]}" stroke-width="1.2" opacity=".6"/>`,
    orchard: (m) => `<rect width="100" height="100" fill="${m[0]}"/>${[[26, 52], [50, 44], [74, 52]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="13" fill="${m[1]}" opacity=".85"/><path d="M${x} ${y + 12}v14" stroke="${m[1]}" stroke-width="2.4"/><circle cx="${x + 4}" cy="${y - 2}" r="2.4" fill="${m[2]}"/>`).join('')}<path d="M6 80h88" stroke="${m[1]}" stroke-width="1.4"/>`,
    stars: (m) => `<rect width="100" height="100" fill="${m[0]}"/>${[[18, 22], [40, 14], [70, 20], [84, 36], [28, 40], [60, 34]].map(([x, y], i) => `<circle cx="${x}" cy="${y}" r="${i % 2 ? 1 : 1.6}" fill="${m[1]}"/>`).join('')}<path d="M0 78L22 60 38 70 62 50 84 66 100 58V100H0z" fill="${m[2]}"/>`
  };
  const SCENE_OF = { 'c-harbor': 'sea', 'c-north': 'field', 'c-paper': 'window', 'c-tide': 'sea', 'c-saturn': 'road', 'c-lantern': 'lantern', 'c-tiny': 'orchard', 'c-drift': 'stars' };
  const TAG = { 'c-harbor': 'Every light is a way home.', 'c-north': 'Some seasons are for staying.', 'c-paper': 'Two windows. One small city.', 'c-tide': 'The sea gives back what it took.', 'c-saturn': 'One car. One summer. No map.' };
  const sceneOf = (it) => SCENE_OF[it.id] || Object.keys(SCENES)[hash(it.title) % 8];
  const scene = (it, m) => `<svg class="cv2-sc" viewBox="0 0 100 100" preserveAspectRatio="xMidYMid slice" aria-hidden="true">${SCENES[sceneOf(it)](m)}</svg>`;
  /* books: clean typographic layouts, one graphic idea each, like a small literary press */
  const BOOK_L = ['band', 'frame', 'initial', 'stripes', 'split', 'rule'];
  const BOOK_OF = { 'c-salt': 'split', 'c-glass': 'stripes', 'c-ember': 'initial', 'c-quiet': 'frame', 'c-mango': 'band', 'c-ninth': 'rule', 'c-river': 'frame', 'c-hollow': 'initial' };
  /** a front cover for any item, in its collection's language */
  function front(it, style) {
    const m = mat(it);
    if (style === 'poster') return `<span class="cv2 pst2" style="${vars(m)}">${scene(it, m)}<span class="pst2-top">${esc(it.by || '')}</span><span class="pst2-b"><span class="pst2-t">${esc(it.title)}</span><span class="pst2-tag">${esc(TAG[it.id] || 'Coming to you soon.')}</span></span></span>`;
    if (style === 'box') return `<span class="cv2 bx2" style="${vars(m)}">${scene(it, m)}<span class="bx-top">${esc(it.title)}</span><span class="bx-plat">${esc(it.by || '')}</span></span>`;
    if (style === 'record') return `<span class="cv2 rc mat" style="${vars(m)}">${svgShape(it, m)}<span class="rc-t"><b>${esc(it.title)}</b><small>${esc(it.by || '')}</small></span></span>`;
    const L = BOOK_OF[it.id] || BOOK_L[hash(it.title + it.id) % BOOK_L.length];
    return `<span class="cv2 bk2 bl-${L} mat" style="${vars(m)}"><i class="bl-a"></i><i class="bl-b"></i>${L === 'initial' ? `<span class="bl-ini">${esc(it.title.replace(/^(The|A) /, '')[0])}</span>` : ''}<span class="bl-au">${esc(it.by || '')}</span><span class="bl-t">${esc(it.title)}</span><i class="bl-mk"></i></span>`;
  }
  /* small line drawings for stamps and recipe cards, in ink */
  const LINE = {
    arches: '<path d="M14 70V44a10 10 0 0 1 20 0v26M40 70V44a10 10 0 0 1 20 0v26M66 70V44a10 10 0 0 1 20 0v26M8 70h84M8 36h84"/>',
    hall: '<path d="M14 72V40l36-18 36 18v32M14 72h72M26 72V46M40 72V46M60 72V46M74 72V46M44 72v-12h12v12"/>',
    leaf: '<path d="M50 78V40M50 58c-14 0-22-10-22-22 12 0 22 8 22 22zM50 50c12 0 20-9 20-20-11 0-20 8-20 20z"/><path d="M30 78h40"/>',
    palm: '<path d="M52 80c-2-18 0-32 4-44M56 36c-8-6-18-6-24 0M56 36c4-9 13-12 21-9M56 36c-2-10-10-15-18-14M56 36c8-3 16 1 20 8"/><path d="M28 80h48"/>',
    bowl: '<path d="M20 50h60a30 22 0 0 1-60 0zM42 74h16M38 40c0-6 6-6 6-12M50 40c0-6 6-6 6-12"/>',
    pan: '<path d="M18 54h50a4 4 0 0 1-4 14H22a4 4 0 0 1-4-14zM68 58h16M34 46c3-4 7-4 10 0s7 4 10 0"/>'
  };
  const line = (k, sw) => `<svg class="cv2-line" viewBox="0 0 100 100" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="${sw || 2.2}" stroke-linecap="round" stroke-linejoin="round">${LINE[k]}</svg>`;
  const cityOf = (it) => { const p = (it.by || '').split('·').map((x) => x.trim()); return /\d/.test(p[1] || '') ? p[0] : p[1] || p[0] || it.title; };
  const stampArt = (it) => { const k = ['arches', 'hall', 'leaf', 'palm'][it.id === 'c-sanjuan' ? 3 : hash(it.title) % 3]; const paper = ['#F4ECDC', '#EFE4CF', '#F2E8E0', '#EAE6D8'][hash(it.id) % 4]; return `<span class="cl-simg" style="background:${paper}"><span class="st-den">${20 + (hash(it.title) % 6) * 5}</span>${line(k)}<b>${esc(cityOf(it))}</b><small>${esc(it.title)}</small></span>`; };
  const recipeArt = (it) => { const m = mat(it); return `<span class="cl-cimg mat" style="${vars(m)}"><span style="color:${m[1]}">${line(hash(it.title) % 2 ? 'bowl' : 'pan', 2.6)}</span></span><span class="cl-cbody"><b class="hand">${esc(it.title)}</b><small>${esc(it.by)}</small><i></i><i></i></span>`; };
  /** a spine on the shelf: cloth, varied type, heights and widths */
  function spine(it, i) {
    const m = mat(it), h = hash(it.title + it.id), v = h % 4, pages = it.pages || 180 + (h % 9) * 45;
    const need = it.title.length * (v === 0 ? 7.4 : 6.6) + (v === 2 || v === 3 ? 44 : 34);
    const hh = Math.round(M.clamp(Math.max(138 + (h % 5) * 8, need), 120, 184)), ww = Math.round(M.clamp(pages * 0.06 + 8, 22, 44));
    const small = need > 184;
    const st = it.status.replace(' ', '-'), lean = it.status === 'want to' && i % 4 === 3;
    const t = `<span class="sp-t">${esc(it.title)}</span>`;
    const au = hh - need > 46 ? `<span class="sp-a">${esc(surname(it.by).slice(0, 7))}</span>` : '';
    const inner = v === 0 ? `${au}${t}<i class="sp-mk"></i>`
      : v === 1 ? `<i class="sp-band"></i>${t}<i class="sp-band"></i>`
        : v === 2 ? `<span class="sp-label">${t}</span><i class="sp-mk"></i>`
          : `<span class="sp-foil">${t}</span>${au}`;
    return `<button class="${cx('cl-spine mat', 'sv' + v, 's-' + st, lean && 'lean', small && 'sp-sm') + f(it)}" style="height:${hh}px;width:${Math.round(ww)}px;${vars(m)}" data-sheet="collection-item" data-id="${it.id}" aria-label="${esc(it.title)}">${inner}${it.status === 'in progress' ? '<i class="cl-ribbon"></i>' : ''}</button>`;
  }
  /* ---------------- one item, drawn in its collection's style */
  function art(it, style, w) {
    const st = it.status.replace(' ', '-');
    if (style === 'shelf') return spine(it, w || 0);
    if (style === 'poster') return `<button class="${cx('cl-poster', 's-' + st) + f(it)}" style="--r:${(hash(it.title) % 5) - 2}deg" data-sheet="collection-item" data-id="${it.id}"><span class="cl-tape"></span><span class="cl-pimg">${front(it, 'poster')}</span></button>`;
    if (style === 'box') return `<button class="${cx('cl-box', 's-' + st) + f(it)}" data-sheet="collection-item" data-id="${it.id}"><span class="cl-bside mat" style="${vars(mat(it))}"></span><span class="cl-bfront">${front(it, 'box')}</span></button>`;
    if (style === 'record') return `<button class="${cx('cl-rec', 's-' + st) + f(it)}" data-sheet="collection-item" data-id="${it.id}"><span class="cl-disc"><i style="background:${mat(it)[2]}"></i></span><span class="cl-sleeve">${front(it, 'record')}</span></button>`;
    if (style === 'card') return `<button class="${cx('cl-card', 's-' + st) + f(it)}" style="--r:${(hash(it.title) % 4) - 1.5}deg" data-sheet="collection-item" data-id="${it.id}">${recipeArt(it)}</button>`;
    if (style === 'stamp') return `<button class="${cx('cl-stamp', 's-' + st) + f(it)}" style="--r:${(hash(it.title) % 5) - 2}deg" data-sheet="collection-item" data-id="${it.id}">${stampArt(it)}${it.status === 'finished' ? `<span class="cl-post">BEEN<br>${X.fmtShort(it.finished || '2026-12-17').toUpperCase()}</span>` : ''}</button>`;
    return `<button class="cl-plain" data-sheet="collection-item" data-id="${it.id}"><span class="cv2-w">${front(it, 'book')}</span></button>`;
  }
  const styleOfItem = (it) => { const c = colOf(it.id); return c ? c.style : 'shelf'; };
  X.bigCover = (it, c) => (c.style === 'card' ? `<span class="cl-card big">${recipeArt(it)}</span>` : c.style === 'stamp' ? `<span class="cl-stamp big">${stampArt(it)}${it.status === 'finished' ? `<span class="cl-post">BEEN<br>${X.fmtShort(it.finished).toUpperCase()}</span>` : ''}</span>` : `<span class="cv2-w ${c.style}">${front(it, c.style === 'shelf' ? 'book' : c.style)}</span>`);
  /* every cover in the app (Today's reading and watching cards included) uses the same press */
  U.cover = (it, w, hh, o) => `<span class="cover cover2" style="width:${w}px;height:${hh}px">${front(it, it.id && S() ? styleOfItem(it) : 'book')}</span>`;
  X.art = art;
  const order = (items) => items.slice().sort((a, b) => ['in progress', 'finished', 'want to', 'dropped'].indexOf(a.status) - ['in progress', 'finished', 'want to', 'dropped'].indexOf(b.status));
  const nowLine = (c) => { const cur = c.items.find((x) => x.status === 'in progress'), K = kindOf(c); if (cur && K.st.some(([id]) => id === 'in progress')) return `<span class="cl-now"><i></i>${esc(lab(c, 'in progress'))} <b>${esc(cur.title)}</b></span>`; const nx = c.items.find((x) => x.status === 'want to'); return nx ? `<span class="cl-now"><i class="off"></i>${esc(lab(c, 'want to'))} <b>${esc(nx.title)}</b></span>` : `<span class="meta">${c.items.length} ${esc(c.title.toLowerCase())}</span>`; };
  function stageOf(ctx, c, max) {
    const shown = order(c.items).slice(0, max);
    const face = c.style === 'shelf' && c.items.find((x) => x.status === 'in progress');
    return c.style === 'shelf' ? `<div class="cl-shelf">${face ? `<button class="cl-face" data-sheet="collection-item" data-id="${face.id}" aria-label="${esc(face.title)}">${front(face, 'book')}</button>` : ''}${shown.filter((x) => x !== face).map((it, i) => art(it, 'shelf', i)).join('')}<span class="cl-bookend"></span></div><span class="cl-board"></span>` : `<div class="cl-stagei st-${c.style}">${shown.map((it) => art(it, c.style)).join('')}</div>`;
  }
  function widget(ctx, c, i) {
    const max = { shelf: ctx.isMac ? 8 : ctx.isPadP ? 7 : 9, poster: 3, box: 3, record: 3, card: 3, stamp: 3 }[c.style] || 4;
    return `<section class="${cx('card cl-w', 'cw-' + c.style, ctx.fresh && 'rise')}" style="${ctx.fresh ? `animation-delay:${i * 0.06}s` : ''}"><header class="card-h"><h3 class="ttl"><button class="cl-wt" data-route="/library/collection" data-p-id="${c.id}">${esc(c.title)}</button></h3><span class="card-h-r">${U.btn('', { sheet: 'collection-add', data: { col: c.id }, kind: 'link', icon: 'plus', title: 'Add to ' + c.title })}${U.btn('Open', { route: '/library/collection', data: { pId: c.id }, kind: 'link' })}</span></header>${stageOf(ctx, c, max)}<footer class="cl-wf">${nowLine(c)}</footer></section>`;
  }
  /** iPhone: a compact tile per collection, a mini of its own widget */
  function tile(ctx, c, i) {
    const max = { shelf: 6, poster: 2, box: 2, record: 1, card: 2, stamp: 2 }[c.style] || 2;
    return `<div class="${cx('cl-tile', 'ct-' + c.style, ctx.fresh && 'rise')}" style="${ctx.fresh ? `animation-delay:${i * 0.05}s` : ''}" data-route="/library/collection" data-p-id="${c.id}" role="link" tabindex="0"><span class="cl-mini">${c.items.length ? stageOf(ctx, c, max) : ''}</span><span class="cl-tn ttl">${esc(c.title)}</span><span class="cl-tl">${nowLine(c)}</span></div>`;
  }
  function collectionsPage(ctx) {
    syncPlaces(ctx.state);
    const s = ctx.state, cs = s.collections;
    const head = X.head(ctx, { sub: '', actions: U.btn(ctx.isPhone ? 'New' : 'New collection', { sheet: 'collection-new', kind: 'dark', icon: 'plus' }) });
    if (ctx.isPhone) return `<div class="lb lb-cols">${head}<div class="cl-tiles">${cs.map((c, i) => tile(ctx, c, i)).join('')}</div></div>`;
    return `<div class="lb lb-cols">${head}<div class="cl-grid">${cs.map((c, i) => widget(ctx, c, i)).join('')}</div></div>`;
  }

  /* ---------------- one library */
  function collectionPage(ctx) {
    syncPlaces(ctx.state);
    const s = ctx.state, c = s.collections.find((x) => x.id === ctx.params.id) || s.collections[0];
    const F = (M.view.clF = M.view.clF && M.view.clF.c === c.id ? M.view.clF : { c: c.id, st: 'all', tag: '', r: 0, when: 'any' });
    const tags = [...new Set(c.items.flatMap((i) => i.tags || []))];
    const dateOf = (i) => i.finished || i.started || i.added || '';
    const list = order(c.items).filter((i) => (F.st === 'all' || i.status === F.st) && (!F.tag || (i.tags || []).includes(F.tag)) && (!F.r || i.rating >= F.r) && (F.when === 'any' || (F.when === 'month' ? dateOf(i).startsWith('2026-12') : dateOf(i).startsWith(F.when))));
    const cnt = (k) => c.items.filter((i) => i.status === k).length;
    const whenL = { any: 'Any time', month: 'This month', 2026: '2026', 2025: '2025' }[F.when];
    const stL = F.st === 'all' ? 'All' : lab(c, F.st), active = (F.when !== 'any') + (F.r > 0) + !!F.tag;
    const pill = (k, label, val, on) => `<button class="${cx('cl-pill', on && 'on')}" data-sheet="cl-filter" data-col="${c.id}" data-k="${k}">${label ? `<span>${label}</span>` : ''}<b>${esc(val)}</b>${U.icon('chev', 12)}</button>`;
    const filters = ctx.isPhone
      ? `<div class="cl-pills">${pill('all', 'Filter', active ? `${stL} +${active}` : stL, F.st !== 'all' || active)}</div>`
      : `<div class="cl-pills">${pill('st', 'Status', stL, F.st !== 'all')}${pill('when', '', whenL, F.when !== 'any')}${pill('r', '', F.r ? `★ ${F.r}${F.r < 5 ? '+' : ''}` : 'Any rating', F.r > 0)}${tags.length ? pill('tag', '', F.tag ? '#' + F.tag : 'Tags', !!F.tag) : ''}${F.st !== 'all' || active ? `<button class="btn btn-link btn-sm" data-action="cl.fclear">Clear</button>` : ''}</div>`;
    const cover = (it) => c.style === 'card' || c.style === 'stamp' ? art(it, c.style) : `<button class="${cx('cl-fc', c.style === 'record' && 'sq', 's-' + it.status.replace(' ', '-')) + f(it)}" data-sheet="collection-item" data-id="${it.id}">${front(it, c.style === 'shelf' ? 'book' : c.style)}</button>`;
    const grid = list.length ? `<div class="${cx('cl-lib', 'lib-' + c.style)}">${list.map((it, i) => `<div class="${cx('cl-li', ctx.fresh && 'rise')}" style="${ctx.fresh ? `animation-delay:${(i * 0.04).toFixed(2)}s` : ''}">${cover(it)}<span class="cl-lt">${esc(it.title)}</span><span class="cl-lm">${esc(it.by)}</span><span class="cl-ls">${U.chip(lab(c, it.status))}${it.rating ? stars(it.rating) : ''}</span></div>`).join('')}</div>` : `<div class="ph" style="padding:44px"><h2 class="ttl">Nothing matches</h2><p>Try another filter.</p>${U.btn('Clear filters', { action: 'cl.fclear', kind: 'ghost' })}</div>`;
    return `<div class="lb lb-col">${U.pageHead(ctx, { back: true, title: esc(c.title), actions: U.btn('Edit', { sheet: 'collection-edit', data: { col: c.id }, kind: 'ghost', icon: 'pencil' }) + U.btn('Add', { sheet: 'collection-add', data: { col: c.id }, kind: 'dark', icon: 'plus' }), sub: `${list.length < c.items.length ? `${list.length} of ` : ''}${c.items.length} item${c.items.length === 1 ? '' : 's'}` })}${c.id === 'books' ? `<div class="cl-trk">${U.tracker('reading', ctx)}</div>` : c.id === 'shows' ? `<div class="cl-trk">${U.tracker('watching', ctx)}</div>` : ''}${filters}${grid}<div class="lb-foot"><button class="btn-danger" data-action="cl.delCol" data-col="${c.id}">Delete collection</button></div></div>`;
  }
  M.registerSheet('cl-filter', {
    size: 'sm',
    render(d) {
      const c = S().collections.find((x) => x.id === d.col) || S().collections[0], F = M.view.clF || { st: 'all', when: 'any', r: 0, tag: '' };
      const tags = [...new Set(c.items.flatMap((i) => i.tags || []))], cnt = (k) => c.items.filter((i) => i.status === k).length;
      const fchip = (on, label, data) => `<button class="${cx('chip', on && 'chip--on')}" data-action="cl.fs" ${U.data(data)}>${label}</button>`;
      const row = (k, title, html) => (d.k === 'all' || d.k === k ? `<div class="cl-fr"><span class="k">${title}</span><div class="nb-chips">${html}</div></div>` : '');
      return `<h2 class="ttl sheet-title">Filter ${esc(c.title)}</h2><div class="cl-fsheet">${row('st', 'Status', fchip(F.st === 'all', `All ${c.items.length}`, { k: 'st', v: 'all' }) + kindOf(c).st.map(([id, l]) => fchip(F.st === id, `${esc(l)} ${cnt(id)}`, { k: 'st', v: id })).join(''))}${row('when', 'When', [['any', 'Any time'], ['month', 'This month'], ['2026', '2026'], ['2025', '2025']].map(([v, l]) => fchip(F.when === v, l, { k: 'when', v })).join(''))}${row('r', 'Rating', [[0, 'Any'], [4, '★ 4+'], [5, '★ 5']].map(([v, l]) => fchip(F.r === v, l, { k: 'r', v })).join(''))}${tags.length ? row('tag', 'Tags', tags.map((t) => fchip(F.tag === t, '#' + esc(t), { k: 'tag', v: t })).join('')) : ''}</div><div class="sheet-acts"><button class="btn btn-dark" data-close-sheet>Show results</button>${U.btn('Clear', { action: 'cl.fclear', kind: 'link' })}</div>`;
    }
  });
  M.action('cl.fs', (d) => { M.act('cl.f', d); M.renderSheet(); });
  M.action('cl.page', (d) => { M.view.clPage = +d.to; M.store.set({}); });
  M.action('cl.f', (d) => { const F = M.view.clF; F[d.k] = d.k === 'r' ? +d.v : d.k === 'tag' && F.tag === d.v ? '' : d.v; M.view.fresh = true; M.render(false); });
  M.action('cl.fclear', () => { const F = M.view.clF; Object.assign(F, { st: 'all', tag: '', r: 0, when: 'any' }); M.store.set({}); M.renderSheet(); });

  /* ---------------- item sheet */
  M.registerSheet('collection-item', {
    size: 'md',
    render(d, ctx) {
      const s = S(); syncPlaces(s); const it = U.findItem(s, d.id); if (!it) return '<h2 class="ttl sheet-title">Not found</h2>';
      const c = colOf(it.id), K = kindOf(c), just = M.flashed('fin:' + it.id), fin = it.status === 'finished', st = fitStatus(c, it.status);
      const flab = lab(c, 'finished');
      const dates = [['Added', it.added], K.st.some(([id]) => id === 'in progress') ? ['Started', it.started] : null, [flab, it.finished]].filter((x) => x && x[1]).map(([k, v]) => `<span><small class="k">${esc(k)}</small>${X.fmtShort(v)}</span>`).join('');
      const tagEd = M.view.clTag === it.id;
      const big = `<span class="ci-art cia-${c.style}">${X.bigCover(it, c)}</span>`;
      const onPage = ctx.path === '/library/collection' && (ctx.params.id || '') === c.id;
      const made = K.count ? `<div class="ci-r"><span class="k">Made</span><span class="ci-made"><b class="num">${it.made || 0}</b> time${it.made === 1 ? '' : 's'}<button class="chip" data-action="cl.made" data-id="${it.id}">${U.icon('plus', 11)}once more</button></span></div>` : '';
      return `<div class="ci ${just ? 'ci-just' : ''}"><div class="ci-cover"><span class="ci-lift">${big}</span>${fin && c.style !== 'stamp' ? `<span class="ci-stamp ${just ? 'slam' : ''}">${esc(flab)}<br><b>${X.fmtShort(it.finished || '2026-12-17')}</b></span>` : ''}${just ? U.confetti() : ''}</div>
<div class="ci-b"><div class="k">${esc(c.title)}</div>${M.view.ciEdit === it.id ? `<form data-submit="cl.details" class="ci-edf"><input type="hidden" name="id" value="${it.id}"/><input name="title" class="add-in" value="${esc(it.title)}" placeholder="Title" autocomplete="off"/><input name="by" class="add-in" value="${esc(it.by || '')}" placeholder="${c.style === 'shelf' ? 'Author' : c.style === 'stamp' ? 'Where' : 'Details'}" autocomplete="off"/><div class="ci-r"><span class="k">In</span><div class="nb-chips">${S().collections.map((x) => `<button type="button" class="${cx('chip', x === c && 'chip--on')}" data-action="cl.move" data-id="${it.id}" data-col="${x.id}">${esc(x.title)}</button>`).join('')}</div></div>${K.st.some(([id]) => id === 'in progress') ? `<div class="ci-r ci-dr"><span class="k">Started</span>${U.datePicker('ciS', { none: 'Not started', quick: false, past: true })}</div>` : ''}${it.status === 'finished' ? `<div class="ci-r ci-dr"><span class="k">${esc(lab(c, 'finished'))}</span>${U.datePicker('ciF', { none: false, quick: false, past: true })}</div>` : ''}<div class="ci-edacts"><button class="btn btn-sm btn-dark">Save</button><button type="button" class="btn btn-sm btn-ghost" data-action="cl.edit" data-id="">Cancel</button></div></form>` : `<h2 class="ttl sheet-title ci-ttl">${esc(it.title)}<button class="nt-ed" data-action="cl.edit" data-id="${it.id}" aria-label="Edit details">${U.icon('pencil', 14)}</button></h2>${it.by ? `<p class="sheet-sub">${esc(it.by)}</p>` : ''}`}
<div class="${cx('ci-stat', K.st.length === 2 && 'two')}">${K.st.map(([id, l]) => `<button class="${cx('ci-s', st === id && 'on')}" data-action="cl.status" data-id="${it.id}" data-v="${id}">${esc(l)}</button>`).join('')}</div>
${K.rate ? `<div class="ci-r"><span class="k">Rating</span>${stars(it.rating, { action: 'cl.rate', id: it.id, big: true })}</div>` : ''}${made}
<div class="ci-r"><span class="k">Tags</span><div class="nb-chips">${(it.tags || []).map((t) => `<button class="chip" data-action="cl.untag" data-id="${it.id}" data-t="${esc(t)}" aria-label="Remove tag ${esc(t)}">#${esc(t)} ×</button>`).join('')}${tagEd ? `<form data-submit="cl.tag" class="ci-tagf"><input name="t" placeholder="tag" autofocus autocomplete="off"/><input type="hidden" name="id" value="${it.id}"/></form>` : `<button class="chip" data-action="cl.tagEd" data-id="${it.id}">${U.icon('plus', 11)}tag</button>`}</div></div>
<textarea class="ci-note" rows="2" placeholder="a note…" data-input="cl.note" data-id="${it.id}">${esc(it.note || '')}</textarea>
${dates ? `<div class="ci-dates">${dates}</div>` : ''}</div></div>
<div class="sheet-acts">${fin || K.st.length < 3 ? '' : U.btn(K.act, { action: 'cl.finish', data: { id: it.id }, kind: 'dark', icon: 'check' })}${onPage ? '' : U.btn('All ' + c.title.toLowerCase(), { route: '/library/collection', data: { pId: c.id }, kind: 'ghost' })}<button class="btn-danger ci-rm" data-action="cl.remove" data-id="${it.id}">Remove</button></div>`;
    }
  });
  M.action('cl.edit', (d) => { M.view.ciEdit = d.id || null; const it0 = d.id && U.findItem(S(), d.id); if (it0 && M.pvReset) { const seed = (v) => ({ value: v || null, month: (v || '2026-12-17').slice(0, 7) + '-01', open: false, text: '', err: false }); M.pvReset('ciS', seed(it0.started)); M.pvReset('ciF', seed(it0.finished || '2026-12-17')); } M.renderSheet(); setTimeout(() => { const i = document.querySelector('.ci-edf input[name=title]'); if (i) i.focus(); }, 40); });
  M.action('cl.details', (d) => { const it = U.findItem(S(), d.id), t = (d.title || '').trim(); if (!t) { const i = document.querySelector('.ci-edf input[name=title]'); if (i) i.classList.add('invalid'); return; } const was = { title: it.title, by: it.by, started: it.started, finished: it.finished }; M.view.ciEdit = null; M.store.set(() => { it.title = t; it.by = (d.by || '').trim(); if (M.view.pv && M.view.pv.ciS && document.querySelector('[data-pk="ciS"]')) it.started = M.pvValue('ciS') || null; if (it.status === 'finished' && M.view.pv && M.view.pv.ciF) it.finished = M.pvValue('ciF') || it.finished; }); M.renderSheet(); M.toast('Saved', () => M.store.set(() => Object.assign(it, was))); });
  M.action('cl.move', (d) => { const s = S(), it = U.findItem(s, d.id), from = colOf(d.id), to = s.collections.find((x) => x.id === d.col); if (!to || to === from) return; const i = from.items.indexOf(it), was = it.status; M.store.set(() => { from.items.splice(i, 1); to.items.unshift(it); it.status = fitStatus(to, it.status); }); M.renderSheet(); M.toast(`Moved to ${to.title}`, () => M.store.set(() => { to.items = to.items.filter((x) => x !== it); from.items.splice(i, 0, it); it.status = was; })); });
  M.action('cl.made', (d) => { const it = U.findItem(S(), d.id); it.made = (it.made || 0) + 1; M.flash('cl:' + it.id); M.store.set({}); M.renderSheet(); });
  const setStatus = (it, v) => { it.manual = true; const was = { status: it.status, finished: it.finished, started: it.started }; it.status = v; if (v === 'finished') it.finished = '2026-12-17'; if (v === 'in progress' && !it.started) it.started = '2026-12-17'; if (v !== 'finished') it.finished = was.status === 'finished' && v !== 'finished' ? null : it.finished; return was; };
  M.action('cl.finish', (d) => {
    const it = U.findItem(S(), d.id), c = colOf(it.id); M.flash('fin:' + it.id); M.flash('cl:' + it.id); const was = setStatus(it, 'finished'); if (kindOf(c).count) it.made = (it.made || 0) + 1; M.store.set({}); M.renderSheet();
    M.toast(`${it.title} · ${lab(c, 'finished').toLowerCase()}`, () => { Object.assign(it, was); M.store.set({}); M.renderSheet(); });
  });
  M.action('cl.status', (d) => { const it = U.findItem(S(), d.id); if (d.v === 'finished') { M.act('cl.finish', d); return; } const was = setStatus(it, d.v); M.flash('cl:' + it.id); M.store.set({}); M.renderSheet(); M.toast(lab(colOf(it.id), d.v), () => { Object.assign(it, was); M.store.set({}); M.renderSheet(); }); });
  M.action('cl.remove', (d) => {
    const it = U.findItem(S(), d.id), c = colOf(d.id);
    M.confirmDanger({ title: `Remove ${it.title}?`, body: `It leaves ${c.title}, with its rating, tags and note.`, label: 'Remove', onConfirm: () => {
      const i = c.items.indexOf(it); const un = X.toTrash(it, null, i, 'item', c.items); M.store.set(() => { c.items.splice(i, 1); }); M.sheet.close();
      M.toast(`Removed from ${c.title}`, () => { un(); M.store.set(() => { c.items.splice(i, 0, it); }); });
    } });
  });
  M.action('cl.rate', (d) => { const it = U.findItem(S(), d.id); it.rating = it.rating === +d.r ? 0 : +d.r; M.store.set({}); M.renderSheet(); });
  M.action('cl.tagEd', (d) => { M.view.clTag = d.id; M.renderSheet(); setTimeout(() => { const i = document.querySelector('.ci-tagf input'); if (i) i.focus(); }, 30); });
  M.action('cl.tag', (d) => { const it = U.findItem(S(), d.id), t = (d.t || '').trim().replace(/^#/, '').toLowerCase(); M.view.clTag = null; if (t && !it.tags.includes(t)) it.tags.push(t); M.store.set({}); M.renderSheet(); });
  M.action('cl.untag', (d) => { const it = U.findItem(S(), d.id); it.tags = it.tags.filter((t) => t !== d.t); M.store.set({}); M.renderSheet(); });
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="cl.note"]'); if (!el) return; const it = U.findItem(S(), el.dataset.id); if (it) it.note = el.value; });

  /* ---------------- new and edit collection: name, style, statuses (any number, her words) */
  const SLUG = (x) => 'st-' + x.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') + '-' + M.uid().slice(0, 3);
  function draftFor(c) {
    if (!c) return { id: null, title: '', style: 'shelf', rows: [{ key: 'n1', label: 'Want to' }, { key: 'n2', label: 'Done' }] };
    return { id: c.id, title: c.title, style: c.style, rows: kindOf(c).st.map(([id, l]) => ({ key: id, label: l })) };
  }
  const styleGrid = (st) => {
    const demo = { id: 'demo', title: 'Your first one', by: '', status: 'in progress', cover: { g: '' } };
    return `<div class="cl-styles">${STYLES.map(([id, l]) => `<button type="button" class="${cx('cl-sty', st === id && 'on')}" data-action="cl.sty" data-id="${id}"><span class="cl-sty-p st-${id}">${id === 'shelf' ? `<span class="cl-shelf mini">${['#2F4A3A', '#6B2B2B', '#22304A', '#C38B2E'].map((c2, i) => `<i style="background:${c2};height:${34 + i * 5}px"></i>`).join('')}</span>` : art(Object.assign({}, demo, { id: 'demo-' + id }), id).replace(/^<button/, '<span').replace(/<\/button>$/, '</span>')}</span><span>${l}</span></button>`).join('')}</div>`;
  };
  const statusEditor = (D) => `<div class="cl-sted"><span class="k">Statuses</span>${D.rows.map((r, i) => `<div class="cl-strow" data-key="${esc(r.key)}"><span class="cl-stn">${i + 1}</span><input class="${cx('add-in', D.bad === i && 'invalid')}" data-input="cl.stl" data-i="${i}" value="${esc(r.label)}" placeholder="Status name" autocomplete="off"/><button type="button" class="nbt-b sm" data-action="cl.stmv" data-i="${i}" data-dir="-1" ${i ? '' : 'disabled'} aria-label="Move up">${U.icon('chev', 14).replace('<svg', '<svg style="transform:rotate(180deg)"')}</button><button type="button" class="nbt-b sm" data-action="cl.stmv" data-i="${i}" data-dir="1" ${i < D.rows.length - 1 ? '' : 'disabled'} aria-label="Move down">${U.icon('chev', 14)}</button><button type="button" class="nbt-b sm" data-action="cl.strm" data-i="${i}" ${D.rows.length > 2 ? '' : 'disabled'} aria-label="Remove status">${U.icon('close', 13)}</button></div>`).join('')}${D.rows.length < 6 ? `<button type="button" class="chip cl-stadd" data-action="cl.stadd">${U.icon('plus', 11)}status</button>` : ''}</div>`;
  function colSheet(edit) {
    return {
      size: 'md',
      render(d) {
        const c = edit ? S().collections.find((x) => x.id === d.col) : null;
        if (!M.view.clDraft || M.view.clDraft.for !== (edit ? d.col : 'new')) M.view.clDraft = Object.assign(draftFor(c), { for: edit ? d.col : 'new' });
        const D = M.view.clDraft;
        return `<h2 class="ttl sheet-title">${edit ? 'Edit collection' : 'New collection'}</h2><form data-submit="cl.saveCol" class="cl-newf"><input name="name" data-input="cl.name" class="${cx('add-in', D.badName && 'invalid')}" value="${esc(D.title)}" placeholder="Board games, plants, podcasts…" ${edit ? '' : 'autofocus'} autocomplete="off"/>${D.badName ? '<p class="v-hint">Give it a name</p>' : ''}
${styleGrid(D.style)}${statusEditor(D)}
<div class="sheet-acts"><button class="btn btn-dark">${edit ? 'Save' : 'Create'}</button><button type="button" class="btn btn-ghost" data-close-sheet>Cancel</button>${edit ? `<button type="button" class="btn-danger ci-rm" data-action="cl.delCol" data-col="${c.id}">Delete collection</button>` : ''}</div></form>`;
      }
    };
  }
  M.registerSheet('collection-new', Object.assign(colSheet(false), { init() { M.view.clDraft = null; } }));
  M.registerSheet('collection-edit', Object.assign(colSheet(true), { init() { M.view.clDraft = null; } }));
  document.addEventListener('input', (e) => {
    const D = M.view.clDraft; if (!D) return;
    const n = e.target.closest('[data-input="cl.name"]'); if (n) { D.title = n.value; if (D.badName && n.value.trim()) { D.badName = false; n.classList.remove('invalid'); const h = n.parentElement.querySelector('.v-hint'); if (h) h.remove(); } return; }
    const l = e.target.closest('[data-input="cl.stl"]'); if (l) D.rows[+l.dataset.i].label = l.value;
  });
  document.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.closest && e.target.closest('[data-input="cl.stl"]')) { e.preventDefault(); const f = e.target.closest('form'); if (f) f.requestSubmit(); } });
  M.action('cl.sty', (d) => { M.view.clDraft.style = d.id; M.renderSheet(); });
  M.action('cl.stadd', () => { const D = M.view.clDraft; D.rows.splice(D.rows.length - 1, 0, { key: 'n' + M.uid(), label: '' }); M.renderSheet(); setTimeout(() => { const i = document.querySelectorAll('[data-input="cl.stl"]'); if (i[D.rows.length - 2]) i[D.rows.length - 2].focus(); }, 40); });
  M.action('cl.strm', (d) => { const D = M.view.clDraft; if (D.rows.length > 2) D.rows.splice(+d.i, 1); M.renderSheet(); });
  M.action('cl.stmv', (d) => { const D = M.view.clDraft, i = +d.i, j = i + +d.dir; if (j < 0 || j >= D.rows.length) return; [D.rows[i], D.rows[j]] = [D.rows[j], D.rows[i]]; M.renderSheet(); });
  M.action('cl.saveCol', (d) => {
    const s = S(), D = M.view.clDraft, name = (d.name || D.title || '').trim();
    D.badName = !name; D.bad = D.rows.findIndex((r) => !r.label.trim()); if (D.bad < 0) D.bad = null;
    if (D.badName || D.bad != null) { M.renderSheet(); return; }
    /* keep each status's identity; a new list still needs a start and an end */
    const SEM = ['want to', 'in progress', 'finished', 'dropped'];
    const ids = D.rows.map((r) => (SEM.includes(r.key) || r.key.startsWith('st-') ? r.key : null));
    if (!ids.includes('want to')) ids[0] = 'want to';
    if (!ids.includes('finished')) { const j = ids.length - 1; ids[j] = 'finished'; }
    D.rows.forEach((r, i) => { if (!ids[i]) ids[i] = !ids.includes('in progress') ? 'in progress' : SLUG(r.label); });
    const statuses = D.rows.map((r, i) => ({ id: ids[i], label: r.label.trim() }));
    const map = {}; D.rows.forEach((r, i) => { map[r.key] = statuses[i].id; });
    if (!D.id) {
      const id = 'col-' + M.uid(); s.collections.push({ id, title: name, style: D.style, statuses, items: [] }); M.view.clDraft = null; M.sheet.close(); M.route('/library/collection', { id });
      M.toast(`${name} created`, () => { s.collections = s.collections.filter((c) => c.id !== id); M.route('/library/collections'); });
      return;
    }
    const c = s.collections.find((x) => x.id === D.id), was = { title: c.title, style: c.style, statuses: c.statuses, items: c.items.map((it) => [it, it.status]) };
    M.store.set(() => { c.title = name; c.style = D.style; c.statuses = statuses; c.items.forEach((it) => { it.status = map[it.status] || 'want to'; }); });
    M.view.clDraft = null; M.sheet.close();
    M.toast('Collection saved', () => M.store.set(() => { Object.assign(c, { title: was.title, style: was.style, statuses: was.statuses }); if (!was.statuses) delete c.statuses; was.items.forEach(([it, st]) => { it.status = st; }); }));
  });
  M.action('cl.delCol', (d) => {
    const s = S(), c = s.collections.find((x) => x.id === d.col);
    M.confirmDanger({ title: `Delete ${c.title}?`, body: `${c.items.length} item${c.items.length === 1 ? '' : 's'} go to Trash with it.`, label: 'Delete', onConfirm: () => {
      const i = s.collections.indexOf(c); s.collections.splice(i, 1); const un = X.toTrash(c, 'collections', i, 'collection');
      M.view.clDraft = null; M.sheet.close(); M.route('/library/collections');
      M.toast(`${c.title} deleted`, () => { un(); s.collections.splice(i, 0, c); M.route('/library/collection', { id: c.id }); });
    } });
  });

  /* ---------------- add to a collection: search cover sources or take a photo */
  const SRC = { shelf: 'Open Library', poster: 'TMDB', box: 'IGDB', record: 'MusicBrainz', card: 'your recipes', stamp: 'Apple Maps' };
  const GR = ['linear-gradient(160deg,#2B3A55,#6C86B5 60%,#E4ECF6)', 'linear-gradient(160deg,#5A2A1E,#C26A44 60%,#F7D8B0)', 'linear-gradient(160deg,#21402F,#5E9A72 60%,#E2F0D8)', 'linear-gradient(160deg,#3E2A55,#8F6BC0 60%,#EDE2FA)'];
  /* a believable catalog search: title, creator, year and a cover, from the source for that kind */
  const FIRST = ['Susanna', 'Ama', 'Daniel', 'Leila', 'Tomás', 'Hana', 'Kwame', 'Iris', 'Mateo', 'Nadia'], LAST = ['Clarke', 'Mensah', 'Okoye', 'Rahimi', 'Ferreira', 'Sato', 'Boateng', 'Lindqvist', 'Moreau', 'Achebe'];
  const titleCase = (q) => q.replace(/\b\w/g, (m) => m.toUpperCase());
  function searchRes(c, q) {
    if (!q) return [];
    const k = BY_STYLE[c.style] || c.id, h = hash(q), T = titleCase(q);
    const who = (i) => `${FIRST[(h + i * 3) % 10]} ${LAST[(h + i * 7) % 10]}`;
    const year = (i) => 2026 - ((h + i * 5) % 22);
    const meta = (i) => k === 'books' ? `${who(i)} · ${year(i)}` : k === 'shows' ? `${year(i)} · ${1 + ((h + i) % 4)} season${(h + i) % 4 ? 's' : ''}` : k === 'films' ? `${year(i)} · dir. ${who(i)}` : k === 'games' ? `${['Switch', 'PC', 'PS5'][(h + i) % 3]} · ${year(i)}` : k === 'records' ? `${who(i)} · ${year(i)}` : k === 'places' ? ['Oakland', 'San Francisco', 'Berkeley'][(h + i) % 3] : `${15 + ((h + i) % 6) * 10} min`;
    /* invented titles only: the prototype never pairs a real title with made-up details */
    const CAT = { books: ['The Cartographer\u2019s Daughter', 'Night Ferry to Accra', 'A House of Small Weather', 'The Lantern Orchard', 'Salt and Paper', 'The Quiet Coast', 'Halfway to Blue', 'The Glass Archive'], shows: ['The Harbour Club', 'Night Shift Kitchen', 'Little Islands'], films: ['The Last Ferry', 'Paper Summer', 'Under Copper Skies'], games: ['Moss Kingdom', 'Signal Garden', 'Tidewalker'], records: ['Velvet Hour', 'Coastline', 'Late Bloom'], places: ['The Linden Room', 'Harbor Hall', 'The Yard'], recipes: ['Peanut stew', 'Kelewele', 'Green shakshuka'] }[k] || ['Untitled one', 'Another one', 'One more'];
    const ql = q.toLowerCase(), hit = CAT.filter((t) => t.toLowerCase().includes(ql)), rest = CAT.filter((t) => !hit.includes(t)).sort((a, b) => hash(a + q) - hash(b + q));
    const titles = hit.concat(rest).slice(0, 3);
    return titles.map((t, i) => ({ id: 'q' + h + i, title: t, by: meta(i), creator: k === 'books' || k === 'records' ? who(i) : '', cover: { g: '' } }));
  }
  M.registerSheet('collection-add', {
    size: 'md',
    render(d, ctx) {
      const c = S().collections.find((x) => x.id === d.col) || S().collections[0], q = (M.view.clQ || '').trim(), res = searchRes(c, q);
      const st = c.style === 'shelf' ? 'book' : c.style;
      return `<h2 class="ttl sheet-title">Add to ${esc(c.title)}</h2>
<label class="lb-search">${U.icon('search', 17)}<input data-input="cl.q" placeholder="Title${BY_STYLE[c.style] === 'books' || BY_STYLE[c.style] === 'records' ? ' or author' : ''}" value="${esc(M.view.clQ || '')}" autofocus autocomplete="off"/></label>
${res.length ? `<div class="cl-res">${res.map((r, i) => `<div class="cl-r"><span class="${cx('cl-rc', 'rc-' + c.style)}">${c.style === 'card' || c.style === 'stamp' ? '' : front(r, st)}</span><span class="cl-rb"><b>${esc(r.title)}</b><small>${esc(r.by)}</small></span><button class="btn btn-sm btn-soft" data-action="cl.add" data-col="${c.id}" data-i="${i}">Add</button></div>`).join('')}</div>` : ''}
<div class="sheet-acts">${U.btn('Take a photo', { action: 'cl.photo', data: { col: c.id }, kind: 'ghost', icon: 'camera' })}<button class="btn btn-link" data-close-sheet>Cancel</button></div>`;
    }
  });
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="cl.q"]'); if (!el) return; M.view.clQ = el.value; const p = el.selectionStart; M.renderSheet(); const i = document.querySelector('[data-input="cl.q"]'); if (i) { i.focus(); i.setSelectionRange(p, p); } });
  /* add, then ask the status on the item itself */
  const addItem = (col, r) => { const s = S(), c = s.collections.find((x) => x.id === col), id = 'ci-' + M.uid(); const it = { id, title: r.title, by: r.by || '', status: 'want to', rating: 0, tags: [], note: '', added: '2026-12-17', cover: { g: '' } }; c.items.unshift(it); M.flash('cl:' + id); M.view.clQ = ''; M.store.set({}); M.sheet.open('collection-item', { id }); M.toast(`Added to ${c.title}`, () => { M.sheet.close(); M.store.set(() => { c.items = c.items.filter((x) => x.id !== id); }); }); };
  M.action('cl.add', (d) => { const c = S().collections.find((x) => x.id === d.col), r = searchRes(c, (M.view.clQ || '').trim())[+d.i]; if (r) addItem(d.col, r); });
  M.action('cl.photo', (d) => addItem(d.col, { title: 'Untitled', by: '' }));

  M.register('/library/collections', { title: 'Collections', ownTabs: true, render: collectionsPage });
  M.register('/library/collection', { title: 'Collection', ownTabs: true, render: collectionPage });
})(window.Mira);

/* ================================================================ Library part 5: People */
(function (M) {
  'use strict';
  const U = M.ui, esc = M.esc, cx = M.cx, S = () => M.store.state, X = M.LIB;
  const av = (p, cls) => `<span class="${cx('pp-av', cls)}">${p.photo ? `<i style="background:${p.photo}"></i>` : X.initials(p.name)}</span>`;
  /** everything that mentions a person, from the structure */
  function mentions(s, p) {
    const n = p.name.toLowerCase(), has = (t) => (t || '').toLowerCase().includes(n), tied = (x) => x.person === p.id || (x.people || []).includes(p.id);
    const C = s.cal || {}, fmtD = (iso) => new Date(iso + 'T12:00').toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' });
    const tasks = s.tasks.concat(s.anytime, s.calTasks || [], (C.tasks || []).filter((x) => x.h == null)).filter((t) => tied(t) || has(t.title));
    const notes = s.notes.filter((x) => tied(x) || has(x.title) || (x.lines || []).some(has));
    const events = s.schedule.filter((x) => tied(x) || has(x.title)).map((x) => ({ when: 'Today ' + M.fmtH(x.h, true), t: x.title }))
      .concat((C.events || []).concat((C.tasks || []).filter((x) => x.h != null)).filter((x) => x.date && x.date !== '2026-12-17' && (tied(x) || has(x.title))).map((x) => ({ when: fmtD(x.date) + (x.h != null ? ' · ' + M.fmtH(x.h, true) : ''), t: x.title }))).concat(s.week.flatMap((w) => w.items.filter((x) => has(x.t)).map((x) => ({ when: `${w.day} ${w.date} · ${M.fmtH(x.h, true)}`, t: x.t }))));
    if (p.id === 'maria') events.push({ when: 'Aug 22, 2027', t: 'maria\u2019s wedding' });
    const lines = X.pagesSorted(s).flatMap((pg) => pg.lines.filter((l) => has(l.t)).map((l) => ({ pg, t: l.t })));
    const projects = s.projects.filter((pr) => tasks.some((t) => t.project === pr.id) || notes.some((x) => x.project === pr.id));
    return { tasks, notes, events, lines, projects, n: tasks.length + notes.length + events.length + lines.length };
  }
  function leaf(p, big) { const [m, d] = (p.birthday || '').split(' '), n = X.daysUntil(p.birthday); return `<span class="${cx('pp-leaf', big && 'big', n != null && n <= 30 && 'soon')}"><small>${esc(m || '—')}</small><b>${esc(d || '')}</b></span>`; }
  function peoplePage(ctx) {
    const s = ctx.state, bd = s.people.filter((p) => p.birthday).map((p) => [p, X.daysUntil(p.birthday)]).sort((a, b) => a[1] - b[1]);
    const head = `${X.head(ctx, { sub: `${s.people.length} people`, actions: `${U.btn(ctx.isPhone ? 'Contacts' : 'Pick from Contacts', { sheet: 'contacts', kind: 'ghost', icon: 'book' })}${U.btn(ctx.isPhone ? 'Add' : 'Add person', { sheet: 'person', data: { id: '' }, kind: 'dark', icon: 'plus' })}` })}`;
    const C = 2 * Math.PI * 30;
    const bdays = `<section class="pp-bd"><h2 class="k">Birthdays coming up</h2><div class="pp-bdrow">${bd.slice(0, ctx.isPhone ? 3 : 5).map(([p, n], i) => { const pct = Math.max(0.04, 1 - n / 120), soon = n <= 30; const gift = s.anytime.find((a) => a.title.includes(p.name.toLowerCase()) && !a.done); return `<button class="${cx('pp-bc', soon && 'soon', ctx.fresh && 'rise')}" style="${ctx.fresh ? `animation-delay:${i * 0.07}s` : ''}" data-route="/library/person" data-p-id="${p.id}"><span class="pp-ring"><svg width="74" height="74" viewBox="0 0 74 74" aria-hidden="true"><circle cx="37" cy="37" r="30" class="pp-rt"/><circle cx="37" cy="37" r="30" class="pp-rf ${ctx.fresh ? 'grow' : ''}" stroke-dasharray="${(pct * C).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 37 37)"/></svg>${av(p)}</span><span class="pp-bn ttl">${esc(p.name)}</span><span class="pp-bw">${esc(p.birthday)} · <b>in ${n} days</b></span>${soon && gift ? U.pencil(gift.title + ' is in Anytime', { size: 16 }) : ''}</button>`; }).join('')}</div></section>`;
    const all = `<section class="card pp-all">${U.head('Everyone', `${s.people.length}`, '')}<div class="pp-list">${s.people.map((p) => { const m = mentions(s, p); return `<button class="pp-row" data-route="/library/person" data-p-id="${p.id}">${av(p)}<span class="pp-rb"><b>${esc(p.name)}</b><small>${esc(p.about || '')}</small></span><span class="pp-rm">${m.n} mention${m.n === 1 ? '' : 's'}</span>${leaf(p)}</button>`; }).join('')}</div></section>`;
    return `<div class="lb lb-people">${head}${bdays}${all}</div>`;
  }
  function personPage(ctx) {
    const s = ctx.state, p = s.people.find((x) => x.id === ctx.params.id) || s.people[0], m = mentions(s, p), n = X.daysUntil(p.birthday);
    const tab = M.view.ppTab || 'tasks';
    const sec = {
      tasks: `<section class="card pp-sec">${U.head('Tasks', m.tasks.length + '', U.btn('+ Task', { action: 'pp.task', data: { name: p.name.toLowerCase() }, kind: 'link' }))}<div class="tlist">${m.tasks.map((t) => U.taskRow(t, ctx)).join('')}</div></section>`,
      notes: `<section class="card pp-sec">${U.head('Notes', m.notes.length + '')}${m.notes.map((x) => `<button class="nt-row" data-route="/library/note" data-p-id="${x.id}"><span class="nt-rt">${esc(x.title)}</span><span class="nt-rh hand">${esc(X.noteLines(x)[0])}</span><span class="nt-rm">${esc(x.date)}</span></button>`).join('')}</section>`,
      events: `<section class="card pp-sec">${U.head('Events', m.events.length + '')}${m.events.map((e) => `<div class="pp-ev">${U.glyph('event', 10)}<span class="trow-title">${esc(e.t)}</span><span class="meta">${esc(e.when)}</span></div>`).join('')}</section>`,
      pages: `<section class="card pp-sec pp-ink">${U.head('In your notebook', m.lines.length + '')}${m.lines.slice(0, 5).map((l) => { const at = l.t.toLowerCase().indexOf(p.name.toLowerCase()); return `<button class="ov-hit" data-route="/notebook" data-p-id="${l.pg.id}" data-p-q="${esc(p.name.toLowerCase())}"><span class="hand">${esc(l.t.slice(0, at))}<mark>${esc(l.t.slice(at, at + p.name.length))}</mark>${esc(l.t.slice(at + p.name.length))}</span><span class="meta">${X.fmtShort(l.pg.at)} →</span></button>`; }).join('')}</section>`
    };
    const hero = `<header class="pp-hero ${ctx.fresh ? 'rise' : ''}">${av(p, 'xl')}<div class="pp-hb"><h1 class="ttl lb-title">${esc(p.name)}</h1><p class="pp-about">${esc(p.about || '+ add a few words')}</p><div class="pp-meta">${p.birthday ? `${leaf(p, true)}<span><b>Birthday ${esc(p.birthday)}</b><br><span class="meta">in ${n} days</span></span>` : `<button class="btn btn-ghost btn-sm" data-sheet="person" data-id="${p.id}">Add a birthday</button>`}${m.projects.map((pr) => `<button class="chip" data-route="/vision/project" data-p-id="${pr.id}">${esc(pr.title)}</button>`).join('')}</div></div><div class="pp-ha">${U.btn('Edit', { sheet: 'person', data: { id: p.id }, kind: 'ghost', size: 'sm', icon: 'pencil' })}</div></header>`;
    const hint = '', has = { notes: m.notes.length, events: m.events.length, pages: m.lines.length };
    const body = ctx.isPhone
      ? `${U.phoneTabs(ctx, [['tasks', 'Tasks'], ['notes', 'Notes'], ['events', 'Events'], ['pages', 'Pages']].filter(([k]) => k === 'tasks' || has[k]), has[tab] || tab === 'tasks' ? tab : 'tasks', { action: 'pp.tab' })}<div class="ph-sec">${sec[has[tab] || tab === 'tasks' ? tab : 'tasks']}</div>`
      : `<div class="pp-grid"><div class="col">${sec.tasks}${has.events ? sec.events : ''}</div><div class="col">${has.notes ? sec.notes : ''}${has.pages ? sec.pages : ''}</div></div>`;
    return `<div class="lb lb-person">${U.pageHead(ctx, { back: true })}${hero}${body}${hint}</div>`;
  }
  M.action('pp.tab', (d) => { M.view.ppTab = d.id; M.store.set({}); });
  M.action('pp.task', (d) => { M.view.addText = 'check in with ' + d.name + ' '; M.sheet.open('add', { kind: 'task' }); });

  /* ---------------- person editor */
  M.registerSheet('person', {
    size: 'sm', enter: 'pp.save',
    init() { M.view.ppD = null; },
    render(d) {
      const p = S().people.find((x) => x.id === d.id) || { name: '', about: '', birthday: '' };
      if (!M.view.ppD || M.view.ppD.for !== (p.id || 'new')) {
        const [bm, bd] = (p.birthday || ' ').split(' '), mi0 = X.MON.indexOf(bm);
        M.view.ppD = { for: p.id || 'new', name: p.name, about: p.about || '' };
        const v = mi0 < 0 ? null : (() => { const n = X.daysUntil(p.birthday), t = new Date(2026, 11, 17 + n); return `${t.getFullYear()}-${String(t.getMonth() + 1).padStart(2, '0')}-${String(t.getDate()).padStart(2, '0')}`; })();
        if (M.pvReset) M.pvReset('ppBd', { value: v, month: (v || '2026-12-17').slice(0, 7) + '-01', open: false, text: '', err: false });
      }
      const D = M.view.ppD;
      const picker = U.datePicker ? U.datePicker('ppBd', { none: 'No birthday', quick: false, past: true, noYear: true }) : '';
      return `<h2 class="ttl sheet-title">${p.id ? 'Edit ' + esc(p.name) : 'Add a person'}</h2><form data-submit="pp.save" class="pp-form"><input type="hidden" name="id" value="${esc(p.id || '')}"/>
<label><span class="k">Name</span><input name="name" data-input="pp.f" data-f="name" class="${cx('add-in', D.bad && 'invalid')}" value="${esc(D.name)}" autofocus autocomplete="off"/>${D.bad ? '<span class="v-hint">Add a name</span>' : ''}</label>
<div class="pp-bdpick"><span class="k">Birthday</span>${picker}</div>
<label><span class="k">About</span><input name="about" data-input="pp.f" data-f="about" class="add-in" value="${esc(D.about)}" placeholder="friend from church…" autocomplete="off"/></label>
<div class="sheet-acts"><button class="btn btn-dark">Save</button><button type="button" class="btn btn-ghost" data-close-sheet>Cancel</button>${p.id ? `<button type="button" class="btn-danger ci-rm" data-action="pp.del" data-id="${p.id}">Delete</button>` : U.btn('Pick from Contacts', { sheet: 'contacts', kind: 'ghost', icon: 'book' })}</div></form>`;
    }
  });
  document.addEventListener('input', (e) => { const el = e.target.closest('[data-input="pp.f"]'); if (el && M.view.ppD) M.view.ppD[el.dataset.f] = el.value; });
  M.action('pp.save', () => {
    const s = S(), D = M.view.ppD, name = (D.name || '').trim();
    if (!name) { D.bad = true; M.renderSheet(); return; }
    const iso = M.pvValue ? M.pvValue('ppBd') : null, bday = iso ? `${X.MON[+iso.slice(5, 7) - 1]} ${+iso.slice(8, 10)}` : '';
    let p = s.people.find((x) => x.id === D.for);
    M.view.ppD = null;
    if (p) { const was = { name: p.name, about: p.about, birthday: p.birthday }; Object.assign(p, { name, about: D.about, birthday: bday }); M.sheet.close(); M.store.set({}); M.toast('Saved', () => M.store.set(() => Object.assign(p, was))); return; }
    p = { id: 'pp-' + M.uid(), name, about: D.about, birthday: bday, src: 'typed' }; s.people.push(p); M.sheet.close(); M.route('/library/person', { id: p.id });
    M.toast(`${name} added`, () => { s.people = s.people.filter((x) => x !== p); M.route('/library/people'); });
  });
  M.action('pp.del', (d) => {
    const s = S(), p = s.people.find((x) => x.id === d.id);
    M.confirmDanger({ title: `Delete ${p.name}?`, body: 'Tasks and notes that mention them stay.', label: 'Delete', onConfirm: () => {
      const i = s.people.indexOf(p), un = X.toTrash(p, 'people', i, 'person'); s.people.splice(i, 1); M.view.ppD = null; M.sheet.close(); M.route('/library/people');
      M.toast(`${p.name} deleted`, () => { un(); s.people.splice(i, 0, p); M.route('/library/person', { id: p.id }); });
    } });
  });

  /* ---------------- Contacts birthday picker */
  const CONTACTS = [['Dami Adeyemi', 'Mar 12', 'linear-gradient(140deg,#C9B8A6,#8C7A6A)'], ['Priya Natarajan', 'May 30', 'linear-gradient(140deg,#D8C3B0,#9E806A)'], ['Jordan Lee', 'Jan 28', ''], ['Tasha Brooks', 'Feb 2', 'linear-gradient(140deg,#BFB3A8,#7E7066)'], ['Sam Okoro', 'Oct 7', ''], ['Elena Ruiz', 'Dec 29', '']];
  M.registerSheet('contacts', {
    size: 'sm',
    render() {
      const pick = (M.view.ppPick = M.view.ppPick || {}), have = S().people.map((p) => p.name), list = CONTACTS.filter(([n]) => !have.includes(n));
      const k = Object.values(pick).filter(Boolean).length;
      return `<h2 class="ttl sheet-title">Birthdays from Contacts</h2><div class="pp-cl">${list.map(([n, b, ph]) => `<button class="${cx('pp-c', pick[n] && 'on')}" data-action="pp.pick" data-n="${esc(n)}">${av({ name: n, photo: ph })}<span class="pp-rb"><b>${esc(n)}</b><small>${b} · in ${X.daysUntil(b)} days</small></span>${U.check(!!pick[n], { action: 'pp.pick', data: { n }, size: 22, asSpan: true })}</button>`).join('') || '<p class="nt-empty">All added.</p>'}</div><div class="sheet-acts"><button class="btn btn-dark" data-action="pp.import" ${k ? '' : 'disabled'}>Add ${k || ''} ${k === 1 ? 'birthday' : 'birthdays'}</button><button class="btn btn-link" data-close-sheet>Cancel</button></div>`;
    }
  });
  M.action('pp.pick', (d) => { M.view.ppPick[d.n] = !M.view.ppPick[d.n]; M.renderSheet(); });
  M.action('pp.import', () => {
    const s = S(), add = CONTACTS.filter(([n]) => M.view.ppPick[n]).map(([n, b, ph]) => ({ id: 'pp-' + M.uid(), name: n.split(' ')[0], about: '', birthday: b, photo: ph || null, src: 'Contacts' }));
    M.view.ppPick = {}; s.people.push(...add); M.sheet.close(); M.view.fresh = true; M.store.set({});
    M.toast(`${add.length} birthday${add.length === 1 ? '' : 's'} added`, () => M.store.set(() => { s.people = s.people.filter((p) => !add.includes(p)); }));
  });

  M.register('/library/people', {
    title: 'People', ownTabs: true, render: peoplePage,
    watch(ctx) { const s = ctx.state, [p, n] = s.people.filter((x) => x.birthday).map((x) => [x, X.daysUntil(x.birthday)]).sort((a, b) => a[1] - b[1])[0]; return `<div class="w-stack"><div class="w-card"><span class="w-k">Next birthday</span><span class="w-t">${esc(p.name)}</span><span class="w-s">${esc(p.birthday)} · in ${n} days</span></div></div>`; }
  });
  M.register('/library/person', { title: 'Person', ownTabs: true, render: personPage });
})(window.Mira);
