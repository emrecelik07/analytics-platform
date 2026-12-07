#!/bin/bash
# Test kullanıcılarını ve gruplarını ekler. Tekrar çalıştırılabilir.
set -euo pipefail

URL=ldap://openldap:3890
ADMIN=cn=admin,dc=test,dc=local
auth=(-x -H "$URL" -D "$ADMIN" -w "$LDAP_ADMIN_PASSWORD")

for i in $(seq 1 60); do
  ldapwhoami "${auth[@]}" >/dev/null 2>&1 && break
  [ "$i" = 60 ] && { echo "LDAP sunucusuna ulaşılamadı"; exit 1; }
  sleep 1
done

# 68 = kayıt zaten var
ldapadd -c "${auth[@]}" -f /seed/users.ldif || [ $? -eq 68 ]

for u in analitik.admin analitik.okur analitik.yetkisiz; do
  ldappasswd "${auth[@]}" -s "$LDAP_USER_PASSWORD" "uid=$u,ou=users,dc=test,dc=local"
done

echo "LDAP test verisi hazır."
