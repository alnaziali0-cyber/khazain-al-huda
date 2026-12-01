import 'package:flutter_test/flutter_test.dart';
import 'package:khazaen_al_huda/features/hijri/application/hijri_date_service.dart';

void main() {
  const service = HijriDateService();

  group('HijriDateService', () {
    test('converts known civil-calendar boundary dates', () {
      final ramadan1445 = service.fromGregorian(DateTime(2024, 3, 11));
      expect(ramadan1445.day, 1);
      expect(ramadan1445.month, 9);
      expect(ramadan1445.year, 1445);

      final shawwal1445 = service.fromGregorian(DateTime(2024, 4, 10));
      expect(shawwal1445.day, 1);
      expect(shawwal1445.month, 10);
      expect(shawwal1445.year, 1445);
    });

    test('applies a bounded manual day correction', () {
      final base = service.fromGregorian(DateTime(2024, 3, 11));
      final plusOne = service.fromGregorian(DateTime(2024, 3, 11), dayAdjustment: 1);
      final minusOne = service.fromGregorian(DateTime(2024, 3, 11), dayAdjustment: -1);

      expect(base.day, 1);
      expect(plusOne.day, 2);
      expect(minusOne.day, 29);
      expect(minusOne.month, 8);
      expect(() => service.fromGregorian(DateTime(2024, 3, 11), dayAdjustment: 3), throwsArgumentError);
    });
  });
}
