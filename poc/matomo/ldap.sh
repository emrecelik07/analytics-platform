#!/bin/bash
# LoginLdap eklentisini (sabit sürüm) kurar ve test LDAP'a bağlar. Tekrar çalıştırılabilir.
# Kullanım (poc/ içinde): make setup-matomo-ldap
set -euo pipefail
cd "$(dirname "$0")"
set -a; . ./.env; . ../ldap/.env; set +a

LOGINLDAP_VERSION=5.2.10
BASE_DN=dc=test,dc=local
GROUPS_DN=ou=groups,$BASE_DN

console() { docker compose exec -T -u www-data matomo php /var/www/html/console "$@"; }
cset() { console config:set --ignore-warn --section="$1" --key="$2" --value="$3" >/dev/null; }

if ! docker compose exec -T matomo test -f /var/www/html/plugins/LoginLdap/plugin.json; then
  echo "LoginLdap $LOGINLDAP_VERSION indiriliyor..."
  docker compose exec -T -u www-data matomo sh -c "
    curl -fsSL -o /tmp/LoginLdap.zip https://plugins.matomo.org/api/2.0/plugins/LoginLdap/download/$LOGINLDAP_VERSION &&
    php -r '\$z = new ZipArchive; \$z->open(\"/tmp/LoginLdap.zip\") === true || exit(1); \$z->extractTo(\"/var/www/html/plugins/\");' &&
    rm /tmp/LoginLdap.zip"
fi
console plugin:activate LoginLdap || true

# Sunucu: uygulamalar dizinde salt okuma hesabıyla arar
cset LoginLdap servers testldap
cset LoginLdap_testldap hostname openldap
cset LoginLdap_testldap port 3890
cset LoginLdap_testldap base_dn "$BASE_DN"
cset LoginLdap_testldap admin_user "cn=readonly,$BASE_DN"
cset LoginLdap_testldap admin_pass "$LDAP_READONLY_PASSWORD"

# Giriş LDAP ile doğrulanır; parola Matomo veritabanına yazılmaz
cset LoginLdap use_ldap_for_authentication 1
cset LoginLdap synchronize_users_after_login 1
cset LoginLdap ldap_user_id_field uid
cset LoginLdap ldap_mail_field mail
# Yalnız iki gruptan birinin üyesi giriş yapabilir (AD'de de memberOf var).
# Dikkat: config:set değerdeki "&" karakterini "&amp;" olarak yazıyor ve eklenti bunu geri
# çevirmiyor; bu yüzden filtrede "&" kullanılmıyor.
cset LoginLdap ldap_user_filter "(|(memberOf=cn=GG-Analitik-Admin,$GROUPS_DN)(memberOf=cn=GG-Analitik-Okur,$GROUPS_DN))"
# Yetkiler eklentinin nitelik eşlemesiyle değil, ldap-grup-esle.sh ile verilir
cset LoginLdap enable_synchronize_access_from_ldap 0
cset LoginLdap new_user_default_sites_view_access ""

docker compose exec -T matomo grep -F -A14 '[LoginLdap]' /var/www/html/config/config.ini.php | grep -v admin_pass
