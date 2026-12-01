import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:timezone/timezone.dart' as tz;

import '../domain/prayer_app_settings.dart';

class PrayerTimeItem {
  const PrayerTimeItem({
    required this.key,
    required this.label,
    required this.time,
    this.isPrayer = true,
  });

  final String key;
  final String label;
  final DateTime time;
  final bool isPrayer;
}

class PrayerSchedule {
  const PrayerSchedule({required this.date, required this.items});

  final DateTime date;
  final List<PrayerTimeItem> items;

  PrayerTimeItem? nextPrayerAt(DateTime now) {
    for (final item in items.where((item) => item.isPrayer)) {
      if (item.time.isAfter(now)) return item;
    }
    return null;
  }
}

/// Astronomical prayer-time calculations with explicit IANA-zone conversion.
/// adhan_dart returns UTC instants; this service converts each instant into the
/// selected location's zone rather than the phone's unrelated local zone.
class PrayerTimesService {
  const PrayerTimesService();

  DateTime todayInTimeZone(String timeZoneId, {DateTime? instant}) {
    final location = _locationFor(timeZoneId);
    return tz.TZDateTime.from(instant ?? DateTime.now().toUtc(), location);
  }

  PrayerSchedule calculate({
    required double latitude,
    required double longitude,
    required DateTime date,
    required String timeZoneId,
    required PrayerAppSettings settings,
  }) {
    _validateCoordinates(latitude, longitude);
    final location = _locationFor(timeZoneId);
    final parameters = _parametersFor(settings.calculationMethod);
    _applyAdjustments(parameters, settings.prayerAdjustments);

    final requestedLocalDate = tz.TZDateTime(
      location,
      date.year,
      date.month,
      date.day,
    );
    final prayerTimes = adhan.PrayerTimes(
      coordinates: adhan.Coordinates(latitude, longitude),
      date: requestedLocalDate,
      calculationParameters: parameters,
    );

    final items = <PrayerTimeItem>[
      PrayerTimeItem(key: 'fajr', label: 'الفجر', time: tz.TZDateTime.from(prayerTimes.fajr, location)),
      PrayerTimeItem(key: 'sunrise', label: 'الشروق', time: tz.TZDateTime.from(prayerTimes.sunrise, location), isPrayer: false),
      PrayerTimeItem(key: 'dhuhr', label: 'الظهر', time: tz.TZDateTime.from(prayerTimes.dhuhr, location)),
      PrayerTimeItem(key: 'asr', label: 'العصر', time: tz.TZDateTime.from(prayerTimes.asr, location)),
      PrayerTimeItem(key: 'maghrib', label: 'المغرب', time: tz.TZDateTime.from(prayerTimes.maghrib, location)),
      PrayerTimeItem(key: 'isha', label: 'العشاء', time: tz.TZDateTime.from(prayerTimes.isha, location)),
    ];

    for (var index = 1; index < items.length; index++) {
      if (items[index].time.isBefore(items[index - 1].time)) {
        throw StateError('Prayer calculation returned a non-chronological schedule.');
      }
    }

    return PrayerSchedule(
      date: requestedLocalDate,
      items: List<PrayerTimeItem>.unmodifiable(items),
    );
  }

  adhan.CalculationParameters _parametersFor(String key) {
    return switch (key) {
      'jafari' => adhan.CalculationMethodParameters.jafari(),
      'tehran' => adhan.CalculationMethodParameters.tehran(),
      'mwl' => adhan.CalculationMethodParameters.muslimWorldLeague(),
      'karachi' => adhan.CalculationMethodParameters.karachi(),
      'ummAlQura' => adhan.CalculationMethodParameters.ummAlQura(),
      'egyptian' => adhan.CalculationMethodParameters.egyptian(),
      _ => throw ArgumentError.value(key, 'calculationMethod', 'Unsupported method.'),
    };
  }

  void _applyAdjustments(adhan.CalculationParameters parameters, Map<String, int> adjustments) {
    const prayers = <String, adhan.Prayer>{
      'fajr': adhan.Prayer.fajr,
      'sunrise': adhan.Prayer.sunrise,
      'dhuhr': adhan.Prayer.dhuhr,
      'asr': adhan.Prayer.asr,
      'maghrib': adhan.Prayer.maghrib,
      'isha': adhan.Prayer.isha,
    };
    for (final entry in adjustments.entries) {
      final prayer = prayers[entry.key];
      if (prayer != null) parameters.adjustments[prayer] = entry.value;
    }
  }

  double qiblaBearing(double latitude, double longitude) {
    _validateCoordinates(latitude, longitude);
    final bearing = adhan.Qibla.qibla(adhan.Coordinates(latitude, longitude));
    if (!bearing.isFinite || bearing < 0 || bearing >= 360) {
      throw StateError('Qibla calculation returned an invalid bearing.');
    }
    return bearing;
  }

  tz.Location _locationFor(String identifier) {
    try {
      return tz.getLocation(identifier);
    } catch (_) {
      throw ArgumentError.value(identifier, 'timeZoneId', 'Enter a valid IANA time-zone identifier, e.g. Asia/Baghdad.');
    }
  }

  void _validateCoordinates(double latitude, double longitude) {
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      throw ArgumentError.value(latitude, 'latitude');
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      throw ArgumentError.value(longitude, 'longitude');
    }
  }
}
