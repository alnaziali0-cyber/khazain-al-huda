# خزائن الهدى | Khazaen Al-Huda

Arabic-first Flutter foundation with the supplied brand mark integrated into the app shell and launcher icon pipeline.

## Brand direction
- Primary: deep logo navy `#032550`
- Accent: logo gold `#CE9333`
- Light surface: warm pearl `#F8F6EF`
- Dark surface: deep blue-charcoal
- Layout: Arabic RTL, Material 3, mobile-first and responsive

## Icon system
The project uses Google's official Material Symbols via `material_symbols_icons` (Apache-2.0). Icons are scalable vector font glyphs and are centrally registered in `lib/core/icons/app_icons.dart`. See `docs/ICON_SYSTEM.md`.

## Requirements
- Flutter stable **3.50.1** with Dart **3.14.0** (pinned in `pubspec.yaml` and `.fvmrc`).

## Run locally
```bash
# Generate platform runner folders if this checkout does not include them.
flutter create --platforms=android,ios,web,windows,macos,linux .
flutter pub get
# Required once for Web SQLite/WASM assets.
dart run sqflite_common_ffi_web:setup
dart run flutter_launcher_icons
dart format lib test
dart analyze
flutter test
flutter run
```

Launcher icon generation is configured for Android, iOS, Web, Windows and macOS. The 1024px source is also included for Linux packaging; the Linux runner/window-manager icon still needs platform-specific wiring after the Linux runner is generated.

Prayer, time-zone, Qibla and Hijri integration notes: `docs/BUILD_08_PRAYER_QIBLA_HIJRI.md`. Audio architecture and manifest: `docs/AUDIO_ENGINE_BUILD_09.md`. Native background playback setup: `docs/platform/AUDIO_BACKGROUND_PLAYBACK.md` (includes the Android monochrome notification icon and R8 keep resource).

## App identity assets
- `assets/brand/source_logo.jpg`: uploaded original logo.
- `assets/brand/khazaen_logo.png`: transparent, trimmed logo for in-app use.
- `assets/launcher/app_icon_1024.png`: full-color launcher icon source.
- `assets/launcher/adaptive_foreground.png`: Android adaptive icon foreground.

## Current implementation scope
- App entry, Arabic RTL and localized date display (Gregorian/Hijri approximation).
- Light/dark theme switching using Riverpod.
- Five-item primary bottom navigation.
- Persistent theme preference, favorites collection and Tasbih counter using SharedPreferencesAsync.
- Favorite controls in dua, ziyarat, library and audio catalog cards.
- Home screen and section catalog.
- Initial screen architecture for Quran, duas, ziyarat, library, audio, prayer, Qibla, favorites, settings and Tasbih.
- Source attribution, rights metadata and strict JSON import for religious passages.
- SQLite schema v9 with source records, content entries, reader bookmarks, reading progress, devotional classifications, library, audio catalogue, audit records, downloads, persisted audio queue state, offline sync metadata and a remote editorial delivery cursor/version map and an audio-file cleanup queue for updated or withdrawn assets.
- Ordered migration from Build 04 schema v1 to schema v2 without discarding existing local content.
- Transactional import queue; imported material is never auto-published.
- Approved-only library search and source-attributed local reader.
- Local editorial review queue with explicit approve/reject decisions and a local audit. Build 11 adds an authenticated server-side editorial workflow; Build 12 adds a user-initiated, checksum-verified feed that installs approved publications into typed local repositories.
- Quran catalogue and reader that consume only approved `quran` records matching the documented per-surah metadata schema.
- Quran ayah selection, local reading-position persistence, resume reading and ayah bookmarks.
- Prayer-time calculations with explicit calculation-method selection, location preferences and IANA time-zone conversion.
- Qibla bearing with live true-north compass on Android/iOS/Web, plus numeric fallback on unsupported desktop platforms.
- Civil/tabular Hijri date display with user-controlled day correction.
- Central icon registry and launcher-icon generation configuration.
- Build 12 typed editorial delivery for Quran, dua, ziyarat, library, audio, tasbih/dhikr and article records, with immutable versioned snapshots, SHA-256 verification, transactional local upserts and withdrawal handling. Audio asset changes invalidate stale downloads, reset playback progress and queue app-owned file cleanup.

## Not yet connected / release evidence required
This project keeps data honest: a working reader or service shell does not imply that a verified content corpus, external provider or production deployment is already connected.
- Verified Quran text, tafsir and surah metadata from an authorized publisher/provider; no Quran corpus is bundled.
- Verified Shia dua/ziyarat texts with exact edition/source/page attribution; no devotional corpus is bundled.
- Licensed audio provider and real recordings; background playback and media-session behavior require target-device validation.
- Prayer-time results require local timetable comparison and juristic review for the selected method/location. The app calculates with user-selected presets but is not an official timetable authority.
- Prayer notification scheduling and delivery validation are not implemented.
- Book packages must be independently checked against the rights holder/publisher; metadata supplied by an importer is a claim, not proof.
- Backend is a reference implementation, not a deployed service. Production HTTPS, SMTP, unique secrets, trusted-proxy configuration, PostgreSQL verification, backups, retention policy, alerting and professional security review remain deployment obligations.
- Admin operations currently use server-side role checks and audit logging; MFA/step-up authentication and an incident-response process remain required for production.
- Personal-account metadata sync remains user-initiated from Settings → Account & Sync. Public editorial content delivery is separately user-initiated from Settings → Content Updates. Background sync and push notifications are not enabled.


This ZIP contains an executable application foundation, local content engines, and a reference account/editorial backend. It is not a hosted service or release-certified app. Flutter SDK was not available in the archive-generation environment; run the verification commands above on a Flutter toolchain before release.


## Build 03 — local interaction layer
- Theme mode persists across restarts.
- Favorites can be added/removed from feature catalogs and are restored at startup.
- Tasbih counter increments, resets with confirmation, and persists locally.
- Automated tests cover app startup, favorites persistence and Tasbih state.

Run the verification suite with:
```bash
flutter pub get
dart format lib test
dart analyze
flutter test
```


## Build 04 — local content data layer
- Added SQLite schema version 1 and platform factory setup for Android/iOS/macOS, Windows/Linux and Web/WASM.
- Added source references, content records, bookmarks and reading-progress tables.
- Added transactional JSON import with record-size limits, supported content-type checks and rights evidence metadata.
- Imported content always enters `pending_review`; the public reader and search only show `approved` records.
- Added local approved-content search and a source-attributed content reader.
- Added database tests for schema operations, bookmarks, progress, import validation and transaction rollback.

Web note: sqflite Web support is experimental and requires `dart run sqflite_common_ffi_web:setup` after platform runner generation. The database setup follows the official sqflite platform matrix; see pub.dev package documentation.


## Build 05 — Quran reading engine and local editorial workflow
- Migrated the local database from schema v1 to v2; existing Build 04 content and reader state are retained.
- Added pending-content review queue, local approve/reject decisions and a review-event audit table.
- Quran approvals require structurally valid surah metadata and sequential ayah numbering; this is structural validation only, not Quran-text authentication.
- Added `QuranContentMetadata` schema validator and per-surah JSON import specification in `docs/QURAN_CONTENT_SCHEMA.md`.
- Replaced the disabled Quran search placeholder with an approved-record catalogue, surah reader, saved reading position, resume navigation and ayah bookmarks.
- Added database migration, review, Quran parser and repository test cases.

No Quran text or surah catalogue has been bundled. Import only a licensed/authorized text edition after comparing the exact Arabic orthography, diacritics, verse boundaries and numbering against the publisher's authoritative copy.


## Build 06 — Islamic library catalogue and reader
- Migrated SQLite from schema v2 to v3 without replacing the existing Quran/content tables.
- Added normalized `library_books`, `library_chapters`, and `library_review_events` tables with foreign keys, uniqueness constraints and indexes.
- Added a bounded JSON library package importer (5 MiB, up to 100 books, 500 chapters per book, 5,000 chapters total) with source and rights-evidence fields.
- Every imported book and chapter enters a pending state; approval or rejection is recorded in a local review-event table.
- Reviewers can open and inspect the full chapter text and bibliographic/rights metadata before deciding.
- Added approved-only library search across book title, author, source title, category, chapter title and chapter body.
- Added book detail pages, chapter reader, previous/next navigation, reading-position persistence and chapter bookmarks.
- Library chapter bookmarks are surfaced in the Favorites tab and reopen the exact saved chapter.
- Older approved `book_excerpt` records remain available in a separate library section for backwards compatibility.

Build 06 still has no bundled books. The import form uses a structural JSON contract; content must be licensed/authorized, checked against the intended edition and manually reviewed before approval. Rights metadata supplied by an importer is a claim, not independent proof. The local review screen is not an authenticated multi-user administrator system.


## Build 07 — Dua & Ziyarat Engine
- Dedicated approved-only catalogues for duas and ziyarat.
- Category filters and keyword search across titles and content.
- Weekday ziyarat filter with fixed convention (Saturday=1 through Friday=7).
- Occasion key and sequence metadata.
- Content bookmarks through the existing favorites store.
- Database schema v4 migration adds indexed devotional classification fields.
- Approval now requires valid devotional classification metadata.
- No religious corpus is bundled; only reviewed and approved imported content appears.

See `docs/DEVOTIONAL_CONTENT_SCHEMA.md` and `docs/QA_REPORT_BUILD_07.md`.



Import templates: `docs/templates/dua_import_template.json` and `docs/templates/ziyarat_import_template.json`.


## Build 08 — Prayer, Qibla and Hijri services
- Added explicit IANA time-zone persistence; astronomical UTC results are converted into the selected location's zone, not blindly into the phone zone.
- Added device time-zone detection where the platform plugin exposes an IANA identifier, with manual IANA entry as fallback.
- Added local Jafari, Tehran, Muslim World League, Karachi, Umm al-Qura and Egyptian calculation presets with per-event minute adjustments.
- Added foreground-only device location acquisition plus manual coordinate entry; no background tracking is configured.
- Added Qibla bearing calculation and a live true-north compass with calibration, availability and unsupported-platform states.
- Added the arithmetic civil/tabular Hijri calendar with bounded ±2-day manual correction and explicit note that it is not an official moon-sighting calendar.
- Added timezone-aware prayer, settings and Hijri unit tests. These tests are included but were not run in the build environment because Dart/Flutter SDKs are unavailable.

Build 08 does not include a prayer notification scheduler, a server-side location service, or authoritative regional prayer timetable verification. The compass plugin supports Android/iOS/Web; desktop platforms show the numeric bearing without a live sensor dial. Android/iOS location permission snippets and HTTPS/Web notes are in `docs/platform/`.


## Build 09 — Audio Engine
- Added an approved-only catalogue, Arabic search and Quran/dua/ziyarat/other categories.
- Added application-wide playback using `just_audio`, `audio_service` and `audio_session`; supports queue, seek, shuffle, repeat, previous/next and progress restoration.
- Added `audio_track` bookmarks to the Favorites screen.
- Added a bounded JSON manifest import. Every imported track enters local human review; no content is published automatically.
- Added native/desktop download handling with HTTPS checks, redirect limit, 500 MiB cap, MIME validation, SHA-256 verification when provided, cancellation and atomic `.part` finalization. Web download is intentionally disabled.
- Added SQLite schema v6 migration and persisted the current queue index across restarts.
- Added Windows/Linux `just_audio_media_kit` playback and Linux MPRIS package support.
- No recordings or third-party catalogue are included; connect a licensed source only after checking streaming, caching, offline-download and redistribution permissions.

Build 09 native background playback still requires the generated runner folders to be configured as described in `docs/platform/AUDIO_BACKGROUND_PLAYBACK.md` (including copying the monochrome Android notification icon), followed by actual Android/iOS/desktop device testing. The local reviewer labels do not provide authenticated role-based administration.


## Build 10 — Account API and opt-in device synchronization
- Added secure credential storage, HTTPS API URL validation and a Dio client with single-flight token refresh.
- Added an opt-in manual sync screen, first-upload consent and explicit account re-binding.
- Added SQLite schema v7 outbox, record versions and cursor metadata; reading bookmark/progress writes enqueue in their local transaction.
- Added idempotent push, paginated pull, conflict handling and stale-event protection.
- Added a FastAPI/PostgreSQL backend baseline with scrypt password hashes, short-lived access tokens, rotating opaque refresh tokens and user-scoped sync records.
- Added Docker Compose, Alembic migrations, health probes, trusted-host/CORS checks and deployment documentation.

## Build 11 — Account lifecycle, administration and content governance
- Added email verification and password reset with hashed one-time tokens, expiry, resend protection and session revocation after password reset.
- Added account JSON export and confirmed account deletion, including server-side sync/session cleanup while preserving offline local religious content.
- Added `user` / `editor` / `admin` authorization, user activation/deactivation, role changes, administrative audit events and a secure local CLI for initial-admin bootstrap or promotion.
- Prevented deletion, deactivation or demotion of the last active administrator.
- Added remote editorial drafts, updates with optimistic `expected_version`, submission, independent administrator approval/rejection, source/rights metadata checks and approved-only public catalogue.
- Added database-backed HMAC-keyed authentication rate limiting and trusted reverse-proxy address handling via explicit `TRUSTED_PROXY_CIDRS`.
- Added account verification/recovery, export/deletion, admin console, editorial edit/review and audit UI flows.
- Added backend tests for account lifecycle, role isolation, admin bootstrap, last-admin protections, stale-editorial writes, proxy forwarding and auth rate limits.

Build 11 is a tested backend reference build, not a live production service. Backend tests and SQLite migration tests were run; Flutter analyzer/tests, native builds, PostgreSQL integration, SMTP delivery, Docker deployment, HTTPS proxy validation, backups and real-device tests were not run in the archive-generation environment. See `docs/BUILD_11_ADMIN_PRIVACY.md`, `docs/QA_REPORT_BUILD_11.md`, `backend/README.md` and `docs/PRIVACY_AND_SECURITY.md`.


## Build 12 — Typed editorial content delivery

- Backend API version is `1.2.0`; the generated contract is `docs/OPENAPI_BUILD_12.json` and the concise endpoint guide is `docs/API_CONTRACT_BUILD_12.md`.
- Added immutable server-side publication snapshots and withdrawal tombstones, exposed through a public, read-only cursor feed.
- Bounded feed pages to five publication events to constrain memory use for book packages; clients process at most 20 pages per user action.
- Added the Flutter Content Updates screen with explicit user confirmation; the feed does not upload favorites, reading history, location or account data.
- Added SHA-256 verification over canonical JSON, strict envelope/cursor/version checks and typed metadata validation before a record can be installed locally.
- Added atomic SQLite application of each feed page and its cursor, with a remote-ID/version/hash map for idempotency and stale-event protection.
- Added typed publication adapters for Quran passages, duas, ziyarat, articles, dhikr, library books/chapters and audio tracks. Withdrawals remove records from approved-only queries without destroying reading bookmarks.
- Added tests for update/withdraw handling, cursor transaction safety, checksum mismatch, typed domain storage and source attribution.

The public delivery endpoint is a reference content feed, not a deployed publisher. It delivers only content approved in the editorial workflow, but source/rights declarations still require independent human and legal review. Flutter/Dart SDK was unavailable during archive validation, so run `dart analyze` and `flutter test` on the target Flutter toolchain before release.


Build 12 uses SQLite schema v9. The additive migration adds `audio_file_cleanup_queue`; when a published audio asset changes or is withdrawn, the app removes its download state transactionally and queues the old file for safe deletion under the app-owned audio directory. An in-flight download records its temporary path and uses an expected-source compare-and-set before it can be marked complete, preventing stale bytes from being attached to a newly published track.

## Build 13 — Full System QA & Release Engineering

- Flutter stable is pinned to **3.50.1 / Dart 3.14.0** in both `pubspec.yaml` and `.fvmrc`.
- GitHub Actions now runs Dart formatting, Flutter analysis/tests, Web build, and Android/iOS/macOS/Windows/Linux release compilation on matching runners.
- One dependency lockfile is resolved by the Flutter quality job and reused for every platform compile in the same workflow run.
- Backend CI adds Ruff, Bandit, pip-audit, OpenAPI contract verification and a PostgreSQL 17 migration/runtime smoke job.
- `tooling/prepare_platforms.py` idempotently applies Android media/location and iOS location/background-audio setup after Flutter runners are generated.
- `tooling/release_preflight.py` checks app/toolchain versions, Alembic ancestry, required release assets, CI gates and accidental secrets/local databases.
- Release policy and target-device gates are in `SECURITY.md` and `docs/RELEASE_CHECKLIST_BUILD_13.md`.

### First local preparation

```bash
flutter create --platforms=android,ios,web,windows,linux,macos .
python tooling/prepare_platforms.py --platform all
flutter pub get
dart run sqflite_common_ffi_web:setup
dart run flutter_launcher_icons
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
python tooling/release_preflight.py
```

The source ZIP does not include generated platform runners or a fabricated `pubspec.lock`. The first successful Flutter 3.50.1 dependency resolution creates the lockfile; commit it before production release. CI shares its generated lockfile among all platform builds within one workflow run. Build 13 is a source archive and release pipeline configuration, not a signed binary, deployed backend or certification.


## Build 14 — Local diagnostics and full-system validation

- Added Settings → Diagnostics with privacy-safe SQLite quick-check and foreign-key integrity checks.
- Shows schema version and aggregate-only approved/pending content, book, audio, download and sync queue counts.
- Copies a safe support report without religious text, user IDs, account credentials or local filesystem paths.
- Added a version-controlled release manifest and source preflight checks for version consistency, local Dart imports, GoRouter duplicate paths, and icon/color registry references.
- Build 14 remains a source archive. Run the pinned Flutter 3.50.1 CI pipeline and platform/device gates before claiming a signed release.
