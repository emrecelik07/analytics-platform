"""Test sitesinde farklı cihaz/tarayıcı kimlikleriyle ziyaretler üretir.

Her ziyaretçi yeni bir tarayıcı bağlamıdır (çerez/depolama paylaşılmaz). Yerelde tüm
istekler aynı IP'den gelir; bu yüzden her ziyaretçiye Türkiye'deki genel IP bloklarından
rastgele bir adres X-Forwarded-For başlığıyla verilir (araçlar bu başlığa yalnız Docker
ağındaki vekilden geldiğinde güvenir; üretimdeki F5 düzeninin benzeri).

Her çalıştırma yeni ziyaretçiler üretir. TOHUM verilirse aynı ziyaretçiler (IP, cihaz, dil)
tekrar üretilir; "geri dönen ziyaretçi" denemek için kullanılabilir.

Kullanım: make trafik [ZIYARETCI=30] [TOHUM=7]
"""
import os
import random
import sys

from playwright.sync_api import sync_playwright

from ortak import SITE, is_tracker_request, start_forwarders

VISITORS = int(sys.argv[1]) if len(sys.argv) > 1 else 30
PAGES = ["index.html", "duyurular.html", "basvuru.html", "iletisim.html", "gizlilik.html"]
REFERRERS = [None, None, "https://www.google.com/", "https://duckduckgo.com/",
             "https://www.estu.edu.tr/", "https://example.org/haber?id=42"]
DEVICES = ["Desktop Chrome", "Desktop Firefox", "Desktop Edge", "Desktop Safari",
           "iPhone 13", "Pixel 7", "Galaxy S9+", "iPad (gen 7)"]
LOCALES = ["tr-TR", "tr-TR", "tr-TR", "en-US", "de-DE"]
# Türk Telekom/TTNet blokları (konum raporu gerçekçi olsun diye)
IP_BLOCKS = ["78.160", "78.161", "78.162", "88.224", "88.225", "88.226", "88.230"]


def random_ip():
    return f"{random.choice(IP_BLOCKS)}.{random.randint(0, 255)}.{random.randint(1, 254)}"


def main():
    seed = os.environ.get("TOHUM")
    random.seed(int(seed) if seed else None)
    start_forwarders()
    sent = {"matomo": 0, "umami": 0, "hata": 0}

    with sync_playwright() as p:
        browser = p.chromium.launch()
        for n in range(VISITORS):
            device = dict(p.devices[random.choice(DEVICES)])
            device.pop("default_browser_type", None)
            context = browser.new_context(
                **device, locale=random.choice(LOCALES),
                extra_http_headers={"X-Forwarded-For": random_ip()},
            )
            page = context.new_page()

            def on_response(res):
                if is_tracker_request(res.url):
                    key = "matomo" if "matomo.php" in res.url else "umami"
                    sent[key if res.ok else "hata"] += 1

            page.on("response", on_response)

            referrer = random.choice(REFERRERS)
            page.goto(f"{SITE}/index.html", referer=referrer, wait_until="networkidle")
            for _ in range(random.randint(1, 4)):
                pii_link = page.locator("text=Kişisel parametreli başvuru bağlantısı")
                if pii_link.count() and random.random() < 0.4:
                    # URL'de kişisel parametre olan bağlantı (yalnız ana sayfada)
                    pii_link.click()
                else:
                    target = random.choice(PAGES)
                    page.click(f"nav a[href='{target}']")
                page.wait_for_load_state("networkidle")
                page.wait_for_timeout(random.randint(300, 1500))
            context.close()
            print(f"ziyaretçi {n + 1}/{VISITORS} bitti", flush=True)
        browser.close()

    print(f"Gönderilen izleme istekleri: {sent}")


if __name__ == "__main__":
    main()
