import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;

/// Resolves and validates IANA time-zone identifiers.
/// Never maps ambiguous abbreviations (e.g. EST) to a region.
class DeviceTimeZoneService {
  const DeviceTimeZoneService();

  Future<String?> getDeviceTimeZoneId() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      final identifier = info.identifier.trim();
      if (identifier.isEmpty) return null;
      tz.getLocation(identifier);
      return identifier;
    } catch (_) {
      // Some desktop/runtime implementations may not expose an IANA identifier.
      // Callers must then ask the user instead of guessing from a UTC offset.
      return null;
    }
  }

  static bool isValidIanaTimeZone(String identifier) {
    if (identifier.trim().isEmpty || identifier != identifier.trim()) return false;
    try {
      tz.getLocation(identifier);
      return true;
    } catch (_) {
      return false;
    }
  }
}
