// Opt-out denetimleri. Adresler config.js'ten okunur; hata sayfayı etkilemez.
(function () {
  var cfg = window.ANALYTICS || {};

  // Matomo: kendi opt-out kodu. Çerezsiz modda yalnız opt-out tercihi için çerez yazar.
  try {
    if (cfg.matomo && cfg.matomo.url) {
      var s = document.createElement('script');
      s.async = true;
      s.src = cfg.matomo.url + 'index.php?module=CoreAdminHome&action=optOutJS' +
        '&divId=matomo-opt-out&language=tr&showIntro=1';
      document.head.appendChild(s);
    }
  } catch (e) { /* yoksay */ }

  // Umami: tracker, localStorage'da "umami.disabled" varsa veri göndermez
  try {
    var durum = document.getElementById('umami-durum');
    var buton = document.getElementById('umami-buton');
    var guncelle = function () {
      var kapali = !!window.localStorage.getItem('umami.disabled');
      durum.textContent = kapali ? 'Umami ile ölçülmüyorsunuz.' : 'Umami ile ölçülüyorsunuz.';
      buton.textContent = kapali ? 'Ölçüme yeniden izin ver' : 'Beni ölçme';
    };
    buton.addEventListener('click', function () {
      if (window.localStorage.getItem('umami.disabled')) {
        window.localStorage.removeItem('umami.disabled');
      } else {
        window.localStorage.setItem('umami.disabled', '1');
      }
      guncelle();
    });
    guncelle();
  } catch (e) { /* yoksay */ }
})();
