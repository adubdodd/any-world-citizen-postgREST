# any-world-citizen — PostgREST API

Read-only REST API over the `btn_warehouse` PostgreSQL database produced by [by-the-numbers-airflow](../by-the-numbers-airflow).

Powered by [PostgREST](https://postgrest.org).

---

## Spin up

> **Prerequisite:** the `by-the-numbers-airflow` stack must be running and Postgres must be healthy before starting this stack.

```bash
# 1. Copy and configure the environment file (only needed once)
cp .env.example .env

# 2. Start PostgREST
docker compose --env-file .env -f infra/docker-compose.yml up -d
```

The API is available at **http://localhost:3000**. The OpenAPI spec is at `GET /`.

To stop:

```bash
docker compose --env-file .env -f infra/docker-compose.yml down
```

---

## Architecture

```
by-the-numbers-airflow/          any-world-citizen-postgREST/
┌─────────────────────┐          ┌──────────────────────────┐
│  Airflow (scheduler)│          │  PostgREST               │
│  Airflow (webserver)│          │  Caddy (production only) │
│  Postgres ──────────┼──────────┼──> api schema            │
└─────────────────────┘          └──────────────────────────┘
        infra_default network (shared)
```

The two stacks share the `infra_default` Docker network so PostgREST can
reach the Postgres container by service name.

---

## Prerequisites

- The `by-the-numbers-airflow` stack must be running with Postgres healthy.
- `btn_warehouse` must be fully migrated through migration `007`.

---

## Local dev setup

### 1. Apply the API migration

Creates the `web_anon` / `authenticator` roles and the `api` schema views:

```bash
docker exec -i infra-postgres-1 psql -U postgres -d btn_warehouse \
  < db/migrations/001_api_roles.sql
```

> `infra-postgres-1` is the default container name when running the airflow
> compose from the `infra/` directory. Adjust if yours differs
> (`docker ps` to confirm).

### 2. Configure the environment

```bash
cp .env.example .env
# The default PGRST_DB_URI in .env.example works for local dev as-is.
```

### 3. Start PostgREST

```bash
docker compose --env-file .env -f infra/docker-compose.yml up -d
```

The API is available at `http://localhost:3000`. The OpenAPI spec is at `GET /`.

---

## Production setup

When you're ready to expose the API publicly:

### 1. Point to your production database

In `.env`, set `PGRST_DB_URI` to your managed Postgres connection string
(Supabase, RDS, Cloud SQL, etc.) and apply `db/migrations/001_api_roles.sql`
against it.

If co-locating on a single server with the airflow stack, the local dev
connection string (`postgres:5432`) continues to work — just run both stacks
on the same machine.

### 2. Set your domain

```bash
# in .env
DOMAIN=api.yourdomain.com
PGRST_OPENAPI_SERVER_PROXY_URI=https://api.yourdomain.com
```

Point your domain's DNS A record at the server's public IP.

### 3. Start with Caddy enabled

Caddy handles TLS automatically via Let's Encrypt — no cert management needed.

```bash
docker compose --env-file .env -f infra/docker-compose.yml \
  --profile production up -d
```

In production, also remove (or comment out) the `ports: - "3000:3000"` line
under the `postgrest` service so that port is no longer exposed directly —
all traffic should flow through Caddy.

---

## Endpoints

| Endpoint             | Description                                      |
|----------------------|--------------------------------------------------|
| `GET /countries`     | Country dimension (name, region, flag, etc.)     |
| `GET /metrics_latest`| Most recent value + rank per country per metric  |
| `GET /metrics_history`| Full time series per country per metric         |

---

## Query examples

**All metrics for one country:**
```
GET /metrics_latest?country_code=eq.USA
```

**One metric ranked across all countries:**
```
GET /metrics_latest?metric=eq.life_expectancy&order=rank.asc
```

**Time series for one country + metric:**
```
GET /metrics_history?country_code=eq.USA&metric=eq.life_expectancy&order=year.asc
```

**Countries in a region:**
```
GET /countries?region=eq.Europe&order=country_name.asc
```

**Select specific columns:**
```
GET /metrics_latest?select=country_code,country_name,flag_emoji,value,rank&metric=eq.literacy_rate
```

**Pagination:**
```
GET /metrics_history?limit=100&offset=0
```

See the [PostgREST filtering docs](https://postgrest.org/en/stable/references/api/tables_views.html) for the full syntax.

---

## Available metrics

| `metric`                          | `category`      | `unit`      | `higher_is_better` |
|-----------------------------------|-----------------|-------------|-------------------|
| `life_expectancy`                 | Health          | years       | true              |
| `median_age`                      | Health          | years       | true              |
| `literacy_rate`                   | Education       | %           | true              |
| `secondary_completion_rate`       | Education       | %           | true              |
| `average_annual_wages_nominal_usd`| Wealth & Work   | USD         | true              |
| `average_annual_wages_ppp_usd`    | Wealth & Work   | PPP USD     | true              |
| `gender_wage_gap_pct`             | Wealth & Work   | %           | false             |
| `tax_revenue_pct_gdp`             | Wealth & Work   | % GDP       | true              |
| `mean_age_at_marriage`            | Social & Family | years       | true              |
| `divorce_rate`                    | Social & Family | per 1,000   | false             |
| `children_per_woman`              | Social & Family | children    | false             |
| `female_labor_participation_pct`  | Social & Family | %           | true              |
