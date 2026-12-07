# Analitik PoC: Matomo ve Umami

Geçici deneme ortamı. Her şey yerelde çalışır; gerçek sunucuya ya da AD'ye bağlanılmaz.
Portlar yalnız `127.0.0.1` üzerinde açılır.

## Gerekenler

- Windows + Docker Desktop (WSL2 backend) ve WSL2 içinde Ubuntu
- Docker Desktop → Settings → Resources → WSL Integration → **Ubuntu** açık
- Ubuntu içinde: `docker`, `docker compose`, `make`, `git`, `openssl`

Kontrol:

```bash
docker version && docker compose version && make --version && git --version
```

## Çalıştırma

```bash
cd poc
make up      # .env dosyalarını üretir ve her şeyi ayağa kaldırır
make ps
```

| Servis | Adres |
| --- | --- |
| Test sitesi | http://localhost:8080 |
| Matomo | http://localhost:8081 |
| Umami | http://localhost:8082 |
| Test LDAP | `ldap://localhost:389` |

Parolalar `poc/*/.env` dosyalarındadır (repoya girmez).

Durdurmak için `make down`, tüm veriyi silip baştan başlamak için `make reset`.

## Test LDAP

Taban DN `dc=test,dc=local`. Parola: `ldap/.env` içindeki `LDAP_USER_PASSWORD`.

| Kullanıcı | Grup |
| --- | --- |
| `analitik.admin` | `GG-Analitik-Admin` |
| `analitik.okur` | `GG-Analitik-Okur` |
| `analitik.yetkisiz` | yok |

## Kurulum sonrası ayarlar

Henüz yazılmadı (Matomo ve Umami ilk kurulum adımları).
