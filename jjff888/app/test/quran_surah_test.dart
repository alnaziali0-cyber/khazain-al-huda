import 'package:flutter_test/flutter_test.dart';
import 'package:khazaen_al_huda/core/database/khazaen_database.dart';
import 'package:khazaen_al_huda/features/quran/domain/quran_surah.dart';

void main() {
  StoredContentEntry makeEntry({required List<Object?> ayahs}) {
    return StoredContentEntry(
      id: 'quran-surah-1',
      contentType: 'quran',
      title: 'سورة تجريبية',
      text: 'نص موحد مطابق للمحتوى المستورد',
      sourceTitle: 'المصدر الموثق',
      author: 'جهة النشر',
      edition: 'الطبعة المعتمدة',
      reviewStatus: 'approved',
      createdAt: DateTime.utc(2026, 1, 1),
      metadata: {
        'surahNumber': 1,
        'revelationType': 'meccan',
        'ayahs': ayahs,
      },
    );
  }

  test('parses an approved structurally valid surah record', () {
    final surah = QuranSurah.fromApprovedEntry(makeEntry(ayahs: [
      {'numberInSurah': 1, 'numberInQuran': 1, 'text': 'نص الآية الأولى'},
      {'numberInSurah': 2, 'numberInQuran': 2, 'text': 'نص الآية الثانية'},
    ]));

    expect(surah.number, 1);
    expect(surah.ayahs, hasLength(2));
    expect(surah.ayahs.last.numberInQuran, 2);
    expect(surah.sourceTitle, 'المصدر الموثق');
  });

  test('rejects a record that is not editorially approved', () {
    final entry = makeEntry(ayahs: [
      {'numberInSurah': 1, 'text': 'نص'},
    ]);
    final pending = StoredContentEntry(
      id: entry.id,
      contentType: entry.contentType,
      title: entry.title,
      text: entry.text,
      sourceTitle: entry.sourceTitle,
      author: entry.author,
      edition: entry.edition,
      reviewStatus: 'pending_review',
      createdAt: entry.createdAt,
      metadata: entry.metadata,
    );

    expect(
      () => QuranSurah.fromApprovedEntry(pending),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects non-sequential ayah numbering and missing text', () {
    expect(
      () => QuranSurah.fromApprovedEntry(makeEntry(ayahs: [
        {'numberInSurah': 2, 'text': 'نص الآية'},
      ])),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => QuranSurah.fromApprovedEntry(makeEntry(ayahs: [
        {'numberInSurah': 1, 'text': '   '},
      ])),
      throwsA(isA<FormatException>()),
    );
  });
}
