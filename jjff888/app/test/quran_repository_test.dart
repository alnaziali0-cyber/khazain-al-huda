import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:khazaen_al_huda/core/content/source_reference.dart';
import 'package:khazaen_al_huda/core/database/khazaen_database.dart';
import 'package:khazaen_al_huda/features/quran/application/quran_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('catalog exposes only reviewed valid surahs and persists reading state', () async {
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);

    const passage = AttributedPassage(
      id: 'quran-surah-001',
      contentType: 'quran',
      title: 'سورة اختبار تكاملية',
      text: 'نص كامل مطابق لمصدر الاختبار البنيوي.',
      source: SourceReference(
        sourceTitle: 'مصدر الاختبار',
        author: 'جهة النشر',
        edition: 'الطبعة المحددة للاختبار',
        rightsStatement: 'بيان حقوق الاختبار موضح في صفحة الدليل',
        rightsStatus: 'open_license',
        licenseId: 'CC-BY-4.0',
        rightsEvidenceUrl: 'https://example.org/test-license',
      ),
      metadata: {
        'surahNumber': 1,
        'revelationType': 'meccan',
        'ayahs': [
          {'numberInSurah': 1, 'numberInQuran': 1, 'text': 'نص اصطناعي للاختبار وليس آية قرآنية.'},
          {'numberInSurah': 2, 'numberInQuran': 2, 'text': 'نص ثانٍ اصطناعي للاختبار وليس آية قرآنية.'},
        ],
      },
    );

    await database.importPassagesForReview([passage]);
    final repository = QuranRepository(database);
    expect((await repository.loadApprovedCatalog()).surahs, isEmpty);

    await database.reviewPendingContent(
      contentId: passage.id,
      decision: 'approved',
      reviewerName: 'مراجع الاختبار',
      note: 'بيانات الاختبار مستوفية للمخطط البنيوي المطلوب.',
    );

    final catalog = await repository.loadApprovedCatalog();
    expect(catalog.surahs, hasLength(1));
    expect(catalog.availableSurahCount, 1);
    expect(catalog.surahs.single.ayahs, hasLength(2));
    expect(await repository.getApprovedSurah(passage.id), isNotNull);
    final verseSearch = await repository.loadApprovedCatalog(query: 'نص ثانٍ');
    expect(verseSearch.surahs.map((surah) => surah.contentId), [passage.id]);
    expect(verseSearch.availableSurahCount, 1);

    await repository.saveReadingPosition(surah: catalog.surahs.single, ayahIndex: 1);
    final progress = await repository.latestReadingProgress();
    expect(progress?.targetId, passage.id);
    expect(progress?.position, 1);
    expect(progress?.totalUnits, 2);

    await repository.bookmarkAyah(surah: catalog.surahs.single, ayahIndex: 0);
    final bookmarks = await repository.listAyahBookmarks();
    expect(bookmarks, hasLength(1));
    expect(bookmarks.single.position, 0);
    expect(bookmarks.single.targetId, 'quran-surah-001|ayah:1');
  });
  test('hides duplicate surah numbers and reports incomplete catalogue', () async {
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);

    const source = SourceReference(
      sourceTitle: 'مصدر اختباري',
      author: 'جهة الاختبار',
      edition: 'طبعة اختبارية',
      rightsStatement: 'بيان حقوق مخصص للاختبار',
      rightsStatus: 'open_license',
      licenseId: 'CC-BY-4.0',
      rightsEvidenceUrl: 'https://example.org/test-rights',
    );

    AttributedPassage testSurah(String id, String title) => AttributedPassage(
          id: id,
          contentType: 'quran',
          title: title,
          text: 'نص اختباري غير قرآني، لا يستخدم في المصحف.',
          source: source,
          metadata: {
            'surahNumber': 1,
            'ayahs': [
              {'numberInSurah': 1, 'text': 'نص اصطناعي للاختبار فقط.'},
            ],
          },
        );

    final first = testSurah('duplicate-surah-a', 'سجل اختبار أول');
    final second = testSurah('duplicate-surah-b', 'سجل اختبار ثانٍ');
    await database.importPassagesForReview([first, second]);
    for (final passage in [first, second]) {
      await database.reviewPendingContent(
        contentId: passage.id,
        decision: 'approved',
        reviewerName: 'مراجع الاختبار',
        note: 'اعتماد سجل اصطناعي لاختبار اكتشاف التكرار.',
      );
    }

    final catalog = await QuranRepository(database).loadApprovedCatalog();
    expect(catalog.surahs, isEmpty);
    expect(catalog.availableSurahCount, 0);
    expect(catalog.duplicateSurahNumbers, [1]);
    expect(catalog.invalidRecordCount, 2);
    expect(catalog.missingSurahNumbers, hasLength(114));
    expect(catalog.isComplete, isFalse);
    expect(await QuranRepository(database).getApprovedSurah(first.id), isNull);

    // Searching one duplicate title must not make the remaining duplicate
    // disappear from catalogue validation.
    final searched = await QuranRepository(database).loadApprovedCatalog(query: 'أول');
    expect(searched.surahs, isEmpty);
    expect(searched.availableSurahCount, 0);
    expect(searched.duplicateSurahNumbers, [1]);
  });

}
