#!/bin/bash
# Mini kesinti testi: analitik çalışırken, durdurulmuşken ve yanıt vermezken (donmuş)
# test sitesinin açılışını ölçer. Sonunda her şey eski haline getirilir.
# Kullanım (poc/ içinde): make kesinti-test
set -euo pipefail
cd "$(dirname "$0")"

APPS=(poc-matomo-matomo-1 poc-umami-umami-1)
run() { make -s --no-print-directory kesinti-olc DURUM="$1"; }

restore() { docker unpause "${APPS[@]}" >/dev/null 2>&1 || true; docker start "${APPS[@]}" >/dev/null; }
trap restore EXIT

run "1-normal"

docker stop "${APPS[@]}" >/dev/null
run "2-analitik-durduruldu (baglanti reddediliyor)"
docker start "${APPS[@]}" >/dev/null
sleep 10

docker pause "${APPS[@]}" >/dev/null
run "3-analitik-donduruldu (baglanti var, yanit yok)"
docker unpause "${APPS[@]}" >/dev/null
