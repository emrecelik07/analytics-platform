#!/bin/bash
# Kişisel URL parametrelerinin veritabanına girip girmediğini ve Matomo'nun sunucu
# tarafında DNT başlığına uyup uymadığını kontrol eder. Kullanım: make gizlilik-test
set -euo pipefail
cd "$(dirname "$0")"
set -a; . matomo/.env; set +a

mdb() { docker compose --project-directory matomo -f matomo/compose.yml exec -T db \
  mariadb -umatomo -p"$MATOMO_DB_PASSWORD" matomo -t -e "$1"; }
pdb() { docker compose --project-directory umami -f umami/compose.yml exec -T db \
  psql -U umami -d umami -c "$1"; }

echo "## Matomo sunucu katmanı: JavaScript olmadan, kişisel parametreli doğrudan izleme isteği"
curl -s -o /dev/null -A "PoC-sunucu-dislama"   "http://localhost:8081/matomo.php?idsite=1&rec=1&send_image=0&url=$(printf %s   'http://localhost:8080/sunucu-dislama-testi.html?email=x@ornek.com&tc=1&token=2&kaynak=dogrudan' | sed 's/&/%26/g; s/?/%3F/; s/@/%40/')"
mdb "SELECT name AS kaydedilen FROM matomo_log_action WHERE name LIKE '%sunucu-dislama-testi%';"

echo "## Matomo: kaydedilen basvuru.html adresleri"
mdb "SELECT DISTINCT name AS kaydedilen_adres FROM matomo_log_action WHERE name LIKE '%basvuru%';"
echo "## Umami: kaydedilen basvuru.html adresleri"
pdb "SELECT DISTINCT url_path, url_query FROM website_event WHERE url_path LIKE '%basvuru%';"
echo "## Kişisel parametre içeren kayıt sayısı (0 olmalı)"
mdb "SELECT COUNT(*) AS matomo FROM matomo_log_action WHERE name REGEXP '(^|[?&])(email|tc|token)=';"
pdb "SELECT COUNT(*) AS umami FROM website_event WHERE url_query ~ '(^|&)(email|tc|token)=' OR referrer_query ~ '(^|&)(email|tc|token)=';"

echo "## Matomo erişim logunda, tarayıcıdan gelen kişisel parametreli satır (son 2 dakika, 0 olmalı)"
docker logs --since 2m poc-matomo-matomo-1 2>&1 | grep -c 'basvuru.html%3Femail' || true

echo "## Matomo sunucu tarafı DNT: JavaScript olmadan, DNT: 1 başlığıyla doğrudan izleme isteği"
for dnt in 0 1; do
  url="http://localhost:8080/dnt-sunucu-testi-$dnt"
  hdr=(); [ "$dnt" = 1 ] && hdr=(-H "DNT: 1")
  curl -s -o /dev/null "${hdr[@]}" -A "PoC-dnt-sunucu/$dnt" \
    "http://localhost:8081/matomo.php?idsite=1&rec=1&send_image=0&url=$url"
done
mdb "SELECT REPLACE(name, 'localhost:8080/', '') AS kaydedilen FROM matomo_log_action WHERE name LIKE '%dnt-sunucu-testi%';"
echo "(dnt-sunucu-testi-1 listede yoksa Matomo DNT başlıklı isteği kaydetmemiş demektir)"
