# Build 08 manifest

- Package: `khazaen_al_huda`
- App version: `1.0.0+8`
- SQLite schema: remains v4 (Build 08 stores prayer configuration in preferences; no new SQLite tables were needed)
- New domain/service files: `PrayerAppSettings` time-zone identifier, `DeviceTimeZoneService`, `PrayerTimesService`, existing `DeviceLocationService` integration, `HijriDateService`
- Updated UI: prayer times, Qibla, Hijri calendar, Home and settings navigation
- New tests: prayer settings serialization/sanitization, timezone-aware prayer calculation, Qibla bearing, Hijri conversion and day correction
- New platform docs: Android, iOS and Web
- No bundled religious text, prayer API credentials, location upload endpoint or notification scheduler
