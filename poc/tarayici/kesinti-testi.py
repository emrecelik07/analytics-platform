"""Analitik erişilemezken test sitesinin açılışını ölçer.

Kullanım: python3 kesinti-testi.py <durum-adı>   (kesinti-testi.sh çağırır)
Her sayfa REPEAT kez, her seferinde yeni tarayıcı bağlamıyla açılır.
  DCL  : DOMContentLoaded (içerik görünür ve kullanılabilir)
  load : window load olayı (tarayıcı sekmesindeki yükleniyor göstergesi bunu bekler)
"""
import statistics
import sys

from playwright.sync_api import sync_playwright

from ortak import SITE, start_forwarders

PAGES = ["index.html", "duyurular.html", "basvuru.html", "iletisim.html"]
REPEAT = 5
AFTER_LOAD_WAIT_MS = 2000  # tracker'ların denemesini gözlemek için
LOAD_TIMEOUT_MS = 20000


def main():
    label = sys.argv[1] if len(sys.argv) > 1 else "?"
    start_forwarders()
    dcl, load, errors, tracker_failed, tracker_pending, tracker_ok, load_missing = [], [], 0, 0, 0, 0, 0

    with sync_playwright() as p:
        browser = p.chromium.launch()
        for _ in range(REPEAT):
            for name in PAGES:
                context = browser.new_context()
                page = context.new_page()
                page_errors = []
                analytics = {}  # istek -> sonuç
                is_analytics = lambda r: "localhost:8081" in r.url or "localhost:8082" in r.url
                page.on("pageerror", lambda e: page_errors.append(str(e)))
                page.on("request", lambda r: analytics.setdefault(r, "cevapsız") if is_analytics(r) else None)
                page.on("requestfailed", lambda r: analytics.__setitem__(r, "başarısız") if is_analytics(r) else None)
                page.on("requestfinished", lambda r: analytics.__setitem__(r, "tamam") if is_analytics(r) else None)
                page.goto(f"{SITE}/{name}", wait_until="domcontentloaded")
                assert page.locator("h1").is_visible()
                try:
                    page.wait_for_function(
                        "performance.getEntriesByType('navigation')[0].loadEventEnd > 0",
                        timeout=LOAD_TIMEOUT_MS,
                    )
                    loaded = True
                except Exception:
                    loaded = False
                timing = page.evaluate(
                    "(() => { const n = performance.getEntriesByType('navigation')[0];"
                    " return [n.domContentLoadedEventEnd, n.loadEventEnd]; })()"
                )
                dcl.append(timing[0])
                if loaded:
                    load.append(timing[1])
                else:
                    load_missing += 1
                page.wait_for_timeout(AFTER_LOAD_WAIT_MS)
                errors += len(page_errors)
                tracker_ok += sum(1 for v in analytics.values() if v == "tamam")
                tracker_failed += sum(1 for v in analytics.values() if v == "başarısız")
                tracker_pending += sum(1 for v in analytics.values() if v == "cevapsız")
                context.close()
        browser.close()

    def fmt(values):
        if not values:
            return "-"
        return f"medyan {statistics.median(values):6.0f} ms, en çok {max(values):6.0f} ms"

    total = REPEAT * len(PAGES)
    print(f"[{label}] {total} sayfa açılışı")
    print(f"  İçerik görünür (DCL)     : {fmt(dcl)}")
    print(f"  load olayı               : {fmt(load)}"
          + (f"   ({load_missing}/{total} açılışta {LOAD_TIMEOUT_MS // 1000} sn içinde gelmedi)"
             if load_missing else ""))
    print(f"  Sayfa JavaScript hatası  : {errors}")
    print(f"  Analitik istekleri       : {tracker_ok} tamam, {tracker_failed} başarısız, "
          f"{tracker_pending} cevapsız ({AFTER_LOAD_WAIT_MS // 1000} sn sonra)")


if __name__ == "__main__":
    main()
