#!/usr/bin/env python3
"""Umami'de "okur" (view-only + ekipte team-view-only) kullanıcısının yetki sınırlarını dener.
Kullanım (poc/ içinde): make umami-yetki-test
"""
import time

from kurulum import HERE, OTHER_SITE_ID, TEST_SITE_ID, call, load_env, login

env = load_env(HERE / ".env")
token = login("okur", env["UMAMI_OKUR_PASSWORD"])
assert token, "okur giriş yapamadı"
now = int(time.time() * 1000)
stats = f"stats?startAt={now - 30 * 86400 * 1000}&endAt={now}"

checks = [
    ("Görebildiği siteler", "GET", "/api/websites?includeTeams=true", None),
    ("Ekip sitesinin istatistiği", "GET", f"/api/websites/{TEST_SITE_ID}/{stats}", None),
    ("Ekip dışı sitenin istatistiği", "GET", f"/api/websites/{OTHER_SITE_ID}/{stats}", None),
    ("Ekip sitesinin adını değiştirme", "POST", f"/api/websites/{TEST_SITE_ID}", {"name": "degisti"}),
    ("Ekip sitesinin verisini sıfırlama", "POST", f"/api/websites/{TEST_SITE_ID}/reset", {}),
    ("Ekip sitesini silme", "DELETE", f"/api/websites/{TEST_SITE_ID}", None),
    ("Yeni site oluşturma", "POST", "/api/websites", {"name": "yeni", "domain": "yeni.ornek"}),
]

for title, method, path, body in checks:
    status, res = call(method, path, body, token)
    detail = ""
    if status == 200 and isinstance(res, dict) and "data" in res:
        detail = " -> " + ", ".join(w["name"] for w in res["data"])
    verdict = "İZİN VERİLDİ" if status == 200 else f"REDDEDİLDİ ({status})"
    print(f"{title:<36} {method:<6} {verdict}{detail}")
