# Forecaster

A small Ruby on Rails app that takes an address (US or BR), resolves it to a zip code through a three-tier strategy, fetches the current weather and a 7-day forecast, caches the result by zip code for 30 minutes, and shows a visible badge when a result comes from cache.

---

## Stack

| Component | Version | Role |
|---|---|---|
| Ruby | `4.0.5` | Language runtime |
| Rails | `8.x` (`~> 8.1`) | Web framework |
| SQLite | bundled | Default Rails adapter (no application schema is created) |
| Redis | `7` | Cache store (30-minute TTL keyed by zip) |
| Tailwind CSS | `4.x` (via `tailwindcss-rails`) | Styling |
| REST Client | latest | HTTP client for Open-Meteo and OpenWeatherMap |
| Geocoder | latest | Third tier of address resolution (Nominatim) |
| dotenv-rails | latest | Environment variables in development |
| rails-i18n | latest | Built-in translations for validations and helpers |
| RSpec, SimpleCov, RuboCop, Reek, Brakeman, Capybara, Cuprite | latest | Test and quality stack |

---

## External APIs

| API | Free tier | API key | Used as |
|---|---|---|---|
| [Open-Meteo](https://open-meteo.com/) | yes, generous | **not required** | Primary weather provider |
| [OpenWeatherMap](https://openweathermap.org/api) | yes, limited | required (`OWM_API_KEY`) | Optional fallback |
| [Nominatim / OSM](https://nominatim.org/) | yes (rate-limited ~1 req/s) | not required | Geocoding (third resolution tier) |

The app boots and runs end-to-end with **no API keys**. Set `OWM_API_KEY` only if you want the fallback to be active when Open-Meteo fails.

---

## Setup with Docker (recommended)

Requires Docker Engine + Docker Compose v2.

```bash
cp .env.example .env
docker compose up
```

The app is served at `http://localhost:3000`.

Useful commands while the stack is up:

```bash
docker compose exec forecaster bundle exec rspec
docker compose exec forecaster bundle exec rubocop
docker compose exec forecaster bundle exec reek
docker compose exec forecaster bundle exec brakeman --quiet --no-pager
docker compose exec forecaster bin/rails console
```

Stop the stack:

```bash
docker compose down
```

---

## Setup without Docker

Requires Ruby `4.0.5` (via rbenv, asdf, mise, or system install), Redis `7` running on `localhost:6379`, and Chromium installed (only needed for system tests).

```bash
bundle install
cp .env.example .env
bin/rails tailwindcss:build
bin/rails server
```

For automatic CSS rebuild on view changes:

```bash
bin/dev
```

---

## Environment variables

| Variable | Required | Default | Purpose |
|---|---|---|---|
| `REDIS_URL` | no | `redis://redis:6379/0` (Docker) / `redis://localhost:6379/0` (host) | Redis connection string for the cache store |
| `OWM_API_KEY` | no | empty | OpenWeatherMap key. When empty, the fallback provider is skipped silently. |
| `RAILS_MASTER_KEY` | only in production | — | Decrypts `config/credentials.yml.enc` |
| `CUPRITE_CHROME_PATH` | no | `/usr/bin/chromium` | Used by system tests to locate Chrome |

---

## How to use

Open `http://localhost:3000`. Type an address in the **Address** field. Optionally, fill in the **zip code** field if you already know it (skips geocoding).

URLs are shareable and bookmarkable, e.g.:

```
http://localhost:3000/forecasts?address=Times+Square%2C+New+York
http://localhost:3000/forecasts?address=&zip=10036
```

A second search for the same zip within 30 minutes shows a small **"from cache"** badge next to the current temperature.

---

## Architecture

The flow on every request:

```
GET /forecasts?address=...&zip=...
       │
       ▼
ForecastsController#show
       │
       ▼
ForecastQuery (top orchestrator)
       │
       ├─ ResolveLocation                    ── returns Location | nil
       │     ├─ tier 1: parse the optional zip hint
       │     ├─ tier 2: regex over the address text
       │     └─ tier 3: Geocoder.search (Nominatim)
       │
       └─ CacheableFetcher(30 min) wrapping
             Weather::Fetch                  ── returns Forecast or raises
                  ├─ Weather::Fetch::OpenMeteo        (primary)
                  └─ Weather::Fetch::OpenWeatherMap   (fallback)
```

Each service inherits from `ApplicationService`, which provides
`def self.call(...) = new(...).call`. Value objects (`Location`, `ZipCode`,
`Forecast`, `ForecastDay`, `Result`) are nested inside the service that
produces them and built with `Data.define` (immutable, value equality).

---

## Decisions and trade-offs

- **Open-Meteo as primary** — no API key required. The evaluator runs the app end-to-end with zero account setup. OpenWeatherMap is a graceful fallback only when `OWM_API_KEY` is present.
- **Three-tier address resolution** — hint > regex > geocoding. The first hit wins, short-circuiting the rest. Cheapest path first.
- **SQLite, no application tables** — there is no domain state to persist. The app is fully reactive: cache is the only state, and it lives in Redis. SQLite stays because Rails 8 expects an adapter; it sits idle.
- **Redis from day one** — even though dev could use `:memory_store`, Redis aligns dev with production behavior and exercises serialization quirks early.
- **No JavaScript framework** — Tailwind handles styling; the form submits a plain `GET` for shareable URLs. Turbo (Rails 8 default) is kept only for the `data-turbo-submits-with` loading label, no custom controllers or frames.
- **`ApplicationService` base class** — every service inherits from it. The `self.call(...) = new(...).call` pattern is declared once, never repeated.
- **Skippable error hierarchy in Weather::Fetch** — providers raise `Weather::Fetch::Skippable` subclasses (`MissingCoordinates`, `NotConfigured`) to signal "skip me, try next". The orchestrator catches `Skippable` to advance the chain and `RestClient::Exception` to classify 4xx (raise `InvalidLocationError`) vs 5xx/timeout (try next).
- **i18n with en + pt-BR locales** — every user-facing string lives in `config/locales/`. Locale picks up from the `Accept-Language` header (default `en`).

---

## Tests and quality

The full quality gate runs inside the container:

```bash
docker compose exec forecaster bundle exec rspec
docker compose exec forecaster bundle exec rubocop
docker compose exec forecaster bundle exec reek
docker compose exec forecaster bundle exec brakeman --quiet --no-pager
```

Layout of the test tree:

```
spec/
├── services/        # unit specs, one per class
│   └── weather/fetch/...
├── requests/        # ForecastsController via HTTP, ForecastQuery mocked
└── system/          # full journey via Chromium headless + Cuprite
    ├── happy_path_journey_spec.rb
    └── non_happy_path_journeys_spec.rb
```

The current run:

- **98 examples**, 0 failures
- SimpleCov: **100%** line and branch coverage on tracked app code
- RuboCop: 34 files, 0 offenses
- Reek: 0 warnings
- Brakeman: 0 warnings

The SimpleCov configuration in `.simplecov` excludes Rails-generated boilerplate (controllers/models/views, initializers, scaffolding) so the gate only enforces coverage on code the team actually wrote.

---

## Limitations

- **Nominatim rate limit (~1 req/s)** — bursts of distinct addresses will get throttled. The 30-minute cache by zip mitigates most of this in practice.
- **OpenWeatherMap fallback only covers current conditions** — the free `/data/2.5/weather` endpoint is enough for current temp + daily high/low, but the extended forecast (next days) returns empty when the fallback is used. Open-Meteo gives both in one call.
- **US zip+4 (`94103-4521`) is not supported** — the parser only recognizes 5-digit US zips and 8-digit BR zips. Zip+4 returns `nil`.
- **No locale switcher in the UI** — pt-BR strings ship in `config/locales/pt-BR.yml` but the only way to see them is via `Accept-Language: pt-BR` from the browser.
- **No retry on transient HTTP errors** — providers fail fast at 5 seconds. The orchestrator skips to the next provider on timeout / 5xx, but never retries the same one.
- **Cuprite system tests need Chromium in the container** — the Dockerfile installs it; for non-Docker runs, install it locally and set `CUPRITE_CHROME_PATH` if needed.

---

## What I would do with more time

- **CI** on GitHub Actions running the full quality gate on every push.
- **Geocoding cache** — cache Nominatim results for ~24h to mitigate the rate limit, beyond the per-zip weather cache that already exists.
- **Cache freshness indicator** — show a "cached X minutes ago" tooltip on the badge.
- **Better OWM coverage** — wire `/data/2.5/forecast` and aggregate the 3-hour intervals into daily highs/lows so the fallback delivers the extended forecast too.
- **Observability** — structured logs (`semantic_logger`), basic metrics (Prometheus + a Grafana dashboard for cache hit rate and provider success rate).
- **UI polish** — per-condition icons, a map showing the resolved location, mobile-first layout tuning.
- **Internationalization expansion** — add an explicit locale switcher in the layout, and ship more locales.
- **Background refresh** — when a cache entry is close to expiring, refresh it asynchronously so users always get instant responses.
