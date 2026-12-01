import 'package:flutter_test/flutter_test.dart';
import 'package:khazaen_al_huda/features/prayer/domain/prayer_app_settings.dart';

void main() {
  group('PrayerAppSettings', () {
    test('round-trips coordinates, time zone and calculation preferences', () {
      const source = PrayerAppSettings(
        latitude: 33.3152,
        longitude: 44.3661,
        locationLabel: 'Baghdad',
        timeZoneId: 'Asia/Baghdad',
        calculationMethod: 'jafari',
        hijriDayAdjustment: 1,
        prayerAdjustments: {'fajr': 2, 'maghrib': -3},
      );

      final decoded = PrayerAppSettings.decode(source.encode());

      expect(decoded.latitude, 33.3152);
      expect(decoded.longitude, 44.3661);
      expect(decoded.locationLabel, 'Baghdad');
      expect(decoded.timeZoneId, 'Asia/Baghdad');
      expect(decoded.calculationMethod, 'jafari');
      expect(decoded.hijriDayAdjustment, 1);
      expect(decoded.prayerAdjustments, {'fajr': 2, 'maghrib': -3});
    });

    test('sanitizes invalid coordinates, unknown methods and out-of-range offsets', () {
      final decoded = PrayerAppSettings.fromJson({
        'latitude': 95,
        'longitude': 44,
        'timeZoneId': 'Not/ARealZone',
        'calculationMethod': 'unknown',
        'hijriDayAdjustment': 7,
        'prayerAdjustments': {'fajr': 90, 'notPrayer': 5},
      });

      expect(decoded.hasLocation, isFalse);
      expect(decoded.calculationMethod, 'jafari');
      expect(decoded.hijriDayAdjustment, 2);
      expect(decoded.prayerAdjustments, {'fajr': 30});
      expect(decoded.timeZoneId, 'Not/ARealZone'); // Verified against tzdb at startup/use.
    });

    test('copyWith can clear stale location and zone independently', () {
      const settings = PrayerAppSettings(
        latitude: 33,
        longitude: 44,
        locationLabel: 'Saved',
        timeZoneId: 'Asia/Baghdad',
      );

      final withoutLocation = settings.copyWith(clearLocation: true);
      expect(withoutLocation.hasLocation, isFalse);
      expect(withoutLocation.timeZoneId, 'Asia/Baghdad');

      final withoutZone = settings.copyWith(clearTimeZone: true);
      expect(withoutZone.hasLocation, isTrue);
      expect(withoutZone.timeZoneId, isNull);
    });
  });
}
