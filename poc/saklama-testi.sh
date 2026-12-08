#!/bin/bash
# Saklama süresi testi: süre geçici olarak 1 gün yapılır, silme çalıştırılır; ham veri ve
# o döneme ait rapor öncesi/sonrası karşılaştırılır. Sonra Matomo ayarı 180 güne döner.
# Önkoşul: make tekil-test (Kasım ve 7 Aralık tarihli veri)
# Kullanım (poc/ içinde): make saklama-test
set -euo pipefail
cd "$(dirname "$0")"
set -a; . matomo/.env; . umami/.env; set +a

RETENTION_DAYS=180
UMAMI_SITE=33333333-3333-4333-8333-333333333333
mdb() { docker compose --project-directory matomo -f matomo/compose.yml exec -T db \
  mariadb -umatomo -p"$MATOMO_DB_PASSWORD" matomo -t -e "$1"; }
pdb() { docker compose --project-directory umami -f umami/compose.yml exec -T db psql -U umami -d umami "$@"; }
mapi() { curl -s -X POST http://localhost:8081/index.php -d module=API -d format=json -d "method=$1" "${@:2}"; echo; }

TOKEN=$(mapi UsersManager.createAppSpecificTokenAuth -d userLogin=poc-admin \
  --data-urlencode "passwordConfirmation=$MATOMO_ADMIN_PASSWORD" -d "description=saklama-$(date +%s)" \
  -d expireHours=1 | sed -n 's/.*"value":"\([0-9a-f]*\)".*/\1/p')
SITE=$(mapi SitesManager.getSitesIdFromSiteUrl -d url=http://tekil.test -d "token_auth=$TOKEN" \
  | sed -n 's/.*"idsite":"\{0,1\}\([0-9]*\).*/\1/p')

matomo_state() {
  mdb "SELECT DATE(visit_first_action_time) AS gun, COUNT(*) AS ham_ziyaret
         FROM matomo_log_visit WHERE idsite = $SITE GROUP BY gun ORDER BY gun;"
  echo -n "Kasım ayı raporu (VisitsSummary.get): "
  mapi VisitsSummary.get -d "idSite=$SITE" -d period=month -d date=2026-11-01 -d "token_auth=$TOKEN"
}

umami_state() {
  pdb -c "SELECT created_at::date AS gun, count(*) AS ham_olay FROM website_event
           WHERE website_id = '$UMAMI_SITE' GROUP BY gun ORDER BY gun;"
  python3 - "$UMAMI_SITE" <<'PY'
import sys
sys.path.insert(0, "umami")
from pathlib import Path
from kurulum import call, load_env, login
t = login("admin", load_env(Path("umami/.env"))["UMAMI_ADMIN_PASSWORD"])
# Kasım 2026, +03
_, s = call("GET", f"/api/websites/{sys.argv[1]}/stats?startAt=1793480400000&endAt=1796072399999", token=t)
print("Kasım ayı raporu (/stats):", {k: (v.get("value", v) if isinstance(v, dict) else v) for k, v in s.items()})
PY
}

PART=${1:-hepsi}   # hepsi | matomo | umami

if [ "$PART" != umami ]; then
echo "########## MATOMO ##########"
echo "== Önce"; matomo_state
echo "== Saklama süresi geçici olarak 1 gün, silme görevi çalıştırılıyor"
mapi PrivacyManager.setDeleteLogsSettings -d enableDeleteLogs=1 -d deleteLogsOlderThan=1 \
  --data-urlencode "passwordConfirmation=$MATOMO_ADMIN_PASSWORD" -d "token_auth=$TOKEN" >/dev/null
# İlk çalıştırma yalnız başlangıç işaretini koyar (PrivacyManager::shouldPurgeData), ikincisi siler
for i in 1 2; do
  docker compose --project-directory matomo -f matomo/compose.yml exec -T -u www-data matomo \
    php console scheduled-tasks:run 'Piwik\Plugins\PrivacyManager\Tasks.deleteLogData' >/dev/null
done
echo "== Sonra"; matomo_state
mapi PrivacyManager.setDeleteLogsSettings -d enableDeleteLogs=1 -d "deleteLogsOlderThan=$RETENTION_DAYS" \
  --data-urlencode "passwordConfirmation=$MATOMO_ADMIN_PASSWORD" -d "token_auth=$TOKEN" >/dev/null
echo "(Saklama süresi yeniden $RETENTION_DAYS gün)"
fi

if [ "$PART" != matomo ]; then
echo; echo "########## UMAMI ##########"
echo "== Önce"; umami_state
echo "== eski-veri-sil.sql, gun=1"
pdb -v gun=1 -f - < umami/sql/eski-veri-sil.sql
echo "== Sonra"; umami_state
fi
