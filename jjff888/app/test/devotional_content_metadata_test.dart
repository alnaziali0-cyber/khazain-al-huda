import 'package:flutter_test/flutter_test.dart';
import 'package:khazaen_al_huda/core/content/devotional_content_metadata.dart';

void main() {
  test('accepts a valid dua category and sequence', () {
    final metadata = DevotionalContentMetadata.fromJson('dua', {
      'categoryKey': 'morning_evening',
      'sequenceNumber': 3,
    });
    expect(metadata.categoryKey, 'morning_evening');
    expect(metadata.sequenceNumber, 3);
  });

  test('requires an occasion key for occasion content', () {
    expect(
      () => DevotionalContentMetadata.fromJson('dua', {'categoryKey': 'occasions'}),
      throwsFormatException,
    );
  });


  test('requires a key and Arabic display label for occasion entries', () {
    final metadata = DevotionalContentMetadata.fromJson('dua', {
      'categoryKey': 'occasions',
      'occasionKey': 'ashura',
      'occasionLabel': 'عاشوراء',
    });
    expect(metadata.occasionKey, 'ashura');
    expect(metadata.occasionLabel, 'عاشوراء');
    expect(
      () => DevotionalContentMetadata.fromJson('dua', {
        'categoryKey': 'occasions',
        'occasionKey': 'ashura',
      }),
      throwsFormatException,
    );
  });

  test('weekday convention is Saturday=1 through Friday=7', () {
    final metadata = DevotionalContentMetadata.fromJson('ziyarat', {
      'categoryKey': 'weekdays',
      'weekdayIndex': 7,
    });
    expect(metadata.weekdayIndex, 7);
    expect(
      () => DevotionalContentMetadata.fromJson('ziyarat', {
        'categoryKey': 'weekdays',
        'weekdayIndex': 0,
      }),
      throwsFormatException,
    );
  });
}
