# Umami önizlemesi

Umami'yi (3.5.1) kendi bilgisayarınızda açıp arayüzünü ve ayarlarını incelemek için. Yalnız gözlem amaçlıdır: KVKK
ayarı ve sunucu kurulumu yoktur. İçinde son 13 aya yayılmış uydurma ziyaret verisi olan bir "Ornek site" hazır gelir.

## Açma

Gereksinim: Docker Desktop (WSL2). Repo kökünde, WSL2 Ubuntu içinde:

```bash
make umami-up
```

Tarayıcıda **http://127.0.0.1:8083** adresini açın. Kullanıcı `admin`, parola `umami` (Umami'nin varsayılan hesabı;
önizleme yalnız bu bilgisayardan erişilebilir).

İlk açılışta image'lar indirilir, birkaç dakika sürebilir. Örnek veri her `make umami-up`'ta kontrol edilir, zaten
varsa yeniden eklenmez. Örnek veri dünde biter: "Gerçek zamanlı" görünüm ve "Bugün" bu yüzden boştur.

## Neye bakılmalı

- **Saklama ve silme:** Ayarlar → Websites → "Ornek site" içindeki veri sıfırlama (reset) ve silme seçenekleri.
  Belli bir süreden eski veriyi otomatik silen bir ayar var mı? (Deneme kurulumunda bulunamamıştı:
  `docs/poc/umami.md`, "Ham verinin silinmesi".)
- **Geçmişe dönük raporlar:** Tarih aralığı seçiminde "bu yıl", "son 12 ay", "tüm zamanlar" ve önceki dönemle
  karşılaştırma. Umami raporları ham veriden anlık hesaplar; ham veri silinirse o dönemin raporu da gider.
- **Dışa aktarma:** Raporların indirilebildiği biçimler.
- **Diğer:** Gerçek zamanlı görünüm, sayfalar, yönlendiren siteler, konum ve cihaz raporları, kullanıcı/ekip
  yetkileri.

## Kapatma ve sıfırlama

```bash
make umami-down     # durdurur, veri kalır
make umami-reset    # her şeyi siler, örnek veriyle sıfırdan açar
```
