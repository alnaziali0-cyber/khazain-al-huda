# Integration Status — Build 14

| Module | Current state | Remaining work / release blocker |
|---|---|---|
| App shell / RTL / themes | Native Stitch palette and six-destination navigation integrated; selected state is route-aware | Physical-device, accessibility and responsive QA; non-Quran secondary screens retain their existing UI where no Stitch export was supplied |
| Brand assets / icon registry | Implemented; wallpaper destination added to shared icon registry | Optical-size review on Android/iOS launchers |
| Favorites | Existing local favorite store and bookmark repositories preserved; native filter/management UI migrated | Unified SQLite favorite store only if cross-device sync/search is required |
| Tasbih counter | Local lightweight persistence | Optional haptics and configurable sets |
| SQLite local database | Schema v9; additive v1→v2→v3→v4→v5→v6→v7→v8→v9 migrations | Run Flutter tests on Android/iOS/desktop/web; test backup/restore and failure recovery |
| General content importer | Validation + atomic pending-review import | File picker, source verification and independent rights verification |
| Library book importer | Bounded JSON book/chapter packages, atomic write, source/rights metadata, pending state | EPUB/PDF extraction, licensed corpus acquisition and independent rights check |
| General editorial review | Local approve/reject + transactional audit; separate Build 11 authenticated remote editorial workflow | Bridge approved remote content into type-specific local records; independent source/rights and scholarly verification |
| Library editorial review | Local book-level approve/reject, chapter preview, review event history | Server-side accounts/roles and independent review controls |
| Library catalogue / reader | Approved-only book/chapter search, book detail, chapter reader, resume state and bookmarks | FTS5/Arabic token index, pagination, reading preferences and verified corpus |
| Quran engine | Approved-only catalogue, reader, bookmarks and reading-position persistence; completeness checks and duplicate-surah quarantine | Authoritative Quran data bundle; orthography/diacritics/ayah proofing; tafsir and licensed audio |
| Duas / ziyarat | Build 07 approved-only catalogues, indexed category search, weekday and occasion metadata, reader, favorites and review gating | Verified corpus, exact edition/source/page and independent rights review |
| Prayer times | Local astronomical calculation engine; Jafari/Tehran/MWL/Karachi/Umm al-Qura/Egyptian presets; IANA timezone conversion; foreground location + manual coordinates; per-event minute adjustment | Compare against a trusted local timetable, confirm juristic conventions, add notification scheduler and test real-device location accuracy; screen refreshes next-prayer state at minute boundaries and on app resume |
| Qibla | Coordinate bearing + true-north live compass on Android/iOS/Web; calibration and no-sensor states | Validate on representative physical devices; desktop has numeric bearing only; verify compass package maturity and heading accuracy |
| Hijri calendar | Civil/tabular conversion with explicit limitation notice and ±2-day manual correction | Adopt authoritative local calendar feed/policy if official month-start display is required |
| Wallpapers | Native preview-only Stitch gallery; remote preview URLs have graceful unavailable states | Supply stable, licensed source image files and add an explicit download/cache lifecycle before advertising wallpaper downloads |
| Audio | Build 09 player/catalogue: approved-only source records, queue/seek/manual shuffle/repeat, persisted progress/current queue item, local review queue, cancellable native/desktop downloads with progress and favorites | No licensed provider or real tracks bundled; validate Android/iOS background capabilities, Web CORS/autoplay, Windows/Linux native playback, Linux MPRIS, codec support, interruption/headset/notification behavior on physical targets; reviewer labels remain local-only |
| Backend and account lifecycle | Build 11–12: FastAPI account/sync backend, email verification and password reset, export/deletion, user/editor/admin RBAC, authenticated editorial API, audit log, database-backed HMAC rate limits, opt-in personal sync and typed approved-content delivery into local SQLite | Production SMTP/TLS/proxy configuration, PostgreSQL concurrency/load tests, MFA/step-up admin protection, backup/restore, event retention design and device QA; remote editorial catalogue is now integrated through the Build 12 typed delivery adapters, but live publisher operation and verified corpus remain outstanding |

## Build 14 UI migration note

- This UI migration does not change the SQLite schema, local content records, imported religious text or user bookmark storage. The exported Quran HTML sample is incomplete (18 verse strings for a 40-verse surah) and is not used as canonical content. Quran recitation playback is not surfaced in the reader until an approved surah-to-audio-track mapping is available.
- The seven supplied HTML exports are design sources only; their HTML/JavaScript is not loaded by the app. Native Flutter screens are used for the supplied destinations, and features absent from the codebase are not represented by fake controls.

## Data integrity rules

- Imported content must provide source metadata and a declared rights pathway with HTTPS evidence.
- All imported rows remain `pending_review` until a human review decision is recorded.
- Quran approval also requires structurally valid surah/ayah metadata; this does not authenticate Quran text.
- Public content and library queries expose approved rows only. Chapter queries join the parent approved book.
- Book imports and review decisions are transactional. A failed chapter insert rolls back the entire package.
- Book chapter numbering is validated as sequential from 1; page references are positive and page ranges cannot be inverted.
- User input is parameterized in SQL queries and LIKE metacharacters are escaped.
- Local reviewer labels are not proof of identity or permission; production editorial roles require authenticated backend authorization.


## Build 07 devotional rules

- Public dua and ziyarat catalogues expose approved records only and require a non-null category key.
- Dua category keys: `daily`, `morning_evening`, `prayer_taqibat`, `munajat`, `occasions`, `general`.
- Ziyarat category keys: `ahl_albayt`, `weekdays`, `occasions`, `shrines`, `general`.
- `occasions` requires a safe `occasionKey`.
- Ziyarat `weekdays` requires `weekdayIndex` using Saturday=1 through Friday=7; other categories and dua records cannot use this field.
- Editorial approval validates classification structure, not authenticity of the narration, text variant, attribution, or legal rights.
- Existing approved devotional rows are returned to the pending queue during the v4 migration; they must pass the new classification review before being visible again.


## Build 08 time and location rules

- Prayer calculations are based on the selected user coordinates and explicit IANA time-zone ID. Do not convert UTC prayer instants with `DateTime.toLocal()` when the selected location may differ from the handset time zone.
- The device time zone is detected where the platform plugin provides an IANA ID; manual location entry accepts a validated IANA identifier. Ambiguous abbreviations are rejected.
- Location acquisition is foreground-only. No background location permission or background tracking is configured.
- True compass is available on Android/iOS/Web; browser use requires HTTPS and iOS Safari sensor permission must be requested from a user gesture. Desktop platforms use numeric Qibla bearing only.
- The Hijri date is an arithmetic civil/tabular estimate, not a moon-sighting or religious-authority calendar.
- Build 08 does not change SQLite schema v4; prayer configuration is stored in small local preferences.


## Build 09 audio rules

- Audio manifest imports require unique IDs, allowed categories, HTTPS stream/artwork URLs, bounded duration and source/rights evidence; imports always start as `pending_review`.
- Approval is a human editorial decision with a reviewer label and note; the local audit is not authenticated identity, role control, or proof that the supplied rights claim is true.
- Public audio search, download and queue APIs return approved tracks only.
- Downloads are disabled on Web; native/desktop downloads require HTTPS, have a 500 MiB cap, validate media MIME type and SHA-256 when supplied, and are atomically finalized from a temporary file.
- SQLite v6 stores audio metadata, review events, download state, playback progress and queue selection. Migration from Build 08 schema v4 creates the audio tables and adds `is_current`; a v5 database gets the additive queue-selection column only.
- Android/iOS background media controls require platform runner changes documented in `docs/platform/AUDIO_BACKGROUND_PLAYBACK.md`; they cannot be claimed enabled until the generated native projects are configured and device-tested.
- Windows/Linux use the media_kit backend; Linux MPRIS requires a supported desktop environment. Windows uses in-app controls in this release.
- No copyrighted recordings are bundled, and no audio provider is configured by default.


## Build 10 account and synchronization rules

- Sync is manual/user-initiated; no hidden background synchronization is configured.
- First upload prompts for consent and prepares only local favorites, reading bookmarks, Quran/library reading progress and the single Tasbih counter.
- Quran/dua/ziyarat/book text, imported corpora, audio files, location, prayer settings and other private content are not sent to this API.
- Access tokens are short-lived; refresh tokens rotate on every refresh and the server stores only a SHA-256 token hash. Reuse of a previous refresh token revokes that session.
- Local sync queue is bound to one account. Changing accounts requires a confirmation that clears the queued changes and version/cursor metadata before seeding local data for the new account.
- Push requests are idempotent by UUID operation ID. Each record uses optimistic `base_version`; conflicts normally resolve to the server snapshot. A server snapshot older than a device-known version is preserved as an unresolved pending operation and is not retried in an infinite loop. The device ignores stale pull events and persists the cursor after each applied change.
- Supported entities are `favorite`, `reading_progress`, `reading_bookmark`, and `tasbih_state` only. Server payloads are size-limited and validated, including internal-only favorite routes and record-key consistency.
- Backend API tests and a SQLite Alembic migration smoke test were executed in the build environment. A GitHub Actions workflow is included for Flutter analyzer/tests and Python backend tests. Flutter `dart analyze`, `flutter test`, native builds, secure storage migration and device-level sync/interruption QA remain unexecuted locally because the Flutter SDK is unavailable.

## Build 11 account, editorial and proxy rules

- Email verification/password reset action tokens are single-use, expiring and stored as hashes. Password reset revokes active sessions.
- Account export is allowlist-based; account deletion requires current password and explicit confirmation and is blocked for the last active administrator.
- `user`, `editor`, `admin` roles are enforced by backend dependencies, not Flutter navigation. Admin bootstrap is performed only through trusted local CLI access.
- Editors can create/update their own draft/rejected content and submit it. A different administrator must approve or reject it.
- Editorial updates require `expected_version`; stale updates return HTTP 409 to prevent lost writes.
- Admin/editorial actions emit server audit events. Rights/source metadata is required for publication but remains a claim that must be independently checked. Build 12 adds a public, cursor-based delivery feed and atomic typed local upserts for Quran, dua, ziyarat, library, audio, dhikr/tasbih and article records. Withdrawn publications are hidden from approved-only readers; user bookmarks are retained. Audio asset updates/withdrawals invalidate stale local download state and queue app-owned file deletion.
- Authentication rate-limit keys are HMACs. Forwarded IPs are trusted only from peers inside exact `TRUSTED_PROXY_CIDRS` ranges; the reverse proxy must sanitize/append forwarding headers correctly.
- Build 11 tests: 22 backend tests passed; Build 12 expands this suite to 31 backend tests. Python compile and fresh SQLite migrations passed. Flutter SDK, PostgreSQL service, Docker, live SMTP and physical devices were not available for this validation run.

## Build 11 production release blockers

- Use verified SMTP, unique server secrets, production HTTPS CORS/hosts and exact proxy source ranges.
- Run integration and multi-process concurrency tests on the target PostgreSQL version.
- Add MFA/step-up authentication for admin operations and conduct independent security review.
- Complete backup encryption/restore drills, observability, operational alerts and sync-change retention/compaction design.
- Run Flutter analyzer/tests, Android/iOS/desktop builds and real-device validation.
- Confirm source editions, content authenticity and rights independently before editorial publication.


## Build 12 editorial delivery integration

- Public read-only endpoints expose immutable publication snapshots and withdrawal tombstones with a monotonic delivery cursor. Delivery pages are limited to five events; clients cap a user-initiated run at 20 pages.
- Flutter fetches the public feed without account credentials. It sends no personal sync rows, location or reading history as part of content delivery.
- The client verifies canonical JSON SHA-256, event envelope identity, ordered cursor progression, bounded payload size, source metadata and content-type-specific structures before writing.
- Each SQLite page and its delivery cursor are committed in one transaction. Remote ID, content version and checksum protect against replay, changed-checksum same-version records and stale versions.
- Typed local targets: Quran/dua/ziyarat/article/dhikr in `content_entries`; library in `library_books` and `library_chapters`; audio in `audio_tracks`.
- A withdrawn item is marked rejected locally so approved-only readers stop showing it. Reading bookmarks are intentionally not deleted.
- The server emits safe source fields under `payload.source_metadata.source`; the app unwraps this contract and maps snake_case bibliographic fields to `SourceReference`, covered by a regression test.
- A structurally valid publication is not proof of textual authenticity, attribution or rights ownership. Keep human review and independent verification as release gates.
- The client negotiates the advertised page limit (maximum five), checks `has_more` against page/server cursors, and expands its current target cursor if new publications appear during pagination. Status/contract failures do not advance the SQLite cursor.
- Flutter analyzer, widget/unit tests and platform builds must still be run with a real Flutter SDK; the SDK was unavailable in this build environment.

- Audio delivery updates compare the currently downloaded track source inside the same SQLite transaction before a download can be marked complete. A changed stream URL or expected checksum removes the old download record, resets its playback position and queues its old local/temporary file path for deletion; withdrawal also removes the track from the persisted queue. Cleanup accepts only paths inside the app-owned audio directory and retains failed tasks for retry.

- Build 12 additional validation: 31 backend tests passed; Python modules compiled; Alembic upgraded a fresh SQLite database to `0003_editorial_content_delivery`; OpenAPI generated at API version 1.2.0. The source-metadata envelope mismatch, page negotiation, moving-cursor race and 5 MiB UTF-8 payload guard have regression coverage.


## Build 13 release engineering

- Flutter stable is pinned to 3.50.1 / Dart 3.14.0 in `pubspec.yaml` and `.fvmrc`.
- GitHub Actions is configured for formatting, Flutter analysis/tests, Web compilation, Android/iOS/macOS/Windows/Linux release compilation, backend lint/security checks, PostgreSQL 17 migrations/runtime smoke and source preflight.
- A single generated Flutter lockfile is passed from the quality job to all platform build jobs within that workflow run. The archive does not yet contain a committed `pubspec.lock`; generate and commit it before production release.
- `tooling/prepare_platforms.py` applies Android foreground-only location/media-service settings and iOS When-In-Use/audio settings after platform runners are generated. The native runner folders are not included in the source ZIP.
- Release-preflight unit tests check app/SDK versions, backend/OpenAPI version alignment, a single Alembic head, required engineering files and exclusion of actual environment secrets/signing keys/local databases.
- Build 13 does not change the API schema (still 1.2.0) or local SQLite schema (v9). It adds release validation and target-platform configuration tooling.
- Source-level/backend checks are reported in `QA_REPORT_BUILD_13.md`. Flutter target builds, PostgreSQL, Docker, SMTP, dependency audits, native signing and physical-device tests still require the configured CI runners or a staging environment.


## Build 14 — Local diagnostics and source validation

- Added a Settings diagnostics page for privacy-safe local SQLite health checks and aggregate content/sync/download counts.
- Added copyable support diagnostics without content text, account identifiers, credentials or local paths.
- Added a release manifest and automated preflight for app/SDK/API/database version agreement, local Dart imports, route uniqueness, icon/color references and diagnostics navigation.
- Source QA currently reports 10 passed checks and two disclosed warnings: no committed Flutter dependency lockfile and no generated runner folders in the source archive.
- Backend and tooling tests were run in the archive environment; Flutter/Dart, PostgreSQL, Docker, signing and physical-device checks still require the CI/target environment.
