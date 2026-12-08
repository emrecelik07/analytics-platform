"""Gizlilik senaryolarında tarayıcının izleme isteği gönderip göndermediğini dener.

Her senaryo ayrı bir tarayıcı bağlamıdır. Sayılan istekler ziyaret verisi taşıyanlardır
(Matomo: /matomo.php, Umami: /api/send).

Kullanım: make gizlilik-test
"""
import json
from urllib.parse import parse_qs, urlparse

from playwright.sync_api import sync_playwright

from ortak import MATOMO, SITE, is_tracker_request, start_forwarders

PII_URL = f"{SITE}/basvuru.html?email=deneme@ornek.com&tc=00000000000&token=test123&kaynak=anasayfa"

SCENARIOS = {
    "Normal ziyaret": {},
    "DNT açık (navigator.doNotTrack=1 + DNT başlığı)": {
        "headers": {"DNT": "1"},
        "init": "Object.defineProperty(Navigator.prototype, 'doNotTrack', {get: () => '1'});",
    },
    "GPC açık (navigator.globalPrivacyControl + Sec-GPC başlığı)": {
        "headers": {"Sec-GPC": "1"},
        "init": "Object.defineProperty(Navigator.prototype, 'globalPrivacyControl', {get: () => true});",
    },
    "Opt-out sayfasında iki araçtan da çıkış": {"opt_out": True},
}


def sent_url(request):
    """İzleme isteğinin araca bildirdiği sayfa adresi."""
    if "matomo.php" in request.url:
        query = parse_qs(urlparse(request.url).query)
        if request.post_data:
            query.update(parse_qs(request.post_data))
        return "Matomo", query.get("url", ["?"])[0]
    payload = json.loads(request.post_data or "{}").get("payload", {})
    return "Umami ", payload.get("url", "?")


def run(p, browser, name, opts, user_agent):
    context = browser.new_context(user_agent=user_agent, extra_http_headers=opts.get("headers", {}))
    if opts.get("init"):
        context.add_init_script(opts["init"])
    page = context.new_page()
    requests = []

    if opts.get("opt_out"):
        page.goto(f"{SITE}/gizlilik.html", wait_until="networkidle")
        page.locator("#matomo-opt-out input[type=checkbox]").first.click()
        page.click("#umami-buton")
        page.wait_for_timeout(500)

    page.on("request", lambda r: requests.append(r) if is_tracker_request(r.url) else None)
    page.goto(f"{SITE}/index.html", wait_until="networkidle")
    page.click("nav a[href='duyurular.html']")
    page.wait_for_load_state("networkidle")
    page.wait_for_timeout(500)

    matomo = sum("matomo.php" in r.url for r in requests)
    umami = len(requests) - matomo
    print(f"{name:<62} Matomo: {matomo} istek   Umami: {umami} istek")
    if opts.get("opt_out"):
        cookies = [c["name"] for c in context.cookies()]
        stored = page.evaluate("window.localStorage.getItem('umami.disabled')")
        print(f"{'':<62} çerezler: {cookies}  localStorage umami.disabled={stored}")
    context.close()


def pii_check(browser):
    context = browser.new_context(user_agent="PoC-gizlilik/url-parametresi")
    page = context.new_page()
    requests = []
    page.on("request", lambda r: requests.append(r) if is_tracker_request(r.url) else None)
    page.goto(PII_URL, wait_until="networkidle")
    page.wait_for_timeout(500)
    print(f"\nKişisel parametreli adres: {PII_URL}")
    print("Tarayıcının araçlara gönderdiği adres:")
    for r in requests:
        tool, url = sent_url(r)
        print(f"  {tool}: {url}")
    print("(Kaydedilen adresler ve sunucu katmanı için aşağıdaki veritabanı çıktısına bakın.)")
    context.close()


def main():
    start_forwarders()
    with sync_playwright() as p:
        browser = p.chromium.launch()
        for i, (name, opts) in enumerate(SCENARIOS.items()):
            run(p, browser, name, opts, f"PoC-gizlilik/{i}")
        pii_check(browser)
        browser.close()


if __name__ == "__main__":
    main()
