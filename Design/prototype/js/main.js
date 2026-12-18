/* Mira prototype · boot */
(function (M) {
  'use strict';
  const finalSeed = M.seed; M.seed = (p) => M.applyModel(M.dedupe(finalSeed(p)), p);
  M.readHash();
  if (!M.DEVICES[M.view.device]) M.view.device = 'mac';
  if (!M.pages[M.view.path]) M.view.path = '/today';
  M.store.state = M.seed(M.phase());
  M.view.fresh = true;
  M.writeHash();
  M.render(true);
  setTimeout(() => { M.view.fresh = false; }, 100);
})(window.Mira);
