import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:khazaen_al_huda/features/prayer/application/prayer_times_service.dart';
import 'package:khazaen_al_huda/features/prayer/domain/prayer_app_settings.dart';

void main() {
  setUpAll(timezone_data.initializeTimeZones);

  const service = PrayerTimesService();

  group('PrayerTimesService', () {
    test('returns six chronologically ordered times in the selected IANA zone', () {
      const settings = PrayerAppSettings(calculationMethod: 'jafari');
      final schedule = service.calculate(
        latitude: 33.3152,
        longitude: 44.3661,
        date: DateTime(2026, 11, 29),
        timeZoneId: 'Asia/Baghdad',
        settings: settings,
      );

      expect(schedule.items, hasLength(6));
      expect(schedule.date, isA<tz.TZDateTime>());
      expect(schedule.items.first.key, 'fajr');
      expect(schedule.items.last.key, 'isha');
      expect(schedule.items[1].isPrayer, isFalse);
      expect(schedule.items.first.time.timeZoneOffset, const Duration(hours: 3));

      for (var index = 1; index < schedule.items.length; index++) {
        expect(schedule.items[index].time.isBefore(schedule.items[index - 1].time), isFalse);
      }
    });

    test('manual minute adjustments shift the selected prayer only', () {
      const baseSettings = PrayerAppSettings(calculationMethod: 'jafari');
      const adjustedSettings = PrayerAppSettings(
        calculationMethod: 'jafari',
        prayerAdjustments: {'fajr': 5},
      );
      final date = DateTime(2026, 11, 29);
      final base = service.calculate(
        latitude: 33.3152,
        longitude: 44.3661,
        date: date,
        timeZoneId: 'Asia/Baghdad',
        settings: baseSettings,
      );
      final adjusted = service.calculate(
        latitude: 33.3152,
        longitude: 44.3661,
        date: date,
        timeZoneId: 'Asia/Baghdad',
        settings: adjustedSettings,
      );

      expect(adjusted.items.first.time.difference(base.items.first.time), const Duration(minutes: 5));
      expect(adjusted.items[2].time, base.items[2].time);
    });

    test('rejects invalid coordinates and unknown IANA zones', () {
      expect(
        () => service.qiblaBearing(91, 0),
        throwsArgumentError,
      );
      expect(
        () => service.calculate(
          latitude: 33,
          longitude: 44,
          date: DateTime(2026, 11, 29),
          timeZoneId: 'Not/ARealZone',
          settings: const PrayerAppSettings(),
        ),
        throwsArgumentError,
      );
    });

    test('calculates a finite qibla bearing in the compass range', () {
      final bearing = service.qiblaBearing(33.3152, 44.3661);
      expect(bearing, isFinite);
      expect(bearing, greaterThanOrEqualTo(0));
      expect(bearing, lessThan(360));
    });

    test('reads the current calendar date in a requested zone', () {
      final reference = DateTime.utc(2026, 11, 29, 22, 30);
      final baghdad = service.todayInTimeZone('Asia/Baghdad', instant: reference);
      expect(baghdad.year, 2026);
      expect(baghdad.month, 11);
      expect(baghdad.day, 30);
      expect(baghdad.timeZoneOffset, const Duration(hours: 3));
    });
  });
}
