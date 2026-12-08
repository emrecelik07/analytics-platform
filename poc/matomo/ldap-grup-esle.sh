#!/bin/bash
# LDAP grubu -> Matomo yetkisi eşlemesi (LoginLdap bunu kendisi yapmıyor, bkz. docs/poc/matomo.md).
#   GG-Analitik-Admin -> superuser
#   GG-Analitik-Okur  -> tüm sitelerde view
# Gruptan çıkarılan kullanıcının superuser yetkisi geri alınır. Zamanlanmış çalıştırılmak üzere tasarlandı.
# Kullanım (poc/ içinde): make matomo-ldap-sync
set -euo pipefail
cd "$(dirname "$0")"
set -a; . ./.env; . ../ldap/.env; set +a

URL=http://localhost:8081
ADMIN=poc-admin
BASE_DN=dc=test,dc=local

console() { docker compose exec -T -u www-data matomo php /var/www/html/console "$@"; }

members() { # members <grup cn>  -> uid listesi
  docker compose --project-directory ../ldap -f ../ldap/compose.yml exec -T openldap \
    container run -- ldapsearch -LLL -x -H ldap://localhost:3890 \
    -D "cn=readonly,$BASE_DN" -w "$LDAP_READONLY_PASSWORD" -b "ou=users,$BASE_DN" \
    "(memberOf=cn=$1,ou=groups,$BASE_DN)" uid | sed -n 's/^uid: //p'
}

api() {
  local method=$1; shift
  local args=(--data-urlencode module=API --data-urlencode "method=$method" --data-urlencode format=json)
  for p in "$@"; do args+=(--data-urlencode "$p"); done
  [ -n "${TOKEN:-}" ] && args+=(--data-urlencode "token_auth=$TOKEN")
  curl -sS -X POST "$URL/index.php" "${args[@]}"
}

TOKEN=$(api UsersManager.createAppSpecificTokenAuth "userLogin=$ADMIN" \
  "passwordConfirmation=$MATOMO_ADMIN_PASSWORD" "description=ldap-grup-esle-$(date +%s)" expireHours=1 \
  | sed -n 's/.*"value":"\([0-9a-f]*\)".*/\1/p')
[ -n "$TOKEN" ] || { echo "API token alınamadı"; exit 1; }

mapfile -t admins < <(members GG-Analitik-Admin)
mapfile -t readers < <(members GG-Analitik-Okur)
echo "GG-Analitik-Admin: ${admins[*]:-}"
echo "GG-Analitik-Okur:  ${readers[*]:-}"

# Matomo'da henüz olmayan kullanıcıları LDAP'tan oluştur
for u in "${admins[@]}" "${readers[@]}"; do
  console loginldap:synchronize-users --login="$u" >/dev/null
done

is_admin() { printf '%s\n' "${admins[@]}" | grep -qx "$1"; }

# Önce: admin grubunda olmayan superuser'ların yetkisini geri al (yerel kurulum hesabı hariç)
for u in $(api UsersManager.getUsersHavingSuperUserAccess | grep -o '"login":"[^"]*"' | cut -d'"' -f4); do
  [ "$u" = "$ADMIN" ] && continue
  if ! is_admin "$u"; then
    echo "superuser geri alındı: $u -> $(api UsersManager.setSuperUserAccess "userLogin=$u" hasSuperUserAccess=0 \
      "passwordConfirmation=$MATOMO_ADMIN_PASSWORD")"
  fi
done

for u in "${admins[@]}"; do
  echo "superuser: $u -> $(api UsersManager.setSuperUserAccess "userLogin=$u" hasSuperUserAccess=1 \
    "passwordConfirmation=$MATOMO_ADMIN_PASSWORD")"
done

for u in "${readers[@]}"; do
  is_admin "$u" && continue   # superuser zaten her siteyi görür
  echo "view (tüm siteler): $u -> $(api UsersManager.setUserAccess "userLogin=$u" access=view idSites=all \
    "passwordConfirmation=$MATOMO_ADMIN_PASSWORD")"
done

