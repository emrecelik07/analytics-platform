#!/bin/bash
# Kaynak kullanımı ve veritabanı boyutu ölçümü.
# Kullanım (poc/ içinde): make olcum ETIKET=bosta
set -euo pipefail
cd "$(dirname "$0")"
set -a; . matomo/.env; . umami/.env; set +a
ETIKET=${1:-olcum}

echo "# Ölçüm: $ETIKET ($(date '+%F %T %Z'))"
echo "# Docker VM: $(docker info --format '{{.NCPU}} CPU, {{.MemTotal}} bayt RAM')"
echo
echo "## docker stats --no-stream"
docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}" \
  $(docker ps -q --filter name=poc-matomo --filter name=poc-umami)
echo
echo "## Matomo veritabanı (MariaDB)"
docker compose --project-directory matomo -f matomo/compose.yml exec -T db \
  mariadb -umatomo -p"$MATOMO_DB_PASSWORD" matomo -t -e "
    SELECT ROUND(SUM(data_length + index_length) / 1024 / 1024, 2) AS toplam_mb,
           COUNT(*) AS tablo_sayisi
      FROM information_schema.tables WHERE table_schema = 'matomo';
    SELECT (SELECT COUNT(*) FROM matomo_log_visit) AS ziyaret,
           (SELECT COUNT(*) FROM matomo_log_link_visit_action) AS eylem,
           (SELECT ROUND(SUM(data_length + index_length) / 1024, 0) FROM information_schema.tables
             WHERE table_schema = 'matomo' AND table_name LIKE 'matomo_archive_%') AS archive_kb;"
echo
echo "## Umami veritabanı (PostgreSQL)"
docker compose --project-directory umami -f umami/compose.yml exec -T db \
  psql -U umami -d umami -c "
    SELECT pg_size_pretty(pg_database_size('umami')) AS toplam,
           (SELECT COUNT(*) FROM session) AS oturum,
           (SELECT COUNT(*) FROM website_event) AS olay;"
