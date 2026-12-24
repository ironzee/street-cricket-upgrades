#!/usr/bin/env python3
"""Run after the Godot web export: python3 web/post_export.py out/
Adds the installable-web-app tags, fullscreen CSS, icons and inject.js."""
import sys, shutil, os
out = sys.argv[1] if len(sys.argv) > 1 else 'out'
here = os.path.dirname(os.path.abspath(__file__))
for f in ['manifest.webmanifest', 'icon-180.png', 'icon-192.png', 'icon-512.png', 'inject.js', 'splash.png', 'splash-portrait.png']:
    shutil.copy(os.path.join(here, f), os.path.join(out, f))
# service worker (#158): network-first with cache fallback for offline play. Cache-first made the first load after each publish run the PREVIOUS build while the new worker installed in the background (Z phone report: stale build after reopen)
import re as _re
_tag = 'dev'
try:
    _m = _re.search(r'BUILD_TAG := "([^"]+)"', open(os.path.join(here, '..', 'scripts', 'ui_skin.gd')).read())
    if _m: _tag = _m.group(1)
except Exception:
    pass
# cache name carries a hash of the game data, so every new build replaces the phone's old cache
import hashlib
try:
    _tag += '-' + hashlib.md5(open(os.path.join(out, 'index.pck'), 'rb').read()).hexdigest()[:8]
except Exception:
    pass
sw = """const V = 'rxi-""" + _tag + """';
const FILES = ['./', 'index.html', 'index.js', 'index.wasm', 'index.pck', 'index.audio.worklet.js', 'index.audio.position.worklet.js', 'manifest.webmanifest', 'inject.js', 'icon-180.png', 'icon-192.png', 'icon-512.png', 'splash.png', 'splash-portrait.png'];
self.addEventListener('install', function (e) { e.waitUntil(caches.open(V).then(function (c) { return Promise.allSettled(FILES.map(function (f) { return c.add(f); })); }).then(function () { return self.skipWaiting(); })); });
self.addEventListener('activate', function (e) { e.waitUntil(caches.keys().then(function (ks) { return Promise.all(ks.filter(function (k) { return k !== V; }).map(function (k) { return caches.delete(k); })); }).then(function () { return self.clients.claim(); })); });
self.addEventListener('fetch', function (e) { if (e.request.method !== 'GET') return; e.respondWith(fetch(e.request).then(function (resp) { var cp = resp.clone(); caches.open(V).then(function (c) { c.put(e.request, cp); }); return resp; }).catch(function () { return caches.match(e.request, { ignoreSearch: true }); })); });
"""
open(os.path.join(out, 'sw.js'), 'w').write(sw)
p = os.path.join(out, 'index.html')
s = open(p).read()
s = s.replace('width=device-width, user-scalable=no, initial-scale=1.0', 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover')
s = s.replace('<link rel="apple-touch-icon" href="index.apple-touch-icon.png"/>', '<link rel="apple-touch-icon" href="icon-180.png"/>')
# #199: branded loading splash + iOS PWA startup image (was the default engine splash)
s = s.replace('<img id="status-splash" class="show-image--true fullsize--true use-filter--true" src="index.png" alt="">', '<img id="status-splash" class="show-image--true fullsize--true use-filter--true" src="splash.png" alt="">')
s = s.replace('<link rel="apple-touch-icon" href="icon-180.png"/>', '<link rel="apple-touch-icon" href="icon-180.png"/>\n<link rel="apple-touch-startup-image" href="splash-portrait.png" media="(orientation: portrait)"/>\n<link rel="apple-touch-startup-image" href="splash.png" media="(orientation: landscape)"/>')
# Use the existing Godot splash while the game pack and full-res kits load.
# This never overlays gameplay: the engine owns the status container.
s = s.replace('<progress id="status-progress"></progress>',
              '<progress id="status-progress" aria-label="Loading Rooftop XI"></progress>')
s = s.replace('<div id="status-notice"></div>',
              '<div id="status-notice"></div><span id="rxi-load-label" role="status">Loading Rooftop XI…</span>')
head = '''<link rel="manifest" href="manifest.webmanifest">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="Rooftop XI">
<meta name="theme-color" content="#14233f">
<style>
html, body { position: fixed; inset: 0; width: 100%; height: 100%; height: 100dvh; overflow: hidden; background: #14233f; overscroll-behavior: none; -webkit-user-select: none; user-select: none; -webkit-touch-callout: none; }
#rxi-load-label { position: absolute; left: 50%; bottom: 15%; transform: translateX(-50%); color: #fff1cc; white-space: nowrap; font: 650 14px system-ui, sans-serif; text-shadow: 0 2px 4px #182338; }
#status-notice[style*="block"] ~ #rxi-load-label { display: none; }
#canvas { position: fixed; inset: 0; width: 100vw; height: 100dvh; }
</style>
<script src="inject.js"></script>
<div id="rx-tip" style="position:fixed;left:50%;bottom:calc(16px + env(safe-area-inset-bottom));transform:translateX(-50%);z-index:40;color:#f5d68c;font:600 13px -apple-system,Arial,sans-serif;text-shadow:0 1px 4px rgba(0,0,0,.65);max-width:84%;text-align:center;pointer-events:none"></div>
<script>
(function () {
  var tips = ['Tip: swipe early to drive straight','Tip: loft it over the parapet for six','Tip: timing beats power','Tip: walls and tanks rebound - house rules','Tip: install from the Share menu for full screen'];
  var i = Math.floor(Math.random() * tips.length);
  var show = function () { var e = document.getElementById('rx-tip'); if (e) e.textContent = tips[i++ % tips.length]; };
  show();
  var iv = setInterval(show, 4000);
  var done = function () { clearInterval(iv); var e = document.getElementById('rx-tip'); if (e) e.remove(); };
  window.addEventListener('pointerdown', done, { once: true });
  setTimeout(done, 30000);
})();
</script>
'''
ver = '''<script>
window.RXI_BUILD = 'rxi-__RXI_V__';
(function () {
  // self-healing stale check (#158 follow-up, Z phone report: menu showed batch-52 hours after
  // batch-56 was live - a frozen tab or an evicted worker can resurrect an old page). Compare the
  // build stamped into this page with the sw.js the network serves NOW; reload once on mismatch.
  var KEY = 'rxi-reload-guard';
  function check() {
    try {
      fetch('sw.js', { cache: 'no-store' }).then(function (r) { return r.text(); }).then(function (t) {
        var m = t.match(/const V = '([^']+)'/);
        if (m && m[1] !== window.RXI_BUILD) {
          if (!sessionStorage.getItem(KEY)) {
            sessionStorage.setItem(KEY, '1');
            location.reload();
          }
        } else if (m) {
          sessionStorage.removeItem(KEY);
        }
      }).catch(function () {});
    } catch (e) {}
  }
  window.addEventListener('pageshow', function (e) { if (e.persisted) check(); });
  check();
})();
</script>
'''.replace('__RXI_V__', _tag)
s = s.replace('</head>', head + ver + '</head>', 1)
open(p, 'w').write(s)
print('patched', p)
