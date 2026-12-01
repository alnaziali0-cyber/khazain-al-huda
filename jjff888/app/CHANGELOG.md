# Changelog

## Build 14 — Native Google Stitch UI migration
- Migrated the seven supplied Stitch screen references into native Flutter Home, Quran catalogue/reader styling, Sections, Favorites, Settings and Wallpaper preview screens; no WebView or screenshot-based screens were introduced.
- Applied the Stitch green, muted-gold, pearl and dark palette through centralized Material 3 theme tokens while retaining legacy semantic color identifiers.
- Reworked the six-destination bottom navigation and kept route selection correct; non-navigation Quran routes no longer show a misleading active destination.
- Connected redesigned screens to existing Quran, Hijri, prayer, favorites, audio bookmarks, library bookmarks, Qibla, Tasbih, content import/update, sync and diagnostics services.
- Added explicit empty/error handling for unavailable Stitch wallpaper preview resources and omitted download controls because source image binaries and rights metadata were not supplied.
- Excluded HTML-only controls for features without working services instead of adding placeholder routes or no-op buttons.
- Executed release preflight (10 passed, 2 warnings, 0 failed) and Python backend/tooling tests (42 passed). Flutter/Dart format, analysis and build remain external validation gates because the SDK is unavailable in this environment.

## Build 14 — Local diagnostics and full-system validation
- Added a privacy-safe in-app diagnostics screen reachable from Settings.
- Added SQLite `quick_check` and foreign-key validation with aggregate-only content, download, sync-outbox and delivery-cursor counts.
- Added a copyable technical report that excludes religious text, account identifiers, credentials and local file paths.
- Added a single release manifest and made source preflight compare app, Flutter, API, Alembic and SQLite versions against it.
- Extended source QA to verify Dart relative/package-local imports, GoRouter path uniqueness, and AppIcons/AppColors references.
- Added database diagnostics tests and release-preflight regression tests.
- Kept external validation gates explicit: Flutter/Dart SDK, native toolchains, PostgreSQL, Docker, SMTP, signing and physical-device testing still require CI or target infrastructure.


## 1.0.0+3 — Build 03
- Added SharedPreferencesAsync-backed storage abstraction for light local state.
- Persisted theme selection, favorites and Tasbih counter.
- Added Tasbih screen and links from Home and Sections.
- Added favorite actions to Dua, Ziyarat, Library and Audio catalog entries.
- Added source-citation and rights metadata domain model.
- Added architecture, content governance, integration status and QA documentation.
- Added widget and unit tests for startup, favorites, theme, Tasbih and source metadata.

## 1.0.0+4 — Build 04
- Added SQLite schema v1 for source references, imported content, bookmarks and reading progress.
- Added Android/iOS/macOS native, Windows/Linux FFI and Web/WASM database-factory setup.
- Added a bounded JSON content importer with validation and atomic transactions.
- Imported passages always enter the editorial review queue; approved-only library search and reader were added.
- Added database unit tests and expanded architecture/content-governance documentation.


## 1.0.0+5 — Build 05
- Migrated SQLite schema from v1 to v2 while retaining existing user data.
- Added a local content-review queue with approve/reject decisions and an audit trail.
- Added strict structural validation for imported Quran surah and ayah metadata.
- Added approved-only Quran catalogue and source-attributed reader.
- Added save/resume reading position and ayah bookmarks.
- Added migration, review workflow, parser and repository tests.
- Added catalogue completeness reporting and duplicate-surah quarantine, including direct-reader link checks.
- Documented the Quran import contract and verification requirements.


## 1.0.0+6 — Build 06
- Added SQLite schema v3 for books, chapters and library review events.
- Added a validated JSON book importer with source/rights evidence requirements.
- Added approved-only book catalogue, chapter search, book detail and chapter reader.
- Added local chapter bookmarks and reading progress for library books.
- Extended the Favorites screen to show saved library chapters.
- Added a library-specific editorial queue with full chapter preview and local audit decisions.
- Preserved earlier approved `book_excerpt` records in the library UI.

## 1.0.0+7 — Build 07
- Added the dedicated Dua & Ziyarat catalogue engine.
- Added schema v4 classification fields and indexes.
- Added metadata validation at editorial approval.
- Added source-aware search, category filters, weekday selection and content favorites.
- Updated JSON import guidance and editorial review metadata display.


## 1.0.0+8 — Build 08
- Added IANA time-zone IDs to prayer settings and converted astronomical UTC instants into the selected location's time zone.
- Added device time-zone detection and validated manual IANA zone entry.
- Added Adhan-based prayer calculations with Jafari, Tehran, MWL, Karachi, Umm al-Qura and Egyptian presets.
- Added validated foreground location access and manual coordinates.
- Added true-north Qibla compass integration with WMM2025 declination and calibration/availability states.
- Added civil/tabular Hijri date rendering and ±2-day user correction.
- Added unit tests for timezone conversion, prayer settings, prayer calculations, Qibla bearing and Hijri calendar boundaries.
- Added platform setup notes for Android, iOS and HTTPS web deployments.
- Added minute-boundary and app-resume refresh to the prayer schedule screen.
- Prevented the live Qibla arrow from using uncorrected magnetic-only samples.
- Updated `intl` to `^0.20.3` for Flutter 3.47+ localization compatibility.


## 1.0.0+9 — Build 09
- Added the dedicated audio catalogue with approved-only tracks, search and category filters.
- Integrated a single app-wide just_audio player wrapped by audio_service for background/media-session controls on supported platforms.
- Added seek, play/pause, previous/next, shuffle, repeat and queue selection.
- Persisted playback progress and the current queue item in SQLite schema v6.
- Added an audio manifest importer with HTTPS, category, duration, source and rights-evidence validation; all imports remain pending review.
- Added a local review queue with human reviewer name, decision note and an audit event.
- Added native/desktop audio downloads with cancellation, bounded size, MIME validation, SHA-256 checks and atomic file finalization. Web download actions are disabled.
- Added audio bookmarks to the general Favorites page.
- Added Windows/Linux media_kit playback backend and Linux MPRIS integration packages.
- Added platform background audio setup notes, manifest schema, integration status and audio-engine QA tests.
- No real recordings or third-party audio catalogues are bundled.


## 1.0.0+10 — Build 10
- Added a FastAPI account and personal-data sync backend with PostgreSQL/SQLAlchemy, Alembic migrations and Docker Compose.
- Added scrypt password hashing, HS256 short-lived access tokens, opaque rotating refresh tokens, refresh-token reuse detection and per-device session revocation.
- Added strict production settings validation, trusted-host enforcement, explicit HTTPS CORS origins, security headers and a reverse-proxy rate-limit example.
- Added user-isolated sync records, idempotent operation replay, optimistic concurrency conflicts, per-user cursors and paginated change feeds.
- Added Flutter secure credential storage, HTTPS API base-URL validation and serialized token refresh.
- Added SQLite schema v7 outbox, record-version and cursor tables; reading bookmarks/progress enqueue atomically with local writes.
- Added first-sync upload consent and initial seeding for local favorites, bookmarks, reading progress and Tasbih state.
- Added explicit account re-binding warning, server-revocation result on logout and privacy disclosure for non-synced religious/audio content.
- Added stale-event protection, strict local remote-payload checks and backend API tests for user isolation, pagination and data validation.
- Added account/API deployment, privacy and integration documentation.


## 1.0.0+11 — Build 11
- Added email verification and password reset using hashed single-use expiring action tokens.
- Added account export and password-confirmed account deletion with explicit server-side cleanup.
- Added admin/editor/user roles, user status controls, audit events and a local administrator bootstrap CLI.
- Protected the last active administrator from demotion, deactivation and account deletion.
- Added remote editorial management with expected-version conflict detection, independent approval and source/rights metadata checks.
- Added atomic HMAC-keyed database rate limits and trusted-proxy-aware client identity resolution.
- Added Flutter account recovery, email verification, export/deletion and admin/editor console flows.
- Added backend lifecycle, role, concurrency, proxy and rate-limit tests plus Build 11 security/QA documentation.


## 1.0.0+12 — Build 12
- Added immutable editorial publication snapshots and withdrawal tombstones to the backend delivery feed.
- Added bounded cursor-paginated public delivery endpoints with SHA-256 checksums and allowlisted source/content metadata.
- Added a user-confirmed Content Updates screen and typed Flutter delivery service.
- Added atomic SQLite publication upserts for Quran, dua, ziyarat, library, audio, dhikr/tasbih and article records.
- Added remote content ID/version/hash tracking, stale-event protection and a persistent delivery cursor.
- Added source, rights-evidence, checksum, payload-size, chapter and typed metadata validation on device.
- Added publication/update/withdrawal integration tests and Build 12 delivery documentation.
- Bumped local SQLite schema to v9 and added a retryable cleanup queue for cached audio invalidated by publication updates or withdrawals.
- Persisted in-progress download temporary paths, added source compare-and-set checks at completion, and prevented stale downloads from being marked as current after an editorial update.
- Added safe app-directory-only cleanup and tests for download invalidation, bookmark/queue handling and withdrawn audio.
- Fixed source metadata contract mapping (`source_metadata.source` and snake_case fields) with regression tests.
- Negotiated feed page limits, validated page continuation flags, and followed a publication cursor that grows while paging.
- Added canonical UTF-8 size checks and server-side 5 MiB publication cap for editorial delivery payloads.

## Build 13 — Full System QA & Release Engineering

- Pinned the Flutter stable toolchain to `3.50.1` in `pubspec.yaml` and `.fvmrc`.
- Reworked CI into format/analyze/test, Web build, per-platform release compile, Python quality/security, PostgreSQL integration and release-preflight jobs.
- CI now resolves one Flutter lockfile per workflow run and reuses it for all target-platform builds; the generated lockfile is uploaded as QA evidence.
- Added repeatable Android/iOS native-runner preparation for foreground-only location permission, media playback service/receiver, notification resources, secure-storage minSdk and iOS background-audio declaration.
- Added native-preparation and release-preflight unit tests.
- Added PostgreSQL 17 migration/runtime smoke validation for migrations, health endpoints, JSON/Unicode round-trips, uniqueness constraints and user-data cascade deletion.
- Added Ruff, Bandit and pip-audit gates for the backend, plus a checked-in OpenAPI 1.2.0 contract snapshot.
- Added release checklist, security policy and source-archive preflight tooling.
- Backend package metadata now matches API version `1.2.0`; no backend API schema change was introduced in Build 13.

Release limitations: `pubspec.lock` is not included because Flutter/Dart SDK was unavailable in the archive-generation environment. GitHub Actions generates a lockfile for each run and shares it among that run's target builds; commit the generated lockfile before a production release. Generated native runner folders are intentionally not embedded in the source ZIP; use `flutter create` followed by `python tooling/prepare_platforms.py --platform all`.
