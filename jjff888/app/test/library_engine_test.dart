import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:khazaen_al_huda/core/database/khazaen_database.dart';
import 'package:khazaen_al_huda/features/library/application/library_import_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('book import is pending until review, then searchable and readable', () async {
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);
    final service = LibraryImportService(database);
    const payload = '''
    {
      "schemaVersion": 1,
      "books": [
        {
          "id": "book-ethics-001",
          "title": "مبادئ الأخلاق",
          "category": "الأخلاق",
          "description": "كتاب اختبار بنيوي لا يمثل مصدراً دينياً حقيقياً.",
          "language": "ar",
          "source": {
            "sourceTitle": "مصدر اختبار وهمي",
            "author": "مؤلف اختباري",
            "edition": "الطبعة التجريبية الأولى",
            "rightsStatement": "بيانات حقوق اصطناعية لأغراض الاختبار فقط",
            "rightsStatus": "open_license",
            "licenseId": "CC-BY-4.0",
            "rightsEvidenceUrl": "https://example.org/test-rights"
          },
          "chapters": [
            {
              "id": "book-ethics-001-chapter-1",
              "number": 1,
              "title": "الفصل الأول",
              "text": "نص تجريبي يحتوي علامة % لاختبار البحث الآمن.",
              "pageStart": 1,
              "pageEnd": 4
            },
            {
              "id": "book-ethics-001-chapter-2",
              "number": 2,
              "title": "الفصل الثاني",
              "text": "محتوى تجريبي ثانٍ للاختبار.",
              "pageStart": 5,
              "pageEnd": 8
            }
          ]
        }
      ]
    }
    ''';

    expect(await service.importJsonForReview(payload), 1);
    expect(await database.pendingLibraryBookCount(), 1);
    expect(await database.searchApprovedLibraryBooks(), isEmpty);
    final pending = await database.listPendingLibraryBooks();
    expect(pending, hasLength(1));
    expect(pending.single.chapterCount, 2);

    await database.reviewPendingLibraryBook(
      bookId: 'book-ethics-001',
      decision: 'approved',
      reviewerName: 'مراجع الاختبار',
      note: 'تم فحص بيانات الحزمة الاصطناعية لأغراض الاختبار.',
    );

    expect(await database.pendingLibraryBookCount(), 0);
    final books = await database.searchApprovedLibraryBooks(query: 'علامة %');
    expect(books, hasLength(1));
    expect(books.single.title, 'مبادئ الأخلاق');
    final book = await database.getApprovedLibraryBookById('book-ethics-001');
    expect(book?.chapterCount, 2);
    final chapters = await database.listApprovedLibraryChapters('book-ethics-001');
    expect(chapters.map((item) => item.number), [1, 2]);
    expect(
      await database.getApprovedLibraryChapterById(
        bookId: 'book-ethics-001',
        chapterId: 'book-ethics-001-chapter-2',
      ),
      isNotNull,
    );

    await database.saveReadingProgress(
      scope: 'library_book',
      targetId: 'book-ethics-001',
      position: 2,
      totalUnits: 2,
    );
    expect(
      (await database.getReadingProgress(scope: 'library_book', targetId: 'book-ethics-001'))?.position,
      2,
    );
    await database.saveBookmark(
      id: 'library_bookmark_ch1',
      targetType: 'library_chapter',
      targetId: 'book-ethics-001-chapter-1',
      title: 'الفصل الأول',
      subtitle: 'مبادئ الأخلاق',
      position: 1,
    );
    expect(await database.listBookmarks(targetType: 'library_chapter'), hasLength(1));
    expect(await database.libraryReviewEventCountFor('book-ethics-001'), 1);
  });

  test('rejected book and its chapters never appear in public queries', () async {
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);
    final service = LibraryImportService(database);
    final payload = _singleBookPayload(bookId: 'book-to-reject');
    await service.importJsonForReview(payload);
    await database.reviewPendingLibraryBook(
      bookId: 'book-to-reject',
      decision: 'rejected',
      reviewerName: 'مراجع الاختبار',
      note: 'تم رفض السجل في اختبار دورة المراجعة.',
    );

    expect(await database.searchApprovedLibraryBooks(), isEmpty);
    expect(await database.getApprovedLibraryBookById('book-to-reject'), isNull);
    expect(await database.listApprovedLibraryChapters('book-to-reject'), isEmpty);
  });

  test('import parser rejects chapter gaps and missing rights evidence', () async {
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);
    final service = LibraryImportService(database);

    final gapPayload = _singleBookPayload(bookId: 'book-gap').replace(
      '"number": 1',
      '"number": 2',
    );
    expect(() => service.parsePayload(gapPayload), throwsA(isA<LibraryImportException>()));

    final noEvidencePayload = _singleBookPayload(bookId: 'book-no-evidence')
        .replace('"rightsEvidenceUrl": "https://example.org/test-rights",', '');
    expect(() => service.parsePayload(noEvidencePayload), throwsA(isA<LibraryImportException>()));
    expect(await database.pendingLibraryBookCount(), 0);
  });

  test('v2 database upgrade creates library tables and preserves old pending content', () async {
    final directory = await Directory.systemTemp.createTemp('khazaen-v2-to-v3-');
    final path = p.join(directory.path, 'build05-v2.db');
    final legacy = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE source_references (
              id TEXT PRIMARY KEY NOT NULL,
              source_title TEXT NOT NULL,
              author TEXT NOT NULL,
              edition TEXT NOT NULL,
              rights_statement TEXT NOT NULL,
              rights_status TEXT,
              license_id TEXT,
              rights_evidence_url TEXT,
              publisher TEXT,
              volume INTEGER,
              page INTEGER,
              chapter TEXT,
              source_url TEXT,
              accessed_at TEXT,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE content_entries (
              id TEXT PRIMARY KEY NOT NULL,
              content_type TEXT NOT NULL,
              title TEXT NOT NULL,
              body TEXT NOT NULL,
              metadata_json TEXT NOT NULL DEFAULT '{}',
              source_id TEXT NOT NULL,
              review_status TEXT NOT NULL,
              reviewed_at TEXT,
              reviewed_by TEXT,
              review_note TEXT,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )
          ''');
          await db.insert('source_references', {
            'id': 'old-source',
            'source_title': 'مصدر قديم',
            'author': 'مؤلف قديم',
            'edition': 'طبعة قديمة',
            'rights_statement': 'حالة الحقوق القديمة',
            'created_at': DateTime.now().toUtc().toIso8601String(),
          });
          await db.insert('content_entries', {
            'id': 'old-pending-entry',
            'content_type': 'article',
            'title': 'مادة محفوظة من Build 05',
            'body': 'يجب أن تبقى بعد الترقية.',
            'metadata_json': '{}',
            'source_id': 'old-source',
            'review_status': 'pending_review',
            'created_at': DateTime.now().toUtc().toIso8601String(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          });
        },
      ),
    );
    await legacy.close();

    final upgraded = await KhazaenDatabase.openAtPath(path);
    try {
      expect(await upgraded.pendingReviewCount(), 1);
      expect(await upgraded.pendingLibraryBookCount(), 0);
      final tableRows = await databaseFactory.databaseExists(path);
      expect(tableRows, isTrue);
      // The new table is queried by the public repository, proving it exists.
      expect(await upgraded.searchApprovedLibraryBooks(), isEmpty);
    } finally {
      await upgraded.close();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });
}

String _singleBookPayload({required String bookId}) => '''
{
  "schemaVersion": 1,
  "books": [
    {
      "id": "$bookId",
      "title": "كتاب اختبار",
      "category": "اختبار",
      "description": "حزمة اصطناعية للاختبارات البرمجية فقط.",
      "language": "ar",
      "source": {
        "sourceTitle": "مصدر اختبار وهمي",
        "author": "مؤلف اختباري",
        "edition": "طبعة اختبارية",
        "rightsStatement": "بيانات حقوق اصطناعية للاختبار",
        "rightsStatus": "open_license",
        "licenseId": "CC-BY-4.0",
        "rightsEvidenceUrl": "https://example.org/test-rights",
        "url": "https://example.org/test-book"
      },
      "chapters": [
        {
          "id": "$bookId-chapter-1",
          "number": 1,
          "title": "الفصل التجريبي",
          "text": "نص اصطناعي للاختبار وليس محتوى منشوراً.",
          "pageStart": 1,
          "pageEnd": 2
        }
      ]
    }
  ]
}
''';
