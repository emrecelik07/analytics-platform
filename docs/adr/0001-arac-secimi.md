# ADR-0001: Analitik aracı seçimi

- **Durum:** Taslak (Faz 1, masa başı değerlendirme tamamlandı; PoC bekleniyor)
- **Tarih:** 2026-12-07
- **Karar verici:** BİDB yöneticisi (Kapı 1)

Bu belge adayları yönetici kararına hazırlar; bir aracı kendisi seçmez. Hücrelerdeki köşeli parantezler (ör. `[M2]`) sondaki kaynak listesine bağlanır. ❓ ile işaretli hücreler kaynakla doğrulanamadı ve PoC'de ya da ek okumayla kapatılacak.

## Bağlam

ESTÜ'nün 40–45 uygulaması için sayfa ziyareti, tekil ziyaretçi, gezilen sayfalar, konum, yönlendiren site, tarayıcı/cihaz istatistikleri; anlık ve günlük/haftalık/aylık/yıllık raporlar. Veri kurum dışına çıkmaz, KVKK'ya uygun ayarlanır, panel girişi AD ile yapılır, uygulama sahiplerine yalnız kendi siteleri için salt okuma yetkisi verilir. Altyapı: tek VM'de container + DBA'nın yönettiği ayrı veritabanı sunucusu (MySQL/MariaDB ya da PostgreSQL).

## Değerlendirme tablosu

| Ölçüt | Matomo On-Premise | Umami | Plausible CE | GoatCounter | Rybbit |
| --- | --- | --- | --- | --- | --- |
| **Lisans** | GPL v3+ [M1]. Bazı eklentiler ücretli (Premium Features) [M13]; ihtiyacımız olan özellikler çekirdekte ve ücretsiz LoginLdap eklentisinde | MIT [U1] | AGPL v3; tracker MIT [P2] | EUPL-1.2 (hafif değiştirilmiş) [G2] | AGPL-3 [R1] |
| **Lisans değiştirme geçmişi** | Çekirdek lisansında değişiklik bulunamadı ❓; ücretli eklenti modeli var | Değişiklik bulunamadı ❓ | 2024'te (v2.1.0) Community/Enterprise ayrımı: SSO, funnels, Sites API gibi özellikler CE dışına alındı [P3][P6] | Değişiklik bulunamadı ❓ | Değişiklik bulunamadı ❓; proje genç |
| **Olgunluk** | 2007'den beri (Piwik adıyla) ❓kaynak eklenecek; 5.x serisi kararlı, 6.0 beta yolda [M9] | v3 sürümünde (MySQL desteği kaldırıldı) [U2] | v3.2.1 (2026-05) [P5] | v2.7.0 (2025-12) [G2] | v2.x; 2025'te çıktı ❓ |
| **Bakım** | Düzenli minor sürümler (5.11 → 5.14, 2026) [M9] | Aktif ❓ (son sürüm tarihi doğrulanacak) | CE yılda iki uzun dönem sürüm; güvenlik yamaları çıkıyor [P2][P5] | Aktif ama son sürüm 2025-12; 12 ayda 161 commit [G2] | Aktif; sürümlerde CVE yamaları [R4] |
| **Arkası** | Matomo ekibi + topluluk; LoginLdap'ı da Matomo geliştiriyor [M2]. Şirket yapısı ❓ | Umami Software (bulut hizmeti de satıyor) [U1] | Plausible Insights OÜ (Estonya) [P5] | Tek geliştirici (Martin Tournoij) [G3] | Bulut hizmeti de satan ekip [R1]; ekip büyüklüğü ❓ |
| **AD / LDAP girişi** | ✅ LoginLdap eklentisi: ücretsiz, GPL, Matomo ekibi geliştiriyor; LDAPS ve LDAP grubundan site bazlı view/admin eşleme var [M2] | ❌ Yerleşik yok; yalnız üçüncü taraf OIDC proxy'leri var [U5] | ❌ SSO yalnız ücretli bulutta, CE'de yok [P2] | ❌ Bulunamadı ❓ | ❌ Bulunamadı ❓ |
| **Veritabanı** | Yalnız MySQL / MariaDB [M3] | Yalnız PostgreSQL (12.14+) [U1][U2] | PostgreSQL + **ClickHouse** [P1] | SQLite ya da PostgreSQL [G1] | PostgreSQL + **ClickHouse** + **Redis** [R2] |
| **Çerezsiz takip** | ✅ "Force tracking without cookies" ayarı [M4] | ✅ Çerezsiz tasarım [U1] | ✅ Çerezsiz [P2] | ✅ [G3] | ✅ [R1] |
| **IP maskeleme** | ✅ 1–3 bayt maskeleme; konum tam IP ile bulunup IP sonra maskelenebiliyor [M5][M6] | ❓ PoC'de bakılacak | Çerez ya da kalıcı kimlik yok [P4]; ziyaretçi, günlük değişen salt + IP + tarayıcı bilgisinin hash'i [P7] | Benzersiz kimlikle takip etmediği belirtiliyor [G3]; IP işleme ❓ | ❓ PoC |
| **Saklama süresi (otomatik silme)** | ✅ Ham veriyi düzenli silme ayarı; raporlar ayrı tutulabiliyor [M7] | ❌ Yerleşik otomatik silme yok; SQL ile elle [U4] | ❓ | ❓ | ❓ |
| **Çok site + site bazlı yetki** | ✅ Rol site bazında: View / Write / Admin / Superuser [M8] | ✅ Teams; "View only" rolü var [U3] | ✅ Viewer rolü var ❓ CE'de doğrulanacak | ❓ | ✅ Organizasyon bazlı ekip [R1] ❓ site bazlı ince yetki |
| **Resmi Docker image** | ✅ Docker Official Image (`matomo`) [M10] | ✅ `docker.umami.is/umami-software/umami` [U1] | ✅ `ghcr.io/plausible/community-edition` [P1] | ✅ `arp242/goatcounter` [G4] | ✅ `ghcr.io/rybbit-io/*` [R2] |
| **Kaynak tüketimi** | PoC'de ölçülecek | PoC'de ölçülecek | ≥2 GB RAM önerisi (ClickHouse) [P1] | Tek statik binary [G1]; hafif olması beklenir, ölçülecek | ≥2 GB RAM önerisi [R3] |
| **Çıkış yolu** | SQL dökümü (MySQL) + API ❓ | SQL dökümü (PostgreSQL) | CSV dışa aktarma [P3] | Dışa aktarma var [G3] | ❓ |
| **Ekibe uygunluk** | PHP; çok kapsamlı belge | Node.js / Next.js | Elixir + ClickHouse | Go | Node.js + ClickHouse |
| **Gerekli raporlar** | Anlık sayaçlar [M9], ziyaret günlüğü [M12], bölge/şehir konumu [M11]; ziyaret içi sayfa akışı ❓ PoC | Anlık ❓, journeys [U1] ❓ PoC | Ziyaret içi sayfa akışı yok gibi ❓; **çok günlük tekil ziyaretçi her gün yeniden sayılıyor** [P4] | Sınırlı rapor seti ❓ | Journeys var [R1]; ürün analitiği ağırlıklı |
| **İşletme karmaşıklığı** | Uygulama + DB + **archiving cron**'u | Uygulama + DB (en basiti) | Uygulama + PostgreSQL + **ClickHouse** | Uygulama + DB | Uygulama + PostgreSQL + **ClickHouse** + **Redis** |

## Eleme

| Aday | Durum | Gerekçe |
| --- | --- | --- |
| Matomo | **PoC'ye** | Tüm zorunlu ölçütleri belgeye göre karşılayan tek aday: AD/LDAP ücretsiz, site bazlı yetki, ham veri saklama süresi, konum için tam IP + saklarken maskeleme. Ek servis gerektirmiyor |
| Umami | **PoC'ye** (yedek) | En sade kurulum, MIT lisans, PostgreSQL, salt okuma rolü var. Eksikleri: AD/LDAP yok, otomatik veri silme yok. Bunlar ek bileşenle (OIDC proxy + AD FS?) ve zamanlanmış SQL işiyle kapatılabilir mi, PoC gösterecek |
| Plausible CE | Elendi | ClickHouse ek servis gerektiriyor; SSO CE'de yok; çok günlük tekil ziyaretçi sayısı tanımı gereği şişiyor (haftalık/aylık/yıllık rapor hedefiyle çatışıyor); lisans ayrımı geçmişi var |
| GoatCounter | Elendi | AD/LDAP yok, tek geliştirici (devamlılık riski), rapor seti sınırlı |
| Rybbit | Elendi | ClickHouse + Redis (3 ayrı veri servisi); ürün analitiği yönelimli (kapsam dışı); genç proje; AD/LDAP bulunamadı |

## PoC'de doldurulacaklar (Matomo ve Umami)

- [ ] Kaynak kullanımı: boşta ve test trafiğinde RAM/CPU, günlük DB büyümesi
- [ ] Raporlar: anlık ziyaretçi, gün/hafta/ay/yıl dönemleri, sayfa bazlı rapor, ziyaret içindeki sayfa akışı, şehir düzeyi konum
- [ ] Haftalık/aylık tekil ziyaretçi, çerezsiz modda nasıl hesaplanıyor
- [ ] IP maskeleme + konum doğruluğu (Matomo: "zenginleştirmede maskeli IP'yi kullan" = Hayır)
- [ ] Opt-out sayfası, DNT/GPC uyumu
- [ ] LDAP girişi: test OpenLDAP container'ı ile; Matomo'da grup → site yetkisi eşlemesi
- [ ] Umami: OIDC proxy ile AD girişi mümkün mü; otomatik veri silme için cron ile SQL
- [ ] Çıkış yolu: SQL dökümünden geri yükleme

## Dikkat edilecek bulgular

- **Matomo'da "view" yetkisi ziyaretçi günlüğünü de gösterir.** View yetkisi olan her kullanıcı ziyaretçi ayrıntılarını (IP, ziyaret geçmişi) görebiliyor [M12]. Uygulama sahiplerine salt okuma verilecekse IP maskeleme zorunlu olmalı, gerekirse ziyaret günlüğü site bazında kapatılmalı.
- **Matomo 6.0 betası yolda** [M9]. Kurulum 5.x ile yapılırsa yakında major yükseltme gerekecek; güncelleme prosedürü (Faz 3) bunu hesaba katmalı.
- Dokümandaki "archiving" terimi Matomo'ya özgü; kesinti izolasyonu tablosu Matomo'nun mimarisine uygun yazılmış.

## Karar

_Kapı 1 toplantısında BİDB yöneticisi tarafından doldurulacak._

## Kaynaklar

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

**Umami**
- [U1] GitHub deposu: https://github.com/umami-software/umami
- [U2] v3.0.0 sürüm notu: https://github.com/umami-software/umami/releases/tag/v3.0.0
- [U3] Teams belgesi: https://docs.umami.is/docs/using-teams
- [U4] Otomatik silme olmadığına dair not: https://docs.pikapods.com/apps/umami
- [U5] Üçüncü taraf OIDC sidecar: https://codeberg.org/vanutp/umami-sso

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
