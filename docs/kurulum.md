# Kurulum kılavuzu (taslak)

Bu belge analitik sunucusunun Ansible ile nasıl kurulacağını anlatır: Docker Engine, nginx (reverse proxy),
log rotasyonu ve Matomo 5.14.3 (ilk kurulum ve KVKK ayarları dahil). Veritabanı playbook'un dışında, DBA'nın ayrı
sunucusundadır.

Bütün komutlar **WSL2 içindeki Ubuntu'da, repo kök klasöründe** çalıştırılır. `make help` hepsini listeler.

## 1. Gereksinimler

- Windows + Docker Desktop (WSL2 backend), Docker Desktop → Settings → Resources → WSL Integration → **Ubuntu** açık
- WSL2 içinde Ubuntu 24.04 (Python 3.12 ile gelir)
- Ubuntu içinde şu paketler:

  ```bash
  sudo apt update
  sudo apt install make git openssl openssh-client python3-venv
  ```

Kontrol:

```bash
docker version && docker compose version && make --version && python3 --version
```

## 2. Ansible'ın kurulması

```bash
make ansible-setup
```

- Ansible ve lint araçları sabit sürümlerle ayrı bir Python sanal ortamına kurulur: `~/.venvs/analytics-platform`.
  Sistem Python'una dokunulmaz. Sürümler: `ansible/requirements.txt`, `ansible/constraints.txt`,
  `ansible/requirements.yml` (community.docker koleksiyonu).
- `python3-venv` eksikse komut bunu söyleyip durur.

## 3. Yerel test makinesinde deneme

Yerelde gerçek sunucu yerine Docker içinde boş bir Ubuntu 24.04 çalışır (`ansible/test-target/`). Yanında sahte bir
MariaDB sunucusu da açılır (gerçekte veritabanı DBA'nın ayrı sunucusunda olacak).

```bash
make target-up       # boş test makinesini ve sahte veritabanını başlatır
make deploy-local    # playbook'u test makinesine uygular (ilk çalıştırma birkaç dakika sürer)
make deploy-local    # ikinci çalıştırma: "changed=0" görülmeli (hiçbir şey değişmez)
make lint            # yamllint + ansible-lint
```

Kontrol:

```bash
curl http://127.0.0.1:8090/healthz   # "ok"
curl http://127.0.0.1:8090/          # Matomo giriş sayfası
make target-ssh                      # test makinesine bağlanır; içinde: sudo docker ps
```

Diğer komutlar:

| Komut | Ne yapar |
| --- | --- |
| `make target-down` | Test makinesini durdurur, içerik kalır |
| `make target-reset` | Her şeyi siler, sıfırdan boş makine açar |
| `make target-ps`, `make target-logs` | Durum ve son kayıtlar |

Notlar:

- Test makinesine bağlanan SSH anahtarı ilk `make target-up`'ta `~/.ssh/analytics-test-target` olarak üretilir.
  Repoda değil, WSL'deki kullanıcı klasöründe durur (repo Windows diskindeyse dosya izinleri korunmaz ve ssh anahtarı
  reddeder).
- Portlar yalnız bilgisayarın kendisine açıktır: SSH `127.0.0.1:2222`, nginx `127.0.0.1:8090`. Başka bir
  programla çakışırsa değerleri kabukta bir kez tanımlayın; bütün `make` komutları bunları kullanır:

  ```bash
  export TARGET_SSH_PORT=2223 TARGET_HTTP_PORT=8091
  make target-reset && make deploy-local
  curl http://127.0.0.1:8091/healthz
  ```

  Çalışan makinenin portu değişince container yeniden oluşturulur ve içine kurulanlar gider; bu yüzden
  `target-reset` ve ardından `deploy-local` gerekir.
- Docker Hub bazen "429 Too Many Requests" der (anonim indirme sınırı). Birkaç dakika bekleyip tekrar deneyin ya da
  Docker Desktop'ta bir Docker hesabıyla oturum açın.

Matomo paneli: tarayıcıda `http://127.0.0.1:8090`. Kullanıcı `admin`, parola `ansible/test-target/.env` içindeki
`LOCAL_MATOMO_ADMIN_PASSWORD`. Yerelde bütün parolalar bu dosyadan okunur (ilk `make target-up` üretir).

## 4. Playbook ne kuruyor

| Ne | Ayrıntı | Ayar (`ansible/roles/analytics/defaults/main.yml`) |
| --- | --- | --- |
| Docker Engine | Docker'ın resmi apt deposundan; imza anahtarı dosyasının özeti (sha256) ve parmak izi kontrol edilir; sürümler sabit ve `apt upgrade` ile değişmesin diye kilitli (hold). Sürüm değişkeni değiştirilince playbook kilidi aşarak o sürüme geçer | `analytics_docker_*` |
| Container çıktıları | `docker logs` dosya başına 10 MB, en çok 5 dosya. Ayar değişirse yalnız yeni oluşturulan container'lara uygulanır. Docker yeniden başlarken container'lar çalışmaya devam eder (`live-restore`) | `analytics_docker_log_max_size`, `analytics_docker_log_max_file` |
| Dizinler | Yapılandırma `/opt/analytics`, kayıtlar `/var/log/analytics` (yalnız root) | `analytics_base_dir`, `analytics_log_dir` |
| nginx | `nginx:1.30.8-alpine`, Docker Compose ile; sağlık kontrolü `/healthz` | `analytics_nginx_image`, `analytics_http_bind_address`, `analytics_http_port` |
| Gerçek istemci IP'si | `X-Forwarded-For` yalnız güvenilen vekillerden kabul edilir (üretimde F5). staging/prod'da liste boşsa playbook başta durur | `analytics_trusted_proxies` |
| Erişim kaydı | IP maskeli (195.175.39.39 → 195.175.0.0; IPv6'da ilk iki grup kalır), adresin sorgu kısmı (kodlanmış `%3F` dahil), yönlendiren ve tarayıcı bilgisi yazılmaz | – |
| Hata kaydı | Seviye `warn` (bkz. "Bilinen durumlar") | `analytics_nginx_error_log_level` |
| Log rotasyonu | `/var/log/analytics/nginx/*.log` her gün döndürülür; bugünün dosyası dahil en çok saklama süresi kadar günlük kayıt tutulur | `analytics_log_retention_days` |
| Matomo | `matomo:5.14.3-apache` (dışarıya port açmaz, yalnız nginx üzerinden) ve raporları 5 dakikada bir hesaplayan `cron` container'ı; dosyaları `matomo` Docker volume'unda | `analytics_matomo_image`, `analytics_matomo_archive_interval` |
| Matomo ilk kurulumu | Sunucudaki `/opt/analytics/matomo-setup.sh` kurulum sihirbazını doldurur (yalnız ilk seferde), sonra ayarları her çalıştırmada yeniden uygular. Parolalar sunucuda yalnız root'un okuyabildiği `/opt/analytics/secrets.env` dosyasında durur (Matomo'nun kendi ayar dosyası da veritabanı parolasını böyle tutar); Ansible çıktısında ve sunucu kayıtlarında görünmez | `analytics_public_url`, `analytics_db_*`, `analytics_matomo_admin_*` |
| Matomo KVKK ayarları | IP 2 bayt maskeli (konum maskelemeden önce bulunur), çerezsiz takip, Do Not Track'e uyum, yönlendiren adresin sorgu kısmı atılır, adreslerden `tc`, `email`, `token` atılır, ham veri 180 gün sonra silinir (raporlar kalır), raporlar panel açılınca değil zamanlanmış işte hesaplanır | `analytics_matomo_raw_data_retention_days`, `analytics_matomo_excluded_query_params` |
| Konum veritabanı | Kurulumda otomatik indirme açılır: DB-IP Lite (ülke/şehir) dosyasını Matomo'nun zamanlanmış görevi ilk saat içinde sunucuya indirir ve ayda bir günceller; ziyaretçi IP'si dışarı gönderilmez | `analytics_matomo_geoip_download` |
| Matomo'nun kendi erişim kaydı | Kapalı (Apache tam adresi ve IP'yi maskesiz yazardı); erişim kaydı yalnız nginx'te, maskeli | – |

### Kayıt saklama süresinin değiştirilmesi

Varsayılan **14 gün** (geçici değer; kesin süre `docs/kvkk.md`'de gerekçelendirilip onaylanacak). Değiştirmek için ilgili
ortamın `ansible/inventories/<ortam>/group_vars/all/main.yml` dosyasına ekleyin:

```yaml
analytics_log_retention_days: 30
```

Sonra playbook'u yeniden çalıştırın (yerelde `make deploy-local`). Yalnız logrotate kuralı
(`/etc/logrotate.d/analytics`) güncellenir, nginx yeniden başlamaz; bir sonraki döndürmede yeni süre geçerli olur.

## 5. Sunucuya kurulum (staging / prod) — taslak

Bu aşamada sunucu yok; adımlar sunucular geldiğinde netleşecek.

1. `ansible/inventories/<ortam>/hosts.yml` içindeki `DOLDURULACAK` alanları (sunucu adresi, servis kullanıcısı),
   `group_vars/all/main.yml` içindeki `analytics_public_url` ve `analytics_db_host` (DBA'dan gelecek) ve
   `group_vars/all/main.yml` içindeki `analytics_trusted_proxies` (F5 çiftinin bütün self/SNAT adresleri)
   doldurulur. Liste boşsa playbook başta durur.
2. F5'te bu sanal sunucunun HTTP profilinde X-Forwarded-For ekleme açık olmalı (gerçek ziyaretçi IP'si için).
   nginx portu (`analytics_http_port`, varsayılan 80) Docker tarafından açılır ve sunucudaki güvenlik duvarını (ufw)
   atlar. Bu porta yalnız F5'in erişebildiği ağ tarafında sağlanmalı ya da `analytics_http_bind_address` yalnız F5'e
   bakan arayüzün adresi yapılmalı.
3. Sunucuya SSH ile anahtarla bağlanılabildiği ve kullanıcının parolasız `sudo` yetkisi olduğu kontrol edilir.
4. Kurulum. Repo Windows diskinde olduğu için Ansible'a ayar dosyasının yeri açıkça verilir. `--check --diff`
   (değişiklik yapmadan ne değişeceğini gösterir) yalnız daha önce kurulmuş bir sunucuda anlamlıdır; boş sunucuda
   yarıda kalır (değişiklik yapmadan deneme, önceki adımların kuracağı paketleri ve depoyu göremez).

   ```bash
   cd ansible
   export ANSIBLE_CONFIG=$PWD/ansible.cfg
   export ANSIBLE_HOME=~/.venvs/analytics-platform/ansible-home
   export PATH=~/.venvs/analytics-platform/bin:$PATH
   ansible-playbook -i inventories/staging playbooks/site.yml                  # kurulum
   ansible-playbook -i inventories/staging playbooks/site.yml --check --diff   # sonraki güncellemelerde önce deneme
   ```

## 6. Bilinen durumlar

- Ortam adı (`analytics_environment`) inventory'de yoksa ya da `local`, `staging`, `prod` dışındaysa playbook en başta
  durur.
- İlk kurulumda nginx bir kez gereksiz yere yeniden başlatılır (yapılandırma ilk kez yazıldığı için); zararsız.
- nginx hata kaydı (`error.log`) bir hata olduğunda istemcinin tam IP'sini, tam istek satırını (sorgu kısmı dahil) ve
  yönlendiren adresi maskesiz yazar; nginx'te bunu maskelemenin yolu yok. Erişim kaydıyla aynı süre sonunda silinir.
  Nasıl ele alınacağı `docs/kvkk.md`'de kararlaştırılacak.
- Aynı gün içinde `logrotate -f` ile elle ikinci kez döndürme "already exists" hatası verir; günlük otomatik döndürme
  etkilenmez.
- `make lint` çıktısında "DSA is deprecated" uyarıları görünebilir; ansible-core'dan gelir, zararsızdır.
- Yerel test ortamının `.env` dosyası bu sürümden önce üretildiyse `LOCAL_MATOMO_ADMIN_PASSWORD` satırı yoktur ve
  playbook en başta durur. `.env.example`'daki gibi satırı ekleyin (değer: `openssl rand -hex 32` çıktısı).
- Test makinesinin içindeki container'lar sahte veritabanını adıyla (`db`) bulamaz; bu yüzden sahte veritabanının test
  ağında sabit bir adresi var (`172.29.0.10`). Gerçek sunucuda veritabanı adresi DBA'dan gelir.
- Konum veritabanını Matomo kurulumdan sonraki ilk saat içinde internetten indirir. Sunucunun internete erişimi yoksa
  kurulum yine tamamlanır ama ülke/şehir bilgisi "bilinmiyor" görünür. Bu durumda `analytics_matomo_geoip_download: false`
  yapılıp veritabanı dosyası elle yüklenir ve panelde (Yönetim → Sistem → Coğrafi konum) konum sağlayıcısı GeoIP 2'ye
  çevrilir.
- `ansible/test-target/.env` yoksa playbook bir "lookup" hatasıyla durur: önce `make target-up` çalıştırın.
- Kurulumdan sonra değiştirilen veritabanı adresi/parolası ve Matomo sürümü (`analytics_matomo_image`) kendiliğinden
  uygulanmaz: Matomo bunları kendi ayar dosyasında ve volume'unda tutar. Güncelleme adımı (`upgrade.yml`) henüz yazılmadı.
  Yönetici parolası değiştirilecekse önce panelden değiştirilmeli; yoksa betik "API token alınamadı" diye durur.
- Kurulum betiği çalışırken (birkaç saniye) parolalar sunucuda `ps` çıktısında `curl` argümanı olarak görünebilir;
  sunucuya yalnız yöneticiler erişebildiği için düşük risk.
- Staging/prod parolaları (`vault_analytics_db_password`, `vault_analytics_matomo_admin_password`) şifreli
  `vault.yml` dosyasında olacak; şifreleme adımı henüz yazılmadı.
- Docker imza anahtarı dosyasını değiştirirse kurulum "checksum ... did not match" hatasıyla durur (değişmiş dosya
  yazılmaz). Yapılacak: yeni dosyayı indirip parmak izinin hâlâ `9DC8 5822 9FC7 DD38 854A E2D8 8D81 803C 0EBF CD88`
  olduğunu kontrol etmek (`gpg --show-keys`), sonra `analytics_docker_gpg_sha256` değerini yeni dosyanın
  `sha256sum` çıktısıyla güncellemek. Docker'ın resmi kurulum sayfası: https://docs.docker.com/engine/install/ubuntu/
- Erişim kaydında adresin sorgu kısmı atılır; ama çift kodlanmış soru işareti (`%253F`) ile gelen bir adres kayda
  tek kodlanmış haliyle (`%3F...`) düşer. Normal takip kodu böyle istek göndermez; `docs/kvkk.md`'de not edilecek.
