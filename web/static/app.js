(function () {
  'use strict';
  var root = document.documentElement;
  var clamp = function (v, a, b) { return Math.min(b, Math.max(a, v)); };
  var lerp = function (a, b, t) { return a + (b - a) * t; };
  var ease = function (t) { return t < .5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2; };
  var reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var COLORS = { right: 'var(--c-right)', left: 'var(--c-left)', bottom: 'var(--c-bottom)', top: 'var(--c-top)' };

  /* ---------- appearance (light / dark / match device) and colour theme ---------- */
  var modeButtons = document.querySelectorAll('[data-mode-pick]');
  var themeButtons = document.querySelectorAll('[data-theme-pick]');
  var store = function (k, v) { try { localStorage.setItem(k, v); } catch (e) {} };
  var load = function (k) { try { return localStorage.getItem(k); } catch (e) { return null; } };
  function setMode(m, save) {
    if (m === 'light' || m === 'dark') root.setAttribute('data-mode', m); else { m = 'system'; root.removeAttribute('data-mode'); }
    modeButtons.forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.modePick === m)); });
    if (save) store('trackrim-mode', m);
  }
  function setTheme(name, save) {
    root.setAttribute('data-theme', name);
    themeButtons.forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.themePick === name)); });
    if (save) store('trackrim-theme', name);
  }
  modeButtons.forEach(function (b) { b.addEventListener('click', function () { setMode(b.dataset.modePick, true); }); });
  themeButtons.forEach(function (b) { b.addEventListener('click', function () { setTheme(b.dataset.themePick, true); }); });
  setMode(load('trackrim-mode') || 'system', false);
  setTheme(root.getAttribute('data-theme') || 'classic', false);

  /* mobile menu: close on link click, outside click or Escape */
  var menu = document.querySelector('details.menu');
  if (menu) {
    menu.addEventListener('click', function (e) { if (e.target.closest('a')) menu.removeAttribute('open'); });
    document.addEventListener('click', function (e) { if (!menu.contains(e.target)) menu.removeAttribute('open'); });
    document.addEventListener('keydown', function (e) { if (e.key === 'Escape') menu.removeAttribute('open'); });
  }

  /* ---------- build the pad: extruded body layers and contact shadow ---------- */
  document.querySelectorAll('.pad3d').forEach(function (pad) {
    var slab = pad.querySelector('.slab');
    var ground = document.createElement('div'); ground.className = 'ground';
    pad.insertBefore(ground, pad.firstChild);
    for (var i = 1; i <= 6; i++) {
      var l = document.createElement('div'); l.className = 'lay'; l.style.setProperty('--i', i);
      pad.insertBefore(l, slab);
    }
  });

  /* ---------- hero pad follows the pointer ---------- */
  var heroPad = document.querySelector('.hero-pad .pad3d');
  if (heroPad && !reduce && window.matchMedia('(pointer:fine)').matches) {
    var px = 0, py = 0, pend = false, heroVisible = true;
    new IntersectionObserver(function (en) { heroVisible = en[0].isIntersecting; }).observe(heroPad);
    var pointerFrame = function () {
      pend = false;
      heroPad.style.transform = 'rotateX(' + (52 - py * 14) + 'deg) rotateZ(' + (-24 + px * 18) + 'deg)';
      heroPad.style.setProperty('--sheen', (50 - px * 90) + '%');
    };
    window.addEventListener('pointermove', function (e) {
      if (!heroVisible) return;
      px = e.clientX / innerWidth - .5; py = e.clientY / innerHeight - .5;
      if (!pend) { pend = true; requestAnimationFrame(pointerFrame); }
    }, { passive: true });
  }

  /* ---------- nav turns dark while it floats over the black story band ---------- */
  var topBar = document.querySelector('header.top');
  var storyEl = document.getElementById('story');
  if (topBar && storyEl) {
    var navCheck = function () {
      var r = storyEl.getBoundingClientRect(), y = 40;
      topBar.classList.toggle('dark', r.top < y && r.bottom > y);
    };
    window.addEventListener('scroll', navCheck, { passive: true });
    navCheck();
  }

  /* ---------- pinned scroll story ---------- */
  var story = document.getElementById('story');
  if (story && !reduce) {
    var pad = story.querySelector('.pad3d');
    var finger = story.querySelector('.finger');
    var edges = { right: pad.querySelector('.e-right'), left: pad.querySelector('.e-left'), bottom: pad.querySelector('.e-bottom'), top: pad.querySelector('.e-top') };
    var steps = story.querySelectorAll('.step');
    var order = Array.prototype.map.call(steps, function (st) { return st.dataset.edge; });
    var label = story.querySelector('.progress');
    var ticking = false;

    var render = function () {
      ticking = false;
      var r = story.getBoundingClientRect();
      var p = clamp(-r.top / Math.max(1, r.height - innerHeight), 0, 1);
      var n = order.length;
      var idx = Math.min(n - 1, Math.floor(p * n));
      var t = clamp(p * n - idx, 0, 1);
      var e = ease(t);
      pad.style.transform = 'rotateX(' + lerp(58, 34, ease(p)) + 'deg) rotateZ(' + lerp(-30, -6, ease(p)) + 'deg)';
      pad.style.setProperty('--sheen', lerp(90, -20, p) + '%');

      var name = order[idx], x, y, value;
      if (name === 'right')  { x = 93.5; y = lerp(74, 26, e); value = e; }
      if (name === 'left')   { x = 6.5;  y = lerp(26, 74, e); value = 1 - e; }
      if (name === 'bottom') { x = lerp(30, 70, e); y = 93.5; value = e; }
      if (name === 'top')    { x = lerp(70, 30, e); y = 6.5;  value = 1 - e; }
      finger.style.left = x + '%'; finger.style.top = y + '%';
      finger.classList.toggle('show', p > .01);
      order.forEach(function (k) { edges[k].classList.toggle('on', k === name); });
      steps.forEach(function (s, i) {
        s.classList.toggle('active', i === idx);
        if (i === idx) s.style.setProperty('--v', Math.round(value * 100) + '%');
      });
      if (label) label.textContent = (idx + 1) + ' / ' + n;
    };
    var onScroll = function () { if (!ticking) { ticking = true; requestAnimationFrame(render); } };
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onScroll, { passive: true });
    render();
  }

  /* ---------- playground ---------- */
  var play = document.getElementById('playground');
  if (play) {
    var padEl = play.querySelector('.padflat');
    var hud = play.querySelector('.hud');
    var hudIco = hud.querySelector('.ico');
    var hudBar = hud.querySelector('.bar');
    var vals = { right: .55, left: .7, bottom: .3, top: 0 };
    var muted = false, playing = false, hideT;
    var icons = { right: 'VOL', left: 'SCREEN', bottom: 'KEYS', top: 'SEEK' };
    var meters = {};
    play.querySelectorAll('[data-ro]').forEach(function (m) { meters[m.dataset.ro] = m; });

    var paint = function (edge) {
      Object.keys(meters).forEach(function (k) {
        var v = k === 'right' && muted ? 0 : vals[k];
        meters[k].querySelector('.meter').style.setProperty('--v', Math.round(v * 100) + '%');
        meters[k].querySelector('b').textContent = k === 'top' ? (playing ? 'play' : 'pause') : Math.round(v * 100) + '%';
      });
    };
    var showHud = function (edge, text) {
      hud.style.setProperty('--k', COLORS[edge]);
      hudIco.textContent = text || icons[edge];
      hudBar.style.display = edge === 'top' ? 'none' : '';
      hudBar.style.setProperty('--v', Math.round((edge === 'right' && muted ? 0 : vals[edge]) * 100) + '%');
      hud.classList.add('show');
      clearTimeout(hideT);
      hideT = setTimeout(function () { hud.classList.remove('show'); }, 1200);
    };
    paint();

    play.querySelectorAll('.zone').forEach(function (zone) {
      var edge = zone.dataset.edge, vertical = edge === 'left' || edge === 'right';
      var active = false, moved = false, t0 = 0, startPos = 0, last = 0;
      var pos = function (e) {
        var r = padEl.getBoundingClientRect();
        return vertical ? 1 - (e.clientY - r.top) / r.height : (e.clientX - r.left) / r.width;
      };
      zone.addEventListener('pointerdown', function (e) {
        active = true; moved = false; t0 = performance.now(); startPos = last = pos(e);
        zone.setPointerCapture(e.pointerId); zone.classList.add('live');
        play.querySelector('.hint').style.opacity = 0;
      });
      zone.addEventListener('pointermove', function (e) {
        if (!active) return;
        var p = pos(e);
        if (!moved && Math.abs(p - startPos) < .03) return;
        moved = true;
        var d = (p - last) * 1.3; last = p;
        if (edge === 'top') {
          vals.top = clamp(vals.top + d, 0, 1);
          showHud('top', d > 0 ? 'SEEK »' : '« SEEK');
        } else {
          vals[edge] = clamp(vals[edge] + d, 0, 1);
          if (edge === 'right') muted = false;
          showHud(edge);
        }
        paint();
      });
      var end = function () {
        if (!active) return; active = false; zone.classList.remove('live');
        if (!moved && performance.now() - t0 < 350) {
          if (edge === 'right') { muted = !muted; paint(); showHud('right', muted ? 'MUTED' : 'VOL'); }
          if (edge === 'top') { playing = !playing; paint(); showHud('top', playing ? 'PLAY' : 'PAUSE'); }
        }
      };
      zone.addEventListener('pointerup', end);
      zone.addEventListener('pointercancel', end);
      zone.addEventListener('keydown', function (e) {
        var step = { ArrowUp: .05, ArrowRight: .05, ArrowDown: -.05, ArrowLeft: -.05 }[e.key];
        if (step === undefined || edge === 'top') return;
        e.preventDefault(); vals[edge] = clamp(vals[edge] + step, 0, 1); paint(); showHud(edge);
      });
    });
  }
})();
