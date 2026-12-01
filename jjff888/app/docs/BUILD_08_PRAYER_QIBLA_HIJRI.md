# Build 08 — Prayer, Qibla and Hijri engineering notes

## Prayer calculation

The app uses `adhan_dart` calculation presets. The Jafari preset is the library's Shia Ithna-Ashari / Leva Institute, Qum configuration (Fajr 16°, Isha 14°, and Maghrib at a solar altitude of −4°). The dropdown also exposes Tehran, Muslim World League, Karachi, Umm al-Qura and Egyptian presets. The calculation method is an explicit user setting; no claim is made that one preset is the local religious authority's official timetable.

The library returns prayer instants as UTC `DateTime` values. Build 08 therefore persists an IANA zone identifier and converts each returned instant using the `timezone` database. The system device zone is detected when possible. Users entering another city manually must set that city's IANA zone (for example `Asia/Baghdad` or `Europe/London`). Abbreviations such as `EST` are not accepted because they are ambiguous.

Manual minute adjustments are bounded to ±30 minutes per event. They are optional local offsets and must only be changed against a reliable local reference. The prayer screen refreshes at minute boundaries while active and refreshes immediately when the app resumes, so the next-prayer card does not remain stale after the app is backgrounded.

## Location privacy and permissions

Coordinates are requested only after the user taps the location button. The app does not enable background tracking. Coordinates and the selected time zone are stored locally in app preferences. Manual coordinates are supported.

## Qibla

The numeric bearing is calculated from coordinates. The live dial uses the device heading and true-north correction from the WMM2025 model through `true_compass`. The package documentation states Android/iOS/Web support, HTTPS for web, and no compass support on macOS/Windows/Linux. Calibration and sensor-unavailable states are surfaced. The live Qibla arrow requires an actual finite `trueHeading`; if the plugin supplies only an uncorrected magnetic heading, the app hides the live arrow and keeps the numeric Qibla bearing to avoid implying a true-north reading. Magnetometer readings remain susceptible to nearby magnetic/metal interference.

`true_compass` 0.0.2 is a recently published dependency; treat the current integration as requiring real-device QA on representative Android/iOS hardware before production release. Do not certify compass accuracy from emulator tests.

## Hijri calendar

The app uses an arithmetic civil/tabular conversion with a manual −2 to +2 day correction. This is a convenience display, not a moon-sighting result or a calendar issued by a religious authority. The user should follow their own trusted local announcement for month starts and adjust the display as needed.

## Platform setup

See `docs/platform/ANDROID_LOCATION_SETUP.md`, `docs/platform/IOS_LOCATION_SETUP.md` and `docs/platform/WEB_LOCATION_COMPASS.md`. Platform runner directories are not bundled in this source archive; generate them with `flutter create` and merge the documented permission entries.

## Dependencies used by this feature

- `adhan_dart: ^2.0.2` — prayer calculation and Qibla bearing.
- `geolocator: ^14.1.2` — foreground location permission and coordinates.
- `timezone: ^0.11.2` — IANA time-zone database and `TZDateTime`.
- `flutter_timezone: ^5.1.1` — device IANA time-zone identifier where supported.
- `true_compass: ^0.0.2` — live compass heading, calibration and WMM2025 true-north correction.

The Build 08 tests are in `test/features/prayer/` and `test/features/hijri/`. Run `flutter pub get`, `dart format lib test`, `dart analyze` and `flutter test` on a machine with the required SDK. This generation environment did not contain Flutter or Dart, so those commands have not been run here.
