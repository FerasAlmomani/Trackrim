/* Runs before first paint: apply the saved light/dark mode and colour theme (no flash). */
(function () {
  try {
    var d = document.documentElement;
    var m = localStorage.getItem('trackrim-mode');
    var t = localStorage.getItem('trackrim-theme');
    if (m === 'light' || m === 'dark') d.setAttribute('data-mode', m);
    if (t && /^[a-z0-9-]+$/.test(t)) d.setAttribute('data-theme', t);
  } catch (e) {}
})();
