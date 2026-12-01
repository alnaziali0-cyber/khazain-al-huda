# Build 09 — Engineering QA Report

## Version
- Application version: `1.0.0+9`
- SQLite schema: `v6`
- Feature: Audio catalogue, playback, queue persistence, review, bookmarks and downloads.

## Checks performed in this build environment

| Check | Result | Notes |
|---|---|---|
| `pubspec.yaml` parsing | PASS | Parsed successfully as YAML. |
| Relative Dart imports | PASS | 79 Dart files scanned; 0 missing local imports. |
| Duplicate imports | PASS | 0 duplicate imports found by static scan. |
| Route registry | PASS | 26 routes; no duplicate route paths detected. |
| Android resource XML | PASS | Notification vector and R8 keep XML parsed successfully. |
| SQLite audio schema smoke test | PASS | Tables, foreign keys, checks and single-current queue index exercised using Python SQLite. |
| v5 → v6 migration smoke test | PASS | Existing queue retained and first queue row selected when adding `is_current`. |
| Queue constraints | PASS | Partial unique index rejects a second current queue item. |
| Audio favorites UI type review | PASS | Bookmark count now remains an `AsyncValue<int>` for the shared card widget. |
| Dart static analysis | NOT RUN | Dart SDK is not installed in this generation environment. |
| Flutter tests | NOT RUN | Flutter SDK is not installed in this generation environment. |
| APK / IPA / desktop build | NOT RUN | Native runner folders and platform toolchains are not present here. |
| Real device audio QA | NOT RUN | Requires Android/iOS devices and desktop/browser test environments. |

## Delivered
- One app-wide `just_audio` player wrapped by `audio_service`.
- Audio session setup and a MediaKit backend for Windows/Linux.
- Approved-only catalogue with search and category filters.
- Queue selection, skip, seek, repeat and application-managed shuffle.
- Persisted queue order, selected item and listening position.
- Bounded JSON manifest import; all imported tracks start in `pending_review`.
- Local review screen with source/rights details and audit entries.
- Native/desktop download flow with cancellation, 500 MiB cap, HTTPS final-URL check, MIME validation, optional expected SHA-256 comparison and atomic `.part` rename.
- Web playback path; local file download is explicitly unsupported in this build.
- Audio bookmarks in the shared Favorites screen.
- Android monochrome notification vector and R8 keep resource templates.
- Platform instructions for Android, iOS, macOS, Windows, Linux and Web.

## Explicit limitations / release blockers
- No real recordings, licensed audio catalogue or publisher integration is bundled.
- A populated rights statement and evidence URL are importer-provided claims; they do not independently prove legal permission. A reviewer must inspect the original grant and confirm streaming, download, offline caching and redistribution scope.
- Local reviewer name/note is not authentication or role-based access control. Multi-user editorial workflows require a secured backend.
- Android/iOS background playback needs generated native runner folders and the documented manifest/activity/capability changes.
- Windows playback, Linux MPRIS, mobile interruptions/headset buttons, lock-screen metadata, web CORS/autoplay, and platform codec support need device-level QA.
- `audio_service_mpris` 0.2.x does not surface external shuffle/loop controls through MPRIS; these controls remain available within the app.

## Recommended verification on a Flutter workstation

```bash
flutter create --platforms=android,ios,web,windows,macos,linux .
flutter pub get
dart run sqflite_common_ffi_web:setup
dart run flutter_launcher_icons
dart format lib test
dart analyze
flutter test
flutter run
```

Before Android background playback, merge the instructions from `docs/platform/AUDIO_BACKGROUND_PLAYBACK.md` into the generated manifest/activity and copy both resources:
- `docs/platform/android_res/drawable/ic_audio_notification.xml`
- `docs/platform/android_res/raw/keep.xml`

This report records static/source checks only where indicated. It does not claim that Dart compilation, Flutter tests, or device playback succeeded.
