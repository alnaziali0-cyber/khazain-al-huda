import '../../../core/database/khazaen_database.dart';
import '../domain/quran_surah.dart';

class QuranRepository {
  const QuranRepository(this._database);

  final KhazaenDatabase _database;

  Future<QuranCatalog> loadApprovedCatalog({String query = ''}) async {
    // There should be one approved record per surah. Fetch beyond 114 so a
    // duplicate import cannot hide a valid record at the end of an alphabetic
    // SQL result set.
    // Load the full approved Quran set before applying the search term. If SQL
    // filtered first, searching one title could conceal another approved record
    // carrying the same surah number.
    final entries = await _database.searchApprovedContent(
      contentType: 'quran',
      limit: 5000,
    );
    final grouped = <int, List<QuranSurah>>{};
    var invalidCount = 0;

    for (final entry in entries) {
      try {
        final surah = QuranSurah.fromApprovedEntry(entry);
        grouped.putIfAbsent(surah.number, () => <QuranSurah>[]).add(surah);
      } on FormatException {
        invalidCount++;
      }
    }

    final surahs = <QuranSurah>[];
    final duplicateNumbers = <int>[];
    for (final entry in grouped.entries) {
      if (entry.value.length != 1) {
        duplicateNumbers.add(entry.key);
        invalidCount += entry.value.length;
        continue;
      }
      surahs.add(entry.value.single);
    }

    surahs.sort((a, b) => a.number.compareTo(b.number));
    duplicateNumbers.sort();
    final availableSurahCount = surahs.length;
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isNotEmpty) {
      surahs.removeWhere((surah) {
        final titleMatches = surah.name.toLowerCase().contains(normalizedQuery);
        final ayahMatches = surah.ayahs.any(
          (ayah) => ayah.text.toLowerCase().contains(normalizedQuery),
        );
        return !titleMatches && !ayahMatches;
      });
    }
    final availableNumbers = grouped.keys.toSet().difference(duplicateNumbers.toSet());
    final missingNumbers = List<int>.generate(
      QuranCatalog.expectedSurahCount,
      (index) => index + 1,
      growable: false,
    ).where((number) => !availableNumbers.contains(number)).toList(growable: false);

    return QuranCatalog(
      surahs: List.unmodifiable(surahs),
      availableSurahCount: availableSurahCount,
      invalidRecordCount: invalidCount,
      duplicateSurahNumbers: List.unmodifiable(duplicateNumbers),
      missingSurahNumbers: List.unmodifiable(missingNumbers),
    );
  }

  Future<QuranSurah?> getApprovedSurah(String contentId) async {
    final entry = await _database.getApprovedContentById(contentId);
    if (entry == null || entry.contentType != 'quran') return null;
    final selected = QuranSurah.fromApprovedEntry(entry);

    // Do not allow a direct/deep link to bypass duplicate detection from the
    // catalogue. A duplicate surah number is quarantined everywhere.
    final approvedEntries = await _database.searchApprovedContent(
      contentType: 'quran',
      limit: 5000,
    );
    var matchingNumberCount = 0;
    for (final candidate in approvedEntries) {
      try {
        final parsed = QuranSurah.fromApprovedEntry(candidate);
        if (parsed.number == selected.number) matchingNumberCount++;
      } on FormatException {
        // Structurally malformed records are excluded from this comparison.
      }
    }
    if (matchingNumberCount != 1) return null;
    return selected;
  }

  Future<ReadingProgress?> latestReadingProgress() {
    return _database.getLatestReadingProgress(scope: 'quran');
  }

  Future<ReadingProgress?> readingProgressFor(String contentId) {
    return _database.getReadingProgress(
      scope: 'quran',
      targetId: contentId,
    );
  }

  Future<void> saveReadingPosition({
    required QuranSurah surah,
    required int ayahIndex,
  }) {
    if (ayahIndex < 0 || ayahIndex >= surah.ayahs.length) {
      throw RangeError.index(ayahIndex, surah.ayahs, 'ayahIndex');
    }
    return _database.saveReadingProgress(
      scope: 'quran',
      targetId: surah.contentId,
      position: ayahIndex,
      totalUnits: surah.ayahs.length,
    );
  }

  Future<void> bookmarkAyah({
    required QuranSurah surah,
    required int ayahIndex,
  }) {
    if (ayahIndex < 0 || ayahIndex >= surah.ayahs.length) {
      throw RangeError.index(ayahIndex, surah.ayahs, 'ayahIndex');
    }
    final ayah = surah.ayahs[ayahIndex];
    return _database.saveBookmark(
      id: 'quran-${surah.contentId}-${ayah.numberInSurah}',
      targetType: 'quran_ayah',
      targetId: '${surah.contentId}|ayah:${ayah.numberInSurah}',
      title: surah.name,
      subtitle: 'الآية ${ayah.numberInSurah}',
      position: ayahIndex,
    );
  }

  Future<List<ReadingBookmark>> listAyahBookmarks() {
    return _database.listBookmarks(targetType: 'quran_ayah');
  }
}
