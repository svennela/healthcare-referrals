# healthcare-referrals

API-only Rails application for synthetic patient and specialty referral records. It does not contain real patient information and it does not authenticate callers. Put it behind an authorization gateway before using it anywhere except a local workstation.

## Stack

| Piece | Version used here | Why |
| --- | --- | --- |
| Ruby | 3.3.14 | 3.3.1 was already installed, but it is vulnerable to CVE-2026-132825. 3.3.14 is the patched 3.3 release and was installed with rbenv. System Ruby is 2.6.10 and is too old. |
| Rails | 8.1.4.1 | Current stable release. Requires Ruby 3.2 or newer. |
| PostgreSQL | 16 (Docker) | No local `psql` or Postgres server is installed. Port 5432 is already taken, so Compose publishes `127.0.0.1:5434`. |
| Redis | 7 (Docker) | Required by Sidekiq 8. No local `redis-server` is installed. |
| Puma | Rails default | HTTP server. |
| Sidekiq | 8.1 | Background processing for referrals. |
| RSpec | rspec-rails 8.1 | Model, request, and job specs. Minitest is skipped. |

## Architecture

```
HTTP  ->  Api::PatientsController / Api::ReferralsController
              |
              ->  Patient / Referral   (Postgres, validations, check constraints)
              ->  Referrals::CreateReferral
                        |
                        ->  ProcessReferralJob   (Sidekiq, queue "referrals")
                                  |
                                  ->  Referrals::ProcessReferral
```

- `GET /health` and `GET /up` are liveness probes. They only check that the process can serve a request and never touch Postgres or Redis.
- `GET /ready` is the readiness probe. It runs `SELECT 1` and returns 503 when Postgres cannot be reached. `connect_timeout: 5` in `config/database.yml` bounds the attempt. Active Record retries a failed connection once, so the worst case is about 10 seconds. Override it with `?connect_timeout=N` in `DATABASE_URL`.
- `GET /health/redis` is a separate Redis check for monitoring and alerting. It is not part of readiness. Without Redis the API still reads and saves records, and `POST /api/referrals` saves the referral and returns 503 so it can be queued later. Failing readiness on Redis would take every instance out of the load balancer together and turn that partial outage into a full one. Point Redis alerts at this endpoint, and at Sidekiq's queue metrics.
- Probe responses contain only `ok` or `unavailable`. Failure logs record only the error class.
- Patients and referrals are created through strong parameters. Referral `status` is not assignable from the client. New referrals start as `pending`.
- `ProcessReferralJob` retries up to five times. The processor takes a row lock, moves `pending` to `processing`, then to `completed`. A second run finds `completed` and returns. A run that fails after the claim leaves `processing`, and the retry finishes that same row. When Sidekiq exhausts retries, the row becomes `failed` unless it is already `completed`.
- `bin/rails referrals:enqueue_open` queues every `pending` or `processing` referral again. That is safe because the processor is idempotent.
- Logs filter names, date of birth, external id, and notes. Production requires `DATABASE_URL`, `REDIS_URL`, and the Rails master key. CORS is not enabled.

## Boot

`bin/rails` loads the Gemfile, then `config/environment.rb`, then the shared settings in `config/application.rb`. `RAILS_ENV` selects one environment file. `server`, `console`, and `db:prepare` use development. RSpec uses test.

![Rails boot flow from bin/rails through RAILS_ENV to the development, test, and production environment files](docs/rails-boot.png)

## Run locally

From `healthcare-referrals`, with rbenv on PATH so Ruby 3.3.1 is selected:

```bash
export PKG_CONFIG_PATH="/opt/homebrew/opt/libpq/lib/pkgconfig:${PKG_CONFIG_PATH}"
bundle config set --local build.pg --with-pg-config=/opt/homebrew/opt/libpq/bin/pg_config
bundle install
docker compose up --detach --wait
bin/rails db:prepare
bin/rails db:seed
bin/rails server -b 127.0.0.1
```

In another shell:

```bash
bundle exec sidekiq -C config/sidekiq.yml
```

Optional environment variables: `PGHOST`, `PGPORT`, `PGUSER`, `PGPASSWORD`, `REDIS_URL`, `PORT`, `RAILS_MAX_THREADS`, `SIDEKIQ_CONCURRENCY`. Production also needs `DATABASE_URL`, `REDIS_URL`, and `APP_HOSTS`.

## API

`POST /api/patients`

```json
{ "patient": { "first_name": "Drew", "last_name": "Synthetic", "date_of_birth": "1990-01-20", "external_id": "SYN-PAT-200" } }
```

`POST /api/referrals`

```json
{ "referral": { "patient_id": 1, "specialty": "cardiology", "notes": "Synthetic referral." } }
```

Specialties: cardiology, dermatology, neurology, oncology, orthopedics, pediatrics, psychiatry, radiology.

Statuses: pending, processing, completed, failed.

List endpoints return at most 100 rows, newest first.

| Status | When |
| --- | --- |
| 200 | Successful read, `GET /health`, `GET /ready` with Postgres reachable, or `GET /health/redis` with Redis reachable |
| 201 | Patient or referral created and the job was queued |
| 400 | Missing parameter or malformed JSON |
| 404 | Unknown patient, referral, or route |
| 409 | Unique constraint race |
| 422 | Validation failed |
| 503 | `/ready` cannot reach Postgres, `/health/redis` cannot reach Redis, or the referral was saved but Redis rejected the job |

## Tests

```bash
docker compose up --detach --wait
bin/rails db:prepare
bundle exec rspec
```

Seed data is fictional (`SYN-PAT-001` and similar) and `db:seed` aborts in production.


