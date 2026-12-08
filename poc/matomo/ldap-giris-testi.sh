#!/bin/bash
# Üç test kullanıcısıyla Matomo'ya web formundan giriş dener ve sonucu yazar.
# Kullanım (poc/ içinde): make matomo-ldap-test
set -uo pipefail
cd "$(dirname "$0")"
set -a; . ../ldap/.env; set +a

URL=http://localhost:8081
JAR=/tmp/poc-matomo-giris.cookies

js_var() { # js_var <ad> <html>  -> panelin yazdığı piwik.<ad> değeri
  sed -n "s/.*piwik\.$1 = \"\{0,1\}\([^\";]*\)\"\{0,1\};.*/\1/p" <<<"$2" | head -1
}

try_login() { # try_login <kullanıcı> <parola>
  : > "$JAR"
  local page nonce home user
  # Not: sayfa önce değişkene alınır; boru erken kapanırsa curl çerezi yazamaz
  page=$(curl -s -c "$JAR" "$URL/index.php?module=Login")
  nonce=$(sed -n 's/.*id="login_form_nonce" value="\([0-9a-f]*\)".*/\1/p' <<<"$page" | head -1)
  curl -s -b "$JAR" -c "$JAR" -o /dev/null "$URL/index.php?module=Login" \
    --data-urlencode "form_login=$1" --data-urlencode "form_password=$2" \
    --data-urlencode "form_nonce=$nonce" --data-urlencode form_redirect=
  home=$(curl -s -b "$JAR" "$URL/index.php?module=CoreHome&action=index&idSite=1&period=day&date=today")
  user=$(js_var userLogin "$home")
  if [ "$user" = "$1" ]; then
    printf '%-20s GİRİŞ BAŞARILI   superuser=%s\n' "$1" "$(js_var hasSuperUserAccess "$home")"
  else
    printf '%-20s GİRİŞ REDDEDİLDİ\n' "$1"
  fi
}

try_login analitik.admin "$LDAP_USER_PASSWORD"
try_login analitik.okur "$LDAP_USER_PASSWORD"
try_login analitik.yetkisiz "$LDAP_USER_PASSWORD"
try_login analitik.okur yanlis-parola
rm -f /tmp/poc-matomo-giris.cookies
