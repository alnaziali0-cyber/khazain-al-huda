# QA Report — Build 04

## Static workspace checks completed

- Parsed `pubspec.yaml` and verified Flutter 3.50+ / Dart 3.14+ constraints.
- Checked all relative Dart imports against files in this archive.
- Checked central AppIcons/AppColors references used by changed screens.
- Checked GoRouter destinations used by the new import, library and reader flows.
- Confirmed project brand and launcher assets exist.
- Executed the SQLite schema SQL extracted from the Dart migration against Python's SQLite engine.
- Executed the SQL `LIKE ... ESCAPE` pattern independently to confirm escaped search characters are accepted by SQLite.
- Verified ZIP integrity after packaging.

## Automated Dart/Flutter checks not run

The generation container does not have Flutter or Dart installed. Therefore `dart format`, `dart analyze`, `flutter test`, device builds, browser builds and platform runtime tests were not run. The new `test/database_test.dart` is included for execution in a Flutter 3.50+/Dart 3.14+ environment.

## Known limitations

- `sqflite_common_ffi_web` is documented as experimental; the Web runner must include its generated WASM/worker assets.
- The importer stores incoming material as `pending_review`. No editorial approval UI, authenticated reviewer role, or legal rights verification service is present in this build.
- The Quran/bookmark and reading-progress database API exists but is not yet connected to a fully sourced Quran corpus or reader position UI.
- No actual Quran, dua, ziyarat or book corpus is included. Religious texts must not be fabricated to populate the database.

## Release gate

Run all Dart tests and static analysis, generate platform folders, run Android and iOS builds, run Windows/Linux desktop tests, and validate Web/WASM behavior before distributing this build.
