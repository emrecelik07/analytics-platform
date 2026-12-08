#!/usr/bin/env python3
"""Umami ilk kurulumu. Tekrar çalıştırılabilir.

- Varsayılan admin parolasını (.env'deki UMAMI_ADMIN_PASSWORD ile) değiştirir
- "Test Ekibi" ekibini ve iki test sitesini oluşturur:
    Test sitesi  -> ekipte (test-site/html/config.js'teki kimlikle)
    Başka site   -> ekip dışında, yalnız admin'in
- "okur" kullanıcısını oluşturur ve ekibe "team-view-only" rolüyle ekler

Kullanım (poc/ içinde): make setup-umami
"""
import json
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

URL = "http://localhost:8082"
HERE = Path(__file__).resolve().parent
TEAM_NAME = "Test Ekibi"
TEST_SITE_ID = "11111111-1111-4111-8111-111111111111"  # test-site/html/config.js ile aynı
OTHER_SITE_ID = "22222222-2222-4222-8222-222222222222"
DEFAULT_ADMIN_PASSWORD = "umami"  # Umami'nin ilk açılış parolası; hemen değiştirilir


def load_env(path):
    env = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if "=" in line and not line.lstrip().startswith("#"):
            key, value = line.split("=", 1)
            env[key.strip()] = value.strip()
    return env


def call(method, path, body=None, token=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(URL + path, data=data, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(req, timeout=30) as res:
            raw = res.read()
            return res.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as err:
        raw = err.read()
        try:
            return err.code, json.loads(raw)
        except ValueError:
            return err.code, raw.decode(errors="replace")


def login(username, password):
    status, res = call("POST", "/api/auth/login", {"username": username, "password": password})
    return res["token"] if status == 200 else None


def items(res):
    """Sayfalı cevaplarda liste 'data' altında gelir."""
    return res.get("data", []) if isinstance(res, dict) else (res or [])


def ensure(ok, what, res):
    if not ok:
        sys.exit(f"HATA: {what}: {res}")


def main():
    env = load_env(HERE / ".env")
    admin_pw = env["UMAMI_ADMIN_PASSWORD"]
    okur_pw = env["UMAMI_OKUR_PASSWORD"]

    for _ in range(60):
        try:
            if call("GET", "/api/heartbeat")[0] == 200:
                break
        except OSError:
            pass
        time.sleep(2)

    token = login("admin", admin_pw)
    if not token:
        token = login("admin", DEFAULT_ADMIN_PASSWORD)
        ensure(token, "admin ile giriş yapılamadı", "")
        status, res = call("POST", "/api/me/password",
                           {"currentPassword": DEFAULT_ADMIN_PASSWORD, "newPassword": admin_pw}, token)
        ensure(status == 200, "admin parolası değiştirilemedi", res)
        token = login("admin", admin_pw)
        print("admin parolası değiştirildi")

    # Ekip
    status, res = call("GET", "/api/teams", token=token)
    team = next((t for t in items(res) if t["name"] == TEAM_NAME), None)
    if not team:
        status, team = call("POST", "/api/teams", {"name": TEAM_NAME}, token)
        ensure(status == 200, "ekip oluşturulamadı", team)
        if isinstance(team, list):  # cevap [ekip, ekip-üyeliği] biçiminde gelir
            team = team[0]
        print(f"ekip oluşturuldu: {TEAM_NAME}")
    team_id = team["id"]

    # Siteler
    for site_id, name, domain, in_team in [
        (TEST_SITE_ID, "Test sitesi", "localhost", True),
        (OTHER_SITE_ID, "Başka site", "baska.ornek", False),
    ]:
        # Olmayan site için de 200 döner, gövde boş olur
        status, existing = call("GET", f"/api/websites/{site_id}", token=token)
        if status != 200 or not existing:
            body = {"id": site_id, "name": name, "domain": domain}
            if in_team:
                body["teamId"] = team_id
            status, res = call("POST", "/api/websites", body, token)
            ensure(status == 200, f"site oluşturulamadı: {name}", res)
            print(f"site oluşturuldu: {name} ({site_id})")

    # Salt okuma kullanıcısı
    status, res = call("GET", "/api/admin/users?pageSize=100", token=token)
    ensure(status == 200, "kullanıcı listesi alınamadı", res)
    okur = next((u for u in items(res) if u["username"] == "okur"), None)
    if not okur:
        status, okur = call("POST", "/api/users",
                            {"username": "okur", "password": okur_pw, "role": "view-only"}, token)
        ensure(status == 200, "okur oluşturulamadı", okur)
        print("kullanıcı oluşturuldu: okur (view-only)")

    status, res = call("GET", f"/api/teams/{team_id}/users", token=token)
    if not any(u.get("userId") == okur["id"] or u.get("user", {}).get("id") == okur["id"] for u in items(res)):
        status, res = call("POST", f"/api/teams/{team_id}/users",
                           {"userId": okur["id"], "role": "team-view-only"}, token)
        ensure(status == 200, "okur ekibe eklenemedi", res)
        print("okur ekibe eklendi: team-view-only")

    print("Umami hazır: http://localhost:8082 (admin / okur; parolalar umami/.env içinde)")


if __name__ == "__main__":
    main()
