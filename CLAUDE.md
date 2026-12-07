# CLAUDE.md — analytics-platform

Bu dosya Claude Code'un bu repoda çalışırken bilmesi gerekenleri içerir. Önce bunu, sonra `docs/adr/0001-arac-secimi.md` dosyasını oku.

## Proje

Eskişehir Teknik Üniversitesi (ESTÜ) Bilgi İşlem Daire Başkanlığı (BİDB) için kurum içi, KVKK uyumlu web analitik platformu. 40–45 web uygulamasının ziyaret istatistikleri (sayfa ziyareti, tekil ziyaretçi, gezilen sayfalar, konum, yönlendiren site, tarayıcı/cihaz; anlık + gün/hafta/ay/yıl raporları) Google Analytics yerine kurumun kendi sunucusunda toplanacak.

İki öğrenci bir ders projesi kapsamında yapıyor. Repo geçici; pilot sonrası BİDB'nin `devops-infra` reposuna taşınacak. Kod ve belgeler Türkçe yazılır (kod içi tanımlayıcılar İngilizce olabilir).

### Değişmez kurallar

- **Kesinti izolasyonu:** Analitik çökse ya da yavaşlasa bile hiçbir uygulama etkilenmez. Tracker her zaman `async`/`defer` yüklenir, `try/catch` içinde çağrılır, sunucu tarafından analitiğe senkron istek atılmaz, Tag Manager kullanılmaz.
- **KVKK:** IP en az son 2 oktet maskeli saklanır; çerezsiz takip; ham veri için saklama süresi ve otomatik silme; DNT/GPC uyumu; opt-out sayfası; konum yalnız ülke/şehir, GeoIP veritabanı yerel; hiçbir üçüncü taraf CDN'e istek gitmez; URL'lerdeki kişisel parametreler (`?tc=`, `?email=`, token) dışlanır.
- Image sürümleri sabitlenir, `latest` kullanılmaz.
- Secret'lar repoya girmez: `.env` gitignore'da, yalnız `.env.example` commit'lenir.
- Ürün analitiği (session replay, ısı haritası, huniler, User ID) kapsam dışı.

## Mevcut durum

- Faz 1, masa başı değerlendirme bitti: `docs/adr/0001-arac-secimi.md`. PoC'ye kalan adaylar **Matomo** ve **Umami**. Plausible CE, GoatCounter ve Rybbit elendi.
- Bitbucket reposu henüz açılmadı; şimdilik yerel git ile çalışılıyor.
- Henüz BİDB'den VM, F5, DB, AD erişimi yok. Her şey yerelde.

## Geliştirme ortamı

- Windows + Docker Desktop (WSL2 backend), 32 GB RAM.
- Komutları **WSL2 içindeki Ubuntu'da** çalıştır (`make`, ileride Ansible orada). Docker Desktop'ta "WSL integration" bu dağıtım için açık olmalı; değilse kullanıcıya söyle.
- İşe başlamadan kontrol et: `docker version`, `docker compose version`, `make --version`, `git --version`. Eksik olan varsa kurulum adımını kullanıcıya söyle; sistem ayarlarını kendin değiştirme.

## Şimdiki görev: Faz 1 PoC (Matomo ve Umami)

Amaç: İki adayı yerelde ayağa kaldırıp ADR'deki ❓ hücreleri ve "PoC'de doldurulacaklar" listesini kanıtla (ekran görüntüsü, komut çıktısı) doldurmak. PoC geçicidir; kalıcı Compose yapısı (`docker/analytics/`) araç seçildikten sonra Faz 2'de kurulacak.

### Klasör yapısı

```
poc/
  README.md              # PoC'yi çalıştırma adımları
  test-site/             # nginx ile sunulan 3–4 sayfalık statik test sitesi
  matomo/                # compose.yml, .env.example, notlar
  umami/                 # compose.yml, .env.example, notlar
  ldap/                  # test OpenLDAP: örnek kullanıcılar ve gruplar (ldif)
  Makefile               # up-matomo, up-umami, down, logs, stats, reset
docs/poc/
  matomo.md              # sonuçlar
  umami.md               # sonuçlar
```

Portlar: test sitesi `8080`, Matomo `8081`, Umami `8082`, LDAP `389`. Her araç kendi compose dosyasında, kendi veritabanıyla çalışır (Matomo → MariaDB, Umami → PostgreSQL). İkisi aynı anda çalışabilmeli.

### Adımlar

1. **İskelet:** `.gitignore` (`.env`, veri volume'ları), `poc/` klasörleri, `poc/README.md`.
2. **Test sitesi:** nginx container; 3–4 sayfa, sayfalar arası link; iki tracker'ın snippet'i de `async` ve `try/catch` içinde; tracker adresleri tek yerden ayarlanır. Bir sayfaya `?email=deneme@ornek.com` içeren link koy (URL'deki kişisel parametrenin dışlandığını test etmek için).
3. **Matomo:** Resmi `matomo` image'ı (sabit 5.x etiketi) + MariaDB (sabit sürüm) + archiving için cron container'ı; tarayıcıdan tetiklenen archiving kapalı. Kurulum sonrası ayarlar:
   - IP maskeleme 2 bayt; "zenginleştirmede maskeli IP'yi kullan" = Hayır (konum tam IP ile bulunur, IP maskeli saklanır)
   - Çerezsiz takibi zorla; DNT'ye uy; opt-out sayfasını göster
   - Eski ham veriyi otomatik silme (ör. 180 gün; değer ADR'de tartışılacak)
   - URL'den hariç tutulacak parametreler: `tc`, `email`, `token`
   - GeoIP: yerel veritabanı (DB-IP Lite ya da MaxMind GeoLite2; MaxMind hesap ve lisans istiyor, kullanıcıya sor)
   - LoginLdap eklentisi: test LDAP'a bağla, `GG-Analitik-Admin` → superuser, `GG-Analitik-Okur` → view olacak şekilde grup eşlemesini dene
   - Ayarlar mümkün olduğunca console komutuyla ya da config dosyasıyla yapılsın (Faz 2'de otomatikleştirilecek); arayüzden yapılan her ayarı `docs/poc/matomo.md`'ye yaz
4. **Umami:** Resmi image (sabit v3 etiketi) + PostgreSQL (sabit sürüm). Bir "View only" kullanıcıyla ekip yetkisini dene. Otomatik veri silme olmadığı için eski veriyi silen SQL'i yaz ve dene. AD girişi için yalnız belge düzeyinde değerlendirme yap (OIDC proxy; AD FS gerekir mi?), kurulum zorunlu değil.
5. **Test LDAP:** Bakımı süren bir OpenLDAP image'ı (sürüm sabit). 3 kullanıcı (admin, okur, yetkisiz) ve iki grup `GG-Analitik-Admin`, `GG-Analitik-Okur`.
6. **Ölçümler:** Her araç için `docker stats --no-stream` (boşta ve test trafiği sonrası) ve veritabanı boyutu. Test trafiği için test sitesinde farklı sayfaları gezen küçük bir script yazılabilir. Not: yerelde tüm istekler aynı IP'den gelir, konum raporu gerçek veri göstermez; bunu sonuçlara yaz.
7. **Raporlar:** Anlık ziyaretçi, gün/hafta/ay/yıl dönemleri, sayfa bazlı rapor, ziyaret içindeki sayfa akışı, konum. Her biri için ekran görüntüsü (`docs/poc/img/`).
8. **Mini kesinti testi:** Analitik container'ını durdur, test sitesini yenile. Sayfa hatasız ve aynı hızda açılmalı. Sonucu yaz.
9. **ADR güncellemesi:** `docs/adr/0001-arac-secimi.md` içindeki ❓ hücreleri ve PoC listesini sonuçlarla güncelle. Kaynak gösterilemeyen yeni iddia ekleme.

### Kabul kriteri

Başka biri `poc/README.md`'yi okuyarak temiz bir makinede iki aracı da ayağa kaldırabiliyor; `docs/poc/*.md` her kontrol maddesi için sonuç + kanıt içeriyor; repoda secret yok.

## Çalışma şekli

- Her adımdan sonra ne yaptığını ve kullanıcının ne görmesi gerektiğini kısa yaz; kullanıcının tarayıcıda kontrol etmesi gereken yerleri (URL ile) belirt.
- Kullanıcı Ansible'ı yeni öğreniyor, Docker/Linux biliyor. Ansible'a gelince kavramları kısaca açıkla.
- Küçük, anlamlı commit'ler; mesajlar Türkçe.
- Emin olmadığın bir ürün özelliğini varsayma; resmi belgeye bak ve linkini sonuç dosyasına yaz.
- Gerçek bir sunucuya, AD'ye ya da kurum sistemine bağlanma; her şey yerel test ortamında.

## İleride (bu görevin dışında, bilgi için)

- Faz 2: Seçilen araç için `docker/analytics/compose.yml`, `.env.example`, `make up/down/logs/reset`.
- Faz 3: `ansible/roles/analytics` (devops-infra düzeninde: defaults, handlers, tasks, templates), inventory'ler `staging` ve `prod`, secret'lar `ansible-vault` ile, ikinci çalıştırmada `changed=0`, `ansible-lint` + `yamllint`.
- Açık sorular BİDB'ye iletildi (süre/kapsam, SSH erişimi, Bitbucket ve CI, devops-infra okuma erişimi, gerçek AD ile test, eksik şemalar). Cevaplar gelince bu dosya güncellenir.
