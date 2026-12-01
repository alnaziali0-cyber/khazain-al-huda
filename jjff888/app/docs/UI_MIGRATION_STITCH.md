# Google Stitch UI Migration — Build 14 source update

## Scope

The seven supplied HTML exports were inspected and used as visual references. The existing Flutter project remains the application source of truth; HTML pages are not hosted in a WebView and are not copied as static screens.

## Native screen mapping

| Stitch export | Native Flutter destination | Integration notes |
|---|---|---|
| `html.html` — الرئيسية | `HomePage` | Hijri date is calculated by `HijriDateService`; next prayer is calculated from the user's saved coordinates, IANA time zone and calculation method; navigation uses existing routes. |
| `html (1).html` — القرآن الكريم | `QuranPage` | Surah list, search, latest reading progress and ayah bookmarks remain backed by approved local Quran records and the existing repository. |
| `html (6).html` — سورة النبأ | `QuranReaderPage` | Reader remains data-driven. The exported markup contains only 18 verse strings while declaring 40 verses, so it is not used as canonical Quran data. Existing copy, bookmark and reading-progress actions are preserved. Its sample reciter control was not copied because the project has no approved surah-to-recording mapping; the independent audio service remains available in the Audio section. |
| `html (4).html` — الأقسام | `SectionsPage` | Organized into daily worship, timings/calendar, and library/media groups. Only routes backed by existing pages/services are shown. |
| `html (3).html` — المفضلة | `FavoritesPage` | Added category filters and delete-all confirmation. Existing audio bookmarks, library reading bookmarks and their open/remove behavior remain available. |
| `html (5).html` — الإعدادات | `SettingsPage` | Existing theme, prayer, Hijri, import, editorial updates, icon catalog, sync and diagnostics functions are preserved and grouped. |
| `html (2).html` — الخلفيات | `WallpapersPage` | Added a native preview gallery using the image preview URLs referenced in the Stitch export. Original image binaries were not included in the ZIP; no download control is shown and failed remote previews display an error state. |

## Design tokens applied

The centralized legacy color identifiers were retained to avoid widespread feature rewrites, but their values now map to the supplied Stitch palette:

- Light primary: `#1B442B`
- Primary container: `#335C41`
- Accent: `#A67C2E`
- Light surface: `#F9FAF5`
- Dark background: `#121412`
- Dark surface/card: `#1A1C1A` / `#1E201E`
- Arabic reading surfaces keep high-contrast text and Material 3 state feedback.

The bottom navigation now follows the six Stitch destinations: Home, Audio, Sections, Favorites, Wallpapers and Settings. Quran remains accessible through Home, Sections, the menu drawer and the reader's navigation flow.

## Existing functionality preserved

- GoRouter destinations and nested reader/detail screens.
- Riverpod state management and shared preferences.
- Approved-content Quran catalogue, search, reader progress and ayah bookmarks.
- Favorites persistence and synchronization outbox.
- Audio catalogue, playback handler, queue, bookmarks and download lifecycle.
- Prayer calculations, user-supplied location, IANA time zone and Hijri manual correction.
- Qibla compass, Tasbih persistence, library reader and chapter bookmarks.
- Content import/review, editorial updates, account sync and local diagnostics.

## Intentionally not invented

The supplied HTML references UI for adhkar, amal, rakats, khatmat, developer management, donations, Adhan/notification scheduling and settings that do not have a complete corresponding feature in this archive. Those entries were not wired to dummy routes or no-op controls. The support contact destination is also absent; the home support entry therefore explains the missing configuration and links to the existing diagnostics page.

The Google Stitch HTML references several `lh3.googleusercontent.com/aida/...` preview images and original asset paths such as `../../images/wallpaper_shrine_1.jpg`. Those original image files are not part of the uploaded project. Wallpaper cards are preview-only until stable source files and redistribution rights are supplied.

## Validation boundary

- `tooling/release_preflight.py`: executed after migration; see the final QA report.
- Python backend and tooling tests: executed; see the final QA report.
- Flutter formatting, analyzer, widget/unit tests and platform compilation: not executed because Flutter and Dart SDK executables are not installed in this execution environment.
- Generated platform runner folders and `pubspec.lock` were already omitted from the source ZIP; no platform build is claimed.
