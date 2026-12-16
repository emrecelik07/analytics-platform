-- Umami önizlemesi için örnek veri: "Ornek site" için son 13 ayda her gün 20-60 ziyaret,
-- her ziyarette 1-4 sayfa. Yıllık görünüm ve önceki dönemle karşılaştırma dolu veriyle incelenebilsin diye.
-- Tekrar çalıştırılırsa bir şey eklemez. Veriler uydurmadır.

-- Varsayılan admin hesabı: parola yine "umami", ama Umami'nin ilk kurulumdaki parola özeti (hash) değiştirilir;
-- böylece önizlemede ilk girişte kapatılamayan "parolayı değiştir" penceresi açılmaz. Yalnız parola hiç
-- değiştirilmediyse güncellenir.
UPDATE "user" SET password = '$2b$10$T4qED9IpkZVExBfTWk3RUOedXYHu4zAF6R.RKJAuz4QQRKSiW4/c.'
WHERE user_id = '41e2b680-648e-4b09-bcd7-3e2b10c06264'
  AND password = '$2b$10$BUli0c.muyCW1ErNJc3jL.vFRFtFJWrT8/GcR4A.sUdCznaXiqFXa';

INSERT INTO website (website_id, name, domain, user_id, created_by, created_at)
VALUES ('5c0ffee0-0000-4000-8000-000000000001', 'Ornek site', 'ornek-site.local',
        '41e2b680-648e-4b09-bcd7-3e2b10c06264', '41e2b680-648e-4b09-bcd7-3e2b10c06264',
        now() - interval '400 days')
ON CONFLICT DO NOTHING;

DO $$
DECLARE
  w uuid := '5c0ffee0-0000-4000-8000-000000000001';
BEGIN
  IF EXISTS (SELECT 1 FROM website_event WHERE website_id = w) THEN
    RAISE NOTICE 'Ornek veri zaten var, bir sey eklenmedi';
    RETURN;
  END IF;

  -- Ziyaretler (oturumlar)
  INSERT INTO session (session_id, website_id, browser, os, device, screen, language, country, region, city, created_at)
  SELECT gen_random_uuid(), w,
         (ARRAY['chrome', 'firefox', 'safari', 'edge-chromium'])[1 + floor(random() * 4)::int],
         (ARRAY['Windows 10', 'Mac OS', 'Android OS', 'iOS'])[1 + floor(random() * 4)::int],
         (ARRAY['desktop', 'laptop', 'mobile', 'tablet'])[1 + floor(random() * 4)::int],
         '1920x1080', 'tr-TR', 'TR', 'TR-26',
         (ARRAY['Eskisehir', 'Ankara', 'Istanbul', 'Izmir'])[1 + floor(random() * 4)::int],
         d + random() * interval '23 hours'
  FROM generate_series(current_date - 395, current_date - 1, interval '1 day') AS d
  CROSS JOIN LATERAL generate_series(1, 20 + floor(random() * 41)::int + 0 * extract(day FROM d)::int) AS n;

  -- Sayfa görüntülemeleri: her ziyarette 1-4 sayfa; ilk sayfada bazen yönlendiren site
  INSERT INTO website_event (event_id, website_id, session_id, visit_id, created_at, url_path, page_title,
                             referrer_domain, event_type, hostname)
  SELECT gen_random_uuid(), w, s.session_id, s.session_id, s.created_at + k * interval '1 minute',
         (ARRAY['/', '/duyurular', '/basvuru', '/iletisim', '/akademik-takvim'])[r.i],
         (ARRAY['Ana sayfa', 'Duyurular', 'Basvuru', 'Iletisim', 'Akademik takvim'])[r.i],
         CASE WHEN k = 1 THEN (ARRAY[NULL, 'google.com', 'bing.com', 'duyuru.example'])[1 + floor(random() * 4)::int] END,
         1, 'ornek-site.local'
  FROM session AS s
  CROSS JOIN LATERAL generate_series(1, 1 + floor(random() * 4)::int + 0 * extract(day FROM s.created_at)::int) AS k
  CROSS JOIN LATERAL (SELECT 1 + floor(random() * 5)::int + 0 * k AS i) AS r
  WHERE s.website_id = w;
END $$;
