const { chromium } = require('playwright');
const path = require('path');
const routes = ['/notebook','/onboarding','/today','/calendar/day','/calendar/week','/calendar/month','/calendar/year','/ask','/vision/projects','/vision/habits','/vision/anytime','/library/notebook','/library/notes','/library/collections','/library/people','/inbox','/search','/settings'];
(async () => {
  const b = await chromium.launch();
  const out = process.argv[2];
  for (const d of ['padL','padP']) {
    const p = await b.newPage({ viewport: { width: 1600, height: 1200 }, deviceScaleFactor: 1 });
    for (const r of routes) {
      const url = 'file://' + path.resolve('__dirname + "/../prototype/index.html"') + `#d=${d}&t=mid&p=${r}`;
      await p.goto('about:blank'); await p.goto(url); await p.waitForTimeout(1800);
      const el = await p.$('.stage-in') || await p.$('.stage');
      await el.screenshot({ path: `${out}/${d}${r.replace(/\//g,'_')}.png` });
    }
    await p.close();
  }
  await b.close();
})();
