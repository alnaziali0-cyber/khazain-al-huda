# Khazaen Al-Huda — Build 12 QA Report

**App version:** `1.0.0+12`  
**Backend API version:** `1.2.0`  
**Local SQLite schema:** `v9`  
**Backend Alembic head:** `0003_editorial_content_delivery`

## Scope

Build 12 integrates the server's approved editorial publication feed with the existing typed local SQLite repositories. It includes publication snapshots, withdrawal tombstones, checksum validation, bounded cursor pagination, typed adapters, and audio-download invalidation/cleanup.

## Build 12 changes

- The Flutter source parser consumes the actual server shape `payload.source_metadata.source` and maps snake_case bibliography fields to `SourceReference`. A regression test checks source title, author, edition and source URL.
- The client negotiates the server page limit (1–5) and rejects malformed status metadata.
- Each page validates `has_more == (next_cursor < server_cursor)`; contract/checksum failures do not advance the cursor.
- If the publication stream grows while paging, the client follows the newest `server_cursor` returned by each page rather than stopping at the initial status snapshot.
- Server and client measure canonical JSON as UTF-8 bytes and enforce a maximum 5 MiB publication event.
- Audio URL/checksum changes invalidate the old download and playback state transactionally, queue the old app-owned file path for cleanup, and use source compare-and-set before an in-flight download can be finalized.
- Cleanup only deletes normalized paths below the app-owned audio directory; failed deletions remain queued for retry.

## Executed validation

| Check | Result |
|---|---|
| Python backend tests | **31 passed** |
| Python source compilation (`app`, Alembic versions) | **PASS** |
| Fresh SQLite Alembic upgrade | **PASS** — reached `0003_editorial_content_delivery` |
| OpenAPI generation | **PASS** — API `1.2.0`, 31 paths, 33 operations, 33 schemas |
| Delivery endpoint presence in OpenAPI | **PASS** — status and changes endpoints present |
| Dart relative import scan | **PASS** — 89 Dart files (75 lib + 14 tests), no missing relative imports |
| GoRouter declaration scan | **PASS** — 24 route declarations, all unique |
| YAML manifests | **PASS** — `pubspec.yaml`, `analysis_options.yaml`, `backend/docker-compose.yml` parsed |
| OpenAPI JSON parse | **PASS** |
| Archive integrity and content exclusions | **PASS** — checked after ZIP generation |

## Not executed in this environment

- `dart format`, `dart analyze`, `flutter test`, APK/IPA builds, desktop builds and Web/WASM runtime tests — Flutter and Dart SDK are not installed in the build environment.
- PostgreSQL integration/concurrency, Docker Compose deployment, SMTP delivery, HTTPS reverse-proxy validation and real-device audio download/cleanup — these require external services or target devices.
- The Flutter test suite includes regression tests for nested source metadata, page-limit negotiation, inconsistent continuation flags, a growing server cursor, typed publication updates, withdrawals, bookmarks and stale audio assets; those client tests were not executed here because the Flutter SDK is absent.

## Release boundary

This is a source/build archive, not a deployed backend or release-certified binary. Before production release, run the Flutter CI workflow on a compatible pinned Flutter/Dart toolchain, run PostgreSQL integration tests, and validate source authenticity and rights independently. No Quran, devotional, library or audio corpus is represented as verified merely because it passes structural/API validation.
