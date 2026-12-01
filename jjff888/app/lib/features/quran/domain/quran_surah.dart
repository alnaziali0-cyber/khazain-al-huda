import '../../../core/content/quran_content_metadata.dart';
import '../../../core/database/khazaen_database.dart';

/// A surah is reconstructed only from an approved, source-attributed database
/// record. This parser validates structure; it does not authenticate Quran text.
class QuranSurah {
  const QuranSurah({
    required this.contentId,
    required this.number,
    required this.name,
    required this.ayahs,
    required this.sourceTitle,
    required this.author,
    required this.edition,
    this.revelationType,
    this.hasBasmala = false,
  });

  final String contentId;
  final int number;
  final String name;
  final List<QuranAyah> ayahs;
  final String sourceTitle;
  final String author;
  final String edition;
  final String? revelationType;
  final bool hasBasmala;

  factory QuranSurah.fromApprovedEntry(StoredContentEntry entry) {
    if (entry.contentType != 'quran' || entry.reviewStatus != 'approved') {
      throw const FormatException('المادة ليست سجلاً قرآنياً معتمداً.');
    }
    final parsed = parseMetadata(entry.metadata);
    return QuranSurah(
      contentId: entry.id,
      number: parsed.surahNumber,
      name: entry.title,
      ayahs: List.unmodifiable(parsed.ayahs.map((ayah) => QuranAyah(
        numberInSurah: ayah.numberInSurah,
        numberInQuran: ayah.numberInQuran,
        text: ayah.text,
      ))),
      sourceTitle: entry.sourceTitle,
      author: entry.author,
      edition: entry.edition,
      revelationType: parsed.revelationType,
      hasBasmala: parsed.hasBasmala,
    );
  }

  /// Validates the import schema before a reviewer can approve a Quran record.
  /// This validates structure only, never the authenticity of the Arabic text.
  static QuranContentMetadata parseMetadata(Map<String, Object?> metadata) {
    return QuranContentMetadata.fromJson(metadata);
  }

}

class QuranAyah {
  const QuranAyah({
    required this.numberInSurah,
    required this.text,
    this.numberInQuran,
  });

  final int numberInSurah;
  final int? numberInQuran;
  final String text;
}

class QuranCatalog {
  const QuranCatalog({
    required this.surahs,
    required this.availableSurahCount,
    required this.invalidRecordCount,
    required this.duplicateSurahNumbers,
    required this.missingSurahNumbers,
  });

  static const expectedSurahCount = 114;

  final List<QuranSurah> surahs;
  final int availableSurahCount;
  final int invalidRecordCount;
  final List<int> duplicateSurahNumbers;
  final List<int> missingSurahNumbers;

  bool get isComplete =>
      availableSurahCount == expectedSurahCount &&
      invalidRecordCount == 0 &&
      duplicateSurahNumbers.isEmpty &&
      missingSurahNumbers.isEmpty;
}
