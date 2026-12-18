/* Mira prototype · tiny DOM morph. Patches live DOM toward new HTML so transitions run, loops keep going and scroll stays put.
   Elements with data-key are matched by key among siblings; others by position. */
(function (M) {
  'use strict';
  function syncAttrs(a, b) {
    for (let i = a.attributes.length - 1; i >= 0; i--) { const n = a.attributes[i].name; if (!b.hasAttribute(n)) a.removeAttribute(n); }
    for (let i = 0; i < b.attributes.length; i++) { const { name, value } = b.attributes[i]; if (a.getAttribute(name) !== value) a.setAttribute(name, value); }
  }
  function same(a, b) {
    if (a.nodeType !== b.nodeType) return false;
    if (a.nodeType !== 1) return true;
    if (a.tagName !== b.tagName) return false;
    const ka = a.getAttribute('data-key'), kb = b.getAttribute('data-key');
    return ka === kb;
  }
  function morphNode(a, b) {
    if (a.nodeType === 3 || a.nodeType === 8) { if (a.nodeValue !== b.nodeValue) a.nodeValue = b.nodeValue; return; }
    if (a.hasAttribute && a.hasAttribute('data-morph-skip')) return;
    syncAttrs(a, b);
    if ((a.tagName === 'INPUT' || a.tagName === 'TEXTAREA') && document.activeElement === a) return;
    if (a.tagName === 'INPUT' && a.value !== (b.getAttribute('value') || '') && !b.hasAttribute('value')) { /* keep typed value */ }
    morphChildren(a, b);
  }
  function morphChildren(a, b) {
    const bk = Array.from(b.childNodes);
    let ai = 0;
    for (let i = 0; i < bk.length; i++) {
      const nb = bk[i]; let na = a.childNodes[ai];
      if (na && same(na, nb)) { morphNode(na, nb); ai++; continue; }
      // try keyed lookahead
      const key = nb.nodeType === 1 && nb.getAttribute('data-key');
      if (key) { const found = Array.from(a.childNodes).slice(ai).find((x) => x.nodeType === 1 && x.getAttribute('data-key') === key); if (found) { a.insertBefore(found, na); morphNode(found, nb); ai++; continue; } }
      const clone = nb.cloneNode(true);
      if (na) a.replaceChild(clone, na); else a.appendChild(clone);
      ai++;
    }
    while (a.childNodes.length > ai) a.removeChild(a.lastChild);
  }
  const tpl = document.createElement('template');
  /** Mira.morph(el, html) — patch el's children to match html */
  M.morph = (el, html) => { tpl.innerHTML = html; morphChildren(el, tpl.content); };
})(window.Mira);
