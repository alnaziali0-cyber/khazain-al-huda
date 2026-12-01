# Khazaen Al-Huda API — Build 14 (API 1.2.0)

API for account lifecycle, personal metadata synchronization, user administration, an authenticated editorial workflow and a public read-only feed of approved editorial publications. It does not bundle a verified Quran, hadith, dua, book or audio corpus; published records are supplied by the editorial team and still require independent textual and rights verification.

## Requirements

- Python 3.11+
- PostgreSQL 15+ (Compose currently uses PostgreSQL 17 Alpine)
- HTTPS reverse proxy for production

## Local setup

```bash
cd backend
python -m venv .venv
# Linux/macOS
. .venv/bin/activate
# Windows PowerShell: .venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
python -m pip install -e ".[test]"
cp .env.example .env
# Edit .env: set a unique JWT_SECRET_KEY and DATABASE_URL for your local Postgres,
# and set a separate RATE_LIMIT_HMAC_SECRET. For production also configure SMTP,
# EMAIL_VERIFICATION_REQUIRED=true, explicit HTTPS CORS origins, trusted hosts,
# exact TRUSTED_PROXY_CIDRS and UVICORN_FORWARDED_ALLOW_IPS values.
alembic upgrade head
python -m app.admin_cli --email admin@example.org
uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

Development OpenAPI: `http://127.0.0.1:8000/docs`.

## Docker Compose

```bash
cd backend
cp .env.example .env
# Replace POSTGRES_PASSWORD and JWT_SECRET_KEY with generated random secrets.
docker compose up --build -d
docker compose logs -f api
```

The API binds to `127.0.0.1:8000` only. Put a TLS reverse proxy in front of it. The Compose network is private and the database port is not published. The first administrator must be created through the local CLI after migrations; never expose an unauthenticated admin-bootstrap HTTP route. If promoting an existing active account, use `python -m app.admin_cli --email admin@example.org --promote-existing`, confirm the exact email and set a new password; existing sessions are revoked.

## Flutter app configuration

Pass only the public API base URL at build time (never put signing keys or database credentials in the app):

```bash
flutter run --dart-define=KHAZAEN_API_BASE_URL=https://api.example.org
```

For Android Emulator development, `http://10.0.2.2:8000` is permitted by the client URL guard. HTTP is not accepted for public hosts. `flutter_secure_storage` 11.2.0 requires Android API 23+ and the Web implementation requires HTTPS or localhost; configure generated Android/iOS/macOS runner projects as described by the plugin documentation before device release.

## API endpoints

| Method | Endpoint | Auth | Purpose |
|---|---|---|---|
| GET | `/health/live` | No | Process liveness |
| GET | `/health/ready` | No | Database readiness probe |
| POST | `/api/v1/auth/register` | No | Register; may require email verification |
| POST | `/api/v1/auth/login` | No | Sign in |
| POST | `/api/v1/auth/verify-email` | One-time code | Verify email ownership |
| POST | `/api/v1/auth/resend-verification` | No | Resend verification code with non-enumerating response |
| POST | `/api/v1/auth/forgot-password` | No | Request password reset with non-enumerating response |
| POST | `/api/v1/auth/reset-password` | One-time code | Reset password and revoke sessions |
| POST | `/api/v1/auth/refresh` | Refresh token | Rotate refresh token and issue access token |
| POST | `/api/v1/auth/logout` | Bearer | Revoke current device session |
| POST | `/api/v1/auth/logout-all` | Bearer | Revoke all active device sessions |
| GET | `/api/v1/auth/me` | Bearer | Current account profile and role |
| GET | `/api/v1/account/export` | Bearer | Export allowlisted synchronized personal metadata |
| DELETE | `/api/v1/account/me` | Bearer + password | Delete account and server-side personal data |
| GET | `/api/v1/admin/users` | Admin | Paginated user list |
| PATCH | `/api/v1/admin/users/{id}/role` | Admin | Change user role |
| PATCH | `/api/v1/admin/users/{id}/active` | Admin | Activate/deactivate account and revoke sessions |
| GET | `/api/v1/admin/audit` | Admin | Administrative audit events |
| POST/PATCH/GET | `/api/v1/editorial/items` | Editor/Admin | Create, update and list drafts |
| POST | `/api/v1/editorial/items/{id}/submit` | Editor/Admin | Submit owned draft for review |
| POST | `/api/v1/editorial/items/{id}/approve` | Admin other than submitter | Approve independently reviewed content |
| POST | `/api/v1/editorial/items/{id}/reject` | Admin other than submitter | Reject with reason |
| GET | `/api/v1/editorial/catalog` | No | Read approved-only editorial entries |
| GET | `/api/v1/editorial/delivery/status` | No | Delivery cursor, page limit and supported typed content |
| GET | `/api/v1/editorial/delivery/changes` | No | Immutable publication snapshots and withdrawal tombstones after a cursor (max 5 events/page) |
| POST | `/api/v1/sync/push` | Bearer | Push up to 100 idempotent operations |
| GET | `/api/v1/sync/changes` | Bearer | Pull up to 500 change events after cursor |
| GET | `/api/v1/sync/status` | Bearer | Current cursor and active session count |

## Security model

- Passwords use per-password random salts and `hashlib.scrypt`; raw passwords are never stored.
- Access tokens are HS256 JWTs with issuer, audience, issued-at, not-before, expiry, token type, session ID and token ID claims.
- Access lifetime is 15 minutes by default; refresh lifetime is 30 days by default and is bounded by settings validators.
- Refresh tokens are opaque, rotated every time and stored only as SHA-256 hashes. Refresh-token reuse revokes the session.
- Authorization checks user status, session ownership, revocation and session expiry on each protected request.
- All sync rows, idempotency keys and cursors are scoped to the authenticated user.
- Production settings reject SQLite, weak/default signing secrets, disabled email verification, incomplete SMTP, wildcard CORS and wildcard trusted hosts; production CORS origins must be explicit HTTPS origins.
- Email action tokens are random, stored as hashes, single-use and expiring. Resetting a password revokes existing sessions.
- Account export omits passwords/tokens/session identifiers and excludes religious text corpora, audio downloads and location data. Account deletion requires the current password and exact confirmation phrase, and protects the last active administrator.
- Admin/editor routes enforce server-side role checks. Approval is independent from the submitter, requires source/rights metadata and emits audit events. Editorial updates use expected-version checks.
- Authentication rate limits use an atomic SQLite/PostgreSQL upsert and HMAC-derived identity keys. `X-Forwarded-For` is trusted only when the immediate peer is within `TRUSTED_PROXY_CIDRS`; configure exact proxy ranges only.
- The application emits baseline response security headers. Configure the provided Nginx edge rate limits and TLS. Run `python -m app.maintenance_cli cleanup-rate-limits --older-than-hours 48` periodically to prune expired rate-limit buckets.

## Tests and lint

```bash
python -m pytest
python -m compileall -q app alembic tests
ruff check app alembic tests
```

## Production release gates still outstanding

Build 11 provides reference implementations for verification, reset, account export/deletion, RBAC, editorial governance and authentication throttling. It is not independently certified or deployed. Before onboarding real users:

- Configure real SMTP delivery and test deliverability, expiry, resend and abuse limits.
- Set unique production secrets, `APP_ENV=production`, `EMAIL_VERIFICATION_REQUIRED=true`, explicit HTTPS CORS origins, trusted hosts and exact `TRUSTED_PROXY_CIDRS`.
- Validate proxy header behavior and rate limits from an external staging network.
- Run PostgreSQL integration and multi-process concurrency tests against the deployed PostgreSQL major version; current CI tests use SQLite.
- Configure backup encryption/retention, restore drills, metrics/alerts and sync-change compaction only after per-device cursor acknowledgements are designed.
- Add MFA or step-up authentication for high-impact admin operations and complete an independent security review.
- Run Flutter analyze/tests, platform builds and device testing. Dart/Flutter SDK was not available in the archive-generation environment.

See `../docs/BUILD_11_ADMIN_PRIVACY.md`, `../docs/BUILD_12_CONTENT_DELIVERY.md`, `../docs/QA_REPORT_BUILD_11.md`, `../docs/PRIVACY_AND_SECURITY.md` and `../docs/API_CONTRACT_BUILD_12.md`.


## Build 12 content delivery

The public delivery feed is intentionally read-only and does not accept personal data. It exposes immutable publication snapshots and withdrawal tombstones after a monotonically increasing cursor. Each event includes a SHA-256 digest of its canonical JSON payload. The device validates the event envelope, source/rights evidence, payload size and typed content metadata before applying each page and cursor in one SQLite transaction.

Supported publication types: `quran`, `dua`, `ziyarat`, `library`, `audio`, `tasbih`, and `article`. The device stores these in their existing typed local tables; the API does not claim to authenticate religious text or legal rights. A human/editorial and independent rights review is still required before publication.


## Build 13 quality and PostgreSQL smoke validation

The backend CI installs `.[test,qa]` and runs pytest, Python compilation, Ruff, Bandit and pip-audit. A separate PostgreSQL 17 service job applies `alembic upgrade head` and executes `scripts/postgres_smoke.py`, which checks the migration head, required tables, health endpoints, JSON/Unicode round-trip, uniqueness constraints and user-data cascade deletion.

To run the PostgreSQL smoke check locally against a dedicated disposable database after migrations:

```bash
export DATABASE_URL='postgresql+psycopg://user:password@localhost:5432/khazaen_test'
alembic upgrade head
python scripts/postgres_smoke.py
```

Do not point the smoke test at production: it creates and deletes a uniquely named test user and sync record.

The OpenAPI contract is snapshotted at `../docs/OPENAPI_BUILD_13.json`. Run `python scripts/export_openapi.py --check` to detect unreviewed contract drift, or use `--write` only when an intentional API change is being recorded.
