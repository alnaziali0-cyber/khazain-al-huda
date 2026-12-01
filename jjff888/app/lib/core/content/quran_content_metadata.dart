/// Structural contract for one imported Quran surah record.
/// It does not verify that the supplied Arabic text matches an authoritative edition.
class QuranContentMetadata {
  const QuranContentMetadata({
    required this.surahNumber,
    required this.ayahs,
    required this.revelationType,
    required this.hasBasmala,
  });

  final int surahNumber;
  final List<QuranContentAyah> ayahs;
  final String? revelationType;
  final bool hasBasmala;

  factory QuranContentMetadata.fromJson(Map<String, Object?> metadata) {
    final rawNumber = metadata['surahNumber'];
    if (rawNumber is! int || rawNumber < 1 || rawNumber > 114) {
      throw const FormatException('رقم السورة غير صالح في بيانات المحتوى.');
    }

    final rawAyahs = metadata['ayahs'];
    if (rawAyahs is! List || rawAyahs.isEmpty || rawAyahs.length > 286) {
      throw const FormatException('قائمة الآيات مفقودة أو خارج النطاق المتوقع.');
    }

    final ayahs = <QuranContentAyah>[];
    var previousQuranNumber = 0;
    for (var index = 0; index < rawAyahs.length; index++) {
      final rawAyah = rawAyahs[index];
      if (rawAyah is! Map) {
        throw FormatException('بيانات الآية رقم ${index + 1} غير صالحة.');
      }

      final map = Map<String, Object?>.from(rawAyah);
      final numberInSurah = map['numberInSurah'];
      final text = map['text'];
      final numberInQuran = map['numberInQuran'];

      if (numberInSurah is! int || numberInSurah != index + 1) {
        throw FormatException('ترقيم الآيات غير متسلسل عند الآية ${index + 1}.');
      }
      if (text is! String || text.trim().isEmpty || text.length > 2000) {
        throw FormatException('نص الآية رقم ${index + 1} فارغ أو غير صالح.');
      }
      if (numberInQuran != null) {
        if (numberInQuran is! int || numberInQuran <= previousQuranNumber) {
          throw FormatException('الترقيم العام للآيات غير متسلسل عند الآية ${index + 1}.');
        }
        previousQuranNumber = numberInQuran;
      }

      ayahs.add(QuranContentAyah(
        numberInSurah: numberInSurah,
        numberInQuran: numberInQuran as int?,
        text: text.trim(),
      ));
    }

    final rawRevelation = metadata['revelationType'];
    if (rawRevelation != null &&
        (rawRevelation is! String ||
            !const {'meccan', 'medinan'}.contains(rawRevelation.trim().toLowerCase()))) {
      throw const FormatException('نوع نزول السورة يجب أن يكون meccan أو medinan.');
    }
    final revelation = rawRevelation is String
        ? rawRevelation.trim().toLowerCase()
        : null;
    final rawBasmala = metadata['hasBasmala'];
    if (rawBasmala != null && rawBasmala is! bool) {
      throw const FormatException('قيمة hasBasmala يجب أن تكون true أو false.');
    }

    return QuranContentMetadata(
      surahNumber: rawNumber,
      ayahs: List.unmodifiable(ayahs),
      revelationType: revelation?.isEmpty == true ? null : revelation,
      hasBasmala: rawBasmala == true,
    );
  }
}

class QuranContentAyah {
  const QuranContentAyah({
    required this.numberInSurah,
    required this.text,
    this.numberInQuran,
  });

  final int numberInSurah;
  final int? numberInQuran;
  final String text;
}
