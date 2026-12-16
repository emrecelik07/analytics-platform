# analytics-platform

ESTÜ Bilgi İşlem Daire Başkanlığı için kurum içi, KVKK uyumlu web analitik platformu. Üniversitenin web
uygulamalarının ziyaret istatistikleri (sayfa görüntüleme, tekil ziyaretçi, konum, yönlendiren site, cihaz) Google
Analytics yerine kurumun kendi sunucusunda, **Matomo 5.14.3** ile toplanır.

- Analitik sunucusu tek bir Linux sunucuda Docker container'ları olarak çalışır: nginx → Matomo (+ raporları
  hesaplayan zamanlanmış iş). Veritabanı (MariaDB) DBA'nın ayrı sunucusundadır.
- Kurulum **Ansible** ile otomatiktir. Yerelde, Docker içindeki boş bir Ubuntu 24.04'e denenir.
- Analitik çökse ya da yavaşlasa bile hiçbir uygulama etkilenmez; IP adresleri maskeli tutulur, çerez kullanılmaz.

## Nereden başlamalı

**Kurulum için: [`docs/kurulum.md`](docs/kurulum.md)**. Kısaca (WSL2 Ubuntu içinde, repo kökünde):

```bash
make ansible-setup   # Ansible'ı kurar (bir kez)
make target-up       # yerel test sunucusunu açar
make deploy-local    # Matomo'yu kurar → http://127.0.0.1:8090
make help            # bütün komutlar
```

**Umami'yi denemek için:** [`docker/umami-preview/README.md`](docker/umami-preview/README.md) — `make umami-up` ile
örnek veriyle dolu bir Umami yerelde açılır (yalnız gözlem amaçlı).

## Klasörler

| Yer | İçerik |
| --- | --- |
| `ansible/` | Kurulum otomasyonu: `inventories/` (local, staging, prod ortamları), `playbooks/site.yml`, `roles/analytics/` (Docker, nginx, log rotasyonu, Matomo) |
| `ansible/test-target/` | Yerel test sunucusu (Docker içinde boş Ubuntu 24.04) ve sahte veritabanı sunucusu |
| `docker/umami-preview/` | Umami'yi yerelde incelemek için önizleme (örnek veriyle) |
| `docs/kurulum.md` | Kurulum kılavuzu |
| `docs/adr/0001-arac-secimi.md` | Araç seçimi: adayların karşılaştırması ve gerekçeler |
| `docs/poc/` | Matomo ve Umami deneme kurulumlarının (PoC) sonuçları ve ekran görüntüleri |
| `docs/sekiller/` | Hedef mimari ve yol haritası şemaları |
| `docs/yapilacaklar.md` | Ekip içi iş listesi ve verilen kararlar |
| `poc/` | Deneme kurulumu ortamı; yalnız başvuru kaynağı olarak duruyor |
| `Makefile` | Bütün komutlar (`make help`) |
| `CLAUDE.md` | Yapay zekâ asistanı (Claude) için proje talimatları |

## Durum

- Yerel kurulum çalışıyor: boş sunucuya tek komutla kurulum, ikinci çalıştırmada değişiklik yok, lint temiz.
- Sırada: staging/prod parolalarının şifrelenmesi (`ansible-vault`), güncelleme ve yedekleme, kesinti testi.
- Henüz yazılmayan belgeler: kullanım kılavuzu, entegrasyon kılavuzu (uygulamalara takip kodu ekleme), KVKK belgesi.
