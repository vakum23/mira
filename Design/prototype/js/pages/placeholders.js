/* Mira prototype · every page in the inventory exists. Pages not built yet render a tasteful placeholder.
   Other agents replace these by calling Mira.register(path, {...}) again in their own file, loaded after this one. */
(function (M) {
  'use strict';
  const U = M.ui;
  const PAGES = [
    ['/notebook', 'Notebook', 'Today’s dated page. Write with Pencil; Parse files what you wrote.'],
    ['/calendar/day', 'Day', 'Any date, in the same layout as Today: Journal (your pages) or Time-blocked.'],
    ['/calendar/week', 'Week', 'Journal spread, Time-blocked and Planner list. The weekly reset sits here on Sunday.'],
    ['/calendar/month', 'Month', 'Your spread, the calendar grid, and what is due this month.'],
    ['/calendar/year', 'Year', 'The year at a glance, master lists you name, and what is coming up.'],
    ['/ask', 'Ask Mira', 'Ask anything about your plans, or find anything you wrote.'],
    ['/vision/projects', 'Projects', 'In focus first, then the rest. Each opens its own page.'],
    ['/vision/project', 'Project', 'Why, what done looks like, milestones, tasks and notes.'],
    ['/vision/habits', 'Habits & routines', 'Today, week and month for every habit, and your routines with their steps.'],
    ['/vision/habit', 'Habit', 'Its rhythm, streak and history.'],
    ['/vision/anytime', 'Anytime', 'Things with no date and no rush.'],
    ['/library/notebook', 'Notebook pages', 'Every page you wrote, by month.'],
    ['/library/notes', 'Notes', 'By topic, by date, and pinned.'],
    ['/library/note', 'Note', 'Your handwriting with a readable copy.'],
    ['/library/collections', 'Collections', 'Books, shows, films, games, recipes and places.'],
    ['/library/collection', 'Collection', 'Browse and mark by status, tag and rating.'],
    ['/library/people', 'People', 'Birthdays and everyone you mention.'],
    ['/library/person', 'Person', 'Everything that mentions them.'],
    ['/inbox', 'Inbox', 'Captures and things Mira was unsure how to file.'],
    ['/search', 'Search', 'Find anything, including your handwriting.'],
    ['/settings', 'Settings', 'Themes, AI, Planner, Notebook, Notifications, Connections and Data.'],
    ['/onboarding', 'Welcome', 'A short welcome, then: what do you want to get done?']
  ];
  PAGES.forEach(([path, title, desc]) => {
    if (M.pages[path]) return;
    M.register(path, { title, placeholder: true, render: (ctx) => (M.SECTIONS[ctx.place] ? '' : `<div class="page-h"><h1 class="ttl page-title">${title}</h1></div>`) + U.placeholder(title, desc, ctx) });
  });

  /* Sheets that other agents will build */
  const SHEETS = [
    ['item', 'Item'], ['routine', 'Routine'], ['habit', 'Habit'], ['tracker-library', 'Trackers'], ['collection-item', 'Collection item'],
    ['person', 'Person'], ['parse-review', 'Parse review'], ['paper', 'Paper'], ['pen', 'Pen'], ['day-jump', 'Jump to a day'],
    ['weekly-reset', 'Weekly reset'], ['note', 'Note'], ['project-edit', 'Project'], ['calendar-settings', 'Calendars'], ['trash', 'Trash']
  ];
  SHEETS.forEach(([name, title]) => {
    if (M.sheets[name]) return;
    M.registerSheet(name, { size: 'sm', placeholder: true, render: (d) => `<h2 class="ttl sheet-title">${title}</h2><p class="sheet-sub">${d.id ? M.esc((M.store.find(d.id) || {}).title || d.id) : ''}</p>` });
  });
})(window.Mira);
