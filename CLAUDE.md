# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

API-only Rails 8.1 app (Ruby 3.3.14) for **synthetic** patient and specialty-referral records, with Sidekiq 8 processing referrals in the background. There is no authentication; the README says it must sit behind an authorization gateway outside a local workstation. All data in seeds and specs is fictional (`SYN-...` external ids) — keep it that way and never add realistic patient data.

## Commands

Infrastructure runs in Docker; Rails and Sidekiq run on the host.

```bash
docker compose up --detach --wait      # Postgres 16 on 127.0.0.1:5434, Redis 7 on 127.0.0.1:6379
bin/rails db:prepare                   # create/migrate dev + test DBs
bin/rails db:seed                      # synthetic data; aborts in production
bin/rails server -b 127.0.0.1          # bin/dev runs only Puma
bundle exec sidekiq -C config/sidekiq.yml   # worker, separate shell (queues: referrals, default)
bin/rails referrals:enqueue_open       # re-queue all pending/processing referrals (idempotent)
```

Tests (need Postgres running; Redis is used through Sidekiq's test mode, DB 1):

```bash
bundle exec rspec                                        # full suite
bundle exec rspec spec/requests/referrals_spec.rb        # one file
bundle exec rspec spec/requests/referrals_spec.rb:72     # one example by line
```

Lint / security / CI:

```bash
bin/rubocop            # rubocop-rails-omakase (e.g. `[ a, b ]` spaced array brackets)
bin/brakeman
bin/bundler-audit
bin/ci                 # runs config/ci.rb: setup, rubocop, bundler-audit, brakeman — NOT rspec
```

Installing the `pg` gem on macOS needs libpq: `bundle config set --local build.pg --with-pg-config=/opt/homebrew/opt/libpq/bin/pg_config`.

## Architecture

Request path: `config/routes.rb` → `Api::*Controller` (inherits `Api::BaseController`) → model or `Referrals::*` service → hand-written serializer in `app/serializers/` (plain classes with `as_json`, no serializer gem).

- **Error contract.** Every error is JSON shaped `{ error: { code, message, details? } }`. `Api::BaseController` maps `RecordNotFound`→404, `RecordInvalid`→422 (`unprocessable_content`, with field-level `details`), `RecordNotUnique`→409, `ParameterMissing`/JSON `ParseError`→400. Routing and middleware errors go through `ErrorsController` via `config.exceptions_app` (`config/application.rb`). Controllers use bang methods (`create!`, `find`) and rely on these rescues rather than branching.
- **Referral lifecycle** (`pending → processing → completed`, or `failed`):
  - `Referrals::CreateReferral` saves the row, *then* calls `ProcessReferralJob.perform_async(id)` outside the transaction. If Redis raises `RedisClient::Error`, the controller returns **503 with the saved referral** and `meta.job_enqueued: false`; the row stays `pending` for `referrals:enqueue_open` to pick up.
  - `ProcessReferralJob` is a plain `Sidekiq::Job` (not Active Job / `ApplicationJob`), queue `referrals`, `retry: 5`. Only the integer id goes into Redis — never put patient fields in job args.
  - `Referrals::ProcessReferral` must stay idempotent: each transition runs under `with_lock`, terminal states (`completed`, `failed`) are never changed, and a run that finds `processing` finishes it. `sidekiq_retries_exhausted` calls `ProcessReferral.mark_failed`. `EnqueueOpenReferrals` and the rake task depend on this idempotency.
  - Clients cannot set `status`; strong params omit it.
- **Validation lives in two places.** Models normalize in `before_validation` (patient `external_id` is stripped and upcased; referral `specialty` is downcased; blank notes become nil) and validate. The database repeats the rules with NOT NULL, a unique index on `patients.external_id`, and CHECK constraints on `referrals.specialty` / `referrals.status`. The specialty list is duplicated in `Referral::SPECIALTIES` and the migration `db/migrate/20261205120001_create_referrals.rb` (which intentionally doesn't call the model) — changing specialties or statuses needs a new migration that replaces the check constraint as well as the model change.
- **Redis config** is centralized in `HealthcareReferrals::RedisConfig.url` (`config/initializers/sidekiq.rb`): `REDIS_URL` is required in production; dev defaults to DB 0, test to DB 1. Use it for any new Redis client.
- **Probes** (`HealthController`):
  - `GET /health` and Rails' `GET /up` are liveness checks and must not touch any dependency.
  - `GET /ready` is PostgreSQL-only readiness and returns 503 when Postgres is unreachable. `connect_timeout` in the `default:` block of `config/database.yml` bounds it. With Active Record's one default reconnect retry, the worst case is about 2 × `connect_timeout`.
  - `GET /health/redis` is Redis monitoring and must stay out of `/ready`. Redis being down only stops job enqueueing, which `CreateReferral` already handles, so gating readiness on it would remove every instance from the load balancer at once.
  - Probe bodies are only `ok`/`unavailable`, and logs carry only the error class.
  - Probe paths live in `probe_paths` in `config/environments/production.rb`, which exempts them from SSL redirect and host authorization. Add new probes there.
  - In development, a database outage makes every request return 500, probes included, because the pending-migration check (`migration_error = :page_load`) connects first. Test and production don't load that middleware.
- **PHI hygiene:** `config/initializers/filter_parameter_logging.rb` filters names, date of birth, external id and notes; log messages in services/jobs log only ids and exception *classes* (Redis errors can include the URL). Follow the same pattern when adding fields or logs.

## Configuration notes

- Postgres is on port **5434** because 5432 is taken on this machine; override with `PGHOST`/`PGPORT`/`PGUSER`/`PGPASSWORD`.
- DB pool (`max_connections`) is `RAILS_MAX_THREADS` or 10; Sidekiq concurrency is `SIDEKIQ_CONCURRENCY` or 5 — keep the pool ≥ Sidekiq concurrency for the worker process.
- Production requires `DATABASE_URL`, `REDIS_URL`, the Rails master key, and should set `APP_HOSTS` (comma-separated; if empty, host checking is off).

## Tests

RSpec only (no Minitest, no FactoryBot). Use the helpers in `spec/support/synthetic_data.rb` (`create_patient`, `create_referral`) and `json_body` from `spec/support/json_response.rb` in request specs. `Sidekiq::Testing.fake!` is on and queues are cleared before each example; use `ProcessReferralJob.jobs` to assert enqueues, or `Sidekiq::Testing.inline!` to run jobs. The test env sets `consider_all_requests_local = false` so request specs exercise the real JSON error responses.
