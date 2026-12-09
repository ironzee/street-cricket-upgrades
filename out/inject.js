(function () {
  var ua = navigator.userAgent || '';
  var isIOS = /iPhone|iPad|iPod/.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  var standalone = window.navigator.standalone === true || (window.matchMedia && matchMedia('(display-mode: fullscreen), (display-mode: standalone)').matches);
  // safe-area probe for the game (read by Godot through JavaScriptBridge)
  var probe = document.createElement('div');
  probe.style.cssText = 'position:fixed;left:0;top:0;width:0;height:0;visibility:hidden;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
  document.documentElement.appendChild(probe);
  window.rxiInsets = function () {
    var s = getComputedStyle(probe); var k = window.devicePixelRatio || 1;
    return [(parseFloat(s.paddingLeft) || 0) * k, (parseFloat(s.paddingRight) || 0) * k, (parseFloat(s.paddingTop) || 0) * k, (parseFloat(s.paddingBottom) || 0) * k].join(',');
  };
  // fullscreen + landscape lock on the first tap (not available on iPhone Safari)
  if (!isIOS && !standalone) {
    var tried = false;
    var go = function () {
      if (tried) return; tried = true;
      var el = document.documentElement;
      var req = el.requestFullscreen || el.webkitRequestFullscreen;
      if (req) {
        var p = req.call(el);
        var lock = function () { try { screen.orientation.lock('landscape').catch(function () {}); } catch (e) {} };
        if (p && p.then) p.then(lock).catch(function () {}); else lock();
      }
    };
    window.addEventListener('pointerup', go, { once: true, capture: true });
    window.addEventListener('touchend', go, { once: true, capture: true });
  }
  // one-time iOS Safari hint
  if (isIOS && !standalone) {
    var seen = false;
    try { seen = localStorage.getItem('rxiHint') === '1'; } catch (e) {}
    if (!seen) {
      document.addEventListener('DOMContentLoaded', function () {
        var d = document.createElement('div');
        d.textContent = 'Tap Share, then Add to Home Screen for full screen';
        d.style.cssText = 'position:fixed;left:50%;top:calc(8px + env(safe-area-inset-top));transform:translateX(-50%);z-index:50;background:rgba(20,35,63,.92);color:#fff1cc;font:600 13px -apple-system,Arial,sans-serif;padding:8px 14px;border-radius:16px;border:2px solid #f5d68c;max-width:80%;text-align:center;pointer-events:none;transition:opacity .6s';
        document.body.appendChild(d);
        try { localStorage.setItem('rxiHint', '1'); } catch (e) {}
        var hide = function () { d.style.opacity = '0'; setTimeout(function () { d.remove(); }, 700); };
        setTimeout(hide, 30000);
        window.addEventListener('touchend', function () { setTimeout(hide, 2500); }, { once: true, capture: true });
      });
    }
  }
})();

// offline + fast repeat loads (#158)
if ('serviceWorker' in navigator && location.protocol.indexOf('http') === 0) {
  window.addEventListener('load', function () { navigator.serviceWorker.register('sw.js').catch(function () {}); });
}
