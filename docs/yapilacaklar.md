# Yapılacaklar ve durum

Son güncelleme: 2026-12-16. Bu dosya ekip içi devir notudur: nerede kaldık, sırada ne var, kim neyi bekliyor.

## Nerede kaldık

- **Faz 1 tamam:** Beş aday masa başında karşılaştırıldı, Matomo ve Umami yerelde PoC ile denendi. Sonuçlar ve kanıtlar `docs/adr/0001-arac-secimi.md`, `docs/poc/matomo.md`, `docs/poc/umami.md` dosyalarında. PoC ortamı `poc/` klasöründe (`poc/README.md`).
- **Ekip kararı (2026-12-15): Matomo ile ilerleniyor.** Resmi araç kararı (Kapı 1) hâlâ BİDB yöneticisinde; ADR-0001'in "Karar" bölümü o karar gelince doldurulur. Gerekçe aşağıda.
- **Repo:** Çalışma şimdilik gizli GitHub reposunda sürüyor. Bitbucket reposu açıldı ama taşıma ertelendi.

## BİDB'nin cevapları (2026-12-15)

| Soru | Cevap | Bizim için anlamı |
| --- | --- | --- |
| Süre ve kapsam | F5 ve sunucu kısmı atlanır. Her şey yerelde Docker'da; Ansible ile kurulum da yerelde, Docker içindeki boş bir Ubuntu 24.04'e denenir | Faz 4–6 bizde değil. Hedef: Faz 2 (Compose) + Faz 3 (Ansible) yerelde |
| SSH erişimi | Kurulumu büyük ihtimalle hoca yapacak; istenirse dışarıda denemek için geçici sunucu verilebilir | Playbook ve `docs/kurulum.md` bizi tanımayan biri tarafından tek başına çalıştırılabilecek netlikte olmalı |
| Bitbucket | Repo açıldı | Kod Bitbucket'a taşınacak |
| AD/LDAP | Yerelde ve test ortamında normal (yerel kullanıcı) girişi yeterli; AD en son aşamada | LDAP işleri öncelik dışı. PoC'deki LDAP çalışması ileride kullanılır |
| Fark ettiğimiz noktalar (tekil ziyaretçi, IP/konum, GeoIP) | "Zaman içinde kurup görelim" | PoC'de zaten denendi; sonuçlar `docs/poc/` içinde |
| Şemalar | WhatsApp'tan gönderildi | `docs/sekiller/` içinde |

**Cevapsız kalanlar:** araç kararının resmi onayı, `devops-infra` reposuna okuma erişimi, Bitbucket Pipelines (CI).

## Ekip kararları (2026-12-15)

| Konu | Karar |
| --- | --- |
| Araç | Matomo ile ilerlenir; resmi onay (Kapı 1) BİDB'de bekliyor. Umami PoC'si yalnız referans |
| Repo | Şimdilik gizli GitHub reposu; Bitbucket'a taşıma ertelendi |
| İsimlendirme | Branch, yeni klasör/dosya, `make` komutları ve değişkenler İngilizce. `docs/` içindeki belge adları (`kurulum.md` gibi) ve mevcut dosyalar Türkçe kalır. Açıklamalar ve belgeler Türkçe |
| Branch | İngilizce ve önekli: `feature/...`, `docs/...` (ör. `feature/matomo-implementation`) |
| Commit mesajı | İngilizce önek + Türkçe açıklama (ör. `docs: Matomo ile devam kararı eklendi`) |
| Ansible | ansible-core 2.21.7 (WSL Ubuntu 24.04'ün Python 3.12'siyle uyumlu), `make ansible-setup` ile ayrı sanal ortam, container yönetimi community.docker 5.4.2 |
| nginx erişim kaydı (2026-12-16) | IP maskeli (IPv4 son iki parça sıfır, Matomo'nun 2 bayt ayarıyla aynı; IPv6'da yalnız ilk iki grup kalır), adresin sorgu kısmı, yönlendiren ve tarayıcı bilgisi yazılmaz |
| Kayıt saklama (2026-12-16) | Sunucuda dosyaya, logrotate ile günlük döndürme; **şimdilik 14 gün** (`analytics_log_retention_days`). Kesin değer `docs/kvkk.md`'de gerekçelendirilip onaylanacak; nasıl değiştirileceği `docs/kurulum.md`'de |

**Sürüm ve veritabanı (2026-12-15):** Matomo **5.14.3** ile ilerlenir (PoC'de denenen sürüm; image `matomo:5.14.3-apache`). 6.x seçilmedi: Active Directory için gereken LoginLdap eklentisinin Matomo 6 uyumlu sürümü yok (son sürüm 5.2.10, 2026-12-07), 6.0'da varsayılan ve kaldırılamayan bot filtresi headless tarayıcıyla yapılan testlerimizi etkileyebilir, API parametre denetimi sıkılaştığı için kurulum script'i yeniden denenmeli. Matomo, yeni ana sürüm çıkınca öncekine en az 12 ay kritik hata ve güvenlik düzeltmesi veriyor (https://endoflife.date/matomo). LoginLdap'ın 6 uyumlu sürümü çıkınca 6.x'e geçiş yeniden değerlendirilir. Sahte veritabanı sunucusu **MariaDB** (PoC ile aynı sürüm, 11.4.14).

## Araç kararı neden gerekli?

İki aracı birlikte götürmek teknik olarak mümkün ama Faz 2–3'ün işini ikiye katlar: iki Compose yapısı, iki farklı veritabanı (Matomo → MariaDB, Umami → PostgreSQL; DBA'ya hangisinin isteneceği de buna bağlı), iki ayrı ayar otomasyonu, yedek/güncelleme prosedürü, tracker snippet'i ve KVKK belgesi. Yol haritasında da "bir faz, öncesindeki kapı geçilmeden başlamaz" yazıyor.

Uygulanacak yol:

1. Karar beklenirken **araçtan bağımsız işler** yapılır (aşağıda "Hemen").
2. Ansible role'ü, araca özgü kısım tek bir yerde (`tasks/app.yml` + şablonlar) duracak şekilde yazılır; araç değişirse yalnız o kısım değişir.
3. Hocaya "belli bir tarihe kadar aksi bir görüş gelmezse önerimiz olan Matomo ile ilerleyeceğiz" diye yazılır. Böylece karar gecikse de iş durmaz.

Öneri gerekçesi (ADR'de ayrıntılı): Matomo'da ham veri silinse de aylık/yıllık raporlar kalıyor; Umami raporları ham veriden hesapladığı için saklama süresi dolunca o dönemin raporları da gidiyor. Ayrıca Matomo URL'deki kişisel parametreleri sunucuda da temizliyor ve AD için hazır LDAP eklentisi var. Eksileri: daha ağır (~410 MB RAM'e karşı ~220 MB), dönem raporları 15–20 dk gecikmeli, 6.0 sürümü yeni çıktı.

## Bizde olanlar

### Hemen (bugün–yarın)

- [x] **Repo gizliliği:** GitHub reposu gizli (2026-12-15'te kontrol edildi).
- [ ] **Bitbucket'a taşıma (ertelendi):** şimdilik GitHub'da devam ediliyor. Taşıma zamanı gelince Bitbucket'ı `origin` yap, branch'i gönder, `main`'e PR aç. Bitbucket reposu boşsa ilk gönderimin nasıl yapılacağını hocaya sor.
  ```bash
  git remote rename origin github
  git remote add origin <bitbucket-repo-adresi>
  git checkout -b faz-1-poc
  git push -u origin faz-1-poc
  ```
- [ ] **Hocaya mesaj:** ekibin Matomo ile ilerlediği ve belli bir tarihe kadar aksi görüş beklendiği (Kapı 1), `devops-infra` okuma erişimi, Pipelines, DBA'nın kullandığı veritabanı motoru (biz MariaDB ile ilerliyoruz; Matomo MySQL ile de çalışır). Faz 2–3 için tahmini teslim tarihi de yazılsın.
- [ ] **Uygulama listesi:** alan adı, sahibi, teknoloji (PHP/.NET/Java/Angular). Bilgiler geldikçe eklenecek.

### Sıradaki işler (önce araçtan bağımsız kısım)

**Altyapı (Faz 3 hazırlığı)**
- [x] **Ansible test hedefi:** Docker'da Ubuntu 24.04 çalıştıran bir "sahte VM". Systemd ve SSH açık, `--privileged` (role bu makinenin içine Docker kuracak, yani container içinde Docker çalışabilmeli). Ansible ona gerçek sunucu gibi SSH ile bağlanır. Yeri: `ansible/test-target/`.
- [x] **Sahte DBA sunucusu:** ayrı bir veritabanı container'ı. Playbook onu kurmaz, yalnız adresini ve kullanıcısını değişken olarak alır (gerçekte veritabanı DBA'da olacak). Motor MariaDB (PoC ile aynı sürüm).
- [x] **Ansible iskeleti** (`devops-infra` düzeninde): `ansible/ansible.cfg`, `inventories/{local,staging,prod}/` (`hosts.yml`, `group_vars/all/{main.yml,vault.yml.example}`), `playbooks/site.yml`, `roles/analytics/{defaults,handlers,tasks,templates}`.
- [x] **Role'ün araçtan bağımsız görevleri:** Docker Engine + compose eklentisi, dizinler, nginx reverse proxy (şemada VM içinde uygulamanın önünde), log rotasyonu. Komutlar: `docs/kurulum.md`.
- [x] **Lint:** `ansible-lint` + `yamllint` yerelde temiz (`make lint`). Pipelines cevabına göre CI'a bağlanır.

**Uygulama ve uyum**
- [ ] **Ortak tracker snippet'i:** PoC'deki `poc/test-site/html/tracker.js` temel alınır. Tracker `load` olayından sonra yüklenir, GPC açıksa yüklenmez, `tc`/`email`/`token` parametreleri temizlenir, her çağrı `try/catch` içinde yapılır, site ID ortam değişkeninden gelir.
- [ ] **`docs/entegrasyon.md` taslağı:** Angular (SPA'da route değişiminde sayfa görüntüleme), PHP (Symfony/CodeIgniter), .NET, Java için kopyala-yapıştır örnekler. Sunucu tarafından analitiğe istek atılmaz.
- [ ] **`docs/kvkk.md` taslağı:** Uygulanan teknik ayarlar ve gerekçeleri; çerez bannerı / açık rıza gerekir mi (KVKK Kurulu çerez rehberi, kaynaklarıyla); ham veri saklama süresi önerisi (PoC'de 180 gün kullanıldı); aydınlatma metni ve çerez politikasına eklenecek metin taslağı.

### Sonraki işler (Matomo)

**Faz 2: yerel Compose (`docker/analytics/`)**
- [ ] `compose.yml`: nginx + uygulama + zamanlanmış işler; sürümler sabit; veritabanı dışarıda (adres değişkenle).
- [ ] `.env.example`, `make up / down / logs / reset`. Secret'lar repoya girmez.
- [ ] İlk kurulum ve KVKK ayarlarının otomasyonu (PoC script'lerinden: `poc/matomo/kurulum.sh` ya da `poc/umami/kurulum.py`).
- [ ] Matomo 5.14.3 (sabit, PoC'deki sürüm); `enable_internet_features = 0` (GeoIP dosyası ve eklenti zip'i sürümü sabit dağıtılır); ziyaret günlüğünü okurlara kapatma; rapor gecikmesi ayarı (`time_before_today_archive_considered_outdated` + cron aralığı); ücretli eklenti tanıtımlarını gizleme; yerel kullanıcı girişi.
- [ ] (Resmi karar Umami çıkarsa) Umami: eski veri silme işi + aylık özet kararı (raporlar silinmesin diye); `PRIVATE_MODE`; `TRUSTED_PROXIES`; opt-out düğmesi.

**Faz 3: Ansible**
- [x] Araca özgü görevler: compose şablonu, ilk kurulum/ayarlar (`matomo-setup.sh`), zamanlanmış işler, nginx sağlık kontrolü (`/healthz`).
- [ ] Secret'lar `ansible-vault` ile.
- [x] Boş test hedefine tek komutla kurulum; ikinci çalıştırmada `changed=0`.
- [ ] `playbooks/upgrade.yml` (önce yedek, sonra sürüm değişkeni, playbook, sağlık kontrolü) ve `playbooks/backup.yml`; yedekten geri yükleme yerelde denenir.
- [ ] Kesinti testi yeni kurulumla tekrarlanır.
- [ ] (İsteğe bağlı) Hocanın vereceği geçici sunucuda deneme.

**Belgeler**
- [ ] `docs/kurulum.md`: yerel ve sunucu kurulumu; gereksinimler, komutlar, hangi kullanıcıyla hangi makinede. Hoca tek başına çalıştırabilmeli.
- [ ] `docs/kullanim.md`: site ekleme, kullanıcı ve yetki, temel raporlar (ekran görüntülü).
- [ ] `docs/runbook.md` taslağı: başlat/durdur, güncelleme, yedek/geri yükleme, disk dolması, zamanlanmış iş gecikmesi.
- [ ] Her faz bir PR ve kısa bir demo ile kapanır; ikiniz birbirinizin PR'ını incelersiniz.

## BİDB'de olanlar

- [ ] Araç kararının resmi onayı (Kapı 1); ekip Matomo ile ilerliyor
- [ ] `devops-infra` reposuna okuma erişimi
- [ ] Bitbucket Pipelines cevabı; `main` korumalıysa PR onayı
- [ ] (İsteğe bağlı) geçici test sunucusu
- [ ] Ham veri saklama süresinin onayı ve `docs/kvkk.md` onayı (Kapı 2)
- [ ] Sonraki aşama, bizim kapsamımız dışında: VM, F5, veritabanı ve AD talepleri, staging/prod kurulumu, pilot uygulamalar, AD entegrasyonu (gerçek AD ve LDAPS ile test; Umami seçilirse kurumda AD FS ya da başka bir OIDC sağlayıcısı olup olmadığı)

## Kalan iş ne kadar?

| Blok | Kabaca süre (yapay zekâ desteğiyle) |
| --- | --- |
| Repo taşıma + mesaj | yarım gün |
| Ansible test hedefi + iskelet + araçtan bağımsız görevler | 1,5–2 gün (Ansible öğrenme dahil) |
| Snippet + entegrasyon + KVKK taslakları | 2 gün |
| Faz 2 Compose (karardan sonra) | 1 gün |
| Faz 3 araca özgü kısım + upgrade/backup | 1,5–2 gün |
| Kurulum/kullanım/runbook belgeleri | 1 gün |

İki kişi paralel çalışırsa yaklaşık bir hafta. En büyük ve en belirsiz parça Ansible (özellikle container içinde Docker çalıştırılan test hedefi).
