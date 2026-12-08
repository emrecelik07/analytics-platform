#!/bin/bash
# LDAP grup üyeliği değişince Matomo yetkisinin değiştiğini gösterir:
#   1) analitik.okur GG-Analitik-Admin grubuna eklenir -> eşlemeden sonra superuser
#   2) gruptan çıkarılır                               -> eşlemeden sonra yeniden yalnız view
# Önkoşul: make setup-matomo-ldap
# Kullanım (poc/ içinde): make matomo-ldap-grup-test
set -euo pipefail
cd "$(dirname "$0")"
set -a; . ../ldap/.env; set +a

BASE_DN=dc=test,dc=local
GROUP="cn=GG-Analitik-Admin,ou=groups,$BASE_DN"
USER_DN="uid=analitik.okur,ou=users,$BASE_DN"

ldapmodify() {
  docker compose --project-directory ../ldap -f ../ldap/compose.yml exec -T openldap \
    container run -- ldapmodify -x -H ldap://localhost:3890 -D "cn=admin,$BASE_DN" -w "$LDAP_ADMIN_PASSWORD" >/dev/null
}

okur_login() { local out; out=$(bash ldap-giris-testi.sh); grep -m1 '^analitik.okur' <<<"$out"; }

remove_from_admins() {
  printf 'dn: %s\nchangetype: modify\ndelete: member\nmember: %s\n' "$GROUP" "$USER_DN" | ldapmodify
}

# Yarıda kalmış bir çalıştırmadan kalan üyelik varsa temizle; çıkışta da başlangıç durumuna dön
remove_from_admins 2>/dev/null || true
trap 'remove_from_admins 2>/dev/null || true; bash ldap-grup-esle.sh >/dev/null' ERR INT

echo "== 1) analitik.okur, GG-Analitik-Admin grubuna ekleniyor"
printf 'dn: %s\nchangetype: modify\nadd: member\nmember: %s\n' "$GROUP" "$USER_DN" | ldapmodify
bash ldap-grup-esle.sh
okur_login

echo "== 2) analitik.okur, GG-Analitik-Admin grubundan çıkarılıyor"
remove_from_admins
bash ldap-grup-esle.sh
okur_login
