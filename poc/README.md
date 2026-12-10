# Analitik PoC: Matomo ve Umami

Geçici deneme ortamı (Faz 1). Her şey yerelde çalışır; gerçek sunucuya, AD'ye ya da kurum sistemine
bağlanılmaz. Portlar yalnız `127.0.0.1` üzerinde açılır. Sonuçlar: [docs/poc/matomo.md](../docs/poc/matomo.md),
[docs/poc/umami.md](../docs/poc/umami.md).

## Gerekenler

- Windows + Docker Desktop (WSL2 backend) ve WSL2 içinde Ubuntu
- Docker Desktop → Settings → Resources → WSL Integration → **Ubuntu** açık
- Docker'a en az 2 CPU ve 4 GB RAM (PoC bu ayarla ölçüldü)
- Ubuntu içinde: `docker`, `docker compose`, `make`, `git`, `openssl`, `curl`, `python3`, `bc`
- İnternet: ilk açılışta image'lar indirilir; Matomo kurulumu DB-IP Lite konum veritabanını
  (download.db-ip.com) ve LoginLdap eklentisini (plugins.matomo.org) indirir

Kontrol:

```bash
docker version && docker compose version && make --version && git --version
```

Bütün komutlar WSL2 Ubuntu içinde, `poc/` klasöründe çalıştırılır. `make help` hepsini listeler.

## 1. Ayağa kaldırma

```bash
cd poc
make up      # .env dosyalarını rastgele parolalarla üretir, tüm container'ları başlatır
make ps
```

| Servis | Adres | Not |
| --- | --- | --- |
| Test sitesi | http://localhost:8080 | 5 sayfa; iki tracker da yüklü |
| Matomo | http://localhost:8081 | MariaDB + archiving cron container'ı |
| Umami | http://localhost:8082 | PostgreSQL |
| Test LDAP | `ldap://localhost:389` | OpenLDAP, taban DN `dc=test,dc=local` |

Parolalar `poc/ldap/.env`, `poc/matomo/.env`, `poc/umami/.env` dosyalarındadır. Bu dosyalar
`make env` ile `.env.example`'dan üretilir ve repoya girmez.

## 2. Kurulum ve ayarlar

Bütün ayarlar script'le yapılır; arayüzden elle bir ayar yapılmaz. Script'ler tekrar çalıştırılabilir.

```bash
make setup-matomo        # kurulum sihirbazı + gizlilik ayarları (~10 sn)
make setup-matomo-ldap   # LoginLdap eklentisi + test LDAP bağlantısı
make matomo-ldap-sync    # LDAP grubu -> Matomo yetkisi (eklentinin yapmadığı eşleme)
make setup-umami         # admin parolası, "Test Ekibi", iki site, "okur" (view-only) kullanıcısı
```

Giriş bilgileri:

| Araç | Kullanıcı | Parola |
| --- | --- | --- |
| Matomo | `poc-admin` (yerel superuser) | `matomo/.env` → `MATOMO_ADMIN_PASSWORD` |
| Matomo | `analitik.admin`, `analitik.okur` (LDAP) | `ldap/.env` → `LDAP_USER_PASSWORD` |
| Umami | `admin` | `umami/.env` → `UMAMI_ADMIN_PASSWORD` |
| Umami | `okur` (view-only) | `umami/.env` → `UMAMI_OKUR_PASSWORD` |

Test LDAP kullanıcıları:

| Kullanıcı | Grup | Matomo'da beklenen |
| --- | --- | --- |
| `analitik.admin` | `GG-Analitik-Admin` | superuser |
| `analitik.okur` | `GG-Analitik-Okur` | tüm sitelerde view |
| `analitik.yetkisiz` | yok | giriş reddedilir |

## 3. Test trafiği ve ölçümler

```bash
make olcum ETIKET=bosta          # boşta CPU/RAM ve veritabanı boyutu
make trafik ZIYARETCI=60         # gerçek tarayıcıyla (Playwright) yeni ziyaretçiler; ilk seferde image derlenir
make olcum ETIKET=trafik-sonrasi
make archive                     # Matomo raporlarını hemen hesapla (cron 5 dakikada bir zaten yapar)
```

`make trafik` her ziyaretçiye rastgele bir Türk Telekom IP'si (X-Forwarded-For) verir; ikisi de bu
başlığı yalnız Docker ağından gelen isteklerde kabul edecek şekilde ayarlıdır. Bu olmadan yerelde
bütün ziyaretler aynı IP'den gelir ve konum raporu boş kalır.

Her çalıştırma yeni ziyaretçiler üretir. `make trafik TOHUM=7` aynı ziyaretçileri (IP, cihaz, dil)
tekrar üretir: Umami aynı ay içinde bunları geri dönen ziyaretçi sayar, Matomo ise ertesi gün yeni
ziyaretçi sayar (çerezsiz modda günlük değişen parmak izi; bkz. `docs/poc/matomo.md`).

Ölçüm çıktıları `docs/poc/kanit/` altına yazılır.

## 4. Testler

| Komut | Ne gösterir |
| --- | --- |
| `make matomo-ldap-test` | LDAP kullanıcılarıyla Matomo'ya giriş (yetkili, okur, yetkisiz, yanlış parola) |
| `make matomo-ldap-grup-test` | Grup üyeliği değişince superuser yetkisinin verilip geri alınması |
| `make umami-yetki-test` | Umami "okur" kullanıcısının yetki sınırları (API) |
| `make gizlilik-test` | DNT, GPC, opt-out ve URL'deki kişisel parametrelerin dışlanması |
| `make konum-test` | Bilinen IP'lerle konum bulma ve IP'nin maskeli saklanması |
| `make tekil-test` | Çerezsiz modda gün/hafta/ay tekil ziyaretçi sayımı |
| `make saklama-test` | Eski ham verinin silinmesi ve raporlara etkisi (`tekil-test`'ten sonra) |
| `make kesinti-test` | Analitik durdurulmuş/donmuşken test sitesinin açılışı |
| `make disa-aktarim-test` | SQL dökümünden yeni veritabanına geri yükleme |
| `make ekran` | Rapor ekran görüntüleri (`docs/poc/img/`) |

`make umami-veri-sil GUN=180` Umami'de 180 günden eski ham veriyi siler (Umami'de otomatik silme yok;
üretimde zamanlanmış iş olarak çalıştırılacak SQL: `umami/sql/eski-veri-sil.sql`).

## Tarayıcıda bakılacak yerler

- http://localhost:8080: sayfalar arasında gezinin; Ana sayfadaki "kişisel parametreli" bağlantı
- http://localhost:8080/gizlilik.html: Matomo ve Umami için opt-out
- http://localhost:8081: Ziyaretçiler → Gerçek zamanlı, Ziyaret kayıtları, Konumlar
- http://localhost:8082: Test sitesi → Genel bakış, Oturumlar, Yolculuklar

## Durdurma ve temizleme

```bash
make down    # durdurur, veri kalır
make reset   # durdurur ve TÜM PoC verisini (volume'lar) siler; .env dosyaları kalır
```

## Klasörler

| Klasör | İçerik |
| --- | --- |
| `test-site/` | nginx + statik sayfalar; tracker adresleri tek yerde: `html/config.js` |
| `matomo/` | compose, kurulum ve LDAP script'leri |
| `umami/` | compose, kurulum ve yetki testi, eski veri silme SQL'i |
| `ldap/` | test OpenLDAP ve örnek kullanıcı/gruplar (`seed/users.ldif`) |
| `tarayici/` | Playwright script'leri (trafik, gizlilik, kesinti, ekran görüntüsü) |
