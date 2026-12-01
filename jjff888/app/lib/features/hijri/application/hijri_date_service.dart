import 'dart:math' as math;

class HijriDateValue {
  const HijriDateValue({required this.day, required this.month, required this.year});

  final int day;
  final int month;
  final int year;

  String get formatted => '$day ${HijriDateService.monthNames[month - 1]} $year هـ';
}

/// Arithmetic Islamic civil/tabular calendar conversion.
/// It is an estimate, not a moon-sighting or Iraqi religious-authority calendar.
class HijriDateService {
  const HijriDateService();

  static const List<String> monthNames = <String>[
    'محرّم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوّال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  HijriDateValue fromGregorian(DateTime date, {int dayAdjustment = 0}) {
    if (dayAdjustment < -2 || dayAdjustment > 2) {
      throw ArgumentError.value(dayAdjustment, 'dayAdjustment', 'Expected -2 through +2.');
    }
    final adjusted = DateTime(date.year, date.month, date.day + dayAdjustment);
    final julianDayAtMidnight = _gregorianToJulianDay(adjusted.year, adjusted.month, adjusted.day) - 0.5;

    final year = ((30 * (julianDayAtMidnight - 1948439.5) + 10646) / 10631).floor();
    final firstOfYear = _islamicToJulianDay(year, 1, 1);
    final month = math.min(
      12,
      ((julianDayAtMidnight - (29 + firstOfYear)) / 29.5).ceil() + 1,
    );
    final day = (julianDayAtMidnight - _islamicToJulianDay(year, month, 1) + 1).floor();

    if (month < 1 || month > 12 || day < 1 || day > 30 || year < 1) {
      throw StateError('Hijri conversion produced an invalid date.');
    }
    return HijriDateValue(day: day, month: month, year: year);
  }

  int _gregorianToJulianDay(int year, int month, int day) {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day + ((153 * m + 2) ~/ 5) + 365 * y +
        (y ~/ 4) - (y ~/ 100) + (y ~/ 400) - 32045;
  }

  double _islamicToJulianDay(int year, int month, int day) {
    return day + (29.5 * (month - 1)).ceil() +
        (year - 1) * 354 + ((3 + 11 * year) / 30).floor() + 1948439.5 - 1;
  }
}
