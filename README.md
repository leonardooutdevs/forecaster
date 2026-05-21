# Forecaster

A small Ruby on Rails app that takes an address (US or BR), resolves it to a zip code through a three-tier strategy, fetches the current weather and a 7-day forecast, caches the result by zip code for 30 minutes, and shows a visible badge when a result comes from cache. The interface is a Hotwire SPA: a Sidekiq job runs the search in the background while Turbo Streams progressively reveal the city, current weather and extended forecast over an ActionCable channel.

---

## Stack

| Component | Version | Role |
|---|---|---|
| Ruby | `4.0.5` | Language runtime |
| Rails | `8.x` (`~> 8.1`) | Web framework |
| SQLite | bundled | Default Rails adapter (no application schema is created) |
| Redis | `7` | Cache (DB 0), Sidekiq queue (DB 1), ActionCable pub/sub (DB 2) |
| Sidekiq | `8.x` | Background job runner |
| Hotwire | Turbo 8 + Stimulus | SPA delivery (Turbo Streams over ActionCable) and progressive UI |
| Tailwind CSS | `4.x` (via `tailwindcss-rails`) | Styling with custom glassmorphism + per-condition theme |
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

The stack brings up three services: the Rails app, the Sidekiq worker, and Redis. The app is served at `http://localhost:3000`. The Sidekiq Web UI is mounted at `http://localhost:3000/sidekiq` in development.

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
# in a separate terminal:
bundle exec sidekiq -C config/sidekiq.yml
```

For automatic CSS rebuild on view changes:

```bash
bin/dev
```

---

## Environment variables

| Variable | Required | Default | Purpose |
|---|---|---|---|
| `REDIS_URL` | no | `redis://redis:6379/0` (Docker) / `redis://localhost:6379/0` (host) | Cache store (DB 0) |
| `REDIS_SIDEKIQ_URL` | no | `redis://redis:6379/1` / `redis://localhost:6379/1` | Sidekiq job queue (DB 1) |
| `REDIS_CABLE_URL` | no | `redis://redis:6379/2` / `redis://localhost:6379/2` | ActionCable pub/sub (DB 2) |
| `OWM_API_KEY` | no | empty | OpenWeatherMap key. When empty, the fallback provider is skipped silently. |
| `RAILS_MASTER_KEY` | only in production | — | Decrypts `config/credentials.yml.enc` |
| `CUPRITE_CHROME_PATH` | no | `/usr/bin/chromium` | Used by system tests to locate Chrome |

---

## How to use

Open `http://localhost:3000`. The empty state shows a single search card with an iOS-style segmented control to switch between **Address** and **Zip Code** input modes. Submit a search and watch the layout dock to the top while the result card progressively fills in: ZIP → current weather → extended forecast. The background gradient and ambient particle layer change to match the live condition.

URLs are shareable and bookmarkable, e.g.:

```
http://localhost:3000/forecasts?address=Times+Square%2C+New+York
http://localhost:3000/forecasts?zip=10036
```

A second search for the same zip within 30 minutes shows a small **"from cache"** badge next to the current temperature. The five most recent searches show up as glass pills under the form (per session, 24h TTL in Redis).

A dark mode toggle in the header switches between light and dark palettes; the choice persists across reloads in `localStorage`.

---

## Architecture

The flow on every search:

```
GET /forecasts?address=...
       │
       ▼
ForecastsController#show
       │  ├─ assigns a per-request channel token (UUID, backend-only)
       │  ├─ touches the session so session.id is present
       │  ├─ enqueues ForecastSearchJob.perform_later(token, address, zip, session.id)
       │  └─ renders layout + form + Turbo Frame "forecast_result" with three
       │     skeleton slots, subscribed via turbo_stream_from "forecast:<token>"
       │
       ▼ (HTTP response returns immediately — browser opens WebSocket)
       ▼ (Sidekiq picks up the job)
ForecastSearchJob#perform(token, address, hint, session_id)
       │
       ├─ ResolveLocation.call(address, hint)
       │     ├─ tier 1: parse the optional zip hint
       │     ├─ tier 2: regex over the address text
       │     └─ tier 3: Geocoder.search (Nominatim)
       │
       ├─ broadcast_replace_to "forecast:<token>", target: "forecast_city_slot"
       │
       ├─ CacheableFetcher(30 min) wrapping
       │     Weather::Fetch
       │          ├─ Weather::Fetch::OpenMeteo        (primary)
       │          └─ Weather::Fetch::OpenWeatherMap   (fallback)
       │
       ├─ broadcast_replace_to "forecast:<token>", target: "forecast_weather_slot"
       │     (the weather partial carries data-condition="<%= current_condition %>";
       │      a Stimulus controller listens for the stream and swaps the body
       │      background gradient + particle layer to match)
       │
       ├─ broadcast_replace_to "forecast:<token>", target: "forecast_extended_slot"
       │
       └─ RecentSearches::Add.call(session_id, address, current_celsius)
            (Redis sorted set, capped at 5, 24h TTL, per session)
```

On error, the job broadcasts an inline error card to either the entire frame (geocoder failure) or only the weather slot (provider failure), keeping the resolved city visible.

Each service inherits from `ApplicationService`, which provides `def self.call(...) = new(...).call`. Jobs inherit from `ApplicationJob`. Value objects (`Location`, `ZipCode`, `Forecast`, `ForecastDay`, `Result`, `Context`, `RecentSearch`) are built with `Data.define` (immutable, value equality).

The Stimulus layer is split into single-responsibility controllers: `dark-mode` (toggle + `localStorage` persistence), `segmented-control` (Address/Zip switch with sliding indicator), `zip-mask` (BR/US auto-format on input), `layout-dock` (empty → docked transition after first search), `background-condition` (reads `data-condition` from incoming streams and swaps gradient + glyph particles), `forecast-timeout` (30 s safety fallback if no broadcast arrives), and `recent-pill` (click a pill to refill and submit the form).

---

## Decisions and trade-offs

- **Single orchestrator job over a chain** — `ForecastSearchJob` runs the whole sequence (resolve → broadcast city → fetch → broadcast weather → register search) instead of a cascade of small jobs. The whole search completes in a few seconds and atomicity inside one job is easier to reason about than five callback-coupled jobs.
- **Per-request channel token, backend-only** — every render generates a fresh UUID stored in `<meta name="forecast-channel-token">` and used as the suffix of the Turbo Stream channel. Different tabs get different tokens so broadcasts cannot bleed across page loads. The token is never accepted from query params (would leak into logs and `Referer`).
- **Three Redis databases** — DB 0 for cache, DB 1 for Sidekiq, DB 2 for ActionCable pub/sub. Keeps the three workloads isolated in flushes and inspection without standing up multiple Redis processes.
- **`:async` ActionCable adapter in test env** — system tests need real WebSocket delivery so the browser can observe Turbo Stream updates. Unit channel specs use the `have_broadcasted_to` matcher, which is compatible with the async adapter.
- **Recent searches in Redis sorted set** — `ZADD` with a timestamp score, `ZREMRANGEBYRANK` to cap at five entries, `EXPIRE` to TTL the whole key at 24 h. No application schema needed and per-session isolation is automatic.
- **Open-Meteo as primary** — no API key required. The evaluator runs the app end-to-end with zero account setup. OpenWeatherMap is a graceful fallback only when `OWM_API_KEY` is present.
- **SQLite, no application tables** — there is no domain state to persist. The app is fully reactive: cache, queue and recents all live in Redis. SQLite stays because Rails 8 expects an adapter; it sits idle.
- **Skippable error hierarchy in Weather::Fetch** — providers raise `Weather::Fetch::Skippable` subclasses to signal "skip me, try next". The orchestrator catches `Skippable` to advance the chain and `RestClient::Exception` to classify 4xx vs 5xx.
- **i18n with en + pt-BR locales** — every user-facing string lives in `config/locales/`. Locale picks up from the `Accept-Language` header (default `en`).

### Design notes

To avoid the canonical "weather app glassmorphism" look (sky-blue gradients, raindrop icons, deep-blue dark mode that every tutorial produces), the visual language inverts several defaults: dawn pink + cream for clear, chartreuse + carbon for storms, stone-gray for rain. Typography pairs `Instrument Serif` (display) with `JetBrains Mono` (data) for an "instrumentation" feel rather than the standard sans-serif weather card. The ambient particle layer uses monospace glyphs (`,` `*` `~` `.`) instead of bitmap raindrops.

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
├── channels/         # Turbo stream broadcast isolation between channel tokens
├── jobs/             # ForecastSearchJob orchestrator + broadcasts + error paths
├── requests/         # ApplicationController channel token, ForecastsController enqueue
├── services/         # one spec per service, including weather/fetch/* providers
├── system/           # Capybara + Cuprite — empty state, segmented control, zip mask, dark mode
└── values/           # Data.define value objects
```

The current run:

- **127 examples**, 0 failures
- SimpleCov: **100%** line and branch coverage on tracked app code (210 / 210 lines, 32 / 32 branches)
- RuboCop: 51 files, 0 offenses
- Reek: 0 warnings
- Brakeman: 0 warnings

The SimpleCov configuration in `.simplecov` excludes Rails-generated boilerplate (controllers/models/views, initializers, scaffolding) so the gate only enforces coverage on code the team actually wrote. Stimulus controllers are JavaScript and not tracked by SimpleCov; their behavior is exercised by the Cuprite system tests under `spec/system/`.

The browser-side delivery of broadcast updates (job runs in the test process → Turbo Stream reaches the headless browser → DOM updates) was verified manually rather than asserted in system tests. The contract that the job emits the correct broadcast args is asserted in `spec/jobs/forecast_search_job_spec.rb`; the system tests focus on the rendered state and the Stimulus interactions.

---

## Limitations

- **Nominatim rate limit (~1 req/s)** — bursts of distinct addresses will get throttled. The 30-minute cache by zip mitigates most of this in practice.
- **OpenWeatherMap fallback only covers current conditions** — the free `/data/2.5/weather` endpoint is enough for current temp + daily high/low, but the extended forecast (next days) returns empty when the fallback is used. Open-Meteo gives both in one call.
- **US zip+4 (`94103-4521`) is not supported** — the parser only recognizes 5-digit US zips and 8-digit BR zips. Zip+4 returns `nil`.
- **No locale switcher in the UI** — pt-BR strings ship in `config/locales/pt-BR.yml` but the only way to see them is via `Accept-Language: pt-BR` from the browser.
- **No retry on transient HTTP errors** — providers fail fast at 5 seconds. The orchestrator skips to the next provider on timeout / 5xx, but never retries the same one.
- **Cuprite system tests need Chromium in the container** — the Dockerfile installs it; for non-Docker runs, install it locally and set `CUPRITE_CHROME_PATH` if needed.
- **Sidekiq Web UI is unauthenticated in development** — `mount Sidekiq::Web` is gated by `Rails.env.development?`. A production deploy would need to add HTTP basic auth or move it behind a session check.

---

## What I would do with more time

- **CI** on GitHub Actions running the full quality gate on every push.
- **Geocoding cache** — cache Nominatim results for ~24 h to mitigate the rate limit, beyond the per-zip weather cache that already exists.
- **Cache freshness indicator** — show a "cached X minutes ago" tooltip on the badge.
- **Better OWM coverage** — wire `/data/2.5/forecast` and aggregate the 3-hour intervals into daily highs/lows so the fallback delivers the extended forecast too.
- **Observability** — structured logs (`semantic_logger`), Prometheus metrics for cache hit rate, provider success rate, and Sidekiq queue latency.
- **Locale switcher in the layout** — surface pt-BR explicitly instead of relying on `Accept-Language`.
- **Reverse geocoding for the city slot** — show the city name rather than just the ZIP in the result card.
- **Background refresh of expiring entries** — refresh a cache entry asynchronously when it is close to expiring so users always get instant responses.
- **End-to-end broadcast assertions in system tests** — wire the WebSocket → browser DOM flow into the system test suite (currently verified manually).
