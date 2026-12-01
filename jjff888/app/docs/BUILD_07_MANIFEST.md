# Build 07 Manifest

Version: `1.0.0+7`
Database schema: `4`
Feature focus: Dua & Ziyarat catalogue engine.

## Added
- `lib/core/content/devotional_content_metadata.dart`: strict category, occasion key/label, weekday and sequence validation.
- `lib/features/devotional/application/devotional_providers.dart`: family provider keyed by search/filter record.
- `lib/features/devotional/presentation/devotional_catalog_page.dart`: shared approved-only catalogue UI.
- Replaced placeholder Dua and Ziyarat feature screens with the catalogue engine.
- Added category and citation fields to content queries and source-aware readers.
- Added schema v4 migration and devotional search index.
- Added structured import templates and metadata rules.

## Migration behavior
Previously approved dua/ziyarat entries are moved back to `pending_review` by schema v4. They require a new review decision against the structured category rules. Occasion entries require both a safe `occasionKey` and a user-facing `occasionLabel`; weekday ziyarat use Saturday=1 through Friday=7. Their source rows, text, IDs and prior content review history are retained.

## Tests added
- Devotional metadata unit tests.
- Database import/approval/category filtering tests.
- Missing category, invalid weekday and missing occasion checks.
- v3-to-v4 migration and re-review path.

## Release gate
Run `flutter pub get`, `dart format lib test`, `flutter analyze` and `flutter test` under Flutter 3.50.x / Dart 3.14.x before treating the build as release-ready. Verify the exact source text and rights evidence independently before approving any imported content.
