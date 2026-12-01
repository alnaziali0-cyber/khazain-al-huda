import 'dart:convert';

/// User-controlled configuration for prayer calculations and Hijri correction.
/// Coordinates are stored only after the user grants location access or enters
/// them manually. No default city or coordinates are inferred.
class PrayerAppSettings {
  const PrayerAppSettings({
    this.latitude,
    this.longitude,
    this.locationLabel,
    this.timeZoneId,
    this.calculationMethod = 'jafari',
    this.hijriDayAdjustment = 0,
    this.prayerAdjustments = const <String, int>{},
  });

  final double? latitude;
  final double? longitude;
  final String? locationLabel;
  /// IANA identifier used to convert UTC astronomical results correctly.
  final String? timeZoneId;
  final String calculationMethod;
  final int hijriDayAdjustment;
  final Map<String, int> prayerAdjustments;

  bool get hasLocation => latitude != null && longitude != null;

  PrayerAppSettings copyWith({
    double? latitude,
    double? longitude,
    String? locationLabel,
    String? timeZoneId,
    String? calculationMethod,
    int? hijriDayAdjustment,
    Map<String, int>? prayerAdjustments,
    bool clearLocation = false,
    bool clearTimeZone = false,
  }) {
    return PrayerAppSettings(
      latitude: clearLocation ? null : (latitude ?? this.latitude),
      longitude: clearLocation ? null : (longitude ?? this.longitude),
      locationLabel: clearLocation ? null : (locationLabel ?? this.locationLabel),
      timeZoneId: clearTimeZone ? null : (timeZoneId ?? this.timeZoneId),
      calculationMethod: calculationMethod ?? this.calculationMethod,
      hijriDayAdjustment: hijriDayAdjustment ?? this.hijriDayAdjustment,
      prayerAdjustments: prayerAdjustments ?? this.prayerAdjustments,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'latitude': latitude,
        'longitude': longitude,
        'locationLabel': locationLabel,
        'timeZoneId': timeZoneId,
        'calculationMethod': calculationMethod,
        'hijriDayAdjustment': hijriDayAdjustment,
        'prayerAdjustments': prayerAdjustments,
      };

  String encode() => jsonEncode(toJson());

  factory PrayerAppSettings.fromJson(Map<String, Object?> json) {
    final latitude = (json['latitude'] as num?)?.toDouble();
    final longitude = (json['longitude'] as num?)?.toDouble();
    final validCoordinates = latitude != null &&
        longitude != null &&
        latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180;
    final rawAdjustments = json['prayerAdjustments'];
    final adjustments = <String, int>{};
    if (rawAdjustments is Map) {
      for (final entry in rawAdjustments.entries) {
        final key = entry.key.toString();
        final value = entry.value;
        if (_prayerKeys.contains(key) && value is num) {
          adjustments[key] = value.toInt().clamp(-30, 30);
        }
      }
    }
    final method = json['calculationMethod'];
    final hijriOffset = json['hijriDayAdjustment'];

    return PrayerAppSettings(
      latitude: validCoordinates ? latitude : null,
      longitude: validCoordinates ? longitude : null,
      locationLabel: json['locationLabel'] is String
          ? (json['locationLabel'] as String).trim().isEmpty
              ? null
              : (json['locationLabel'] as String).trim()
          : null,
      timeZoneId: json['timeZoneId'] is String && (json['timeZoneId'] as String).trim().isNotEmpty
          ? (json['timeZoneId'] as String).trim()
          : null,
      calculationMethod: method is String && _methodKeys.contains(method)
          ? method
          : 'jafari',
      hijriDayAdjustment: hijriOffset is num
          ? hijriOffset.toInt().clamp(-2, 2)
          : 0,
      prayerAdjustments: adjustments,
    );
  }

  factory PrayerAppSettings.decode(String? source) {
    if (source == null || source.trim().isEmpty) {
      return const PrayerAppSettings();
    }
    try {
      final decoded = jsonDecode(source);
      if (decoded is Map) {
        return PrayerAppSettings.fromJson(Map<String, Object?>.from(decoded));
      }
    } catch (_) {
      // Corrupt or old preferences fall back to safe, unconfigured defaults.
    }
    return const PrayerAppSettings();
  }

  static const Set<String> _prayerKeys = {
    'fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha',
  };

  static const Set<String> _methodKeys = {
    'jafari', 'tehran', 'mwl', 'karachi', 'ummAlQura', 'egyptian',
  };
}
