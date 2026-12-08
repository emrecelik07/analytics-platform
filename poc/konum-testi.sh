#!/bin/bash
# Konum bulma ve IP maskeleme testi. Yerelde ziyaretler özel IP'den geldiği için konum boş
# kalır; burada bilinen genel IP'lerle doğrudan izleme isteği gönderilir.
#   Matomo: "cip" parametresi (yalnız token ile kabul edilir)
#   Umami : X-Forwarded-For başlığı (TRUSTED_PROXIES ayarsızken en soldaki adres alınır)
# Kullanım (poc/ içinde): make konum-test
set -euo pipefail
cd "$(dirname "$0")"
set -a; . matomo/.env; set +a

IPS=(8.8.8.8 195.175.39.39)
UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Safari/537.36 PoC-konum"
UMAMI_SITE=11111111-1111-4111-8111-111111111111

TOKEN=$(curl -s -X POST http://localhost:8081/index.php -d module=API -d format=json \
  -d method=UsersManager.createAppSpecificTokenAuth -d userLogin=poc-admin \
  --data-urlencode "passwordConfirmation=$MATOMO_ADMIN_PASSWORD" \
  -d "description=konum-testi-$(date +%s)" -d expireHours=1 | sed -n 's/.*"value":"\([0-9a-f]*\)".*/\1/p')

for ip in "${IPS[@]}"; do
  curl -s -o /dev/null -X POST http://localhost:8081/matomo.php -A "$UA" \
    -d idsite=1 -d rec=1 -d send_image=0 -d "cip=$ip" -d "token_auth=$TOKEN" \
    --data-urlencode "url=http://localhost:8080/konum-testi-$ip"
  curl -s -o /dev/null -X POST http://localhost:8082/api/send -A "$UA" \
    -H "Content-Type: application/json" -H "X-Forwarded-For: $ip" \
    -d "{\"type\":\"event\",\"payload\":{\"website\":\"$UMAMI_SITE\",\"hostname\":\"localhost\",\"url\":\"/konum-testi-$ip\",\"language\":\"tr-TR\",\"screen\":\"1920x1080\"}}"
done

echo "## Matomo: kaydedilen IP ve konum"
docker compose --project-directory matomo -f matomo/compose.yml exec -T db \
  mariadb -umatomo -p"$MATOMO_DB_PASSWORD" matomo -t -e "
    SELECT a.name AS sayfa, INET6_NTOA(v.location_ip) AS kaydedilen_ip,
           v.location_country AS ulke, v.location_region AS bolge, v.location_city AS sehir
      FROM matomo_log_visit v
      JOIN matomo_log_action a ON a.idaction = v.visit_entry_idaction_url
     WHERE a.name LIKE '%konum-testi%';
    SELECT INET6_NTOA(location_ip) AS diger_ziyaretlerin_ip, COUNT(*) AS ziyaret
      FROM matomo_log_visit GROUP BY location_ip;"

echo "## Umami: oturum tablosunun sütunları (IP sütunu yok) ve kaydedilen konum"
docker compose --project-directory umami -f umami/compose.yml exec -T db psql -U umami -d umami -c "
  SELECT string_agg(column_name, ', ' ORDER BY ordinal_position) AS session_sutunlari
    FROM information_schema.columns WHERE table_name = 'session';" -c "
  SELECT e.url_path AS sayfa, s.country AS ulke, s.region AS bolge, s.city AS sehir
    FROM website_event e JOIN session s ON s.session_id = e.session_id
   WHERE e.url_path LIKE '/konum-testi%';"

echo "## Matomo'nun konum sağlayıcısı ve veritabanı dosyası"
docker compose --project-directory matomo -f matomo/compose.yml exec -T matomo ls -l /var/www/html/misc/DBIP-City.mmdb
echo "## Umami image'ındaki konum veritabanı"
docker compose --project-directory umami -f umami/compose.yml exec -T umami ls -l /app/geo
