# Build 14 — System Validation & Release Checklist

## Source integrity
- [x] App, Flutter, backend API, Alembic and SQLite versions are declared in `docs/RELEASE_MANIFEST.json`.
- [x] Preflight compares source versions against the release manifest.
- [x] Preflight verifies relative/package-local Dart imports.
- [x] Preflight rejects duplicate GoRouter paths.
- [x] Preflight verifies `AppIcons` and `AppColors` references.
- [x] Preflight scans the source archive for secrets, signing keys and local database files.
- [x] Preflight records missing lockfile and generated native runners as warnings.

## App diagnostics
- [x] Settings → Diagnostics route is registered.
- [x] Local SQLite `quick_check` runs read-only.
- [x] Foreign-key violations are counted.
- [x] Content, library, audio, download and sync queue metrics are aggregate-only.
- [x] Technical report does not include content body, user ID, account email, credentials or local file paths.
- [x] Database diagnostics unit test is included.

## Locally executed checks in this build environment
- [x] Backend pytest suite: 33 tests passed.
- [x] Tooling unit suite: 9 tests passed, including Build 14 source-audit regression tests.
- [x] Python compileall.
- [x] SQLite migration graph check.
- [x] OpenAPI snapshot consistency.
- [x] Source archive integrity and excluded-file scan.

## Required before production release
- [ ] Run `dart format --output=none --set-exit-if-changed lib test` using Flutter 3.50.1.
- [ ] Run `flutter analyze` and `flutter test` (including the new database diagnostics test).
- [ ] Commit the generated `pubspec.lock`.
- [ ] Run Web, Android APK/AAB, iOS, macOS, Windows and Linux CI builds.
- [ ] Run PostgreSQL 17 migrations and `backend/scripts/postgres_smoke.py`.
- [ ] Run Ruff, Bandit and pip-audit in CI.
- [ ] Validate location, audio background, secure storage, database WASM and offline behavior on physical devices/browsers.
- [ ] Validate backup/restore, privacy, account deletion and production SMTP/HTTPS infrastructure.
- [ ] Complete independent religious text provenance, edition, licensing and scholarly review.
- [ ] Sign release artifacts only in protected CI with private signing infrastructure.

Build 14 is a source archive and a local diagnostics feature release. It is not a signed binary, deployed backend, or release certification.
