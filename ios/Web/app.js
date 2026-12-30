/* Runs before the atlas page starts. It joins the page to the phone: voice, touch feedback, saved progress. */
(() => {
  const post = (type, data = {}) => window.webkit.messageHandlers.app.postMessage({ type, ...data });
  const boot = window.__BOOT || {};
  delete window.__BOOT;

  const mark = name => post('mark', { name, ms: performance.now() });
  mark('script');

  // Saved progress. The app keeps its own copy, and puts it back if the web storage is empty.
  try {
    for (const [k, v] of Object.entries(boot.saved || {})) if (localStorage.getItem(k) === null) localStorage.setItem(k, v);
  } catch (e) {}
  const pending = {};
  let timer = null;
  const flush = () => {
    clearTimeout(timer); timer = null;
    for (const k of Object.keys(pending)) { post('save', { key: k, value: pending[k] }); delete pending[k]; }
  };
  const setItem = Storage.prototype.setItem;
  Storage.prototype.setItem = function (k, v) {
    setItem.call(this, k, v);
    if (this === window.localStorage) { pending[k] = String(v); if (!timer) timer = setTimeout(flush, 800); }
  };
  document.addEventListener('visibilitychange', () => { if (document.hidden) flush(); });

  // Voice. The page asks for a "tts" service, and the app gives it the voice of the phone.
  const waiting = new Map();
  let nextId = 0;
  window.__spoken = (id, ok) => { const w = waiting.get(id); if (!w) return; waiting.delete(id); ok ? w.res() : w.rej(new Error('stopped')); };
  const tts = {
    speak: (text, o = {}) => new Promise((res, rej) => { const id = ++nextId; waiting.set(id, { res, rej }); post('speak', { id, text: String(text), rate: o.rate || 1 }); }),
    stop: () => post('hush'),
  };
  window.claude = { use: async name => (name === 'tts' ? tts : null) };

  // Touch feedback: a tap on a control, and each step of the year while the timeline moves under a finger.
  document.addEventListener('click', e => { if (e.target.closest && e.target.closest('button,.chip,.mk,.pm,.td')) post('haptic', { kind: 'tap' }); }, true);
  let touching = false, lastTick = 0;
  document.addEventListener('touchstart', e => { touching = !!e.target.closest('#asc'); }, { passive: true, capture: true });
  const watchYear = () => {
    const y = document.querySelector('#ay');
    if (!y || y.__w) return;
    y.__w = 1;
    new MutationObserver(() => {
      const now = performance.now();
      if (touching && now - lastTick > 70) { lastTick = now; post('haptic', { kind: 'tick' }); }
    }).observe(y, { childList: true, characterData: true, subtree: true });
  };

  // The keyboard. See :root.kb in app.css.
  const vv = window.visualViewport;
  if (vv) {
    const fit = () => {
      const a = document.activeElement;
      const typing = !!a && (a.tagName === 'TEXTAREA' || (a.tagName === 'INPUT' && !/checkbox|radio|range|button/.test(a.type)));
      const kb = typing && !a.closest('.ov') && document.documentElement.clientHeight - vv.height > 120; // innerHeight can shrink with the keyboard
      document.documentElement.style.setProperty('--vvh', vv.height + 'px');
      document.documentElement.classList.toggle('kb', kb);
      if (kb || !typing) window.scrollTo(0, 0);
    };
    vv.addEventListener('resize', fit);
    // The size can change before or after the focus, so look again when the keyboard has stopped moving.
    document.addEventListener('focusin', () => { for (const ms of [50, 400, 900]) setTimeout(fit, ms); });
    document.addEventListener('focusout', () => setTimeout(fit, 50));
  }

  // A tap on a search result while the keyboard is open: close the keyboard first, so that the map puts the place in the middle of its full size.
  window.addEventListener('click', e => {
    const b = e.target.closest && e.target.closest('#apanel button:not(.x)');
    if (!b || !document.documentElement.classList.contains('kb')) return;
    e.stopImmediatePropagation(); e.preventDefault();
    document.activeElement.blur();
    setTimeout(() => { document.documentElement.classList.remove('kb'); requestAnimationFrame(() => setTimeout(() => b.click(), 60)); }, 120);
  }, true);

  // Tell the app when the atlas is on the screen, so that it can take the start screen away.
  let ready = false;
  const look = () => {
    watchYear();
    if (!ready && document.querySelector('#amap svg, #amap canvas') && document.querySelector('#ay')?.textContent) {
      ready = true;
      mark('atlas');
      requestAnimationFrame(() => requestAnimationFrame(() => post('ready')));
    }
  };
  document.addEventListener('DOMContentLoaded', () => {
    mark('dom');
    look();
    new MutationObserver(look).observe(document.querySelector('#main') || document.body, { childList: true, subtree: true });
  });
})();
