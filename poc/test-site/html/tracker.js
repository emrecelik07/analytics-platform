// Kesinti izolasyonu: tracker'lar async yüklenir, her biri kendi try/catch'inde.
// Analitik kapalıysa yalnız script isteği başarısız olur; sayfa etkilenmez.
(function () {
  var cfg = window.ANALYTICS || {};

  // Global Privacy Control: iki tracker da GPC'ye bakmıyor, burada ele alınır.
  // (DNT'yi trackerlar kendileri kontrol ediyor; aşağıdaki ayarlara bakın.)
  try {
    if (navigator.globalPrivacyControl === true) return;
  } catch (e) { /* yoksay */ }

  // Kişisel URL parametreleri tarayıcıdan hiç çıkmasın: sunucuya ulaşırsa
  // web sunucusu erişim loguna yazılır (Matomo PoC bulgusu).
  var SENSITIVE = ['tc', 'email', 'token'];

  function clean(value) {
    if (!value) return value;
    var url = new URL(value, window.location.origin);
    SENSITIVE.forEach(function (p) { url.searchParams.delete(p); });
    return value.charAt(0) === '/' ? url.pathname + url.search + url.hash : url.href;
  }

  function loadScript(src, attrs) {
    var s = document.createElement('script');
    s.async = true;
    s.src = src;
    for (var key in attrs || {}) {
      s.setAttribute(key, attrs[key]);
    }
    document.head.appendChild(s);
  }

  // Matomo. Sunucudaki parametre dışlama ayarı ikinci katman olarak kalır.
  try {
    var m = cfg.matomo;
    if (m && m.url) {
      var _paq = (window._paq = window._paq || []);
      _paq.push(['setCustomUrl', clean(window.location.href)]);
      _paq.push(['setReferrerUrl', clean(document.referrer)]);
      _paq.push(['disableCookies']);
      _paq.push(['setDoNotTrack', true]);
      _paq.push(['trackPageView']);
      _paq.push(['enableLinkTracking']);
      _paq.push(['setTrackerUrl', m.url + 'matomo.php']);
      _paq.push(['setSiteId', m.siteId]);
      loadScript(m.url + 'matomo.js');
    }
  } catch (e) { /* analitik hatası sayfayı etkilemez */ }

  // Umami. Sunucuda parametre dışlama yok; gönderilmeden önce burada temizlenir.
  try {
    var u = cfg.umami;
    if (u && u.url) {
      window.umamiBeforeSend = function (type, payload) {
        try {
          payload.url = clean(payload.url);
          payload.referrer = clean(payload.referrer);
          return payload;
        } catch (e) {
          return null; // temizlenemiyorsa hiç gönderme
        }
      };

      loadScript(u.url + 'script.js', {
        'data-website-id': u.websiteId,
        'data-do-not-track': 'true',
        'data-before-send': 'umamiBeforeSend'
      });
    }
  } catch (e) { /* analitik hatası sayfayı etkilemez */ }
})();
