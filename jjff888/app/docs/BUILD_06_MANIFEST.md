# Build 06 Manifest

- App version: `1.0.0+6`
- SQLite schema: `3`
- New files: `core/content/library_book_payload.dart`; library import service; library book, chapter, import and review pages; `test/library_engine_test.dart`; `docs/LIBRARY_IMPORT_SCHEMA.md`; `docs/QA_REPORT_BUILD_06.md`.
- Modified: database schema/repository, Riverpod database providers, router, library listing, favorites, README, architecture and content-governance documents.
- Data migration: SQLite schema v2 → v3; additive only.
- Content bundle: none included.
- Release gate: Flutter/Dart analysis, automated tests and per-platform builds still need to run in a Flutter SDK environment.
