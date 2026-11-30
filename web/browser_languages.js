// Loaded before flutter_bootstrap.js (a file, since the web admin's
// Content-Security-Policy allows only scripts from its own origin).
// Chromium on Linux reports "en-US@posix" when LANG is C or POSIX.
// Flutter's engine passes each browser language to Intl.Locale, which
// throws on such a tag, and the page would never start. Give it only tags
// Intl.Locale takes (the modifier dropped), and English if none is left.
(function () {
  try {
    var tags = [];
    (navigator.languages || [navigator.language]).forEach(function (tag) {
      var clean = String(tag || '').replace(/@.*$/, '');
      try { new Intl.Locale(clean); if (tags.indexOf(clean) < 0) tags.push(clean); } catch (e) {}
    });
    if (!tags.length) tags = ['en-US'];
    Object.defineProperty(Navigator.prototype, 'languages', { get: function () { return tags.slice(); }, configurable: true });
    Object.defineProperty(Navigator.prototype, 'language', { get: function () { return tags[0]; }, configurable: true });
  } catch (e) {}
})();
