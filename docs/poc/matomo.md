# PoC sonuçları: Matomo

- **Tarih:** 2026-12-08
- **Sürümler:** `matomo:5.14.3-apache`, `mariadb:11.4.14`, LoginLdap 5.2.10, test LDAP `osixia/openldap:2.6.15`
- **Ortam:** Docker Desktop (WSL2), Docker VM'i 2 CPU / 4 GB RAM. Kurulum `make reset` sonrası
  [poc/README.md](../../poc/README.md) adımlarıyla baştan yapıldı; aşağıdaki çıktılar o çalıştırmadan.
- **Kanıtlar:** komut çıktıları [kanit/](kanit/), ekran görüntüleri [img/](img/)

## Özet

| Kontrol | Sonuç | Kanıt |
| --- | --- | --- |
| Script'le kurulum, tekrar çalıştırılabilir | ✅ Kurulum ve ayarlar ~7 sn; arayüzden hiçbir ayar yapılmadı | `make setup-matomo` |
| Archiving yalnız cron'da | ✅ Tarayıcı tetiklemesi kapalı ve zorlanmış; günlük rapor 15–20 dk gecikmeli (aşağıda) | [img/matomo-02](img/matomo-02-ozet-gun.png) |
| IP 2 bayt maskeli, konum tam IP ile | ✅ `195.175.0.0` saklandı, şehir Esenyurt bulundu | [kanit/konum.txt](kanit/konum.txt) |
| Çerezsiz takip | ✅ Zorunlu; opt-out dışında çerez yazılmıyor | [kanit/gizlilik.txt](kanit/gizlilik.txt) |
| DNT / GPC | ✅ İkisinde de 0 istek (GPC tracker'ımızda ele alınıyor; Matomo'nun DNT desteği resmen "deprecated") | [kanit/gizlilik.txt](kanit/gizlilik.txt) |
| Opt-out sayfası | ✅ Gömülü opt-out çalışıyor, sonrasında 0 istek | [img/test-sitesi-gizlilik-opt-out](img/test-sitesi-gizlilik-opt-out.png) |
| URL'deki kişisel parametreler | ✅ Veritabanında 0 kayıt, erişim logunda 0 satır | [kanit/gizlilik.txt](kanit/gizlilik.txt) |
| Ham veri otomatik silme | ✅ Eski ham veri silindi, rapor kaldı | [kanit/saklama.txt](kanit/saklama.txt) |
| Konum (yerel GeoIP) | ✅ DB-IP Lite şehir veritabanı sunucuda; ülke/bölge/şehir raporu | [img/matomo-08](img/matomo-08-konum.png) |
| LDAP girişi | ✅ Grup üyesi girer, yetkisiz ve yanlış parola reddedilir | [kanit/matomo-ldap-giris.txt](kanit/matomo-ldap-giris.txt) |
| LDAP grubu → yetki | ⚠️ Eklentide **yok**; PoC'de script'le çözüldü, verme ve geri alma çalışıyor | [kanit/matomo-ldap-grup.txt](kanit/matomo-ldap-grup.txt) |
| Raporlar | ✅ Anlık, gün/hafta/ay/yıl, sayfa, ziyaret içi sayfa akışı, konum | [img/](img/) |
| Tekil ziyaretçi (çerezsiz) | ⚠️ Tekil ≈ ziyaret; aynı kişi gün içinde ikinci kez gelirse iki tekil sayılıyor | [kanit/tekil-ziyaretci.txt](kanit/tekil-ziyaretci.txt) |
| Kesinti izolasyonu | ✅ Matomo durdurulmuş ya da donmuşken sayfa aynı hızda, JS hatası yok | [kanit/kesinti.txt](kanit/kesinti.txt) |
| Çıkış yolu (SQL dökümü) | ✅ `mariadb-dump` → yeni veritabanı: 40 tablonun 40'ı aynı | [kanit/disa-aktarim.txt](kanit/disa-aktarim.txt) |
| Kaynak tüketimi | Boşta ~410 MiB RAM (3 container) | [kanit/olcum-*.txt](kanit/) |

## 1. Kurulum

Matomo çekirdeğinde komut satırından kurulum yok. [matomo/kurulum.sh](../../poc/matomo/kurulum.sh) web
kurulum sihirbazının adımlarını `curl` ile sırayla gönderiyor, sonra ayarları `console config:set` ve
HTTP API ile yapıyor. Script tekrar çalıştırılınca kurulumu atlıyor, ayarları yeniden uyguluyor.

**Arayüzden yapılan ayar yok.** Aşağıdaki her ayar script'te; Faz 3'te Ansible görevine çevrilebilir.

| Ayar | Nasıl | Değer |
| --- | --- | --- |
| Tarayıcıdan archiving | `config:set` | `enable_browser_archiving_triggering=0`, `browser_archiving_disabled_enforce=1` |
| Arayüz dili | `config:set` | `default_language="tr"` |
| Vekil arkasında istemci IP'si | `config:set` | `proxy_client_headers=["HTTP_X_FORWARDED_FOR"]`, `proxy_ips=["172.16.0.0/12"]` (üretimde F5'in adresi) |
| IP maskeleme | API `PrivacyManager.setAnonymizeIpSettings` | 2 bayt; zenginleştirmede maskeli IP = Hayır; yönlendiren adresin sorgu kısmı atılır |
| Çerezsiz takip | aynı çağrı | `forceCookielessTracking=1` |
| DNT | API `PrivacyManager.activateDoNotTrack` | açık |
| Ham veri silme | API `PrivacyManager.setDeleteLogsSettings` | 180 gün |
| Silme görevinin sıklığı | API `PrivacyManager.setScheduleReportDeletionSettings` | her gün (varsayılan 7 gün) |
| URL'den dışlanan parametreler | API `SitesManager.setGlobalQueryParamExclusion` | `tc`, `email`, `token` |
| GeoIP | sihirbazın son adımı (`setup_geoip2=1`) | DB-IP Lite şehir veritabanı `misc/DBIP-City.mmdb`'ye iner, aylık güncellenir |
| LoginLdap | [matomo/ldap.sh](../../poc/matomo/ldap.sh), `config:set` | bkz. bölüm 6 |

Archiving cron'u ayrı bir container (`cron`): aynı image, `www-data` kullanıcısı, 5 dakikada bir
`core:archive`. Resmi öneri de cron ile archiving ve tarayıcı tetiklemesinin kapatılması
([Matomo FAQ: Auto-Archiving](https://matomo.org/faq/on-premise/how-to-set-up-auto-archiving-of-your-reports/)).

**Bulgu: günlük rapor gecikmesi.** Bugünün raporu en sık `time_before_today_archive_considered_outdated`
saniyede bir (varsayılan 900) yeniden hesaplanıyor (`config/global.ini.php`). 60 ziyaretçilik trafikten
hemen sonra "Ziyaret özeti" 42 ziyaret gösterdi, ham veride 60 vardı; `make archive` "Processed 0
archives" dedi. Rapor geçersiz kılınıp yeniden hesaplanınca 61 oldu. Yani gün/hafta raporu
15–20 dakika geride kalabilir; **anlık ekran** ham veriden okunduğu için gecikmesiz. Faz 2'de bu değer
(ör. 300 sn) ve cron aralığı birlikte ayarlanmalı.

## 2. Gizlilik (KVKK)

Ayarların ekranı: [img/matomo-11-gizlilik-ayarlari.png](img/matomo-11-gizlilik-ayarlari.png),
[img/matomo-12-ham-veri-silme.png](img/matomo-12-ham-veri-silme.png).

### IP maskeleme ve konum

`make konum-test` bilinen iki genel IP ile istek gönderdi ([kanit/konum.txt](kanit/konum.txt)):

| Gönderilen IP | Saklanan IP | Ülke | Bölge | Şehir |
| --- | --- | --- | --- | --- |
| 8.8.8.8 | 8.8.0.0 | us | CA | Mountain View |
| 195.175.39.39 | 195.175.0.0 | tr | 34 | Esenyurt |

Konum tam IP ile bulunuyor, IP maskeli saklanıyor ([Matomo: IP anonimleştirme](https://matomo.org/faq/general/how-does-ip-address-anonymisation-work-in-matomo/)).
Test trafiğindeki bütün ziyaretlerin IP'si de `78.160.0.0` gibi maskeli.

**Yerel ortam uyarısı:** Yerelde bütün istekler aynı (Docker) IP'sinden gelir ve konum bulunamaz.
Konum raporunun bir şey göstermesi için trafik script'i her ziyaretçiye rastgele bir Türk Telekom
IP'si (`X-Forwarded-For`) verdi; Matomo bu başlığı yalnız Docker ağından kabul edecek şekilde ayarlı.
[img/matomo-08-konum.png](img/matomo-08-konum.png)'deki iller bu sahte IP'lerin DB-IP'deki karşılığıdır,
gerçek ziyaretçi dağılımı değildir. DB-IP Lite'ın şehir doğruluğu (195.175.39.39 için "Esenyurt")
gerçek trafikle pilotta değerlendirilmeli.

GeoIP veritabanı sunucuda (`misc/DBIP-City.mmdb`, ~125 MB); konum için dışarıya sorgu gitmiyor.
Veritabanı dosyasını Matomo aylık olarak download.db-ip.com'dan indiriyor (bkz. "Dışarıya giden istekler").
MaxMind GeoLite2 hesap ve lisans anahtarı istediği için PoC'de denenmedi
([Matomo FAQ: DB-IP ve MaxMind](https://matomo.org/faq/how-to/faq_163/)).

### Çerezsiz takip, DNT, GPC, opt-out

`make gizlilik-test` gerçek tarayıcıyla dört durumu denedi ([kanit/gizlilik.txt](kanit/gizlilik.txt)):

| Durum | Matomo'ya giden istek |
| --- | --- |
| Normal ziyaret | 2 |
| DNT açık | 0 |
| GPC açık | 0 |
| Opt-out sonrası | 0 |

- **Çerez:** Normal ziyarette çerez yazılmıyor. Opt-out sonrasında tek çerez `mtm_consent_removed`;
  opt-out'un çerezle çalıştığı resmi belgede de yazıyor ([Matomo FAQ: opt-out](https://matomo.org/faq/how-to/faq_20000/)).
- **DNT:** Tracker'da `setDoNotTrack(true)` ve sunucuda DNT ayarı açık. Sunucu tarafı ayrıca denendi:
  JavaScript olmadan `DNT: 1` başlıklı istek kaydedilmedi. Matomo DNT desteğini **deprecated** ilan etmiş
  ve ileride kaldırılabileceğini yazıyor ([aynı FAQ](https://matomo.org/faq/how-to/faq_20000/)); bu yüzden
  DNT'ye güvenmek yerine tracker'daki kontrol esas alınmalı.
- **GPC:** Matomo'nun tracker'ında da sunucusunda da GPC kontrolü bulunamadı. Test sitesinin
  [tracker.js](../../poc/test-site/html/tracker.js) dosyası `navigator.globalPrivacyControl` açıksa
  hiçbir tracker'ı yüklemiyor. Bu kontrol, uygulamalara verilecek snippet'in parçası olmalı.
- **Opt-out sayfası:** [gizlilik.html](http://localhost:8080/gizlilik.html) Matomo'nun gömülü opt-out'unu
  (`optOutJS`) gösteriyor. Yerelde HTTP kullanıldığı için Matomo "site HTTPS değil" uyarısı veriyor;
  üretimde HTTPS ile kalkar.

### URL'deki kişisel parametreler

Ana sayfadaki bağlantı: `basvuru.html?email=deneme@ornek.com&tc=00000000000&token=test123&kaynak=anasayfa`.

- Matomo'nun global parametre dışlaması ([Matomo FAQ](https://matomo.org/faq/how-to/faq_81/)) yalnız
  sunucu tarafında çalışıyor. İlk denemede tracker tam adresi gönderdi; adres veritabanına temiz yazıldı
  ama **Apache erişim loguna kişisel parametrelerle düştü**.
- Çözüm: [tracker.js](../../poc/test-site/html/tracker.js) adresi göndermeden önce `tc`, `email`, `token`
  parametrelerini siliyor (`setCustomUrl`, `setReferrerUrl`). Sunucu dışlaması ikinci katman olarak kaldı.
- Sonuç: tarayıcıdan giden adres `basvuru.html?kaynak=anasayfa`; veritabanında kişisel parametreli
  kayıt 0, erişim logunda 0 satır. JavaScript'siz doğrudan istekte de sunucu dışlaması parametreleri attı.

### Ham verinin silinmesi

`make saklama-test` ([kanit/saklama.txt](kanit/saklama.txt)): Kasım ve Aralık tarihli ziyaretler
gönderildi, saklama süresi geçici olarak 1 gün yapılıp silme görevi çalıştırıldı.

| | Ham ziyaret (30 Kas, 1 Ara, 7 Ara, 8 Ara) | Kasım raporu |
| --- | --- | --- |
| Önce | 1, 1, 2, 1 | 1 ziyaret |
| Sonra | –, –, 2, 1 | 1 ziyaret |

Ham veri silindi, arşivlenmiş rapor kaldı ([Matomo FAQ: eski ham veriyi silme](https://matomo.org/faq/troubleshooting/faq_42/)).
Görev ilk çalıştırmada yalnız başlangıç işaretini koyuyor, silme ikincisinde oluyor
(`plugins/PrivacyManager/PrivacyManager.php`); sonra en çok `delete_logs_schedule_lowest_interval` günde bir
çalışıyor. Varsayılan 7 gün olduğu için ham veri 180 günü bir haftaya kadar aşabilir; PoC bunu 1 güne indirdi.

**Not:** Silinen dönemin raporu, o döneme ait yeni rapor isteği gelirse (ör. yeni bir segment)
yeniden hesaplanamaz; yalnız arşivlenmiş raporlar kalır.

## 3. Raporlar

| Rapor | Ekran görüntüsü |
| --- | --- |
| Anlık ziyaretçi | [matomo-01-anlik](img/matomo-01-anlik.png) |
| Gün / hafta / ay / yıl | [02](img/matomo-02-ozet-gun.png), [03](img/matomo-03-ozet-hafta.png), [04](img/matomo-04-ozet-ay.png), [05](img/matomo-05-ozet-yil.png) |
| Sayfa bazlı | [matomo-06-sayfalar](img/matomo-06-sayfalar.png) |
| Ziyaret içindeki sayfa akışı | [matomo-07-ziyaret-gunlugu-sayfa-akisi](img/matomo-07-ziyaret-gunlugu-sayfa-akisi.png) |
| Konum (ülke/bölge/şehir) | [matomo-08-konum](img/matomo-08-konum.png) |
| Yönlendiren site | [matomo-09-yonlendiren](img/matomo-09-yonlendiren.png) |
| Tarayıcı / cihaz | [matomo-10-cihaz-tarayici](img/matomo-10-cihaz-tarayici.png) |

Hepsi çekirdekte, ek eklenti gerekmedi. 60 ziyaretçilik trafik iki araca da aynı sayıda istek
gönderdi (212 sayfa görüntüleme, 0 hata).

Menüde ücretli eklentilerin tanıtımları (Huniler, Sıcaklık haritaları, Oturum kayıtları, A/B, AI
Insights) görünüyor; bunlar kapsam dışı. Hangi eklentinin kapatılmasıyla gizlendiği Faz 2'de denenmeli.

### Tekil ziyaretçi (çerezsiz mod)

Çerez olmadığında Matomo ziyaretçiyi bir parmak izi (`config_id`) ile tanıyor: işletim sistemi,
tarayıcı adı ve sürümü, eklentiler, IP, dil, kurulumun gizli tuzu ve **her gün değişen** bir tuzun
hash'i (`core/Tracker/Settings.php`). Eşleşme yalnız son ziyaretin 30 dakikası içinde
(`visit_standard_length=1800`) aranıyor; yeni ziyaret rastgele yeni bir ziyaretçi kimliği alıyor
(`core/Tracker/Visit.php`). Kaynak:
[matomo 5.14.3 core/Tracker](https://github.com/matomo-org/matomo/tree/5.14.3/core/Tracker).

`make tekil-test` aynı "kişiyi" (aynı tarayıcı ve IP) farklı günlerde gönderdi ([kanit/tekil-ziyaretci.txt](kanit/tekil-ziyaretci.txt)):

| Dönem | Gerçek kişi | Matomo tekil | Matomo tekil (`window_look_back_for_visitor=86400`) |
| --- | --- | --- | --- |
| 7 Aralık (aynı kişi 2 ziyaret) | 1 | 2 | 1 |
| Hafta 7–13 Ara | 1 | 3 | 2 |
| Ay Aralık (2 kişi) | 2 | 4 | 3 |

- Varsayılan ayarda **tekil ziyaretçi ≈ ziyaret**.
- `[Tracker] window_look_back_for_visitor = 86400` ile günlük tekil doğru oluyor; ama günlük tuz
  değiştiği için haftalık/aylık tekil, günlük tekillerin toplamına eşit kalıyor.
- Çerezsiz modda haftalık/aylık/yıllık tekil ziyaretçi sayısı kişi sayısı olarak okunmamalı.
  Bu, raporlarda açıklama olarak yazılmalı ya da yönetime "ziyaret" metriği önerilmeli.

## 4. Yetkiler ve okur görünümü

- `view` yetkisi raporları gösteriyor, ayar menülerini göstermiyor
  ([img/matomo-15-okur-gorunumu.png](img/matomo-15-okur-gorunumu.png)).
- `view` yetkisi **ziyaret günlüğünü ve ziyaretçi profilini de gösteriyor** (maskeli IP, sayfa akışı,
  cihaz, şehir). ADR'deki "Dikkat edilecek bulgular" notu PoC'de doğrulandı.
- Matomo 5.14.3'te ziyaret günlüğü ve profili sistem genelinde ya da site bazında kapatılabiliyor;
  kapalıyken "toplulaştırılmış anlık rapor" açılabiliyor (`plugins/Live/SystemSettings.php`,
  `plugins/Live/MeasurableSettings.php`). **PoC'de denenmedi**; uygulama sahiplerine salt okuma
  verilecekse Faz 2'de denenmeli.

## 5. Kesinti izolasyonu

`make kesinti-test` ([kanit/kesinti.txt](kanit/kesinti.txt)): test sitesinin 4 sayfası, her durumda 5 kez açıldı.

| Durum | İçerik görünür (medyan) | load olayı (medyan) | JS hatası |
| --- | --- | --- | --- |
| Normal | 18 ms | 20 ms | 0 |
| Matomo ve Umami durduruldu (`docker stop`) | 18 ms | 19 ms | 0 |
| Donduruldu: bağlantı var, yanıt yok (`docker pause`) | 17 ms | 18 ms | 0 |

İlk sürümde tracker'lar `DOMContentLoaded`'da ekleniyordu. Analitik donunca sayfanın `load` olayı hiç
gelmedi; durdurulunca ~1,2 sn gecikti (dosyadaki "Önce" bölümü). Tracker'lar `load` olayından sonra
eklenince fark kalmadı. **Uygulamalara verilecek snippet bu biçimde olmalı.**

## 6. AD / LDAP girişi

Test LDAP: OpenLDAP, `GG-Analitik-Admin` (analitik.admin), `GG-Analitik-Okur` (analitik.okur), grupsuz
analitik.yetkisiz. LoginLdap ayarları [matomo/ldap.sh](../../poc/matomo/ldap.sh) içinde, `config:set` ile.
Ekran: [img/matomo-13-ldap-ayarlari.png](img/matomo-13-ldap-ayarlari.png).

Giriş testi ([kanit/matomo-ldap-giris.txt](kanit/matomo-ldap-giris.txt)):

| Kullanıcı | Sonuç |
| --- | --- |
| analitik.admin | giriş başarılı, superuser |
| analitik.okur | giriş başarılı, superuser değil (tüm sitelerde view) |
| analitik.yetkisiz | reddedildi (LDAP filtresi yalnız iki grubun üyelerini kabul ediyor) |
| analitik.okur, yanlış parola | reddedildi |

### Bulgu: grup → yetki eşlemesi eklentide yok

ADR'de "LDAP grubundan site bazlı view/admin eşleme var" yazıyordu; **doğru değil**. LoginLdap yetkiyi
yalnız kullanıcı kaydındaki öznitelikten okuyor: "LoginLdap also supports synchronizing access levels using
attributes found in LDAP" (ör. `view: all`, `admin: 1,2,3`, `superuser: 1`). Grupla ilgili tek ayar giriş
filtresi ("Required User Group") ([LoginLdap README](https://github.com/matomo-org/plugin-LoginLdap)).
AD'de bu, kullanıcı nesnelerine öznitelik yazmak (şema değişikliği ya da `extensionAttribute*`) demek.

PoC'deki çözüm: [matomo/ldap-grup-esle.sh](../../poc/matomo/ldap-grup-esle.sh) grup üyelerini
`ldapsearch` ile okuyor, Matomo API ile `GG-Analitik-Admin` → superuser, `GG-Analitik-Okur` → tüm
sitelerde view veriyor; admin grubundan çıkanın superuser yetkisini geri alıyor. Grup değişikliği testi
([kanit/matomo-ldap-grup.txt](kanit/matomo-ldap-grup.txt)): okur admin grubuna eklenince superuser oldu,
çıkarılınca yeniden yalnız view.

Bu script zamanlanmış iş olarak (ör. 15 dakikada bir) çalışmalı; arada gecikme olur. Site bazlı yetki
için (her uygulama sahibine yalnız kendi sitesi) grup adlandırması ve site eşlemesi BİDB ile
kararlaştırılmalı (ör. `GG-Analitik-<site>` → o sitede view).

**Denenmeyenler:** LDAPS (test LDAP düz LDAP), gerçek AD (`sAMAccountName`/`userPrincipalName`,
iç içe gruplar). Gerçek AD ile test BİDB'ye açık soru olarak iletildi.

## 7. Kaynak tüketimi ve veritabanı

`docker stats --no-stream`, Docker VM 2 CPU / 4 GB ([kanit/olcum-bosta.txt](kanit/olcum-bosta.txt),
[olcum-trafik-sirasinda.txt](kanit/olcum-trafik-sirasinda.txt), [olcum-trafik-sonrasi.txt](kanit/olcum-trafik-sonrasi.txt)):

| Container | Boşta | Trafik sırasında | Trafik sonrası |
| --- | --- | --- | --- |
| matomo (Apache + PHP) | 309 MiB | 288 MiB | 277 MiB |
| db (MariaDB) | 102 MiB | 103 MiB | 108 MiB |
| cron | 1 MiB | 1 MiB | 8 MiB |
| **Toplam** | **~412 MiB** | **~392 MiB** | **~393 MiB** |

CPU bu yükte %3'ün altında. 60 ziyaret / 212 sayfa görüntülemenin arşivlenmesi (gün/hafta/ay/yıl)
1,1 sn sürdü.

Veritabanı: boş kurulum 0,95 MB → 60 ziyaret / 212 eylem sonrası 1,44 MB (rapor arşivleri 288 KB dahil).
Bu örnek, günlük büyüme tahmini için fazla küçük; tablo sayfa ayırma payı sonucu bozuyor.
**Bu bir yük testi değil**; 40–45 sitenin gerçek trafiğiyle RAM, CPU ve günlük büyüme pilotta ölçülmeli.

## 8. Çıkış yolu

`make disa-aktarim-test` ([kanit/disa-aktarim.txt](kanit/disa-aktarim.txt)): `mariadb-dump --single-transaction`
çıktısı yeni bir veritabanına yüklendi; 40 tablonun hepsinde satır sayısı aynı (ör. `log_visit` 68/68,
`log_link_visit_action` 224/224). Döküm 509 KB, döküm + yükleme 0,84 sn. Veri ayrıca HTTP API ile
dışa alınabiliyor (PoC'deki bütün ayarlar API ile yapıldı).

## 9. Dışarıya giden istekler (sunucu tarafı)

Ziyaretçinin tarayıcısı yalnız Matomo sunucusuna gidiyor. Matomo **sunucusu** ise PoC'de dışarıya şunlar
için bağlandı:

- Güncelleme kontrolü (panelde "Güncelleme yayınlanmış: Matomo 6.0.0" uyarısı)
- GeoIP veritabanı indirme ve aylık güncelleme (download.db-ip.com)
- LoginLdap eklentisinin indirilmesi (plugins.matomo.org; [matomo/ldap.sh](../../poc/matomo/ldap.sh))

`config/global.ini.php`'de `enable_internet_features = 0` bu bağlantıları kapatıyor; açıklamasına göre
otomatik güncelleme ve GeoIP veritabanı güncellemesi de kapanıyor. Faz 2'de: dış bağlantı kapalı,
eklenti zip'i ve GeoIP dosyası sürümü sabitlenmiş biçimde dağıtılır, GeoIP elle (ör. aylık) güncellenir.
DB-IP Lite'ın lisans koşulları (atıf) o aşamada kontrol edilmeli.

## 10. Faz 2'ye notlar

- **Sürüm:** PoC 5.14.3 ile yapıldı; Matomo'nun güncelleme kontrolü 2026-12-08'de 6.0.0'ın çıktığını
  gösterdi ([img/matomo-02-ozet-gun.png](img/matomo-02-ozet-gun.png)). Faz 2'de 5.x mi 6.x mi kurulacağına
  karar verilmeli; LoginLdap'ın 6.x uyumluluğu kontrol edilmeli.
- Snippet: `load` sonrası yükleme, GPC kontrolü, kişisel parametre temizliği ([tracker.js](../../poc/test-site/html/tracker.js)).
- Vekil: `proxy_ips` F5'in adresine göre yazılmalı; yoksa istemcinin yazdığı `X-Forwarded-For` kabul edilir.
- Günlük rapor gecikmesi: `time_before_today_archive_considered_outdated` ve cron aralığı.
- LDAP grup eşleme script'i: zamanlanmış iş, hata bildirimi, site bazlı grup kuralı.
- Ziyaret günlüğünü okurlara kapatma seçeneği.
- `enable_internet_features = 0` ve GeoIP güncelleme prosedürü.
