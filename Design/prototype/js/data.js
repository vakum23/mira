/* Mira prototype · mock data for Thursday Dec 17. Mira.seed(phase) builds the whole store.
   No money or body-weight data anywhere. No category colours: colour only means time or state. */
(function (M) {
  'use strict';

  /* Cover art: CSS gradients, drawn by M.ui.cover(). g = gradient, ink = title colour, motif = small accent */
  const C = (g, motif) => ({ g, motif: motif || '' });

  M.seed = function (phase) {
    const am = phase === 'am', mid = phase === 'mid', pm = phase === 'pm';
    return {
      date: { iso: '2026-12-17', weekday: 'Thursday', label: 'Thursday · December 17', short: 'Thu, Dec 17' },
      user: { name: 'Vera', monogram: 'V' },
      weather: am ? { t: 48, d: 'Fog until 10', icon: 'fog' } : mid ? { t: 57, d: 'Clear and bright', icon: 'sun' } : { t: 46, d: 'Clear night', icon: 'moon' },
      line: {
        am: 'Easy morning. Design review at 2.',
        mid: 'Walk at 5:30 closes your steps before bible study.',
        pm: 'Ch 7 is the last thing open. Lights out by 11 for 8 hours.'
      }[phase],

      /* ---------------- rituals */
      ritual: {
        started: !am, startedAt: '8:12', intention: am ? '' : 'protect the afternoon for design',
        closed: false, closeNote: '', dismissedStart: false
      },

      /* ---------------- schedule (today). kind: event | task | habit | routine. band = long background event */
      schedule: [
        { id: 's-morning', h: 7, d: 0.5, title: 'morning routine', sub: '4 steps', kind: 'routine', routine: 'r-morning' },
        { id: 's-work', h: 9, d: 8, title: 'work from home', sub: '9 to 5', kind: 'event', band: true },
        { id: 's-standup', h: 10, d: 0.5, title: 'team standup', sub: 'Zoom', kind: 'event', place: 'Zoom' },
        { id: 's-lunch', h: 12, d: 0.75, title: 'lunch', sub: 'anti-inflammatory', kind: 'habit' },
        { id: 's-review', h: 14, d: 1, title: 'design review', sub: 'service assistant', kind: 'event', project: 'p-mira' },
        { id: 's-sprint', h: 16, d: 0.5, title: 'sprint planning', sub: '', kind: 'event' },
        { id: 's-walk', h: 17.5, d: 0.5, title: 'walk', sub: 'toward 15k', kind: 'habit', session: 'h-steps', adds: 6000, done: pm },
        { id: 's-bible', h: 18.25, d: 1.25, title: 'bible study', sub: 'grace community', kind: 'event', place: 'Grace Community' },
        { id: 's-ch7', h: 20, d: 1, title: 'draft ch 7', sub: 'of all the stars', kind: 'task', project: 'p-stars', done: false },
        { id: 's-night', h: 22, d: 0.5, title: 'night routine', sub: '4 steps', kind: 'routine', routine: 'r-night' }
      ],
      /* Mira's pencil notes in the schedule margin, by hour */
      margin: {
        am: [{ h: 10, t: 'standup moved to Zoom' }, { h: 14, t: 'deck is in Library' }, { h: 17.5, t: 'petco on the way: cat food' }],
        mid: [{ h: 14.5, t: 'deck is in Library' }, { h: 17.45, t: 'petco: cat food' }, { h: 18.25, t: 'leave by 6:05' }],
        pm: [{ h: 20, t: '1,200 words last time' }, { h: 22, t: 'bed by 11 = 8 hours' }]
      }[phase],
      suggestions: am ? [{ id: 'sg-1', h: 11, d: 1, title: 'prep design review deck' }] : [],

      /* ---------------- tasks for today */
      tasks: [
        { id: 't-cat', title: 'cat food for nebula', chip: 'today', note: 'petco is on your walk', done: pm, doneAt: '5:48' },
        { id: 't-zoya', title: 'text zoya re: co-host', chip: '', person: 'zoya', person: 'zoya', done: !am, doneAt: '12:40' },
        { id: 't-venue', title: 'venue shortlist', chip: '', project: 'p-club', note: '3 saved in Library', done: pm, doneAt: '7:40' },
        { id: 't-dress', title: 'wedding guest dress', chip: 'from yesterday', done: false },
        { id: 't-log', title: 'mistakes log template', chip: 'due Fri', done: false }
      ],
      anytime: ['buy flight to bwi', 'confirm puerto rico airbnb', 'practice djing', 'return library book', 'restock sunscreen', 'back up phone photos', 'repot the monstera', 'gift for mom', 'renew renters insurance', 'new running shoes', 'book muay thai fight night', 'thank-you card for kemi']
        .map((t, i) => ({ id: 'a-' + i, title: t, done: false, project: t.includes('puerto') ? 'p-pr' : null })),

      /* ---------------- habits. rhythm: daily | weekly(n) | amount */
      habits: [
        { id: 'h-spanish', title: 'spanish lesson', rhythm: 'every day', streak: 23, doneToday: pm, week: [1, 1, 1, 1, 0, 0, 0], unit: 'day' },
        { id: 'h-vitamins', title: 'vitamins', rhythm: 'every morning', via: 'morning routine', doneToday: !am, streak: 41, week: [1, 1, 1, 1, 0, 0, 0] },
        { id: 'h-bible', title: 'bible study', rhythm: '3 times a week', target: 3, count: pm ? 2 : 1, doneToday: pm, week: [0, 1, 0, 0, 0, 0, 0] },
        { id: 'h-steps', title: 'walk 15k steps', rhythm: '15,000 a day', amount: 15000, source: 'Apple Health', auto: true },
        { id: 'h-reading', title: 'reading 20 pages', rhythm: '20 pages a day', amount: 20, source: 'reading tracker', auto: true }
      ],
      routines: [
        { id: 'r-morning', title: 'morning routine', at: '7:00 AM', steps: [{ t: 'make the bed', done: !am || true }, { t: 'vitamins', habit: 'h-vitamins', done: !am || true }, { t: 'glass of water', done: !am || true }, { t: 'ten minutes of bible', done: !am }] },
        { id: 'r-night', title: 'night routine', at: '10:00 PM', steps: [{ t: 'tidy the desk', done: false }, { t: 'skin care', done: false }, { t: 'lay out clothes', done: false }, { t: 'read in bed', done: false }] }
      ],

      /* ---------------- trackers (living widgets on Today) */
      trackers: {
        mood: am ? 'hopeful' : mid ? 'calm' : 'content',
        water: am ? 1 : mid ? 5 : 8, waterGoal: 8,
        steps: am ? 1240 : mid ? 9240 : 15420, stepsGoal: 15000, stepsBase: am ? 1240 : mid ? 9240 : 9420,
        sleep: { score: 82, h: '7h 12m', goal: '8h' },
        mindful: am ? 0 : mid ? 12 : 20, mindfulGoal: 20,
        reading: { item: 'c-salt', page: am ? 132 : mid ? 142 : 152, pages: 320, startPage: 132, yesterday: 24 },
        watching: { item: 'c-harbor', ep: am ? 4 : mid ? 4 : 5, eps: 8, next: 'The Lantern Keeper', len: 48 },
        countdown: { n: 15, of: 'New Year\u2019s Day' }
      },
      widgets: ['mood', 'water', 'steps', 'sleep', 'mindful', 'reading', 'watching', 'countdown'],

      /* ---------------- notebook pages (handwriting lines) */
      pages: [
        { id: 'pg-17', date: '2026-12-17', label: 'Thu, Dec 17', head: 'wfh, bible study tonight', parsed: mid || pm ? '2:04 PM' : null, lines: [
          { t: 'cat food for nebula!!', to: 'task · today', mark: 'petco is on your walk route, open till 9', item: 't-cat' },
          { t: 'text zoya re: co-host', to: 'task', mark: am ? '' : 'done at 12:40', done: !am, item: 't-zoya' },
          { t: 'venue shortlist, 3 max', to: 'task · social club', mark: '3 venues already saved in Library', item: 't-venue' },
          { t: 'walk at 5:30 \u2192 15k', to: 'habit · 5:30', mark: 'feeds your steps', item: 's-walk' },
          { t: 'draft ch 7 after dinner', to: '8:00 PM', mark: 'blocked 8 to 9', item: 's-ch7' },
          { t: 'wedding guest dress??', to: 'anytime', mark: '' },
          { t: 'feeling calm today', to: 'mood · calm', mark: '' },
          { t: 'bible study 6:15, bring the journal', to: 'event · 6:15', mark: 'leave by 6:05', item: 's-bible' }
        ] },
        { id: 'pg-16', date: '2026-12-16', label: 'Wed, Dec 16', head: 'office day', parsed: '9:40 PM', lines: [
          { t: 'wedding guest dress', to: 'task · today', mark: 'moved to Thursday' },
          { t: 'spanish \u2713', to: 'habit · day 22', mark: '' },
          { t: 'zoya might co-host the club??', to: 'note · social club', mark: 'ask her this week' },
          { t: 'ch 6 done!! 2,400 words', to: 'project · of all the stars', mark: '' },
          { t: 'tired. bed early', to: 'mood · tired', mark: '' }
        ] },
        { id: 'pg-15', date: '2026-12-15', label: 'Tue, Dec 15', head: 'sprint demo', parsed: '10:12 PM', lines: [
          { t: 'demo went well', to: 'note', mark: '' },
          { t: 'look at venues in oakland', to: 'task · social club', mark: '3 saved' },
          { t: 'mom bday jan 9 \u2192 gift', to: 'anytime', mark: 'birthday is in 3 weeks' },
          { t: 'idea: club book swap night', to: 'note · ideas', mark: '' }
        ] }
      ],

      /* ---------------- projects */
      projects: [
        { id: 'p-club', title: 'social club', why: 'a place for interest-based meetups, not partying', deadline: 'Mar 31', deadlineKind: 'hard', status: 'active', focus: true, next: 'venue shortlist',
          milestones: [{ t: 'name and concept', done: true }, { t: 'venue shortlist', done: false }, { t: 'first event', done: false }], tasks: ['t-venue', 't-zoya'], done: 6, total: 14 },
        { id: 'p-stars', title: 'Of All the Stars', why: 'finish the first draft', deadline: 'June', deadlineKind: 'soft', status: 'active', focus: true, next: 'draft ch 7',
          milestones: [{ t: 'chapters 1 to 6', done: true }, { t: 'chapters 7 to 12', done: false }, { t: 'first draft', done: false }], tasks: ['s-ch7'], done: 6, total: 24 },
        { id: 'p-pvl', title: 'Player vs. Love', why: 'romance draft, slow and steady', deadline: null, status: 'paused', focus: false, next: 'outline act two', milestones: [], tasks: [], done: 3, total: 12 },
        { id: 'p-pr', title: 'Puerto Rico trip', why: 'warm week in January', deadline: 'Jan 12', deadlineKind: 'hard', status: 'active', focus: true, next: 'confirm puerto rico airbnb', milestones: [{ t: 'flights', done: true }, { t: 'stay', done: false }, { t: 'packing list', done: false }], tasks: ['a-1'], done: 2, total: 6 },
        { id: 'p-mira', title: 'Mira app', why: 'the planner I actually want', deadline: null, status: 'active', focus: false, next: 'design review prep', milestones: [{ t: 'Today design', done: true }, { t: 'prototype', done: false }], tasks: [], done: 9, total: 20 }
      ],

      /* ---------------- collections */
      collections: [
        { id: 'books', title: 'Books', style: 'shelf', items: [
          { id: 'c-salt', title: 'The Salt Orchard', by: 'Ines Calloway', status: 'in progress', rating: 0, cover: C('linear-gradient(155deg,#2F7A66,#5DB88A 55%,#F2C6A0)') },
          { id: 'c-glass', title: 'A Glass of Rivers', by: 'Noor Ade', status: 'finished', rating: 4, cover: C('linear-gradient(160deg,#1F3A5F,#4F7FB0 60%,#C9E1F2)') },
          { id: 'c-ember', title: 'Ember Year', by: 'T. Okafor', status: 'want to', rating: 0, cover: C('linear-gradient(165deg,#7A2E1F,#D2643C 55%,#F7C98B)') },
          { id: 'c-quiet', title: 'Quiet Hours', by: 'Lena Moss', status: 'finished', rating: 5, cover: C('linear-gradient(160deg,#4A3F6B,#9B87C9 60%,#EADFF7)') }
        ] },
        { id: 'shows', title: 'Shows', style: 'poster', items: [
          { id: 'c-harbor', title: 'Harbor Lights', by: 'season 1', status: 'in progress', cover: C('linear-gradient(170deg,#2B2140,#6E3E6E 55%,#E8836F)', 'moon') },
          { id: 'c-north', title: 'North Field', by: 'season 2', status: 'want to', cover: C('linear-gradient(170deg,#21352B,#4E7A5A 55%,#D8C98A)') }
        ] },
        { id: 'films', title: 'Films', style: 'poster', items: [
          { id: 'c-paper', title: 'Paper Moons', by: '2025', status: 'finished', rating: 4, cover: C('linear-gradient(170deg,#1D1B33,#3D3A6B 60%,#B8A6E0)', 'moon') },
          { id: 'c-tide', title: 'Low Tide', by: '2026', status: 'want to', cover: C('linear-gradient(170deg,#0F3D4A,#2E8A95 60%,#F1D7A6)') }
        ] },
        { id: 'games', title: 'Games', style: 'box', items: [
          { id: 'c-lantern', title: 'Lanternfall', by: 'Switch', status: 'in progress', cover: C('linear-gradient(160deg,#3A2410,#B8742E 60%,#FFE1A8)', 'sun') }
        ] },
        { id: 'recipes', title: 'Recipes', style: 'card', items: [
          { id: 'c-jollof', title: 'Smoky jollof', by: '45 min', status: 'finished', cover: C('linear-gradient(160deg,#9A2E12,#E2683A 60%,#FFD08A)') },
          { id: 'c-bowl', title: 'Turmeric lentil bowl', by: '25 min', status: 'want to', cover: C('linear-gradient(160deg,#7A5A12,#D9A33A 60%,#FFF0B8)') }
        ] },
        { id: 'places', title: 'Places', style: 'stamp', items: [
          { id: 'c-loft', title: 'The Loft on 9th', by: 'venue · Oakland', status: 'want to', cover: C('linear-gradient(160deg,#5A4632,#A88F6A 60%,#F1E4CB)') },
          { id: 'c-garden', title: 'Garden Room', by: 'venue · SF', status: 'want to', cover: C('linear-gradient(160deg,#2F5A3A,#6FA07A 60%,#E1F0D8)') },
          { id: 'c-hall', title: 'Mercer Hall', by: 'venue · Berkeley', status: 'want to', cover: C('linear-gradient(160deg,#3A3352,#7A70A8 60%,#E4DFF5)') }
        ] }
      ],

      /* ---------------- notes, people, inbox */
      notes: [
        { id: 'n-1', title: 'Club book swap night', topic: 'Ideas', date: 'Dec 15', project: 'p-club', pinned: true, text: 'Everyone brings one book they loved and leaves with another.' },
        { id: 'n-2', title: 'Ch 7 beats', topic: 'Plans', date: 'Dec 14', project: 'p-stars', pinned: false, text: 'Arrival at the observatory. The protector lies. End on the second star.' },
        { id: 'n-3', title: 'What a good week feels like', topic: 'Reflections', date: 'Dec 13', pinned: false, text: 'Walks every day, one long writing night, phone off by 10.' },
        { id: 'n-4', title: 'Packing for Puerto Rico', topic: 'Lists', date: 'Dec 12', project: 'p-pr', pinned: false, text: 'sunscreen, linen shirt, snorkel, book' },
        { id: 'n-5', title: 'Zoya as co-host', topic: 'Things to remember', date: 'Dec 16', project: 'p-club', person: 'zoya', pinned: true, text: 'She has run supper clubs before. Ask about Thursdays.' }
      ],
      people: [
        { id: 'zoya', name: 'Zoya', about: 'friend · maybe co-hosting the club', birthday: 'Apr 3' },
        { id: 'maria', name: 'Maria', about: 'friend from work', birthday: 'Aug 21' },
        { id: 'mom', name: 'Mom', about: 'family', birthday: 'Jan 9' }
      ],
      inbox: [
        { id: 'i-1', text: 'dj class saturday?', guess: 'event · Sat 2 PM', source: 'notebook · Dec 16' },
        { id: 'i-2', text: 'nebula vet in january', guess: 'task · January', source: 'Watch · voice' }
      ],

      /* ---------------- calendar */
      week: [
        { day: 'Mon', date: 14, items: [{ h: 10, t: 'team standup' }, { h: 18, t: 'muay thai' }] },
        { day: 'Tue', date: 15, items: [{ h: 10, t: 'team standup' }, { h: 15, t: 'sprint demo' }] },
        { day: 'Wed', date: 16, items: [{ h: 9, t: 'office day' }, { h: 19, t: 'spanish class' }] },
        { day: 'Thu', date: 17, today: true, items: [{ h: 10, t: 'team standup' }, { h: 14, t: 'design review' }, { h: 18.25, t: 'bible study' }] },
        { day: 'Fri', date: 18, items: [{ h: 10, t: 'team standup' }, { h: 17, t: 'mistakes log due' }] },
        { day: 'Sat', date: 19, items: [{ h: 11, t: 'farmers market' }, { h: 20, t: 'kemi\u2019s dinner' }] },
        { day: 'Sun', date: 20, items: [{ h: 10, t: 'church' }, { h: 17, t: 'weekly reset' }] }
      ],
      month: [
        { d: 18, t: 'mistakes log template', kind: 'due' },
        { d: 24, t: 'christmas eve', kind: 'event' },
        { d: 31, t: 'year review', kind: 'event' }
      ],
      bigDates: [{ d: 'Jan 1', t: 'New Year\u2019s Day' }, { d: 'Jan 9', t: 'mom\u2019s birthday' }, { d: 'Jan 12', t: 'Puerto Rico' }, { d: 'Mar 31', t: 'social club opens' }],
      masterLists: [
        { id: 'ml-1', title: '2027 big things', lines: ['land in Ghana', 'first amateur Muay Thai fight', 'finish Of All the Stars', 'open the social club'] },
        { id: 'ml-2', title: 'places to go', lines: ['Lisbon', 'Puerto Rico', 'Accra', 'Kyoto'] },
        { id: 'ml-3', title: 'learn this year', lines: ['DJing', 'spanish to B1', 'film photography'] }
      ],
      pet: { name: 'nebula', kind: 'cat' }
    };
  };
})(window.Mira);
