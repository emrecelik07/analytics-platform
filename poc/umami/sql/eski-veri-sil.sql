-- Umami: saklama süresinden eski ziyaret verisini siler (Umami'de yerleşik otomatik silme yok).
--
-- Kullanım:  psql -U umami -d umami -v gun=180 -f eski-veri-sil.sql
--            (PoC'de: make umami-veri-sil GUN=180; zamanlanmış iş olarak günde bir çalıştırılır)
--
-- DİKKAT: Umami raporları ham olaylardan anlık hesaplar, ayrı bir rapor tablosu yoktur.
-- Silinen dönemin raporları da (yıllık karşılaştırmalar dahil) kaybolur.
--
-- Şema v3.5.1'e göredir (prisma/schema.prisma). Umami yükseltmesinde tablolar kontrol edilmeli.
-- Veritabanında yabancı anahtar yok (relationMode = "prisma"); sıra tutarlılık için seçildi:
-- önce olaya bağlı veriler, en son olayı kalmamış oturumlar.

\set ON_ERROR_STOP on

BEGIN;

CREATE TEMP TABLE sinir ON COMMIT DROP AS
  SELECT now() - make_interval(days => :gun) AS t;

SELECT 'Silme sınırı' AS adim, (SELECT t FROM sinir)::text AS deger;

WITH d AS (DELETE FROM event_data      WHERE created_at < (SELECT t FROM sinir) RETURNING 1)
SELECT 'event_data' AS tablo, count(*) AS silinen FROM d;
WITH d AS (DELETE FROM revenue         WHERE created_at < (SELECT t FROM sinir) RETURNING 1)
SELECT 'revenue', count(*) FROM d;
WITH d AS (DELETE FROM session_replay  WHERE created_at < (SELECT t FROM sinir) RETURNING 1)
SELECT 'session_replay', count(*) FROM d;
WITH d AS (DELETE FROM heatmap_event   WHERE created_at < (SELECT t FROM sinir) RETURNING 1)
SELECT 'heatmap_event', count(*) FROM d;
WITH d AS (DELETE FROM error_event     WHERE created_at < (SELECT t FROM sinir) RETURNING 1)
SELECT 'error_event', count(*) FROM d;
WITH d AS (DELETE FROM website_event   WHERE created_at < (SELECT t FROM sinir) RETURNING 1)
SELECT 'website_event', count(*) FROM d;
WITH d AS (DELETE FROM session_data    WHERE created_at < (SELECT t FROM sinir) RETURNING 1)
SELECT 'session_data', count(*) FROM d;
WITH d AS (DELETE FROM session_link    WHERE created_at < (SELECT t FROM sinir) RETURNING 1)
SELECT 'session_link', count(*) FROM d;

-- Eski ve artık hiçbir olayı olmayan oturumlar
WITH d AS (
  DELETE FROM session s
   WHERE s.created_at < (SELECT t FROM sinir)
     AND NOT EXISTS (SELECT 1 FROM website_event e WHERE e.session_id = s.session_id)
     AND NOT EXISTS (SELECT 1 FROM session_data sd WHERE sd.session_id = s.session_id)
     AND NOT EXISTS (SELECT 1 FROM revenue r WHERE r.session_id = s.session_id)
  RETURNING 1)
SELECT 'session', count(*) FROM d;

COMMIT;
