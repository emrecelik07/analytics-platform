# PoC sonuçları: Umami

- **Tarih:** 2026-12-08
- **Sürümler:** `ghcr.io/umami-software/umami:3.5.1`, `postgres:17.12-alpine`
- **Ortam:** Docker Desktop (WSL2), Docker VM'i 2 CPU / 4 GB RAM. Kurulum `make reset` sonrası
  [poc/README.md](../../poc/README.md) adımlarıyla baştan yapıldı; aşağıdaki çıktılar o çalıştırmadan.
- **Kanıtlar:** komut çıktıları [kanit/](kanit/), ekran görüntüleri [img/](img/)

## Özet

| Kontrol | Sonuç | Kanıt |
| --- | --- | --- |
| Script'le kurulum, tekrar çalıştırılabilir | ✅ API ile; arayüzden hiçbir ayar yapılmadı | `make setup-umami` |
| IP saklama | ✅ IP hiç saklanmıyor (oturum tablosunda IP sütunu yok) | [kanit/konum.txt](kanit/konum.txt) |
| Konum (yerel GeoIP) | ✅ Image içindeki GeoLite2 ile ülke/bölge/şehir; 8.8.8.8 için şehir yok | [kanit/konum.txt](kanit/konum.txt) |
| Çerezsiz takip | ✅ Çerez yok | [kanit/gizlilik.txt](kanit/gizlilik.txt) |
| DNT / GPC / opt-out | ✅ Üçünde de 0 istek (GPC tracker'ımızda ele alınıyor) | [kanit/gizlilik.txt](kanit/gizlilik.txt) |
| URL'deki kişisel parametreler | ✅ Veritabanında 0 kayıt (`data-before-send` ile tarayıcıda temizleniyor) | [kanit/gizlilik.txt](kanit/gizlilik.txt) |
| Ham veri otomatik silme | ⚠️ Yerleşik değil; SQL script'i yazıldı ve çalışıyor, **ama o dönemin raporları da siliniyor** | [kanit/saklama.txt](kanit/saklama.txt) |
| Raporlar | ✅ Anlık, gün/hafta/ay/yıl, sayfa, oturum içi sayfa akışı, yolculuklar, konum | [img/](img/) |
| Tekil ziyaretçi | ✅ Ay içinde doğru; ⚠️ ay sınırını geçen dönemde aynı kişi iki kez sayılıyor | [kanit/tekil-ziyaretci.txt](kanit/tekil-ziyaretci.txt) |
| Salt okuma yetkisi | ✅ "View only" kullanıcı yalnız ekibin sitesini görüyor, değişiklikler 401 | [kanit/umami-yetki.txt](kanit/umami-yetki.txt) |
| AD girişi | ❌ Yerleşik yok; yalnız üçüncü taraf OIDC aracı + AD FS gibi bir OIDC sağlayıcı ile (belge düzeyinde) | bölüm 6 |
| Kesinti izolasyonu | ✅ Umami durdurulmuş ya da donmuşken sayfa aynı hızda, JS hatası yok | [kanit/kesinti.txt](kanit/kesinti.txt) |
| Çıkış yolu (SQL dökümü) | ✅ `pg_dump` → yeni veritabanı: 30 tablonun 30'u aynı | [kanit/disa-aktarim.txt](kanit/disa-aktarim.txt) |
| Kaynak tüketimi | Boşta ~218 MiB RAM (2 container) | [kanit/olcum-*.txt](kanit/) |

## 1. Kurulum

İki container: uygulama ve PostgreSQL ([umami/compose.yml](../../poc/umami/compose.yml)). Archiving ya da cron yok.

[umami/kurulum.py](../../poc/umami/kurulum.py) HTTP API ile:

- Varsayılan `admin` / `umami` hesabının parolasını `.env`'deki değerle değiştiriyor. Varsayılan hesap
  resmi belgede yazılı; v3.5.0'dan beri ilk girişte parola değiştirmek zorunlu
  ([Umami: Login](https://docs.umami.is/docs/login)).
- "Test Ekibi" ekibini, ekipteki "Test sitesi"ni ve ekip dışındaki "Başka site"yi oluşturuyor.
- `okur` kullanıcısını (`view-only`) oluşturup ekibe `team-view-only` rolüyle ekliyor.

Ortam değişkenleri ([Umami: Environment variables](https://docs.umami.is/docs/environment-variables)):

| Değişken | Değer | Neden |
| --- | --- | --- |
| `APP_SECRET` | rastgele | Oturum token'larını imzalar; v3.5.0'dan beri zorunlu |
| `DISABLE_TELEMETRY`, `DISABLE_UPDATES` | `1` | Telemetri ve güncelleme kontrolü dışarı istek atmasın |
| `TRUSTED_PROXIES` | `172.16.0.0/12` (üretimde F5'in adresi) | Aşağıdaki bulguya bakın |

**Bulgu: `TRUSTED_PROXIES`.** Ayarsızken Umami `X-Forwarded-For` zincirindeki **en soldaki** adresi
kullanıyor; bu adresi istemci kendisi yazabilir (image içindeki `/api/send` kodu). Konum ve ziyaretçi
kimliği bu adresten hesaplandığı için üretimde F5'in adresi `TRUSTED_PROXIES`'e yazılmalı.

Belgede ayrıca "Disables all external network calls" açıklamalı `PRIVATE_MODE` var; **PoC'de denenmedi**,
Faz 2'de açılması değerlendirilmeli.

## 2. Gizlilik (KVKK)

### IP ve konum

`make konum-test` bilinen iki IP'yi `X-Forwarded-For` ile gönderdi ([kanit/konum.txt](kanit/konum.txt)):

| Gönderilen IP | Saklanan IP | Ülke | Bölge | Şehir |
| --- | --- | --- | --- | --- |
| 8.8.8.8 | (saklanmıyor) | US | – | – |
| 195.175.39.39 | (saklanmıyor) | TR | TR-34 | Istanbul |

- Oturum tablosunda IP sütunu yok: `session_id, website_id, browser, os, device, screen, language,
  country, region, city, created_at, distinct_id`.
- IP yalnız iki şey için kullanılıyor: konum bulma ve oturum kimliği. Oturum kimliği site, IP,
  tarayıcı bilgisi (User-Agent) ve **ayda bir değişen** tuzun hash'i (image içindeki `/api/send` kodu,
  `SALT_ROTATION`). Ziyaret = oturum + saat dilimi.
- GeoIP veritabanı image'ın içinde (`/app/geo/GeoLite2-City.mmdb`, ~50 MB); konum için dışarıya sorgu
  yok. Dosya MaxMind'dan değil, üçüncü taraf bir yeniden dağıtımdan (GitSquared/node-geolite2-redist)
  build sırasında geliyor. Güncellemesi Umami image'ının güncellenmesine bağlı.

**Yerel ortam uyarısı:** Yerelde bütün istekler aynı IP'den gelir. Trafik script'i her ziyaretçiye
rastgele bir Türk Telekom IP'si verdi; ekran görüntülerindeki iller bu sahte IP'lerin karşılığıdır.
Konum doğruluğu gerçek trafikle pilotta değerlendirilmeli.

### Çerezsiz takip, DNT, GPC, opt-out

`make gizlilik-test` ([kanit/gizlilik.txt](kanit/gizlilik.txt)):

| Durum | Umami'ye giden istek |
| --- | --- |
| Normal ziyaret | 2 |
| DNT açık | 0 |
| GPC açık | 0 |
| Opt-out sonrası | 0 |

- **Çerez:** Umami çerez yazmıyor.
- **DNT:** Tracker yalnız `data-do-not-track="true"` verilirse DNT'ye bakıyor; belge bu özelliği
  "deprecated" diye anıyor ([Umami: Tracker configuration](https://docs.umami.is/docs/tracker-configuration)).
- **GPC:** Tracker'da GPC kontrolü yok. Test sitesinin [tracker.js](../../poc/test-site/html/tracker.js)
  dosyası GPC açıksa hiçbir tracker'ı yüklemiyor.
- **Opt-out:** Umami'nin hazır bir opt-out sayfası yok. Belgedeki yöntem, tarayıcıda
  `localStorage` `umami.disabled=1` koymak ([Umami: Exclude my own visits](https://docs.umami.is/docs/exclude-my-own-visits));
  bu her site (origin) için ayrı. Test sitesinin [gizlilik sayfası](http://localhost:8080/gizlilik.html)
  bunu "Beni ölçme" düğmesiyle yapıyor ([img/test-sitesi-gizlilik-opt-out.png](img/test-sitesi-gizlilik-opt-out.png)).
  Her uygulamanın gizlilik sayfasına bu düğme eklenmeli.

### URL'deki kişisel parametreler

Umami'de sunucu tarafında parametre dışlama ayarı bulunamadı. Tracker'ın `data-before-send` kancası
(aynı belge) gönderimden önce `url` ve `referrer`'dan `tc`, `email`, `token` parametrelerini siliyor
([tracker.js](../../poc/test-site/html/tracker.js)). Sonuç: gönderilen adres `basvuru.html?kaynak=anasayfa`,
veritabanında kişisel parametreli kayıt 0.

Bu temizlik tamamen tarayıcıda; snippet'i doğru kullanmayan bir uygulamanın kişisel parametreleri
veritabanına yazılır. Matomo'daki gibi ikinci (sunucu) katman yok.

### Ham verinin silinmesi

Umami'de yerleşik saklama süresi ya da otomatik silme yok. [umami/sql/eski-veri-sil.sql](../../poc/umami/sql/eski-veri-sil.sql)
verilen günden eski olayları ve bağlı verileri (olay verisi, gelir, replay, ısı haritası, hata olayı,
oturum verisi) siliyor, sonra olayı kalmamış oturumları siliyor. Tek transaction içinde. Üretimde
günde bir zamanlanmış iş olarak çalıştırılmalı (`make umami-veri-sil GUN=180`).

`make saklama-test` ([kanit/saklama.txt](kanit/saklama.txt)), süre 1 gün:

| | Ham olay (30 Kas, 1 Ara, 7 Ara, 8 Ara) | Kasım raporu |
| --- | --- | --- |
| Önce | 1, 1, 2, 1 | 1 ziyaret, 1 görüntüleme |
| Sonra | –, –, –, 1 | **0** |

**Bulgu: Umami raporları ham olaylardan anlık hesaplıyor**, ayrı rapor tablosu yok. Ham veri silinince
o dönemin raporu da gidiyor. 180 günlük saklama süresiyle "yıllık rapor" ve geçen yılla karşılaştırma
mümkün olmaz. Çözüm seçenekleri: saklama süresini uzatmak (KVKK değerlendirmesi gerekir) ya da silmeden
önce aylık özetleri ayrı bir tabloya/dosyaya almak (ek geliştirme).

Script şemaya bağlı (Umami 3.5.1, `prisma/schema.prisma`); veritabanında yabancı anahtar yok
(`relationMode = "prisma"`). Umami yükseltmelerinde tablo listesi kontrol edilmeli.

## 3. Raporlar

| Rapor | Ekran görüntüsü |
| --- | --- |
| Anlık ziyaretçi | [umami-01-anlik](img/umami-01-anlik.png) |
| Gün / hafta / ay / yıl | [02](img/umami-02-ozet-gun.png), [03](img/umami-03-ozet-hafta.png), [04](img/umami-04-ozet-ay.png), [05](img/umami-05-ozet-yil.png) |
| Oturumlar (konum, cihaz, tarayıcı) | [umami-06-oturumlar](img/umami-06-oturumlar.png) |
| Oturum içindeki sayfa akışı | [umami-07-oturum-sayfa-akisi](img/umami-07-oturum-sayfa-akisi.png) |
| Yolculuklar (sayfa geçişleri, toplu) | [umami-08-journeys](img/umami-08-journeys.png) |

Sayfa, yönlendiren, tarayıcı, cihaz ve konum dökümleri "Genel bakış" sayfasının alt bölümlerinde.
Raporlar ham veriden okunduğu için gecikme yok: 60 ziyaretçilik trafikten hemen sonra özet 60 ziyaret
ve 212 görüntüleme gösterdi ([img/umami-02-ozet-gun.png](img/umami-02-ozet-gun.png)).

v3 menüsünde "Tekrar oynatmalar" (session replay) ve "Isı haritaları" da var; bunlar kapsam dışı.
PoC snippet'i bunları açmıyor.

### Tekil ziyaretçi

`make tekil-test` aynı "kişiyi" (aynı tarayıcı ve IP) farklı günlerde gönderdi ([kanit/tekil-ziyaretci.txt](kanit/tekil-ziyaretci.txt)):

| Dönem | Gerçek kişi | Umami tekil | Umami ziyaret |
| --- | --- | --- | --- |
| 7 Aralık (aynı kişi 2 ziyaret) | 1 | 1 | 2 |
| Hafta 7–13 Ara | 1 | 1 | 3 |
| Hafta 30 Kas–6 Ara (aynı kişi 30 Kas ve 1 Ara) | 1 | **2** | 2 |
| Ay Aralık (2 kişi) | 2 | 2 | 4 |

Tuz ayda bir değiştiği için aynı ay içinde tekil ziyaretçi doğru. Ay sınırını geçen dönemde (hafta,
yıl) aynı kişi her ay yeniden sayılıyor; yıllık tekil ziyaretçi en çok 12 kata kadar şişebilir.
Aynı IP ve tarayıcıyı paylaşan farklı kişiler (ör. kurum NAT'ı arkasında aynı bilgisayar modeli) tek
kişi sayılır; bu her çerezsiz yöntemin sınırı.

## 4. Yetkiler

`make umami-yetki-test` ([kanit/umami-yetki.txt](kanit/umami-yetki.txt)), `okur` kullanıcısı
(`view-only` + ekipte `team-view-only`):

| İşlem | Sonuç |
| --- | --- |
| Görebildiği siteler | yalnız "Test sitesi" |
| Ekip sitesinin istatistiği | izin verildi |
| Ekip dışı sitenin istatistiği | 401 |
| Siteyi yeniden adlandırma, verisini sıfırlama, silme | 401 |
| Yeni site oluşturma | 401 |

Ekranlar: [img/umami-09-ekip-yetkileri.png](img/umami-09-ekip-yetkileri.png) (ekip üyeleri ve rolleri),
[img/umami-10-okur-gorunumu.png](img/umami-10-okur-gorunumu.png) (okur, ekip seçiliyken yalnız bir site).
Rollerin listesi: [Umami: Using teams](https://docs.umami.is/docs/using-teams).

Site bazlı yetki ekip üzerinden veriliyor: her uygulama sahibi grubu için bir ekip, sitesi o ekipte.
40–45 site için ekip ve üyelik yönetimi elle ya da API ile yapılmalı.

Okur, oturum ayrıntısını (şehir, cihaz, tarayıcı, gezdiği sayfalar) görüyor; IP saklanmadığı için IP'yi göremiyor.

## 5. Kesinti izolasyonu

`make kesinti-test` ([kanit/kesinti.txt](kanit/kesinti.txt)) Matomo ve Umami'yi birlikte durdurup dondurdu;
sonuçlar [matomo.md, bölüm 5](matomo.md#5-kesinti-izolasyonu) ile aynı: normal 20 ms, durdurulmuş 19 ms,
donmuş 18 ms (load olayı, medyan), JS hatası 0.

Umami container'ı `docker pause` sonrasında kısa süre "unhealthy" göründü (healthcheck donukken
başarısız oldu), birkaç saniye içinde "healthy" oldu.

## 6. AD girişi (belge düzeyinde değerlendirme)

Kurulum yapılmadı; CLAUDE.md'deki kapsama göre yalnız değerlendirme.

**Umami'de yerleşik AD/LDAP/OIDC girişi yok.** Ortam değişkenleri belgesinde ve SSS'te SSO, OIDC ya da
LDAP geçmiyor ([environment variables](https://docs.umami.is/docs/environment-variables),
[FAQ](https://docs.umami.is/docs/faq)). Image'daki `/sso` sayfası bir kimlik sağlayıcı entegrasyonu değil:
yalnız hazır bir Umami oturum token'ını alıp saklıyor ve yönlendiriyor (`src/app/sso/SSOPage.tsx`).

Seçenekler:

| Seçenek | Ne yapar | Değerlendirme |
| --- | --- | --- |
| **umami-sso** (üçüncü taraf) | Umami'nin `/login` ve `/logout` adreslerini devralan küçük bir OIDC "sidecar"ı. Kullanıcıyı OIDC `sub` ile eşliyor, yeni kullanıcının adını `preferred_username`'den alıyor; `APP_SECRET` Umami ile aynı olmalı ([codeberg.org/vanutp/umami-sso](https://codeberg.org/vanutp/umami-sso)) | Tek yol bu gibi görünüyor, ama 26 commit, 6 yıldız, etiketli sürüm yok, son commit 2026-11-28. Bakım riski yüksek. Mevcut bütün kullanıcıların parolası kullanılamaz yapılmalı (README). Grup → rol/ekip eşlemesi yapıp yapmadığı doğrulanmadı |
| **oauth2-proxy** önde | Umami'nin önüne kimlik doğrulama koyar; AD FS sağlayıcısı var ([oauth2-proxy: ADFS](https://oauth2-proxy.github.io/oauth2-proxy/configuration/providers/adfs)) | Yalnız erişimi kısıtlar; Umami kendi girişini yine ister (çift giriş), rol vermez. Tek başına yeterli değil |
| Umami'ye OIDC/LDAP desteği eklemek (fork) | – | Bakım yükü; önerilmez |

**AD FS gerekir mi?** OIDC tabanlı her seçenek bir OIDC sağlayıcısı istiyor; AD'nin kendisi (LDAP/Kerberos)
OIDC konuşmuyor. AD FS, Windows Server 2016 ve sonrasında OIDC sağlıyor
([Microsoft Learn: AD FS OpenID Connect/OAuth](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/development/ad-fs-openid-connect-oauth-concepts)).
Yani Umami + AD için ya kurumda AD FS (ya da AD'ye bağlı başka bir OIDC sağlayıcı) olmalı, ya da
kurulmalı. **BİDB'ye soru:** Kurumda AD FS ya da başka bir OIDC sağlayıcı var mı?

Karşılaştırma: Matomo'da LoginLdap doğrudan AD'ye LDAP ile bağlanıyor; ek kimlik sağlayıcı gerekmiyor
(grup eşlemesi için script gerekiyor; bkz. [matomo.md, bölüm 6](matomo.md#6-ad--ldap-girişi)).

## 7. Kaynak tüketimi ve veritabanı

`docker stats --no-stream`, Docker VM 2 CPU / 4 GB ([kanit/olcum-bosta.txt](kanit/olcum-bosta.txt),
[olcum-trafik-sirasinda.txt](kanit/olcum-trafik-sirasinda.txt), [olcum-trafik-sonrasi.txt](kanit/olcum-trafik-sonrasi.txt)):

| Container | Boşta | Trafik sırasında | Trafik sonrası |
| --- | --- | --- | --- |
| umami (Node.js) | 163 MiB | 220 MiB | 248 MiB |
| db (PostgreSQL) | 55 MiB | 45 MiB | 46 MiB |
| **Toplam** | **~218 MiB** | **~265 MiB** | **~294 MiB** |

CPU bu yükte %3'ün altında. Uygulamanın belleği trafikle arttı; uzun süreli kullanımda nereye
oturduğu pilotta izlenmeli.

Veritabanı: boş kurulum 9.494 kB → 60 oturum / 212 olay sonrası 9.974 kB. Örnek, günlük büyüme tahmini
için fazla küçük. **Bu bir yük testi değil**; gerçek trafikle pilotta ölçülmeli. Raporlar ham olaylardan
hesaplandığı için büyük veride rapor sorgularının hızı da pilotta izlenmeli.

## 8. Çıkış yolu

`make disa-aktarim-test` ([kanit/disa-aktarim.txt](kanit/disa-aktarim.txt)): `pg_dump` çıktısı yeni bir
veritabanına yüklendi; 30 tablonun hepsinde satır sayısı aynı (ör. `website_event` 215/215, `session` 63/63).
Döküm 126 KB, döküm + yükleme 0,40 sn.

## 9. Faz 2'ye notlar

- `TRUSTED_PROXIES` = F5'in adresi; `PRIVATE_MODE` denenmeli.
- Eski veri silme SQL'i zamanlanmış iş olarak; rapor kaybı nedeniyle saklama süresi ve aylık özet kararı.
- Opt-out: her uygulamanın gizlilik sayfasına `umami.disabled` düğmesi.
- Snippet: `load` sonrası yükleme, GPC kontrolü, `data-before-send` ile kişisel parametre temizliği
  ([tracker.js](../../poc/test-site/html/tracker.js)).
- AD girişi: AD FS sorusu cevaplanmadan Umami için AD girişi planlanamaz.
- GeoIP güncellemesi Umami image güncellemesine bağlı.
