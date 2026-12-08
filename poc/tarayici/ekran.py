"""Raporların ve ayar sayfalarının ekran görüntülerini docs/poc/img/ altına alır.

Kullanım: make ekran   (önce make trafik; anlık ziyaretçi ekranı son 30 dakikayı gösterir)
"""
import os
import sys

from playwright.sync_api import Error as PlaywrightError, sync_playwright

from ortak import MATOMO, SITE, UMAMI, UMAMI_TEST_SITE_ID, env, start_forwarders

OUT = "/img"
VIEWPORT = {"width": 1440, "height": 900}
ONLY = sys.argv[1] if len(sys.argv) > 1 else ""   # "matomo" | "umami" | "" (hepsi)


def matomo_url(period, category, subcategory, site=1):
    hash_part = f"idSite={site}&period={period}&date=today&category={category}&subcategory={subcategory}"
    return f"{MATOMO}/index.php?module=CoreHome&action=index&idSite={site}&period={period}&date=today#?{hash_part}"


MATOMO_SHOTS = [
    ("matomo-01-anlik", matomo_url("day", "General_Visitors", "General_RealTime")),
    ("matomo-02-ozet-gun", matomo_url("day", "General_Visitors", "General_Overview")),
    ("matomo-03-ozet-hafta", matomo_url("week", "General_Visitors", "General_Overview")),
    ("matomo-04-ozet-ay", matomo_url("month", "General_Visitors", "General_Overview")),
    ("matomo-05-ozet-yil", matomo_url("year", "General_Visitors", "General_Overview")),
    ("matomo-06-sayfalar", matomo_url("day", "General_Actions", "General_Pages")),
    ("matomo-07-ziyaret-gunlugu-sayfa-akisi", matomo_url("day", "General_Visitors", "Live_VisitorLog")),
    ("matomo-08-konum", matomo_url("day", "General_Visitors", "UserCountry_SubmenuLocations")),
    ("matomo-09-yonlendiren", matomo_url("day", "Referrers_Referrers", "Referrers_WidgetGetAll")),
    ("matomo-10-cihaz-tarayici", matomo_url("day", "General_Visitors", "DevicesDetection_Devices")),
    ("matomo-11-gizlilik-ayarlari", f"{MATOMO}/index.php?module=PrivacyManager&action=privacySettings&idSite=1&period=day&date=today"),
    ("matomo-12-ham-veri-silme", f"{MATOMO}/index.php?module=PrivacyManager&action=gdprTools&idSite=1&period=day&date=today"),
    ("matomo-13-ldap-ayarlari", f"{MATOMO}/index.php?module=LoginLdap&action=admin&idSite=1&period=day&date=today"),
    ("matomo-14-kullanicilar", f"{MATOMO}/index.php?module=UsersManager&action=index&idSite=1&period=day&date=today"),
]

UMAMI_SITE_URL = f"{UMAMI}/websites/{UMAMI_TEST_SITE_ID}"
UMAMI_SHOTS = [
    ("umami-01-anlik", f"{UMAMI_SITE_URL}/realtime"),
    ("umami-02-ozet-gun", f"{UMAMI_SITE_URL}?date=0day"),
    ("umami-03-ozet-hafta", f"{UMAMI_SITE_URL}?date=0week"),
    ("umami-04-ozet-ay", f"{UMAMI_SITE_URL}?date=0month"),
    ("umami-05-ozet-yil", f"{UMAMI_SITE_URL}?date=0year"),
    ("umami-06-oturumlar", f"{UMAMI_SITE_URL}/sessions?date=0day"),
    ("umami-08-journeys", f"{UMAMI_SITE_URL}/journeys?date=0day"),
]


def shot(page, name, url, wait_ms=3000, script=None, wait_until="networkidle"):
    try:
        page.goto(url, wait_until=wait_until)
    except PlaywrightError as err:
        # İstemci tarafı yönlendirme ilk isteği iptal edebilir; sayfanın oturmasını bekle
        if "ERR_ABORTED" not in str(err):
            raise
        page.wait_for_load_state("load")
    page.wait_for_timeout(wait_ms)
    page.keyboard.press("Escape")  # olası tanıtım/duyuru pencereleri
    page.wait_for_timeout(300)
    if script:
        page.evaluate(script)
    page.screenshot(path=f"{OUT}/{name}.png", full_page=True)
    print(f"  {name}.png  ({page.url})")


def matomo_login(page, user, password):
    page.goto(f"{MATOMO}/index.php?module=Login", wait_until="networkidle")
    page.fill("#login_form_login", user)
    page.fill("#login_form_password", password)
    page.click("#login_form_submit")
    page.wait_for_load_state("networkidle")


def umami_login(page, user, password):
    page.goto(f"{UMAMI}/login", wait_until="networkidle")
    page.fill("input[name=username]", user)
    page.fill("input[name=password]", password)
    page.click("button[type=submit]")
    page.wait_for_url(lambda u: "/login" not in u, timeout=20000)
    page.wait_for_load_state("networkidle")


def new_page(browser, umami_locale=False):
    context = browser.new_context(viewport=VIEWPORT, locale="tr-TR")
    if umami_locale:
        # Umami localStorage değerlerini JSON olarak okur
        context.add_init_script("window.localStorage.setItem('umami.locale', JSON.stringify('tr-TR'));")
    return context, context.new_page()


def matomo(browser):
    print("Matomo (poc-admin):")
    context, page = new_page(browser)
    matomo_login(page, "poc-admin", env("MATOMO_ADMIN_PASSWORD"))
    for name, url in MATOMO_SHOTS:
        shot(page, name, url)
    context.close()

    print("Matomo (LDAP kullanıcısı analitik.okur, view yetkisi):")
    context, page = new_page(browser)
    matomo_login(page, "analitik.okur", env("LDAP_USER_PASSWORD"))
    shot(page, "matomo-15-okur-gorunumu", matomo_url("day", "General_Visitors", "General_Overview"))
    context.close()


# Ekibe katılma kodu ekran görüntüsünde görünmesin
MASK_TEAM_CODE = """document.querySelectorAll('input').forEach(i => {
  if (i.value.startsWith('team_')) i.value = 'team_••••••••';
});"""


def umami(browser):
    print("Umami (admin):")
    context, page = new_page(browser, umami_locale=True)
    umami_login(page, "admin", env("UMAMI_ADMIN_PASSWORD"))
    for name, url in UMAMI_SHOTS:
        shot(page, name, url)

    # En çok sayfa gezilen oturumun ayrıntısı (ziyaret içindeki sayfa akışı)
    token = page.evaluate("window.localStorage.getItem('umami.auth')")
    headers = {"Authorization": f"Bearer {token.strip(chr(34))}"} if token else {}
    res = page.request.get(f"{UMAMI}/api/websites/{UMAMI_TEST_SITE_ID}/sessions"
                           f"?startAt=0&endAt=9999999999999&pageSize=50", headers=headers)
    sessions = res.json().get("data", []) if res.ok else []
    if sessions:
        best = max(sessions, key=lambda s: s.get("views", 0))
        shot(page, "umami-07-oturum-sayfa-akisi", f"{UMAMI_SITE_URL}/sessions/{best['id']}")
    else:
        print(f"  oturum listesi alınamadı ({res.status})")

    teams = page.request.get(f"{UMAMI}/api/teams", headers=headers).json()
    team_list = teams.get("data", teams) if isinstance(teams, dict) else teams
    if team_list:
        shot(page, "umami-09-ekip-yetkileri", f"{UMAMI}/settings/teams/{team_list[0]['id']}",
             script=MASK_TEAM_CODE)
    context.close()

    print("Umami (okur, view-only):")
    context, page = new_page(browser, umami_locale=True)
    umami_login(page, "okur", env("UMAMI_OKUR_PASSWORD"))
    # okur'un kendi sitesi yok; üst menüden ekip seçilince yalnız ekibin sitesini görmeli
    page.goto(f"{UMAMI}/websites", wait_until="networkidle")
    page.mouse.click(400, 26)  # üst menüdeki hesap/ekip seçici
    page.get_by_role("menu").get_by_text("Test Ekibi", exact=True).click()
    page.wait_for_timeout(3000)
    shot(page, "umami-10-okur-gorunumu", page.url)
    context.close()


def optout(browser):
    print("Test sitesi:")
    context, page = new_page(browser)
    shot(page, "test-sitesi-gizlilik-opt-out", f"{SITE}/gizlilik.html", wait_ms=1500)
    context.close()


def main():
    start_forwarders()
    with sync_playwright() as p:
        browser = p.chromium.launch()
        if ONLY in ("", "matomo"):
            matomo(browser)
        if ONLY in ("", "umami"):
            umami(browser)
        if ONLY == "":
            optout(browser)
        browser.close()


if __name__ == "__main__":
    main()
