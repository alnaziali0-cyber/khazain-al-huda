# Khazaen Al-Huda — Build 14 QA Report

**Application:** `1.0.0+14`  
**Flutter pin:** `3.50.1` / Dart `3.14.0`  
**Backend package/API:** `1.2.0`  
**SQLite schema:** `v9` (unchanged)  
**Alembic head:** `0003_editorial_content_delivery` (unchanged)

## Build 14 scope

- Added Settings → Diagnostics page.
- Added local SQLite `quick_check(1)` and `foreign_key_check` inspection.
- Added aggregate-only counts for approved/pending passages, books and audio tracks, downloaded audio, pending sync operations and the content delivery cursor.
- Added a technical report copy action that deliberately omits content text, account identifiers, credentials and local filesystem paths.
- Added database unit tests for empty-database health and count changes after editorial approval.
- Added a widget test for the diagnostics page with an offline/unconfigured API.
- Added `docs/RELEASE_MANIFEST.json` as the shared source for app, Flutter, backend API, Alembic and SQLite versions.
- Extended preflight with local Dart import resolution, duplicate GoRouter path detection, AppIcons/AppColors reference validation and diagnostics navigation wiring.

## Executed in this archive-generation environment

| Check | Result |
|---|---|
| Backend pytest (`cd backend && python -m pytest -q`) | **33 passed** |
| Tooling tests (`python -m unittest discover -s tooling/tests -v`) | **9 passed** |
| Python compilation (`compileall` over backend app, Alembic, tests and scripts) | **PASS** |
| OpenAPI snapshot verification (`python scripts/export_openapi.py --check`) | **PASS** — API `1.2.0`, 31 paths |
| Source preflight | **10 passed, 2 warnings, 0 failed** |
| Dart source audit | **PASS** — 92 Dart files, 30 unique routes, 41 icon references and 14 color references resolved |
| Alembic migration graph | **PASS** — 3 linear revisions, expected head |
| Secret/local-data archive scan | **PASS** — no `.env`, signing key or local database files found |
| ZIP integrity | **PASS** |

## Not executed locally

- Dart formatting, `flutter analyze`, `flutter test` (including the new diagnostics DB/widget tests), and target platform compilation — Flutter/Dart SDK are not installed in this environment.
- PostgreSQL 17 integration, Docker image build/run and backup/restore drills — PostgreSQL and Docker are not installed here.
- Ruff, Bandit and pip-audit — configured in CI but unavailable in the local environment.
- SMTP delivery, HTTPS proxy, app signing, App Store / Play Store validation and physical-device behavior — require external infrastructure and devices.

## Preflight warnings

1. `pubspec.lock` is not included. Generate it with the pinned Flutter SDK and commit it after successful `flutter pub get`.
2. Generated native runner directories are not included in the source archive. The documented Flutter creation and `tooling/prepare_platforms.py` steps must run before platform builds.

## Release interpretation

Build 14 is a source archive with a local diagnostics feature and stronger source consistency checks. The diagnostics test source is included but has not been executed without Flutter. This build is not a signed APK/AAB/IPA, a deployed backend, a PostgreSQL certification, or a production release approval. Run the full CI workflow and target-device checklist before distribution.
