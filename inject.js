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

// #196: portrait overlay - rotate prompt with rooftop skyline art
document.addEventListener('DOMContentLoaded', function () {
  var st = document.createElement('style');
  st.textContent =
    '#rxi-rotate{position:fixed;inset:0;z-index:9999;display:none;align-items:center;justify-content:center;background:linear-gradient(180deg,#0a1428 0%,#14283e 55%,#3a2f4a 100%);font-family:-apple-system,Arial,sans-serif}' +
    '#rxi-rotate .rr-card{background:#0e2b28;border:3px solid #f2c14e;border-radius:18px;padding:28px 34px;text-align:center;box-shadow:0 12px 40px rgba(0,0,0,.5)}' +
    '#rxi-rotate .rr-sky{display:flex;align-items:flex-end;justify-content:center;gap:6px;height:64px;margin-bottom:18px}' +
    '#rxi-rotate .rr-sky span{display:block;width:22px;background:#1d5e56;border:2px solid #2f8a72;border-bottom:none;border-radius:4px 4px 0 0}' +
    '#rxi-rotate .rr-sky span:nth-child(1){height:26px}#rxi-rotate .rr-sky span:nth-child(2){height:44px}' +
    '#rxi-rotate .rr-sky span:nth-child(3){height:60px;background:#f2c14e;border-color:#f8dd8a}' +
    '#rxi-rotate .rr-sky span:nth-child(4){height:38px}#rxi-rotate .rr-sky span:nth-child(5){height:50px}' +
    '#rxi-rotate .rr-phone{width:34px;height:58px;margin:0 auto 16px;border:3px solid #f5d68c;border-radius:8px;animation:rxiRot 1.6s ease-in-out infinite}' +
    '@keyframes rxiRot{0%,20%{transform:rotate(0)}55%,80%{transform:rotate(90deg)}100%{transform:rotate(0)}}' +
    '#rxi-rotate .rr-title{color:#f2c14e;font-size:26px;font-weight:800;letter-spacing:2px;margin-bottom:8px}' +
    '#rxi-rotate .rr-sub{color:#ffeec2;font-size:15px}';
  document.head.appendChild(st);
  var ov = document.createElement('div');
  ov.id = 'rxi-rotate';
  ov.innerHTML = '<div class="rr-card"><div class="rr-sky"><span></span><span></span><span></span><span></span><span></span></div><div class="rr-phone"></div><div class="rr-title">ROOFTOP XI</div><div class="rr-sub">Rotate your phone to play</div></div>';
  document.body.appendChild(ov);
  var check = function () { ov.style.display = (window.innerHeight > window.innerWidth * 1.15) ? 'flex' : 'none'; };
  window.addEventListener('resize', check);
  window.addEventListener('orientationchange', check);
  check();
});
