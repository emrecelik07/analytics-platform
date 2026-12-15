# ADR-0001: Analitik aracı seçimi

- **Durum:** Karar bekleniyor (Faz 1 masa başı değerlendirme ve Matomo/Umami PoC'si tamamlandı; ekip önerisi Matomo, bkz. docs/yapilacaklar.md)
- **Tarih:** 2026-12-07, PoC sonuçlarıyla güncellendi 2026-12-08
- **Karar verici:** BİDB yöneticisi (Kapı 1)

Bu belge adayları yönetici kararına hazırlar; bir aracı kendisi seçmez. Hücrelerdeki köşeli parantezler (ör. `[M2]`) sondaki kaynak listesine bağlanır. `[PoC-M]` ve `[PoC-U]` yerel PoC'nin sonuç belgeleridir (komut çıktısı ve ekran görüntüsüyle). ❓ ile işaretli hücreler kaynakla doğrulanamadı.

## Bağlam

ESTÜ'nün 40–45 uygulaması için sayfa ziyareti, tekil ziyaretçi, gezilen sayfalar, konum, yönlendiren site, tarayıcı/cihaz istatistikleri; anlık ve günlük/haftalık/aylık/yıllık raporlar. Veri kurum dışına çıkmaz, KVKK'ya uygun ayarlanır, panel girişi AD ile yapılır, uygulama sahiplerine yalnız kendi siteleri için salt okuma yetkisi verilir. Altyapı: tek VM'de container + DBA'nın yönettiği ayrı veritabanı sunucusu (MySQL/MariaDB ya da PostgreSQL).

**BİDB notu (2026-12-15):** AD entegrasyonu son aşamaya ertelendi; yerel ve test ortamında araçların kendi kullanıcı girişi kullanılacak. Bu, AD/LDAP satırını kararın ön koşulu olmaktan çıkarır ama ileride yine gerekecek. F5 ve sunucu kurulumu bu aşamanın dışında; Compose ve Ansible yerelde denenecek.

## Değerlendirme tablosu

Plausible CE, GoatCounter ve Rybbit masa başında elendi; onların ❓ hücreleri PoC kapsamında değildi ve öyle bırakıldı.

| Ölçüt | Matomo On-Premise | Umami | Plausible CE | GoatCounter | Rybbit |
| --- | --- | --- | --- | --- | --- |
| **Lisans** | GPL v3+ [M1]. Bazı eklentiler ücretli (Premium Features) [M13]; ihtiyacımız olan özellikler çekirdekte ve ücretsiz LoginLdap eklentisinde | MIT [U1] | AGPL v3; tracker MIT [P2] | EUPL-1.2 (hafif değiştirilmiş) [G2] | AGPL-3 [R1] |
| **Lisans değiştirme geçmişi** | Çekirdek lisansında değişiklik bulunamadı ❓; ücretli eklenti modeli var | Değişiklik bulunamadı ❓ | 2024'te (v2.1.0) Community/Enterprise ayrımı: SSO, funnels, Sites API gibi özellikler CE dışına alındı [P3][P6] | Değişiklik bulunamadı ❓ | Değişiklik bulunamadı ❓; proje genç |
| **Olgunluk** | 2007'den beri (Piwik adıyla) ❓kaynak eklenecek; PoC 5.14.3 ile yapıldı. Matomo'nun güncelleme kontrolü 2026-12-08'de 6.0.0'ın çıktığını gösterdi [PoC-M] | v3 sürümünde (MySQL desteği kaldırıldı) [U2]; PoC 3.5.1 ile yapıldı [PoC-U] | v3.2.1 (2026-05) [P5] | v2.7.0 (2025-12) [G2] | v2.x; 2025'te çıktı ❓ |
| **Bakım** | Düzenli minor sürümler (5.11 → 5.14, 2026) [M9] | Aktif ❓ (son sürüm tarihi doğrulanacak) | CE yılda iki uzun dönem sürüm; güvenlik yamaları çıkıyor [P2][P5] | Aktif ama son sürüm 2025-12; 12 ayda 161 commit [G2] | Aktif; sürümlerde CVE yamaları [R4] |
| **Arkası** | Matomo ekibi + topluluk; LoginLdap'ı da Matomo geliştiriyor [M2]. Şirket yapısı ❓ | Umami Software (bulut hizmeti de satıyor) [U1] | Plausible Insights OÜ (Estonya) [P5] | Tek geliştirici (Martin Tournoij) [G3] | Bulut hizmeti de satan ekip [R1]; ekip büyüklüğü ❓ |
| **AD / LDAP girişi** | ✅ LoginLdap eklentisi: ücretsiz, GPL, Matomo ekibi geliştiriyor [M2]. Test LDAP ile giriş çalıştı [PoC-M]. ⚠️ **Grup → yetki eşlemesi yok**: yetki yalnız kullanıcı özniteliğinden okunuyor [M17]; PoC'de grup eşlemesi script'le yapıldı [PoC-M]. LDAPS ve gerçek AD denenmedi | ❌ Yerleşik yok [U6][U10]. Üçüncü taraf OIDC sidecar'ı var (genç, tek geliştirici) [U5]; AD için önde bir OIDC sağlayıcısı, ör. AD FS 2016+ gerekir [X1] [PoC-U] | ❌ SSO yalnız ücretli bulutta, CE'de yok [P2] | ❌ Bulunamadı ❓ | ❌ Bulunamadı ❓ |
| **Veritabanı** | Yalnız MySQL / MariaDB [M3] | Yalnız PostgreSQL (12.14+) [U1][U2] | PostgreSQL + **ClickHouse** [P1] | SQLite ya da PostgreSQL [G1] | PostgreSQL + **ClickHouse** + **Redis** [R2] |
| **Çerezsiz takip** | ✅ "Force tracking without cookies" ayarı [M4]; PoC'de çerez yazılmadı (opt-out çerezi hariç) [PoC-M] | ✅ Çerezsiz tasarım [U1]; PoC'de doğrulandı [PoC-U] | ✅ Çerezsiz [P2] | ✅ [G3] | ✅ [R1] |
| **Çerezsiz modda tekil ziyaretçi** | ⚠️ Ziyaretçi parmak izi günlük tuzla ve 30 dk pencereyle eşleşiyor; varsayılanda tekil ≈ ziyaret. Ayarla günlük tekil düzelir, haftalık/aylık tekil günlüklerin toplamı olur [PoC-M] | ✅ Ay içinde doğru; ⚠️ tuz ayda bir değiştiği için ay sınırını geçen dönemde aynı kişi yeniden sayılıyor [PoC-U] | Çok günlük tekil ziyaretçi her gün yeniden sayılıyor [P4] | ❓ | ❓ |
| **IP maskeleme** | ✅ 1–3 bayt maskeleme; konum tam IP ile bulunup IP sonra maskelenebiliyor [M5][M6]. PoC'de 2 bayt: `195.175.39.39` → `195.175.0.0`, şehir bulundu [PoC-M] | ✅ IP hiç saklanmıyor (oturum tablosunda IP sütunu yok); yalnız konum ve oturum hash'i için kullanılıyor [PoC-U] | Çerez ya da kalıcı kimlik yok [P4]; ziyaretçi, günlük değişen salt + IP + tarayıcı bilgisinin hash'i [P7] | Benzersiz kimlikle takip etmediği belirtiliyor [G3]; IP işleme ❓ | ❓ PoC |
| **DNT / GPC / opt-out** | DNT var ama resmen "deprecated" [M14]; GPC desteği yok (snippet'te ele alındı); gömülü opt-out formu [M14]. PoC'de üçünde de 0 istek [PoC-M] | DNT `data-do-not-track` ile, "deprecated" [U7]; GPC yok (snippet'te); hazır opt-out sayfası yok, `localStorage` bayrağı [U8]. PoC'de üçünde de 0 istek [PoC-U] | – | – | – |
| **URL'deki kişisel parametreler** | Sunucu tarafında global dışlama [M15]; tek başına yetmiyor (Apache erişim loguna düşüyor), PoC'de tracker'da da temizlendi [PoC-M] | Sunucu tarafında ayar bulunamadı; tracker'ın `data-before-send` kancasıyla temizlendi [U7][PoC-U] | – | – | – |
| **Saklama süresi (otomatik silme)** | ✅ Ham veriyi düzenli silme ayarı; raporlar ayrı tutulabiliyor [M7]. PoC'de ham veri silindi, rapor kaldı [PoC-M] | ❌ Yerleşik otomatik silme yok [U4]; PoC'de SQL script'i yazıldı ve çalıştı. ⚠️ Raporlar ham veriden hesaplandığı için **silinen dönemin raporu da gidiyor** [PoC-U] | ❓ | ❓ | ❓ |
| **Çok site + site bazlı yetki** | ✅ Rol site bazında: View / Write / Admin / Superuser [M8]. ⚠️ View yetkisi ziyaret günlüğünü de gösteriyor (PoC'de doğrulandı) [M12][PoC-M] | ✅ Teams; "View only" rolü var [U3]. PoC'de okur yalnız ekibin sitesini gördü, değişiklikler 401 [PoC-U] | ✅ Viewer rolü var ❓ CE'de doğrulanacak | ❓ | ✅ Organizasyon bazlı ekip [R1] ❓ site bazlı ince yetki |
| **Resmi Docker image** | ✅ Docker Official Image (`matomo`) [M10] | ✅ `docker.umami.is/umami-software/umami` [U1] (PoC'de `ghcr.io` adresi) | ✅ `ghcr.io/plausible/community-edition` [P1] | ✅ `arp242/goatcounter` [G4] | ✅ `ghcr.io/rybbit-io/*` [R2] |
| **Kaynak tüketimi** | Boşta ~410 MiB RAM (uygulama + MariaDB + cron), 60 ziyaretçilik trafikte CPU %3'ün altında; yük testi değil [PoC-M] | Boşta ~220 MiB, trafik sonrası ~290 MiB RAM (uygulama + PostgreSQL), CPU %3'ün altında; yük testi değil [PoC-U] | ≥2 GB RAM önerisi (ClickHouse) [P1] | Tek statik binary [G1]; hafif olması beklenir, ölçülecek | ≥2 GB RAM önerisi [R3] |
| **Çıkış yolu** | SQL dökümü (MariaDB): PoC'de yeni veritabanına geri yüklendi, 40 tablonun hepsi aynı [PoC-M] + HTTP API | SQL dökümü (PostgreSQL): PoC'de geri yüklendi, 30 tablonun hepsi aynı [PoC-U] | CSV dışa aktarma [P3] | Dışa aktarma var [G3] | ❓ |
| **Ekibe uygunluk** | PHP; çok kapsamlı belge | Node.js / Next.js | Elixir + ClickHouse | Go | Node.js + ClickHouse |
| **Gerekli raporlar** | Anlık sayaçlar [M9], ziyaret günlüğü [M12], bölge/şehir konumu [M11]; ziyaret içi sayfa akışı ve dönem raporları PoC'de görüldü. ⚠️ Gün/hafta raporu archiving nedeniyle 15–20 dk gecikmeli; anlık ekran gecikmesiz [PoC-M] | Anlık, dönemler, oturum içi sayfa akışı, journeys [U1], şehir düzeyi konum PoC'de görüldü; raporlar gecikmesiz [PoC-U] | Ziyaret içi sayfa akışı yok gibi ❓; **çok günlük tekil ziyaretçi her gün yeniden sayılıyor** [P4] | Sınırlı rapor seti ❓ | Journeys var [R1]; ürün analitiği ağırlıklı |
| **İşletme karmaşıklığı** | Uygulama + DB + **archiving cron**'u [M16] (+ LDAP grup eşleme işi) | Uygulama + DB (en basiti) (+ eski veri silme işi; AD için OIDC sidecar + OIDC sağlayıcı) | Uygulama + PostgreSQL + **ClickHouse** | Uygulama + DB | Uygulama + PostgreSQL + **ClickHouse** + **Redis** |

## Eleme

| Aday | Durum | Gerekçe |
| --- | --- | --- |
| Matomo | **PoC'ye** | Tüm zorunlu ölçütleri belgeye göre karşılayan tek aday: AD/LDAP ücretsiz, site bazlı yetki, ham veri saklama süresi, konum için tam IP + saklarken maskeleme. Ek servis gerektirmiyor. (PoC notu: LDAP grubundan yetki eşlemesi eklentide yok, script gerekiyor) |
| Umami | **PoC'ye** (yedek) | En sade kurulum, MIT lisans, PostgreSQL, salt okuma rolü var. Eksikleri: AD/LDAP yok, otomatik veri silme yok. Bunlar ek bileşenle (OIDC proxy + AD FS?) ve zamanlanmış SQL işiyle kapatılabilir mi, PoC gösterecek. (PoC notu: AD için üçüncü taraf OIDC sidecar'ı + AD FS gibi bir OIDC sağlayıcı gerekiyor; SQL ile silme çalışıyor ama silinen dönemin raporunu da siliyor) |
| Plausible CE | Elendi | ClickHouse ek servis gerektiriyor; SSO CE'de yok; çok günlük tekil ziyaretçi sayısı tanımı gereği şişiyor (haftalık/aylık/yıllık rapor hedefiyle çatışıyor); lisans ayrımı geçmişi var |
| GoatCounter | Elendi | AD/LDAP yok, tek geliştirici (devamlılık riski), rapor seti sınırlı |
| Rybbit | Elendi | ClickHouse + Redis (3 ayrı veri servisi); ürün analitiği yönelimli (kapsam dışı); genç proje; AD/LDAP bulunamadı |

## PoC'de doldurulacaklar (Matomo ve Umami)

Ayrıntı ve kanıtlar: [docs/poc/matomo.md](../poc/matomo.md), [docs/poc/umami.md](../poc/umami.md).

- [x] **Kaynak kullanımı:** boşta Matomo ~410 MiB, Umami ~220 MiB RAM; 60 ziyaretçilik trafikte CPU %3'ün altında. Günlük DB büyümesi bu küçük örnekle tahmin edilemedi; yük ve büyüme pilotta gerçek trafikle ölçülmeli.
- [x] **Raporlar:** iki araçta da anlık ziyaretçi, gün/hafta/ay/yıl, sayfa bazlı rapor, ziyaret içi sayfa akışı ve şehir düzeyi konum var (ekran görüntüleri `docs/poc/img/`). Matomo'nun dönem raporları 15–20 dk gecikmeli.
- [x] **Çerezsiz tekil ziyaretçi:** Matomo'da tekil ≈ ziyaret (ayarla günlük düzelir, haftalık/aylık düzelmez). Umami'de ay içinde doğru, ay sınırında çift sayım. İkisinde de uzun dönem tekil sayısı kişi sayısı olarak okunmamalı.
- [x] **IP maskeleme + konum:** Matomo IP'yi 2 bayt maskeli saklıyor, şehri tam IP ile buluyor. Umami IP saklamıyor. Yerelde gerçek konum dağılımı ölçülemez (sahte IP'lerle denendi).
- [x] **Opt-out, DNT/GPC:** ikisinde de DNT, GPC ve opt-out sonrası 0 istek. GPC iki araçta da yok, snippet'te ele alındı. DNT iki araçta da "deprecated". Umami'nin hazır opt-out sayfası yok.
- [x] **LDAP girişi:** Matomo + test OpenLDAP ile giriş çalışıyor. Grup → yetki eşlemesi eklentide yok; script'le yapıldı, verme ve geri alma doğrulandı.
- [x] **Umami:** AD girişi yerleşik değil; üçüncü taraf OIDC sidecar'ı + AD FS (ya da başka OIDC sağlayıcı) gerekir (belge düzeyinde). Eski veri silme SQL'i yazıldı ve çalışıyor; silinen dönemin raporu da kayboluyor.
- [x] **Çıkış yolu:** iki aracın SQL dökümü yeni veritabanına geri yüklendi, bütün tablolar aynı.

Ek PoC bulgusu (iki araç için ortak): kesinti testinde tracker'lar sayfa yüklenirken eklendiğinde analitiğin donması sayfanın `load` olayını engelledi; tracker'lar `load` sonrasına alınınca analitik durmuş ya da donmuşken sayfa açılışı değişmedi. Uygulamalara verilecek snippet buna göre yazılmalı.

## Dikkat edilecek bulgular

- **Matomo'da "view" yetkisi ziyaretçi günlüğünü de gösterir.** View yetkisi olan her kullanıcı ziyaretçi ayrıntılarını (maskeli IP, ziyaret geçmişi) görebiliyor [M12]; PoC'de doğrulandı. Matomo 5.14.3'te ziyaret günlüğü site bazında kapatılabiliyor [PoC-M]; uygulama sahiplerine salt okuma verilecekse Faz 2'de denenmeli.
- **Matomo 6.0.0 çıktı** (PoC'deki güncelleme kontrolüne göre) [PoC-M]. Kurulum 5.x ile yapılırsa yakında major yükseltme gerekecek; LoginLdap'ın 6.x uyumluluğu ve güncelleme prosedürü (Faz 3) bunu hesaba katmalı.
- **Matomo sunucusu dışarıya bağlanıyor** (güncelleme kontrolü, GeoIP indirme, eklenti indirme). `enable_internet_features = 0` ile kapatılabiliyor; o zaman GeoIP elle güncellenir [PoC-M].
- **Umami'de ham veri silmek raporları da siler.** 180 günlük saklama ile yıllık rapor tutulamaz; ya saklama süresi uzatılmalı (KVKK değerlendirmesi) ya da silmeden önce özet alınmalı [PoC-U].
- **Vekil arkasında istemci IP'si:** iki araçta da güvenilen vekil (F5) adresi ayarlanmalı; Umami'de ayarsızken istemcinin yazdığı `X-Forwarded-For` kullanılıyor [PoC-U][U6].
- Dokümandaki "archiving" terimi Matomo'ya özgü; kesinti izolasyonu tablosu Matomo'nun mimarisine uygun yazılmış.

## Karar

_Kapı 1 toplantısında BİDB yöneticisi tarafından doldurulacak._

## Kaynaklar

**PoC**
- [PoC-M] Matomo PoC sonuçları: [docs/poc/matomo.md](../poc/matomo.md)
- [PoC-U] Umami PoC sonuçları: [docs/poc/umami.md](../poc/umami.md)

**Matomo**
- [M1] IPAnonymizer.php lisans başlığı (GPL v3+): https://sources.debian.org/src/matomo/5.5.1%2Bdfsg-3/plugins/PrivacyManager/IPAnonymizer.php
- [M2] LoginLdap eklentisi: https://plugins.matomo.org/LoginLdap
- [M3] Desteklenen veritabanları: https://matomo.org/faq/how-to-install/faq_55/
- [M4] Çerezsiz takibi zorlama: https://matomo.org/faq/how-do-i-enforce-tracking-without-cookies/
- [M5] Gizlilik ayarları, IP maskeleme ve konum: https://matomo.org/privacy-how-to/
- [M6] IP anonimleştirme nasıl çalışır: https://matomo.org/faq/general/how-does-ip-address-anonymisation-work-in-matomo/
- [M7] Eski ham veriyi silme: https://matomo.org/faq/troubleshooting/faq_42/
- [M8] Kullanıcı rolleri: https://fr.matomo.org/faq/general/user-roles-in-matomo/
- [M9] Sürüm notları (5.13), 5.14 ve 6.0 beta haberi: https://matomo.org/changelog/matomo-5-13-0/ · https://www.linuxcompatible.org/story/matomo-5140-adds-privacysafe-realtime-analytics/
- [M10] Docker Official Image: https://hub.docker.com/r/library/matomo
- [M11] Coğrafi konum kurulumu: https://fr.matomo.org/docs/geo-locate/
- [M12] PRIVACY.md: https://sources.debian.org/src/matomo/5.8.0-1/PRIVACY.md
- [M13] Premium Features notu (5.6.0 sürüm notu): https://matomo.org/changelog/matomo-5-6-0/
- [M14] Opt-out formu ve DNT'nin "deprecated" olması: https://matomo.org/faq/how-to/faq_20000/
- [M15] URL sorgu parametrelerini dışlama: https://matomo.org/faq/how-to/faq_81/
- [M16] Archiving cron'u ve tarayıcı tetiklemesini kapatma: https://matomo.org/faq/on-premise/how-to-set-up-auto-archiving-of-your-reports/
- [M17] LoginLdap README, "Matomo Access Synchronization": https://github.com/matomo-org/plugin-LoginLdap

**Umami**
- [U1] GitHub deposu: https://github.com/umami-software/umami
- [U2] v3.0.0 sürüm notu: https://github.com/umami-software/umami/releases/tag/v3.0.0
- [U3] Teams belgesi: https://docs.umami.is/docs/using-teams
- [U4] Otomatik silme olmadığına dair not: https://docs.pikapods.com/apps/umami
- [U5] Üçüncü taraf OIDC sidecar: https://codeberg.org/vanutp/umami-sso
- [U6] Ortam değişkenleri (TRUSTED_PROXIES, PRIVATE_MODE; SSO/OIDC/LDAP değişkeni yok): https://docs.umami.is/docs/environment-variables
- [U7] Tracker ayarları (`data-do-not-track`, `data-before-send`): https://docs.umami.is/docs/tracker-configuration
- [U8] Kendi ziyaretlerini dışlama (`umami.disabled`): https://docs.umami.is/docs/exclude-my-own-visits
- [U9] Varsayılan yönetici hesabı: https://docs.umami.is/docs/login
- [U10] SSS: https://docs.umami.is/docs/faq

**Kimlik sağlayıcı**
- [X1] AD FS OpenID Connect/OAuth (AD FS 2016 ve sonrası): https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/development/ad-fs-openid-connect-oauth-concepts
- [X2] oauth2-proxy ADFS sağlayıcısı: https://oauth2-proxy.github.io/oauth2-proxy/configuration/providers/adfs

**Plausible CE**
- [P1] CE kurulum deposu: https://github.com/plausible/community-edition
- [P2] README (Cloud / CE farkları): https://raw.githubusercontent.com/plausible/analytics/master/README.md
- [P3] Sürüm notları (v2.1.0, CE ayrımı): https://www.Github.com/plausible/analytics/releases
- [P4] Tekil ziyaretçi tartışması: https://github.com/plausible/analytics/discussions/970
- [P5] Proje özeti (son sürüm, şirket): https://www.opentechhub.io/plausible/
- [P6] CE duyurusu: https://ingest.plausible.io/blog/community-edition
- [P7] Plausible'ın ziyaretçi kimliği tanımı (karşılaştırma sayfası): https://docs.sealmetrics.com/compare/plausible.md

**GoatCounter**
- [G1] README: https://raw.githubusercontent.com/arp242/goatcounter/master/README.md
- [G2] Bakım durumu ve lisans: https://ideaproof.io/open-source/project/goatcounter
- [G3] Özellikler ve geliştirici: https://www.linuxlinks.com/goatcounter-web-analytics-platform/
- [G4] v2.7.0 sürümü ve Docker image: https://newreleases.io/project/github/arp242/goatcounter/release/v2.7.0

**Rybbit**
- [R1] GitHub deposu: https://github.com/rybbit-io/rybbit
- [R2] Self-host bileşenleri: https://railway.com/deploy/rybbit-29
- [R3] Kurulum gereksinimleri: https://xcloud.host/what-is-rybbit-analytics/index.md
- [R4] v2.10.0 sürüm notu: https://newreleases.io/project/github/rybbit-io/rybbit/release/v2.10.0
