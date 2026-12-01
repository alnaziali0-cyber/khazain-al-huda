# QA Report — Build 05

**Build:** `1.0.0+5`  
**Date:** 2026-11-29  
**Scope:** Quran reading pipeline, local editorial workflow, SQLite schema migration and source-level consistency.

## Included engineering work

- SQLite schema version 2 with a Build 04 v1 → Build 05 v2 migration.
- Pending-content review queue with local approve/reject decisions and transactional audit events.
- Structural validator for imported Quran surah and ayah metadata.
- Approved-only Quran catalogue and local reader.
- Per-surah reading progress, resume navigation, ayah bookmarks and verse-text search.
- Duplicate-surah quarantine in the catalogue and direct-reader path.
- Dataset completeness reporting against the expected 114 surah-number slots.
- Documentation of the JSON import envelope and human verification workflow.

## Checks completed in this environment

- All relative Dart import paths resolve to existing files.
- All `AppIcons` references resolve to the central icon registry (53 registered icons).
- GoRouter route declarations are unique (17 routes).
- Delimiter-balance scan completed across the Dart source and test files.
- Fresh SQLite schema and indexes executed against the host SQLite engine.
- Review status update and audit-event insertion executed against SQLite.
- Transaction rollback behavior exercised against SQLite.
- Build 04 v1 migration statements executed against a legacy schema fixture; all three review columns and the new audit table were created while the old content row remained present.
- ZIP archive integrity checked after packaging.

## Not executed — do not treat as release certification

The current build environment does not contain Flutter or Dart SDK binaries. Therefore these commands were **not** run here:

- `dart format lib test`
- `dart analyze`
- `flutter test`
- `flutter build apk` / `flutter build appbundle`
- iOS, Windows, macOS, Linux or Web builds
- Physical-device, accessibility, performance or sensor checks

Run the verification commands in `README.md` with Flutter 3.50.0 / Dart 3.14.0 or newer before accepting this build for release. The source-level scans and host SQLite checks are useful checks, but they are not substitutes for Dart compilation or Flutter tests.

## Content and security limitations

- No Quran text or surah dataset is bundled. The reader is populated only after importing an authorized dataset, checking the exact script/orthography/diacritics/ayah segmentation against its authoritative edition, and completing editorial review.
- Quran metadata validation checks structure and numbering only. It does not verify Arabic text authenticity or legal rights.
- The local reviewer name and note are not authentication, role-based permissions, signed approval or a tamper-resistant server audit.
- Duplicate approved records for one surah number are hidden, including when opening a direct reader link.
- Prayer-time calculation, Qibla sensor integration, licensed audio, notifications, authoritative Hijri date source and backend synchronization remain unintegrated.
- `sqflite_common_ffi_web` is experimental; Web requires `dart run sqflite_common_ffi_web:setup` and browser-specific verification.
