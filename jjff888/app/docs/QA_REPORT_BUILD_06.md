# QA Report — Build 06

**Version:** `1.0.0+6`  
**Database schema:** `3`  
**Scope:** Structured library catalogue, JSON import, editorial review, full chapter reader, chapter bookmarks and reading progress.

## Changes included

- SQLite v2 → v3 migration for `library_books`, `library_chapters`, and `library_review_events`.
- Foreign keys, unique chapter ordering per book, positive page-number checks and lookup indexes.
- JSON importer with size/count bounds, metadata validation, sequential chapter numbering and HTTPS rights-evidence declaration.
- Transactional book+chapter import. Conflicts roll back the complete package.
- Imported books remain pending; no import path auto-publishes books.
- Review queue shows bibliography, rights metadata and full chapter text before approve/reject.
- Public queries return only approved books and chapters.
- Search spans title, author, source title, category, chapter title and chapter text using bound SQL values and escaped LIKE wildcards.
- Reader stores last chapter per book and saves chapter bookmarks; bookmarks are visible in Favorites.
- Existing approved `book_excerpt` content remains in a separate section for backward compatibility.

## Source-level checks performed

- Local Dart import paths scanned for missing files.
- Router paths scanned for duplicates.
- Central icon references scanned against the icon registry.
- New schema SQL executed against host SQLite.
- New library insert/search/review/read SQL exercised against host SQLite fixtures.
- SQL `LIKE ... ESCAPE` behavior checked for literal `%`, `_` and backslash handling.
- ZIP integrity checked after packaging.

## Not executed

The generation environment does not have Flutter or Dart SDK binaries. These commands were not run:

- `dart format lib test`
- `dart analyze`
- `flutter test`
- `flutter build apk` / `flutter build appbundle`
- device/browser integration tests

Run all commands on a machine with the project’s declared Flutter/Dart toolchain before treating this as release-ready.

## Known limitations

- No book texts are bundled. Only user-provided/imported packages can populate the library.
- HTTPS rights-evidence is a structural requirement, not independent legal verification.
- Local review uses a typed reviewer name and is not secure RBAC or remote audit.
- Search currently uses bounded SQL substring matching, not an FTS5/semantic search index.
- No EPUB/PDF extraction, cloud catalogue sync, cross-device sync, pagination or font customization yet.
- Web SQLite is experimental under the configured package and requires its WASM setup plus browser verification.

## Additional checks completed after integration

- Pygments Dart lexer + delimiter scan across 51 Dart source/test files reported no lexer errors or unbalanced delimiters. This is a source-level scan, not a Dart compiler.
- All local relative imports resolve.
- All 21 GoRouter route declarations are unique.
- All referenced `AppIcons` and `AppColors` entries exist in their central registries.
- All declared Flutter assets exist on disk.
- `pubspec.yaml` parses as YAML and reports version `1.0.0+6`.
- Host SQLite executed all new Build 06 library DDL statements; unique chapter constraints, transaction rollback, review-event writes, and additive v2→v3 migration preservation were exercised.
