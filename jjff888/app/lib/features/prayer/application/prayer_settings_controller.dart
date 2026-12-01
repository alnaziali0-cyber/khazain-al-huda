import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_preferences.dart';
import '../domain/prayer_app_settings.dart';
import 'device_time_zone_service.dart';

const prayerSettingsStorageKey = 'khazaen.prayer_settings.v1';

final initialPrayerAppSettingsProvider = Provider<PrayerAppSettings>(
  (ref) => const PrayerAppSettings(),
);

final prayerAppSettingsProvider = StateNotifierProvider<PrayerAppSettingsController, PrayerAppSettings>((ref) {
  return PrayerAppSettingsController(
    ref.watch(appPreferencesProvider),
    ref.watch(initialPrayerAppSettingsProvider),
  );
});

class PrayerAppSettingsController extends StateNotifier<PrayerAppSettings> {
  PrayerAppSettingsController(this._preferences, PrayerAppSettings initial)
      : super(initial);

  final AppPreferences _preferences;

  Future<void> setLocation({
    required double latitude,
    required double longitude,
    required String label,
    required String timeZoneId,
  }) async {
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      throw ArgumentError.value(latitude, 'latitude', 'Must be between -90 and 90.');
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      throw ArgumentError.value(longitude, 'longitude', 'Must be between -180 and 180.');
    }
    if (!DeviceTimeZoneService.isValidIanaTimeZone(timeZoneId)) {
      throw ArgumentError.value(timeZoneId, 'timeZoneId', 'Must be a valid IANA time-zone identifier.');
    }
    state = state.copyWith(
      latitude: latitude,
      longitude: longitude,
      locationLabel: label.trim().isEmpty ? 'موقع محدد يدوياً' : label.trim(),
      timeZoneId: timeZoneId,
    );
    await _persist();
  }

  Future<void> setTimeZoneId(String timeZoneId) async {
    if (!DeviceTimeZoneService.isValidIanaTimeZone(timeZoneId)) {
      throw ArgumentError.value(timeZoneId, 'timeZoneId', 'Enter a valid IANA identifier such as Asia/Baghdad.');
    }
    state = state.copyWith(timeZoneId: timeZoneId.trim());
    await _persist();
  }

  Future<void> clearLocation() async {
    state = state.copyWith(clearLocation: true);
    await _persist();
  }

  Future<void> setCalculationMethod(String method) async {
    const supported = {'jafari', 'tehran', 'mwl', 'karachi', 'ummAlQura', 'egyptian'};
    if (!supported.contains(method)) {
      throw ArgumentError.value(method, 'method', 'Unsupported calculation method.');
    }
    state = state.copyWith(calculationMethod: method);
    await _persist();
  }

  Future<void> setPrayerAdjustment(String prayerKey, int minutes) async {
    const supported = {'fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'};
    if (!supported.contains(prayerKey)) {
      throw ArgumentError.value(prayerKey, 'prayerKey', 'Unknown prayer.');
    }
    if (minutes < -30 || minutes > 30) {
      throw ArgumentError.value(minutes, 'minutes', 'Adjustment must be between -30 and 30.');
    }
    final updated = Map<String, int>.from(state.prayerAdjustments);
    if (minutes == 0) {
      updated.remove(prayerKey);
    } else {
      updated[prayerKey] = minutes;
    }
    state = state.copyWith(prayerAdjustments: updated);
    await _persist();
  }

  Future<void> setHijriDayAdjustment(int offset) async {
    if (offset < -2 || offset > 2) {
      throw ArgumentError.value(offset, 'offset', 'Hijri correction must be between -2 and +2 days.');
    }
    state = state.copyWith(hijriDayAdjustment: offset);
    await _persist();
  }

  Future<void> _persist() => _preferences.setString(prayerSettingsStorageKey, state.encode());
}
