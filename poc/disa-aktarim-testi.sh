#!/bin/bash
# Çıkış yolu testi: veritabanı SQL dökümü alınır, aynı sunucuda yeni bir veritabanına geri
# yüklenir ve iki veritabanındaki tablo satır sayıları karşılaştırılır.
# Döküm dosyaya yazılmaz (repoya/diske veri düşmez); doğrudan geri yüklemeye aktarılır.
# Kullanım (poc/ içinde): make disa-aktarim-test
set -euo pipefail
cd "$(dirname "$0")"
set -a; . matomo/.env; . umami/.env; set +a

mexec() { docker compose --project-directory matomo -f matomo/compose.yml exec -T db "$@"; }
uexec() { docker compose --project-directory umami -f umami/compose.yml exec -T db "$@"; }
mroot() { mexec mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" "$@"; }

echo "########## MATOMO (MariaDB) ##########"
mroot -e "DROP DATABASE IF EXISTS matomo_geri; CREATE DATABASE matomo_geri;"
start=$(date +%s.%N)
mexec mariadb-dump -uroot -p"$MARIADB_ROOT_PASSWORD" --single-transaction --routines matomo \
  | mexec mariadb -uroot -p"$MARIADB_ROOT_PASSWORD" matomo_geri
printf "döküm + geri yükleme: %.2f sn\n" "$(echo "$(date +%s.%N) - $start" | bc)"
echo "döküm boyutu (sıkıştırmasız): $(mexec mariadb-dump -uroot -p"$MARIADB_ROOT_PASSWORD" --single-transaction matomo | wc -c | numfmt --to=iec)"

# information_schema satır sayıları InnoDB'de tahminidir; COUNT(*) ile kesin sayılır
mtables=$(mroot -N -e "SELECT table_name FROM information_schema.tables WHERE table_schema='matomo' ORDER BY table_name")
fark=0; toplam=0
for t in $mtables; do
  a=$(mroot -N -e "SELECT COUNT(*) FROM matomo.\`$t\`")
  b=$(mroot -N -e "SELECT COUNT(*) FROM matomo_geri.\`$t\`" 2>/dev/null || echo YOK)
  toplam=$((toplam + 1))
  if [ "$a" != "$b" ]; then fark=$((fark + 1)); echo "FARK: $t  kaynak=$a  geri=$b"; fi
done
echo "tablo: $toplam, satır sayısı farklı tablo: $fark"
echo "Örnek tablolar (kaynak / geri yüklenen):"
for t in matomo_log_visit matomo_log_link_visit_action matomo_site matomo_user; do
  printf '  %-32s %s / %s\n' "$t" "$(mroot -N -e "SELECT COUNT(*) FROM matomo.$t")" "$(mroot -N -e "SELECT COUNT(*) FROM matomo_geri.$t")"
done
mroot -e "DROP DATABASE matomo_geri;"

echo; echo "########## UMAMI (PostgreSQL) ##########"
uexec psql -q -U umami -d postgres -c "SET client_min_messages=warning" -c "DROP DATABASE IF EXISTS umami_geri" -c "CREATE DATABASE umami_geri"
start=$(date +%s.%N)
uexec pg_dump -U umami -d umami --no-owner | uexec psql -q -U umami -d umami_geri -v ON_ERROR_STOP=1 >/dev/null
printf "döküm + geri yükleme: %.2f sn\n" "$(echo "$(date +%s.%N) - $start" | bc)"
echo "döküm boyutu (sıkıştırmasız): $(uexec pg_dump -U umami -d umami --no-owner | wc -c | numfmt --to=iec)"

utables=$(uexec psql -U umami -d umami -At -c "SELECT tablename FROM pg_tables WHERE schemaname='public' ORDER BY 1")
fark=0; toplam=0
for t in $utables; do
  a=$(uexec psql -U umami -d umami -At -c "SELECT count(*) FROM \"$t\"")
  b=$(uexec psql -U umami -d umami_geri -At -c "SELECT count(*) FROM \"$t\"" 2>/dev/null || echo YOK)
  toplam=$((toplam + 1))
  if [ "$a" != "$b" ]; then fark=$((fark + 1)); echo "FARK: $t  kaynak=$a  geri=$b"; fi
done
echo "tablo: $toplam, satır sayısı farklı tablo: $fark"
echo "Örnek tablolar (kaynak / geri yüklenen):"
for t in website_event session website team; do
  printf '  %-32s %s / %s\n' "$t" "$(uexec psql -U umami -d umami -At -c "SELECT count(*) FROM $t")" \
    "$(uexec psql -U umami -d umami_geri -At -c "SELECT count(*) FROM $t")"
done
uexec psql -q -U umami -d postgres -c "DROP DATABASE umami_geri;"
