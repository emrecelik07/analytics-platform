#!/usr/bin/env python3
"""Çerezsiz modda tekil ziyaretçi sayımı: aynı kişinin farklı günlerdeki ziyaretleri
hafta/ay raporunda bir kez mi, birden çok kez mi sayılıyor?

Ayrı bir test sitesine (her iki araçta) geçmiş tarihli izleme istekleri gönderilir:
  Kişi A: 30 Kasım ve 1 Aralık (aynı hafta, farklı ay)
  Kişi B: 7 Aralık iki ziyaret (10:00, 15:00) + 8 Aralık (aynı hafta ve ay)
Her kişinin IP'si ve tarayıcısı sabittir. Tekrar çalıştırmayın: veriler birikir
(make reset sonrası bir kez çalıştırılmak üzere).

Kullanım (poc/ içinde): make tekil-test [TEKIL_ETIKET=ad]
  TEKIL_ETIKET verilirse ayrı bir test sitesi kullanılır (ayar değişikliğini denemek için).
"""
import json
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid
from datetime import datetime, timedelta, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "umami"))
from kurulum import call as umami_call, load_env, login as umami_login  # noqa: E402

TR = timezone(timedelta(hours=3))
MATOMO = "http://localhost:8081"
LABEL = sys.argv[1] if len(sys.argv) > 1 else ""
SITE_URL = f"http://tekil{'-' + LABEL if LABEL else ''}.test"
UMAMI_SITE = (str(uuid.uuid5(uuid.NAMESPACE_URL, SITE_URL)) if LABEL
              else "33333333-3333-4333-8333-333333333333")
UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36"

VISITS = [  # (kişi, IP, zaman)
    ("A", "78.160.10.10", datetime(2026, 11, 30, 10, 0, tzinfo=TR)),
    ("A", "78.160.10.10", datetime(2026, 12, 1, 10, 0, tzinfo=TR)),
    ("B", "78.160.20.20", datetime(2026, 12, 7, 10, 0, tzinfo=TR)),
    ("B", "78.160.20.20", datetime(2026, 12, 7, 15, 0, tzinfo=TR)),
    ("B", "78.160.20.20", datetime(2026, 12, 8, 9, 0, tzinfo=TR)),
]

PERIODS = [  # (ad, Matomo period, Matomo date, başlangıç, bitiş (dahil değil), gerçek tekil kişi)
    ("Gün 30 Kasım", "day", "2026-11-30", datetime(2026, 11, 30), datetime(2026, 12, 1), 1),
    ("Gün 7 Aralık (2 ziyaret)", "day", "2026-12-07", datetime(2026, 12, 7), datetime(2026, 12, 8), 1),
    ("Hafta 30 Kas-6 Ara (A)", "week", "2026-11-30", datetime(2026, 11, 30), datetime(2026, 12, 7), 1),
    ("Hafta 7-13 Ara (B)", "week", "2026-12-07", datetime(2026, 12, 7), datetime(2026, 12, 14), 1),
    ("Ay Kasım (A)", "month", "2026-11-01", datetime(2026, 11, 1), datetime(2026, 12, 1), 1),
    ("Ay Aralık (A ve B)", "month", "2026-12-01", datetime(2026, 12, 1), datetime(2027, 1, 1), 2),
]


def matomo_api(method, **params):
    data = {"module": "API", "method": method, "format": "json", **params}
    req = urllib.request.Request(MATOMO + "/index.php", data=urllib.parse.urlencode(data).encode())
    with urllib.request.urlopen(req, timeout=60) as res:
        return json.loads(res.read())


def matomo_track(token, site_id, ip, when):
    data = urllib.parse.urlencode({
        "idsite": site_id, "rec": 1, "send_image": 0, "url": SITE_URL + "/", "action_name": "Ana sayfa",
        "cip": ip, "cdt": int(when.timestamp()), "token_auth": token, "ua": UA, "lang": "tr-TR",
    }).encode()
    urllib.request.urlopen(urllib.request.Request(MATOMO + "/matomo.php", data=data), timeout=30).read()


def umami_track(ip, when):
    body = json.dumps({"type": "event", "payload": {
        "website": UMAMI_SITE, "hostname": "tekil.test", "url": "/", "title": "Ana sayfa",
        "language": "tr-TR", "screen": "1920x1080", "timestamp": int(when.timestamp()),
    }}).encode()
    req = urllib.request.Request("http://localhost:8082/api/send", data=body, method="POST")
    req.add_header("Content-Type", "application/json")
    req.add_header("User-Agent", UA)
    req.add_header("X-Forwarded-For", ip)
    urllib.request.urlopen(req, timeout=30).read()


def main():
    menv = load_env(HERE / "matomo" / ".env")
    uenv = load_env(HERE / "umami" / ".env")

    token = matomo_api("UsersManager.createAppSpecificTokenAuth", userLogin="poc-admin",
                       passwordConfirmation=menv["MATOMO_ADMIN_PASSWORD"],
                       description="tekil-test", expireHours=1)["value"]
    found = matomo_api("SitesManager.getSitesIdFromSiteUrl", url=SITE_URL, token_auth=token)
    if found:
        site_id = found[0]["idsite"]
    else:
        site_id = matomo_api("SitesManager.addSite", siteName=f"Tekil ziyaretçi testi {LABEL}".strip(), urls=SITE_URL,
                             timezone="Europe/Istanbul", token_auth=token)["value"]

    utoken = umami_login("admin", uenv["UMAMI_ADMIN_PASSWORD"])
    status, existing = umami_call("GET", f"/api/websites/{UMAMI_SITE}", token=utoken)
    if not existing:
        umami_call("POST", "/api/websites",
                   {"id": UMAMI_SITE, "name": f"Tekil ziyaretçi testi {LABEL}".strip(),
                    "domain": urllib.parse.urlparse(SITE_URL).hostname}, utoken)

    for person, ip, when in VISITS:
        matomo_track(token, site_id, ip, when)
        umami_track(ip, when)
    print(f"Gönderilen ziyaretler: {len(VISITS)} (Matomo site {site_id}, Umami {UMAMI_SITE})")

    subprocess.run(["docker", "compose", "--project-directory", "matomo", "-f", "matomo/compose.yml",
                    "exec", "-T", "-u", "www-data", "matomo", "php", "console", "core:archive",
                    f"--force-idsites={site_id}", "--url=http://localhost:8081/"],
                   cwd=HERE, check=True, stdout=subprocess.DEVNULL)

    print(f"\n{'Dönem':<28}{'Gerçek kişi':>12}{'Matomo tekil':>14}{'Matomo ziyaret':>16}"
          f"{'Umami tekil':>13}{'Umami ziyaret':>15}")
    for name, period, date, start, end, real in PERIODS:
        m = matomo_api("VisitsSummary.get", idSite=site_id, period=period, date=date, token_auth=token)
        start_ms = int(start.replace(tzinfo=TR).timestamp() * 1000)
        end_ms = int(end.replace(tzinfo=TR).timestamp() * 1000) - 1
        _, u = umami_call("GET", f"/api/websites/{UMAMI_SITE}/stats?startAt={start_ms}&endAt={end_ms}",
                          token=utoken)

        def val(x):
            return x.get("value", x) if isinstance(x, dict) else x

        print(f"{name:<28}{real:>12}{str(m.get('nb_uniq_visitors', '-')):>14}{str(m.get('nb_visits', '-')):>16}"
              f"{str(val(u.get('visitors', '-'))):>13}{str(val(u.get('visits', '-'))):>15}")


if __name__ == "__main__":
    main()
