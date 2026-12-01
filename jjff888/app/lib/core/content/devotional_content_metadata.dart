/// Structured catalogue metadata for approved dua and ziyarat records.
/// This validates classification and navigation fields only; it does not
/// authenticate an attribution, chain, text variant, or religious ruling.
class DevotionalContentMetadata {
  const DevotionalContentMetadata({
    required this.categoryKey,
    this.occasionKey,
    this.occasionLabel,
    this.weekdayIndex,
    this.sequenceNumber,
  });

  static const duaCategories = <String>{
    'daily',
    'morning_evening',
    'prayer_taqibat',
    'munajat',
    'occasions',
    'general',
  };

  static const ziyaratCategories = <String>{
    'ahl_albayt',
    'weekdays',
    'occasions',
    'shrines',
    'general',
  };

  /// Weekday convention: 1=Saturday, 2=Sunday, ..., 7=Friday.
  final String categoryKey;
  final String? occasionKey;
  final String? occasionLabel;
  final int? weekdayIndex;
  final int? sequenceNumber;

  factory DevotionalContentMetadata.fromJson(
    String contentType,
    Map<String, Object?> json,
  ) {
    if (contentType != 'dua' && contentType != 'ziyarat') {
      throw FormatException('نوع المحتوى غير مدعوم في محرك الأدعية والزيارات.');
    }
    final rawCategory = json['categoryKey'];
    if (rawCategory is! String || rawCategory.trim().isEmpty) {
      throw FormatException('categoryKey مطلوب لتصنيف المادة.');
    }
    final category = rawCategory.trim();
    final allowed = contentType == 'dua' ? duaCategories : ziyaratCategories;
    if (!allowed.contains(category)) {
      throw FormatException('قيمة categoryKey غير معروفة لهذا النوع من المحتوى.');
    }

    final rawOccasion = json['occasionKey'];
    String? occasionKey;
    if (rawOccasion != null) {
      if (rawOccasion is! String || !_isSafeKey(rawOccasion.trim())) {
        throw FormatException('occasionKey يجب أن يكون معرفاً نصياً صالحاً.');
      }
      occasionKey = rawOccasion.trim();
    }

    final rawOccasionLabel = json['occasionLabel'];
    String? occasionLabel;
    if (rawOccasionLabel != null) {
      if (rawOccasionLabel is! String || rawOccasionLabel.trim().length < 2 || rawOccasionLabel.trim().length > 120) {
        throw FormatException('occasionLabel يجب أن يكون نصاً من 2 إلى 120 حرفاً.');
      }
      occasionLabel = rawOccasionLabel.trim();
    }

    final rawWeekday = json['weekdayIndex'];
    int? weekdayIndex;
    if (rawWeekday != null) {
      if (rawWeekday is! num || rawWeekday != rawWeekday.round() || rawWeekday < 1 || rawWeekday > 7) {
        throw FormatException('weekdayIndex يجب أن يكون رقماً صحيحاً من 1 إلى 7.');
      }
      weekdayIndex = rawWeekday.toInt();
    }

    final rawSequence = json['sequenceNumber'];
    int? sequenceNumber;
    if (rawSequence != null) {
      if (rawSequence is! num || rawSequence != rawSequence.round() || rawSequence < 1 || rawSequence > 100000) {
        throw FormatException('sequenceNumber يجب أن يكون رقماً صحيحاً موجباً.');
      }
      sequenceNumber = rawSequence.toInt();
    }

    if (contentType == 'ziyarat' && category == 'weekdays' && weekdayIndex == null) {
      throw FormatException('weekdayIndex مطلوب لزيارة يوم الأسبوع.');
    }
    if (weekdayIndex != null && !(contentType == 'ziyarat' && category == 'weekdays')) {
      throw FormatException('weekdayIndex مسموح فقط لتصنيف زيارات أيام الأسبوع.');
    }
    if (category == 'occasions' && (occasionKey == null || occasionLabel == null)) {
      throw FormatException('occasionKey وoccasionLabel مطلوبان للمادة المرتبطة بمناسبة.');
    }

    return DevotionalContentMetadata(
      categoryKey: category,
      occasionKey: occasionKey,
      occasionLabel: occasionLabel,
      weekdayIndex: weekdayIndex,
      sequenceNumber: sequenceNumber,
    );
  }

  Map<String, Object?> toColumns() => {
        'category_key': categoryKey,
        'occasion_key': occasionKey,
        'weekday_index': weekdayIndex,
        'sequence_number': sequenceNumber,
      };

  static bool _isSafeKey(String value) {
    if (value.isEmpty || value.length > 80) return false;
    return RegExp(r'^[a-z0-9][a-z0-9_-]*$').hasMatch(value);
  }
}
