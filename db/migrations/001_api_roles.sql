-- ============================================================
-- any-world-citizen: PostgREST API Roles & Schema
-- File:    001_api_roles.sql
--
-- Creates:
--   Roles:    web_anon, authenticator
--   Schema:   api
--   Views:    api.countries, api.metrics_latest, api.metrics_history
--
-- Apply with:
--   docker exec -i infra-postgres-1 psql -U postgres -d btn_warehouse \
--     < db/migrations/001_api_roles.sql
-- ============================================================

BEGIN;

-- ============================================================
-- 1. Roles
-- ============================================================

-- web_anon: the role PostgREST uses for unauthenticated requests.
-- No login — it is SETted into by PostgREST at request time.
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'web_anon') THEN
        CREATE ROLE web_anon NOLOGIN;
    END IF;
END $$;

-- authenticator: the role PostgREST connects to the DB as.
-- It has no privileges of its own; it SWITCHes to web_anon per request.
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'authenticator') THEN
        CREATE ROLE authenticator NOINHERIT LOGIN PASSWORD 'change_me_in_production';
    END IF;
END $$;

GRANT web_anon TO authenticator;

-- ============================================================
-- 2. API schema
-- ============================================================

CREATE SCHEMA IF NOT EXISTS api;

-- ============================================================
-- 3. Views
--
-- Thin wrappers over gold/dim so PostgREST exposes a stable
-- surface that is decoupled from internal schema changes.
-- ============================================================

CREATE OR REPLACE VIEW api.countries AS
    SELECT
        country_code,
        iso3_code,
        iso_numeric,
        country_name,
        official_name,
        region,
        subregion,
        capital,
        population,
        area_km2,
        landlocked,
        un_member,
        independent,
        flag_emoji,
        languages,
        currencies,
        borders,
        timezones,
        latitude,
        longitude
    FROM dim.countries;

CREATE OR REPLACE VIEW api.metrics_latest AS
    SELECT
        country_code,
        country_name,
        flag_emoji,
        metric,
        label,
        category,
        value,
        unit,
        latest_year,
        higher_is_better,
        rank,
        total_ranked
    FROM gold.country_metrics_latest;

CREATE OR REPLACE VIEW api.metrics_history AS
    SELECT
        country_code,
        country_name,
        flag_emoji,
        year,
        metric,
        label,
        category,
        value,
        unit
    FROM gold.country_metrics_history;

-- ============================================================
-- 4. Grants
-- ============================================================

GRANT USAGE ON SCHEMA api TO web_anon;
GRANT SELECT ON api.countries        TO web_anon;
GRANT SELECT ON api.metrics_latest   TO web_anon;
GRANT SELECT ON api.metrics_history  TO web_anon;

COMMIT;
