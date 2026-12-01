import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:khazaen_al_huda/features/prayer/application/device_time_zone_service.dart';

void main() {
  setUpAll(timezone_data.initializeTimeZones);

  group('DeviceTimeZoneService', () {
    test('accepts IANA region identifiers', () {
      expect(DeviceTimeZoneService.isValidIanaTimeZone('Asia/Baghdad'), isTrue);
      expect(DeviceTimeZoneService.isValidIanaTimeZone('Europe/London'), isTrue);
      expect(DeviceTimeZoneService.isValidIanaTimeZone('Etc/UTC'), isTrue);
    });

    test('rejects ambiguous abbreviations, invalid names and whitespace', () {
      expect(DeviceTimeZoneService.isValidIanaTimeZone('EST'), isFalse);
      expect(DeviceTimeZoneService.isValidIanaTimeZone('Not/ARealZone'), isFalse);
      expect(DeviceTimeZoneService.isValidIanaTimeZone(' Asia/Baghdad '), isFalse);
    });
  });
}
