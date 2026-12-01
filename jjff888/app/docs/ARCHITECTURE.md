# Engineering Architecture

## Current application boundary

The current Flutter target is an Arabic-first, RTL, multi-platform client. The UI is organized feature-first and depends on Riverpod controllers and small domain contracts. Widgets do not access storage APIs directly.

```text
Presentation (Flutter widgets)
        |
        v
Application (Riverpod controllers/providers)
        |
        v
Domain (entities, validation rules, repository contracts)
        |
        v
Data / Infrastructure (preferences adapter, future APIs, local DB)
```

## Implemented in Build 03 and 04

- `AppPreferences` is a small abstraction over `SharedPreferencesAsync`.
- Theme, favorites and the Tasbih count are restored before the first frame.
- Favorite and Tasbih writes are serialized to avoid overlapping writes replacing newer state.
- Feature catalog cards can be added to and removed from Favorites.
- Religious content source metadata has a domain contract in `core/content/source_reference.dart`.
- Build 04 adds a single-connection SQLite owner in `core/database/khazaen_database.dart`.
- Database schema version 2 stores source references, content entries, reader bookmarks, reading progress, editorial review metadata and review audit events. An ordered v1-to-v2 migration retains Build 04 data.
- Imported passages are inserted transactionally with `review_status = pending_review`; public library queries select approved records only.
- A JSON import service validates schema version, record bounds, content type, bibliographic metadata and HTTPS rights-evidence declarations.
- The library screen searches approved records and presents source title, author and edition; the content reader loads only approved rows.
- Database factories are configured per target: native sqflite on Android/iOS/macOS, FFI on Windows/Linux, and SQLite/WASM on Web.

## Storage policy

`SharedPreferencesAsync` remains reserved for lightweight settings and small counters. Structured content, reader bookmarks and reading progress now have SQLite tables and a schema version. Large audio files remain in the file system; only their metadata and download state should later be stored in SQLite.

## Database platform notes

- Web SQLite is experimental and requires `dart run sqflite_common_ffi_web:setup` after generating the Flutter web runner.
- Windows/Linux use the application-support directory, not the process working directory.
- Keep one database connection per app process; do not open/close it for each query.
- Use bound SQL parameters for all user input. Schema changes require a version bump and an ordered migration.
- `sqflite_common_ffi` is used for desktop and database tests.

## Remote service policy

Private API client secrets must never be embedded in a Flutter binary. Providers that require confidential credentials must be called through an authenticated backend. Public read-only APIs may be accessed directly only after reviewing their current terms, rate limits, and CORS/platform constraints.

## UI policy

- Feature-first modules remain isolated.
- `AppIcons` is the single semantic icon registry.
- Colors live in `AppColors` and themes in `AppTheme`.
- RTL is applied at the application boundary; exceptions must be explicitly localized.
- Loading, empty, error and permission-denied states must be designed before integrating real providers.


## Build 05 Quran reading layer

- `core/content/quran_content_metadata.dart` owns the import shape and structural validation for surah number, sequential ayah numbering and non-empty Arabic text fields.
- `features/quran/domain/quran_surah.dart` maps an approved database entry into a reader model.
- `features/quran/application/quran_repository.dart` reads approved records and persists reading position/bookmarks through the database owner.
- `features/quran/application/quran_providers.dart` exposes the catalog and local reading state to UI widgets.
- `features/quran/presentation` contains the search/catalog page and source-attributed surah reader.

The local reader deliberately ships without Quran text. It does not infer the canonical script, verse count, diacritics or basmala placement. An authorized data bundle must be supplied and independently proof-read for the chosen edition.

## Editorial workflow boundary

Build 05 adds a local review queue and audit trail to make the import lifecycle usable. Reviewer names are user-entered display labels; there is no login, cryptographic signature, permission boundary or remote audit server. Do not expose this local approval action as a production administrator system.


## Build 06 library architecture

- `core/content/library_book_payload.dart` defines immutable import DTOs and the package-validation exception.
- `features/library/application/library_import_service.dart` parses bounded JSON packages and validates bibliographic, rights-evidence, chapter-order and page-range metadata before persistence.
- SQLite schema v3 adds a normalized book/chapter catalogue with a separate review-event table. The v2-to-v3 migration is additive and leaves Quran/content tables intact.
- `KhazaenDatabase` writes a complete book package in one transaction, stores it as pending, and exposes approved-only search/read queries.
- Library readers use the same shared `reading_progress` and `reading_bookmarks` tables with scoped identifiers.
- Favorites now displays saved library chapter bookmarks and opens the referenced book/chapter route.
- Book search is bounded SQL substring matching. An FTS5 or semantic index is intentionally deferred until platform support and Arabic tokenization are assessed.

### Library visibility invariant

A public book lookup must require `library_books.review_status = 'approved'`. A chapter lookup must join its parent book and enforce the same approved condition. Rejected and pending books are never returned by the public catalogue/reader queries.
