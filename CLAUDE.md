# CLAUDE.md — analytics-platform

Bu dosya Claude Code'un bu repoda çalışırken bilmesi gerekenleri içerir. Önce bunu, sonra `docs/yapilacaklar.md` ve `docs/adr/0001-arac-secimi.md` dosyalarını oku.

## Proje

Eskişehir Teknik Üniversitesi (ESTÜ) Bilgi İşlem Daire Başkanlığı (BİDB) için kurum içi, KVKK uyumlu web analitik platformu. 40–45 web uygulamasının ziyaret istatistikleri (sayfa ziyareti, tekil ziyaretçi, gezilen sayfalar, konum, yönlendiren site, tarayıcı/cihaz; anlık + gün/hafta/ay/yıl raporları) Google Analytics yerine kurumun kendi sunucusunda toplanacak.

İki öğrenci bir ders projesi kapsamında yapıyor. Repo geçici; pilot sonrası BİDB'nin `devops-infra` reposuna taşınacak, bu yüzden klasör, role ve değişken adları `devops-infra` düzenine uymalı. Kod ve belgeler Türkçe yazılır (kod içi tanımlayıcılar İngilizce olabilir).

Hedef mimari ve yol haritası şemaları: `docs/sekiller/`. Özet: analitik uygulaması tek Linux VM'de container olarak çalışır, VM içinde önünde **nginx reverse proxy** vardır; zamanlanmış işler (rapor, temizlik) aynı VM'dedir; veritabanı DBA'nın yönettiği **ayrı bir sunucudadır** (playbook kurmaz); dışarıya F5 üzerinden açılır.

### Değişmez kurallar

- **Kesinti izolasyonu:** Analitik çökse ya da yavaşlasa bile hiçbir uygulama etkilenmez. Tracker sayfanın `load` olayından sonra yüklenir (PoC'de `DOMContentLoaded`'da yüklemenin analitik donunca sayfayı beklettiği görüldü), `try/catch` içinde çağrılır, sunucu tarafından analitiğe senkron istek atılmaz, Tag Manager kullanılmaz.
- **KVKK:** IP en az son 2 oktet maskeli saklanır (konum tam IP ile bulunup sonra maskelenir); çerezsiz takip; ham veri için saklama süresi ve otomatik silme; DNT/GPC uyumu (GPC'yi araçlar desteklemiyor, snippet'te kontrol edilir); opt-out sayfası; konum yalnız ülke/şehir, GeoIP veritabanı yerel; hiçbir üçüncü taraf CDN'e istek gitmez; URL'lerdeki kişisel parametreler (`tc`, `email`, `token`) tracker'da temizlenir.
- Image sürümleri sabitlenir, `latest` kullanılmaz.
- Secret'lar repoya girmez: `.env` gitignore'da, yalnız `.env.example` commit'lenir; Ansible'da secret'lar `ansible-vault` ile.
- Ürün analitiği (session replay, ısı haritası, huniler, User ID) kapsam dışı.

## Mevcut durum (2026-12-15)

- **Faz 1 tamam.** Masa başı değerlendirme + Matomo ve Umami PoC'si: `docs/adr/0001-arac-secimi.md`, `docs/poc/matomo.md`, `docs/poc/umami.md`. PoC ortamı `poc/` klasöründe ve **referans olarak duruyor**; ayar script'leri (`poc/matomo/kurulum.sh`, `poc/umami/kurulum.py`) Faz 2–3'te kaynak olarak kullanılır. `poc/` altında yeni iş yapma.
- **Ekip kararı (2026-12-15): Matomo ile ilerleniyor.** Resmi araç kararı (Kapı 1) BİDB yöneticisinde bekliyor; ADR-0001'in "Karar" bölümüne dokunulmaz. Faz 2–3 Matomo'ya göre yazılır; Umami PoC'si yalnız referans.
- **Repo:** gizli GitHub reposunda devam ediliyor; Bitbucket'a taşıma ertelendi (bkz. `docs/yapilacaklar.md`).
- **Sürüm ve veritabanı:** Matomo 5.14.3, PoC'deki sürüm (6.x seçilmedi; gerekçe `docs/yapilacaklar.md`). Sahte veritabanı MariaDB.

### BİDB'nin kararları (2026-12-15)

- F5 ve gerçek sunucu bu aşamada yok. Her şey yerelde Docker'da. Ansible kurulumu yerelde, **Docker içindeki boş bir Ubuntu 24.04**'e denenir.
- Staging/prod kurulumunu büyük ihtimalle BİDB yapacak. Playbook ve `docs/kurulum.md`, ekibi tanımayan biri tarafından tek başına çalıştırılabilmeli. İstenirse geçici bir test sunucusu verilebilir.
- AD/LDAP **son aşamaya ertelendi**; yerelde normal (yerel kullanıcı) girişi kullanılır. PoC'deki LDAP çalışması ileride kullanılmak üzere duruyor.
- Henüz cevap yok: araç kararının resmi onayı, `devops-infra` okuma erişimi, Bitbucket Pipelines.

## Geliştirme ortamı

- Windows + Docker Desktop (WSL2 backend), 32 GB RAM. Komutlar **WSL2 içindeki Ubuntu'da** çalıştırılır (`make`, Ansible orada).
- Ansible Windows'ta doğrudan çalışmaz; WSL2 Ubuntu'da `make ansible-setup` ile ayrı bir Python sanal ortamına (`~/.venvs/analytics-platform`) kurulur. Sürümler `ansible/requirements.txt` + `ansible/constraints.txt` + `ansible/requirements.yml` içinde sabit. Ansible komutları `make` üzerinden çalıştırılır (repo Windows diskinde olduğu için `ANSIBLE_CONFIG` gerekir). Gerekirse `sudo apt install python3-venv` adımını kullanıcıya söyle; sistem ayarlarını kendin değiştirme.

## Şimdiki görev: Faz 3 hazırlığı (Matomo)

Ayrıntılı liste ve öncelik: `docs/yapilacaklar.md`. Önce role'ün araçtan bağımsız kısmı yazılır; Matomo'ya özgü kısım role'de tek yerde (`tasks/app.yml` + `templates/`) durur.

### 1. Ansible test hedefi (`ansible/test-target/`)

- Ubuntu 24.04 tabanlı bir container: systemd + OpenSSH sunucusu, `--privileged` (role bu makineye Docker Engine kuracak; container içinde Docker çalışabilmeli). Yaygın bir seçenek, Ansible role testleri için hazırlanmış systemd'li Ubuntu 24.04 image'larıdır; kullanmadan önce bakımını ve etiketini kontrol et, sürümü sabitle.
- Ansible bu makineye **SSH ile** bağlanır (gerçek sunucudaki gibi), `docker` connection eklentisiyle değil. Test için bir SSH anahtar çifti üretilir; özel anahtar repoya girmez.
- Ayrı bir "sahte DBA" veritabanı container'ı; playbook onu kurmaz, yalnız bağlantı bilgisini değişkenden alır. Motor MariaDB (PoC ile aynı sürüm).
- `make` hedefleri: `target-up`, `target-down`, `target-reset` (sıfırdan boş makine), `target-ssh`.

### 2. Ansible iskeleti (`devops-infra` düzeninde)

```
ansible/
  ansible.cfg
  inventories/
    local/  staging/  prod/      # hosts.yml, group_vars/all/{main.yml, vault.yml.example}
  playbooks/
    site.yml                     # (devops-infra'daki common role) + analytics
    upgrade.yml                  # sonra
    backup.yml                   # sonra
  roles/
    analytics/                   # defaults, handlers, tasks, templates
```

- `devops-infra`'daki `common` role'üne erişim yok. `site.yml`'de yeri bir yorumla işaretlenir; yerelde sunucu temel ayarı yapılmaz.
- Role'de araca özgü kısım tek yerde durur (`tasks/app.yml` + `templates/`); bu görevde o dosya boş/iskelet kalır.

### 3. Role'ün araçtan bağımsız görevleri

- Docker Engine + compose eklentisi (Docker'ın resmi apt deposu, sürüm sabit).
- Uygulama dizinleri ve izinler.
- nginx reverse proxy container'ı ve yapılandırması (gerçek istemci IP'si: `X-Forwarded-For` yalnız güvenilen vekilden kabul edilir; yerelde Docker ağı, üretimde F5 adresi değişken olur).
- Log rotasyonu.
- İkinci çalıştırmada `changed=0`.
- `ansible-lint` ve `yamllint` temiz.

### Kabul kriteri

`make target-reset` ile boş makine açılır; `make deploy-local` (`ansible-playbook -i inventories/local playbooks/site.yml`) tek komutla Docker'ı ve nginx'i kurar; ikinci çalıştırma `changed=0`; lint temiz; kullanılan komutlar `docs/kurulum.md` taslağına yazılmış.

## Çalışma şekli

- Kullanıcı Docker ve Linux biliyor, Ansible'ı yeni öğreniyor. Ansible kavramlarını (inventory, playbook, role, task, handler, idempotency, vault) ilk geçtikleri yerde kısaca açıkla.
- Her adımdan sonra ne yaptığını ve kullanıcının neyi kontrol etmesi gerektiğini kısa yaz.
- Küçük, anlamlı commit'ler. Mesaj: İngilizce önek + Türkçe açıklama (ör. `docs: Matomo ile devam kararı eklendi`, `feat: ...`, `fix: ...`).
- Yeni iş `main`'e değil branch'e. Branch adları İngilizce ve önekli (ör. `feature/matomo-implementation`, `docs/matomo-decision`).
- İsimlendirme: branch, yeni klasör/dosya, `make` komutları ve değişkenler İngilizce; `docs/` içindeki belge adları ve mevcut dosyalar Türkçe kalır; açıklamalar ve belgeler Türkçe.
- Commit'ler kullanıcının git kimliğiyle atılır; commit'e ortak yazar satırı (`Co-Authored-By`) ya da Claude'a ait başka bir iz eklenmez. Her commit'ten önce fark ve mesaj kullanıcıya gösterilir, onay alınır.
- Karar gerektiren her noktada kullanıcıya sorulur; varsayımla ilerlenmez.
- Her adımdan sonra değişiklikler ayrı bir agent'a (alt görev) kontrol ettirilir, bulgular düzeltilir; commit ondan sonra önerilir.
- Proje klasöründe hiçbir dosya silinmez. Tek istisna: git, commit gibi işlemler sırasında kendi geçici kilit dosyalarını kendisi temizler.
- Kullanıcıyla yazışırken kısaltmalar (BİDB, DBA, AD, VM vb.) açık adlarıyla yazılır.
- Emin olmadığın bir ürün özelliğini varsayma; resmi belgeye bak ve linkini ilgili belgeye yaz.
- Gerçek bir sunucuya, AD'ye ya da kurum sistemine bağlanma; her şey yerel test ortamında.

## Karardan sonra (bilgi için)

- Faz 2: `docker/analytics/` (nginx + uygulama + zamanlanmış işler; veritabanı dışarıda), `.env.example`, `make up/down/logs/reset`, ilk kurulum ve KVKK ayarlarının otomasyonu.
- Faz 3'ün kalanı: araca özgü görevler, vault, `upgrade.yml`, `backup.yml`, geri yükleme denemesi, kesinti testi.
- Belgeler: `docs/kurulum.md`, `docs/kullanim.md`, `docs/entegrasyon.md`, `docs/kvkk.md`, `docs/runbook.md`.
