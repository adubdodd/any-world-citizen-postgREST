-- ============================================================
-- any-world-citizen: Metrics Catalog View
-- File:    002_metrics_catalog.sql
--
-- Creates:
--   api.metrics_available — one row per metric with label,
--   category, unit, higher_is_better, and country_count.
--
-- Useful for building dynamic filter UIs without hardcoding
-- metric metadata on the client.
--
-- Apply with:
--   docker exec -i infra-postgres-1 psql -U postgres -d btn_warehouse \
--     < db/migrations/002_metrics_catalog.sql
-- ============================================================

BEGIN;

CREATE OR REPLACE VIEW api.metrics_available AS

WITH counts AS (
    SELECT
        metric,
        COUNT(*) AS country_count,
        MAX(latest_year) AS most_recent_year
    FROM gold.country_metrics_latest
    GROUP BY metric
),

meta AS (
    SELECT DISTINCT ON (metric)
        metric,
        label,
        category,
        unit,
        higher_is_better
    FROM gold.country_metrics_latest
    ORDER BY metric
)

SELECT
    m.metric,
    m.label,
    m.category,
    m.unit,
    m.higher_is_better,
    c.country_count,
    c.most_recent_year
FROM meta m
JOIN counts c ON c.metric = m.metric
ORDER BY m.category, m.label;

GRANT SELECT ON api.metrics_available TO web_anon;

COMMIT;
