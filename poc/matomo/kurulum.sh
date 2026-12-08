#!/bin/bash
# Matomo ilk kurulumu ve PoC ayarları. Tekrar çalıştırılabilir.
# Kullanım (poc/ içinde): make setup-matomo
set -euo pipefail
cd "$(dirname "$0")"
set -a; . ./.env; set +a

URL=http://localhost:8081
ADMIN=poc-admin
SITE_URL=http://localhost:8080
RETENTION_DAYS=180          # ham veri saklama süresi; değer ADR'de tartışılacak
JAR=/tmp/poc-matomo-kurulum.cookies

console() { docker compose exec -T -u www-data matomo php /var/www/html/console "$@"; }

# --- 1. Kurulum sihirbazı (web formları curl ile doldurulur) -----------------
step() { # step <action> [curl argümanları]
  local action=$1; shift
  curl -sS -b "$JAR" -c "$JAR" -o /tmp/poc-matomo-step.html -w "%{http_code}" \
    "$URL/index.php?module=Installation&action=$action" "$@"
}

until curl -s -o /dev/null "$URL/"; do sleep 2; done

page=$(curl -s "$URL/index.php")
if [[ $page == *action=systemCheck* ]]; then
  echo "Matomo kuruluyor..."
  : > "$JAR"
  step welcome >/dev/null
  step systemCheck >/dev/null
  step databaseSetup \
    --data-urlencode host=db --data-urlencode username=matomo \
    --data-urlencode "password=$MATOMO_DB_PASSWORD" --data-urlencode dbname=matomo \
    --data-urlencode tables_prefix=matomo_ --data-urlencode 'adapter=PDO\MYSQL' \
    --data-urlencode schema=Mariadb >/dev/null
  step tablesCreation >/dev/null
  # Bülten kutuları işaretsiz: dışarıya kayıt isteği gitmez
  step setupSuperUser \
    --data-urlencode "login=$ADMIN" --data-urlencode "password=$MATOMO_ADMIN_PASSWORD" \
    --data-urlencode "password_bis=$MATOMO_ADMIN_PASSWORD" \
    --data-urlencode email=poc-admin@example.org >/dev/null
  step firstWebsiteSetup \
    --data-urlencode "siteName=Test sitesi" --data-urlencode "url=$SITE_URL" \
    --data-urlencode timezone=Europe/Istanbul --data-urlencode ecommerce=0 >/dev/null
  # setup_geoip2: DB-IP Lite şehir veritabanını Matomo sunucusuna indirir (aylık günceller)
  step finished \
    --data-urlencode anonymise_ip=1 --data-urlencode setup_geoip2=1 >/dev/null
  rm -f /tmp/poc-matomo-kurulum.cookies /tmp/poc-matomo-step.html
  echo "Kurulum tamam."
else
  echo "Matomo zaten kurulu, ayarlara geçiliyor."
fi

# --- 2. Config dosyası ayarları ---------------------------------------------
# Raporlar yalnız cron container'ında hesaplanır; panel açılınca archiving tetiklenmez
console config:set \
  'General.enable_browser_archiving_triggering=0' \
  'General.browser_archiving_disabled_enforce=1' \
  'General.default_language="tr"'

# Ters vekil arkasında gerçek istemci IP'si: X-Forwarded-For yalnız güvenilen vekillerden
# (burada Docker ağları; üretimde F5'in adresi) kabul edilir
console config:set   'General.proxy_client_headers=["HTTP_X_FORWARDED_FOR"]'   'General.proxy_ips=["172.16.0.0/12"]'

# --- 3. API ile gizlilik ayarları -------------------------------------------
api() { # api <Metot> [parametreler...]  (token POST gövdesinde gider)
  local method=$1; shift
  local args=(--data-urlencode "module=API" --data-urlencode "method=$method" --data-urlencode "format=json")
  for p in "$@"; do args+=(--data-urlencode "$p"); done
  [ -n "${TOKEN:-}" ] && args+=(--data-urlencode "token_auth=$TOKEN")
  curl -sS -X POST "$URL/index.php" "${args[@]}"
  echo
}

TOKEN=$(api UsersManager.createAppSpecificTokenAuth "userLogin=$ADMIN" \
  "passwordConfirmation=$MATOMO_ADMIN_PASSWORD" "description=poc-kurulum-$(date +%s)" expireHours=1 \
  | sed -n 's/.*"value":"\([0-9a-f]*\)".*/\1/p')
[ -n "$TOKEN" ] || { echo "API token alınamadı"; exit 1; }

echo "IP maskeleme (2 bayt), konum tam IP ile, çerezsiz takip zorunlu, referrer sorgusu atılır:"
api PrivacyManager.setAnonymizeIpSettings anonymizeIPEnable=1 ipAddressMaskLength=2 \
  useAnonymizedIpForVisitEnrichment=0 anonymizeReferrer=exclude_query forceCookielessTracking=1

echo "DNT'ye uy:"
api PrivacyManager.activateDoNotTrack

echo "Ham veriyi $RETENTION_DAYS günden sonra sil:"
api PrivacyManager.setDeleteLogsSettings enableDeleteLogs=1 "deleteLogsOlderThan=$RETENTION_DAYS" \
  "passwordConfirmation=$MATOMO_ADMIN_PASSWORD"

echo "Silme görevi her gün çalışsın (varsayılan 7 günde bir; ham veri süreyi bir hafta aşabilir):"
api PrivacyManager.setScheduleReportDeletionSettings deleteLowestInterval=1   "passwordConfirmation=$MATOMO_ADMIN_PASSWORD"

echo "URL'den dışlanan parametreler:"
api SitesManager.setGlobalQueryParamExclusion exclusionType=custom queryParamsToExclude=tc,email,token

echo "Kontrol:"
api PrivacyManager.getAnonymisationSettings
api SitesManager.getExcludedQueryParametersGlobal
docker compose exec -T matomo grep archiving /var/www/html/config/config.ini.php
