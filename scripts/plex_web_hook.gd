extends RefCounted

# The same top-level click hook runs in WebView2 and Android WebView. It sends
# only identifiers. Server addresses and authorization stay in the native client.
const SCRIPT := r"""
(() => {
  if (window !== window.top || window.__pwPlex) return;
  const hosted = location.origin === 'https://app.plex.tv' && /^\/(desktop(\/|$)|$)/.test(location.pathname);
  if (!hosted && !(/^https?:$/.test(location.protocol) && /^\/web(\/|$)/.test(location.pathname))) return;
  const win = window.chrome && window.chrome.webview;
  let pending;
  function details(href) {
    if (!href) return null;
    let url;
    try { url = new URL(href, location.href); } catch (_) { return null; }
    if (url.origin !== location.origin) return null;
    const route = url.hash.replace(/^#!?/, '') || url.pathname + url.search;
    const match = route.match(/\/server\/([a-zA-Z0-9_-]+)\/details\?(.+)$/);
    if (!match) return null;
    const key = (new URLSearchParams(match[2]).get('key') || '').match(/^\/library\/metadata\/(\d+)\/?$/);
    return key && {server: match[1], key: key[1]};
  }
  function itemFor(button) {
    const direct = details(button.closest('a[href]')?.href);
    if (direct) return direct;
    // Poster controls are often siblings of the details link. Never guess
    // between several titles or fall through to an unrelated page's movie.
    const card = button.closest('[data-testid="cellItem"], [data-testid="poster"], [class*="PosterCard"], [class*="MetadataPoster"], [class*="ListItem-container"], [role="row"], [data-rating-key]');
    if (card) {
      const items = new Map();
      for (const a of card.querySelectorAll('a[href]')) {
        const item = details(a.href);
        if (item) items.set(item.server + ':' + item.key, item);
      }
      if (items.size === 1) return items.values().next().value;
      const key = card.getAttribute('data-rating-key');
      const server = location.hash.match(/\/server\/([a-zA-Z0-9_-]+)\//);
      return !items.size && /^\d+$/.test(key) && server ? {server: server[1], key} : null;
    }
    return details(location.href);
  }
  function finish(id, accepted) {
    if (!pending || pending.id !== id) return;
    const p = pending;
    pending = null;
    clearTimeout(p.timer);
    if (accepted) {
      document.querySelectorAll('video').forEach(v => v.pause());
    } else if (p.button.isConnected && p.href === location.href && !document.hidden) {
      p.button.click(); // Untrusted replay: let the original Plex handler run once.
    }
  }
  function onClick(ev) {
    if (!ev.isTrusted || ev.defaultPrevented || ev.button !== 0 || ev.ctrlKey || ev.metaKey || ev.altKey || ev.shiftKey) return;
    const button = ev.target.closest?.('button, [role="button"], a[href], [data-testid="preplay-play"]');
    if (!button || button.disabled || button.closest('video,[class*="PlayerControls"]')) return;
    const tag = ['data-testid','data-qa-id','data-action','class'].map(k => button.getAttribute(k) || '').join(' ');
    const label = (button.getAttribute('aria-label') || button.title || button.textContent || '').trim();
    if (/trailer|preview|shuffle|playlist|queue|watch together|extra|avance|tráiler|预告|play next|play all|play version|playback settings/i.test(label + ' ' + tag)) return;
    if (!/(^|[\s_-])(preplay-play(-button)?|playButton|play-button|resumeButton|resume-button|play|resume)([\s_-]|$)|PosterCard(Overlay)?PlayButton/i.test(tag) &&
        !/^(play|resume|play movie|play episode|play from (start|beginning)|resume playing|reproducir|reanudar|播放|继续播放|从头播放)(\s+\d.*)?$/i.test(label)) return;
    const item = itemFor(button);
    if (!item) return;
    ev.preventDefault(); ev.stopImmediatePropagation();
    if (pending) return;
    const id = Date.now().toString(36) + Math.random().toString(36).slice(2);
    pending = {id, button, href: location.href, timer: setTimeout(() => finish(id, false), 25000)};
    const msg = 'PWPLEX:' + JSON.stringify({...item, id, restart: /from (start|beginning)|desde el principio|从头/.test(label.toLowerCase())});
    try {
      if (win) win.postMessage(msg);
      else if (window.prompt(msg, '') !== 'ok') finish(id, false);
    } catch (_) { finish(id, false); }
  }
  window.__pwPlex = {finish, dispose() {
    if (pending) clearTimeout(pending.timer);
    pending = null;
    window.removeEventListener('click', onClick, true);
    delete window.__pwPlex;
  }};
  window.addEventListener('click', onClick, true);
})();
"""
