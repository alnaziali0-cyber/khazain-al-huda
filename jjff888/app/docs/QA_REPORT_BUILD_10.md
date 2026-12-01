# Khazaen Al-Huda — Build 10 QA Report

**Build:** `1.0.0+10`  
**SQLite schema:** `v7`  
**Date:** 2026-11-29  
**Scope:** Backend account/session API, opt-in personal-metadata synchronization, Flutter integration and project structure.

## Executed checks

| Check | Result | Evidence |
|---|---|---|
| Backend API tests | PASS | `11 passed` using the installed test environment |
| Python bytecode compilation | PASS | `python -m compileall -q app alembic tests` |
| Alembic migration smoke test | PASS | `alembic upgrade head` and `alembic current` against temporary SQLite; revision `0001_initial (head)` |
| Dart local import audit | PASS | 71 Dart files under `lib/`; no missing relative import/export/part targets |
| GoRouter route audit | PASS | 27 static route declarations; 27 unique paths |
| YAML parsing | PASS | `pubspec.yaml`, `backend/docker-compose.yml`, GitHub Actions workflow |
| OpenAPI schema | PASS | Generated from the FastAPI app; 11 paths; JSON parsed successfully |
| ZIP integrity | PASS | Archive test executed after packaging |

### Backend versions present in the offline validation environment

- FastAPI 0.128.2
- Uvicorn 0.48.0
- SQLAlchemy 2.0.50
- Alembic 1.18.4
- pydantic-settings 2.14.1
- PyJWT 2.13.0
- pytest 9.0.2
- httpx 0.28.1

`backend/pyproject.toml` retains minimum versions at or below the locally tested set and bounded upper versions so a connected package resolver can select a newer compatible release. The environment had no package-network access, so current dependency resolution was not performed.

## Not executed — must be run on the release toolchain

| Check | Status | Reason |
|---|---|---|
| `flutter pub get` | NOT RUN | Flutter/Dart SDK unavailable in build environment |
| `dart analyze` / `flutter analyze` | NOT RUN | Flutter/Dart SDK unavailable |
| `flutter test` | NOT RUN | Flutter/Dart SDK unavailable; includes the newly added sync-client tests |
| Android/iOS/Web/Desktop builds | NOT RUN | Flutter SDK and generated platform runners unavailable |
| PostgreSQL integration tests | NOT RUN | No PostgreSQL service or Docker runtime available |
| Docker image / Compose validation | NOT RUN | Docker CLI unavailable |
| Ruff lint | NOT RUN | Ruff executable unavailable |
| Real-device secure-storage, refresh and sync QA | NOT RUN | Requires native builds and devices |

No `pubspec.lock` is included because dependency resolution could not be run without Flutter. Generate and commit it with `flutter pub get` before a release build.

## Build 10 implementation summary

- FastAPI API for registration, login, refresh rotation, current-session logout, logout-all, profile, health and sync.
- PostgreSQL-backed SQLAlchemy models and Alembic initial migration.
- Scrypt password hashes, short-lived HS256 access tokens and rotating opaque refresh tokens stored server-side only as SHA-256 hashes.
- SQLite v7 client outbox, per-record server versions and per-user change cursors.
- Manual sync only; first upload requires explicit consent.
- Allowlisted synchronized records: favorites, reading progress, reading bookmarks and the Tasbih count.
- Religious text, book files, audio files, location and prayer settings are excluded.
- Push idempotency, paginated pull, tombstones, optimistic conflict checks, and protection against applying older remote snapshots.
- HTTPS-only public API URL policy in the client; credentials in platform secure storage.
- CI workflow added for Flutter analysis/tests and Python backend tests (workflow has not yet run in this environment).

## Known production blockers

1. Deploy the API behind TLS with real PostgreSQL, generated secrets, explicit trusted hosts/CORS and reverse-proxy rate limits.
2. Add email verification and password reset before public registration.
3. Add authenticated account export/deletion and user-facing consent controls.
4. Add authenticated administrator/editor roles; local review labels are not authorization.
5. Define sync-log retention/compaction with per-device acknowledgements before deleting change history.
6. Add encrypted backups, restore tests, metrics, alerting and abuse monitoring.
7. Commit resolved Flutter dependency lockfile; run Flutter analyze/tests and all target builds.
8. Test token refresh/logout, sync conflict recovery, offline/online transitions and account switching on Android/iOS/Web devices.

**Release assessment:** Build 10 backend reference implementation and structural checks are complete. It is not a hosted service and is not yet release-certified or production-ready.
