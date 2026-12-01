import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:khazaen_al_huda/core/content/source_reference.dart';
import 'package:khazaen_al_huda/core/database/khazaen_database.dart';
import 'package:khazaen_al_huda/features/content_import/application/content_import_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<KhazaenDatabase> openDatabaseForTest() {
    return KhazaenDatabase.openAtPath(inMemoryDatabasePath);
  }

  test('local diagnostics report healthy schema and privacy-safe aggregate counts', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    final report = await database.runIntegrityDiagnostics();

    expect(report.schemaVersion, 9);
    expect(report.integrityOk, isTrue);
    expect(report.foreignKeyViolations, 0);
    expect(report.isHealthy, isTrue);
    expect(report.approvedContent, 0);
    expect(report.pendingContent, 0);
    expect(report.approvedBooks, 0);
    expect(report.pendingBooks, 0);
    expect(report.approvedAudioTracks, 0);
    expect(report.pendingAudioTracks, 0);
    expect(report.downloadedAudioTracks, 0);
    expect(report.pendingSyncOperations, 0);
    expect(report.remoteDeliveryCursor, 0);
  });

  test('creates schema and persists reading bookmarks and progress', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    await database.saveBookmark(
      id: 'quran-al-fatiha',
      targetType: 'quran_surah',
      targetId: '1',
      title: 'سورة الفاتحة',
      subtitle: 'علامة قراءة',
      position: 4,
    );
    final bookmarks = await database.listBookmarks(targetType: 'quran_surah');
    expect(bookmarks, hasLength(1));
    expect(bookmarks.single.position, 4);
    final bookmarkOperation = (await database.listSyncOutbox(limit: 10))
        .singleWhere((item) => item.entityType == 'reading_bookmark');
    expect(bookmarkOperation.payload?['targetType'], 'quran_surah');

    await database.saveReadingProgress(
      scope: 'quran',
      targetId: 'surah:1',
      position: 5,
      totalUnits: 7,
    );
    final progress = await database.getReadingProgress(
      scope: 'quran',
      targetId: 'surah:1',
    );
    expect(progress, isNotNull);
    expect(progress!.position, 5);
    expect(progress.totalUnits, 7);
  });

  test('diagnostic counts update after a review decision without exposing content', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    const passage = AttributedPassage(
      id: 'diagnostic-content-001',
      contentType: 'article',
      title: 'عنوان داخلي للاختبار',
      text: 'نص داخلي لا يدخل في تقرير التشخيص.',
      source: SourceReference(
        sourceTitle: 'مصدر اختبار التشخيص',
        author: 'مؤلف اختبار',
        edition: 'طبعة اختبار',
        rightsStatement: 'بيان حقوق اختباري',
        rightsStatus: 'open_license',
        licenseId: 'CC-BY-4.0',
        rightsEvidenceUrl: 'https://example.org/diagnostics-rights',
      ),
    );
    await database.importPassagesForReview([passage]);

    final pending = await database.runIntegrityDiagnostics();
    expect(pending.pendingContent, 1);
    expect(pending.approvedContent, 0);

    await database.reviewPendingContent(
      contentId: passage.id,
      decision: 'approved',
      reviewerName: 'QA',
      note: 'Approved in a local database test.',
    );

    final approved = await database.runIntegrityDiagnostics();
    expect(approved.pendingContent, 0);
    expect(approved.approvedContent, 1);
    expect(approved.isHealthy, isTrue);
  });

  test('imports fully attributed records into review queue, not public library', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);
    final service = ContentImportService(database);

    const payload = '''{
      "schemaVersion": 1,
      "passages": [
        {
          "id": "dua-test-001",
          "contentType": "dua",
          "title": "عنوان المادة",
          "text": "نص أُدخل للمراجعة وليس نصاً معتمداً للنشر.",
          "metadata": {"language": "ar"},
          "source": {
            "sourceTitle": "مصدر تجريبي",
            "author": "مؤلف تجريبي",
            "edition": "بيانات طبعة تجريبية",
            "rightsStatement": "ترخيص معلن في مستند المصدر",
            "rightsStatus": "open_license",
            "licenseId": "CC-BY-4.0",
            "rightsEvidenceUrl": "https://example.org/rights"
          }
        }
      ]
    }''';

    expect(await service.importJsonForReview(payload), 1);
    expect(await database.pendingReviewCount(), 1);
    expect(await database.searchApprovedContent(), isEmpty);
  });

  test('approves dua only with validated devotional category metadata and filters it', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    const passage = AttributedPassage(
      id: 'dua-morning-test',
      contentType: 'dua',
      title: 'دعاء صباحي للاختبار',
      text: 'نص اختبار لا يمثل دعاءً مأثوراً.',
      source: SourceReference(
        sourceTitle: 'مصدر مراجعة اختباري',
        author: 'جهة اختبار',
        edition: 'طبعة اختبار',
        rightsStatement: 'بيان حقوق تجريبي للاختبار',
        rightsStatus: 'open_license',
        licenseId: 'CC-BY-4.0',
        rightsEvidenceUrl: 'https://example.org/dua-rights',
      ),
      metadata: {
        'categoryKey': 'morning_evening',
        'sequenceNumber': 2,
      },
    );

    await database.importPassagesForReview([passage]);
    await database.reviewPendingContent(
      contentId: passage.id,
      decision: 'approved',
      reviewerName: 'مراجع اختبار',
      note: 'تم التحقق من بيانات التصنيف في اختبار الوحدة.',
    );

    final allDuas = await database.searchApprovedDevotionalContent(contentType: 'dua');
    final morning = await database.searchApprovedDevotionalContent(
      contentType: 'dua',
      categoryKey: 'morning_evening',
    );
    expect(allDuas, hasLength(1));
    expect(morning, hasLength(1));
    expect(morning.single.categoryKey, 'morning_evening');
    expect(morning.single.sequenceNumber, 2);
    expect(await database.searchApprovedDevotionalContent(
      contentType: 'ziyarat',
    ), isEmpty);
  });

  test('prevents approval of dua with missing category metadata', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    const passage = AttributedPassage(
      id: 'dua-legacy-no-category',
      contentType: 'dua',
      title: 'دعاء قديم ببيانات ناقصة',
      text: 'نص محفوظ للمراجعة فقط.',
      source: SourceReference(
        sourceTitle: 'مصدر',
        author: 'مؤلف',
        edition: 'طبعة',
        rightsStatement: 'بيان حقوق للاختبار',
        rightsStatus: 'open_license',
        licenseId: 'CC-BY-4.0',
        rightsEvidenceUrl: 'https://example.org/rights',
      ),
      metadata: {'language': 'ar'},
    );

    await database.importPassagesForReview([passage]);
    await expectLater(
      database.reviewPendingContent(
        contentId: passage.id,
        decision: 'approved',
        reviewerName: 'مراجع اختبار',
        note: 'بيانات التصنيف غير مكتملة ولا يمكن اعتمادها.',
      ),
      throwsA(isA<FormatException>()),
    );
    expect(await database.pendingReviewCount(), 1);
    expect(await database.reviewEventCountFor(passage.id), 0);
  });

  test('validates ziyarat weekdays and occasion metadata', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    const source = SourceReference(
      sourceTitle: 'مصدر اختبار',
      author: 'مؤلف اختبار',
      edition: 'طبعة اختبار',
      rightsStatement: 'بيان حقوق للاختبار',
      rightsStatus: 'open_license',
      licenseId: 'CC-BY-4.0',
      rightsEvidenceUrl: 'https://example.org/rights',
    );
    const invalid = AttributedPassage(
      id: 'ziyarat-weekday-invalid',
      contentType: 'ziyarat',
      title: 'زيارة يومية للاختبار',
      text: 'نص غير مأثور للاختبار.',
      source: source,
      metadata: {'categoryKey': 'weekdays', 'weekdayIndex': 8},
    );
    await expectLater(
      database.importPassagesForReview([invalid]),
      throwsA(isA<ContentImportException>()),
    );

    const missingOccasion = AttributedPassage(
      id: 'ziyarat-occasion-invalid',
      contentType: 'ziyarat',
      title: 'زيارة مناسبة للاختبار',
      text: 'نص غير مأثور للاختبار.',
      source: source,
      metadata: {'categoryKey': 'occasions'},
    );
    await database.importPassagesForReview([missingOccasion]);
    await expectLater(
      database.reviewPendingContent(
        contentId: missingOccasion.id,
        decision: 'approved',
        reviewerName: 'مراجع اختبار',
        note: 'يجب تحديد المناسبة قبل الاعتماد.',
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects a passage without rights evidence', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    const passage = AttributedPassage(
      id: 'unverified-1',
      contentType: 'dua',
      title: 'مادة غير مكتملة',
      text: 'نص تجريبي',
      source: SourceReference(
        sourceTitle: 'كتاب',
        author: 'مؤلف',
        edition: 'طبعة',
        rightsStatement: 'الحقوق غير محسومة',
      ),
    );

    await expectLater(
      database.importPassagesForReview([passage]),
      throwsA(isA<ContentImportException>()),
    );
    expect(await database.pendingReviewCount(), 0);
  });

  test('rolls back database writes when a later record conflicts', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    const source = SourceReference(
      sourceTitle: 'مصدر موثق',
      author: 'مؤلف',
      edition: 'الطبعة الأولى',
      rightsStatement: 'ترخيص معلن',
      rightsStatus: 'open_license',
      licenseId: 'CC-BY-4.0',
      rightsEvidenceUrl: 'https://example.org/license',
    );
    const alreadyStored = AttributedPassage(
      id: 'existing-id',
      contentType: 'article',
      title: 'مادة سابقة',
      text: 'نص المادة السابقة',
      source: source,
    );
    const firstInBatch = AttributedPassage(
      id: 'new-id',
      contentType: 'article',
      title: 'مادة جديدة',
      text: 'نص المادة الجديدة',
      source: source,
    );
    const duplicateInDatabase = AttributedPassage(
      id: 'existing-id',
      contentType: 'article',
      title: 'مادة مكررة',
      text: 'نص مكرر',
      source: source,
    );

    await database.importPassagesForReview([alreadyStored]);
    await expectLater(
      database.importPassagesForReview([firstInBatch, duplicateInDatabase]),
      throwsA(isA<DatabaseException>()),
    );
    // The first insert in the second batch must also be rolled back.
    expect(await database.pendingReviewCount(), 1);
  });

  test('rejects unknown schema and unsupported content types before database writes', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);
    final service = ContentImportService(database);

    expect(
      () => service.parsePayload('{"schemaVersion":2,"passages":[]}'),
      throwsA(isA<ContentImportException>()),
    );
    expect(await database.pendingReviewCount(), 0);
  });

  test('upgrades an existing Build 04 schema v1 database through the current schema', () async {
    final directory = await Directory.systemTemp.createTemp('khazaen-migration-');
    final path = p.join(directory.path, 'legacy-v1.db');

    final legacy = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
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
              review_status TEXT NOT NULL DEFAULT 'pending_review',
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL,
              FOREIGN KEY (source_id) REFERENCES source_references(id) ON DELETE RESTRICT
            )
          ''');
          await db.insert('source_references', {
            'id': 'legacy-source',
            'source_title': 'مصدر قديم',
            'author': 'جهة النشر',
            'edition': 'الطبعة الأولى',
            'rights_statement': 'بيان الحقوق الموثق',
            'rights_status': 'open_license',
            'license_id': 'CC-BY-4.0',
            'rights_evidence_url': 'https://example.org/legacy-rights',
            'created_at': DateTime.now().toUtc().toIso8601String(),
          });
          await db.insert('content_entries', {
            'id': 'legacy-article',
            'content_type': 'article',
            'title': 'مادة قديمة',
            'body': 'محتوى محفوظ من الإصدار السابق.',
            'metadata_json': '{}',
            'source_id': 'legacy-source',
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
      expect(await upgraded.searchApprovedLibraryBooks(), isEmpty);
      expect(await upgraded.listPendingContentReview(), hasLength(1));
      await upgraded.reviewPendingContent(
        contentId: 'legacy-article',
        decision: 'approved',
        reviewerName: 'مراجع الترقية',
        note: 'تم فحص سجل الترقية للحفاظ على البيانات.',
      );
      expect(await upgraded.reviewEventCountFor('legacy-article'), 1);
      expect(await upgraded.pendingReviewCount(), 0);
    } finally {
      await upgraded.close();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });

  test('schema v3 migration adds devotional indexes without losing approved entries', () async {
    final directory = await Directory.systemTemp.createTemp('khazaen-v3-migration-');
    final path = p.join(directory.path, 'legacy-v3.db');
    final legacy = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE source_references (
              id TEXT PRIMARY KEY NOT NULL,
              source_title TEXT NOT NULL,
              author TEXT NOT NULL,
              edition TEXT NOT NULL,
              rights_statement TEXT NOT NULL DEFAULT '',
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
          await db.execute('''
            CREATE TABLE content_review_events (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              content_id TEXT NOT NULL,
              decision TEXT NOT NULL,
              reviewer_name TEXT NOT NULL,
              note TEXT NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');
          await db.insert('source_references', {
            'id': 'legacy-source',
            'source_title': 'مصدر محفوظ',
            'author': 'مؤلف محفوظ',
            'edition': 'طبعة محفوظة',
            'created_at': DateTime.now().toUtc().toIso8601String(),
          });
          await db.insert('content_entries', {
            'id': 'legacy-approved-dua',
            'content_type': 'dua',
            'title': 'مادة قديمة مصنفة لاحقاً',
            'body': 'نص محفوظ للاختبار وليس نصاً مأثوراً.',
            'metadata_json': '{"categoryKey":"daily"}',
            'source_id': 'legacy-source',
            'review_status': 'approved',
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
      expect(await upgraded.listPendingContentReview(), hasLength(1));
      expect(await upgraded.searchApprovedDevotionalContent(
        contentType: 'dua',
      ), isEmpty);
      expect(await upgraded.getApprovedContentById('legacy-approved-dua'), isNull);
      await upgraded.reviewPendingContent(
        contentId: 'legacy-approved-dua',
        decision: 'approved',
        reviewerName: 'مراجع ترقية',
        note: 'تمت إعادة مراجعة تصنيف المادة في اختبار الترقية.',
      );
      final restored = await upgraded.searchApprovedDevotionalContent(
        contentType: 'dua',
        categoryKey: 'daily',
      );
      expect(restored, hasLength(1));
      expect(restored.single.categoryKey, 'daily');
    } finally {
      await upgraded.close();
      if (await directory.exists()) await directory.delete(recursive: true);
    }
  });

  test('human review moves content out of the queue and writes an audit event', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    const source = SourceReference(
      sourceTitle: 'مصدر مصحفي موثق',
      author: 'جهة النشر',
      edition: 'بيانات الطبعة',
      rightsStatement: 'بيان حقوق الاستخدام ومصدره موضح في الدليل',
      rightsStatus: 'open_license',
      licenseId: 'CC-BY-4.0',
      rightsEvidenceUrl: 'https://example.org/quran-rights',
    );
    const passage = AttributedPassage(
      id: 'quran-surah-test',
      contentType: 'quran',
      title: 'سورة اختبار',
      text: 'هذا نص اختبار بنيوي وليس آيات قرآنية.',
      source: source,
      metadata: {
        'surahNumber': 1,
        'ayahs': [
          {'numberInSurah': 1, 'numberInQuran': 1, 'text': 'نص اختبار غير قرآني'},
        ],
      },
    );

    await database.importPassagesForReview([passage]);
    expect(await database.pendingReviewCount(), 1);
    expect(await database.listPendingContentReview(), hasLength(1));
    expect((await database.listPendingContentReview()).single.metadata['surahNumber'], 1);
    expect(await database.searchApprovedContent(contentType: 'quran'), isEmpty);

    await database.reviewPendingContent(
      contentId: passage.id,
      decision: 'approved',
      reviewerName: 'مراجع المحتوى',
      note: 'تم التحقق من المصدر والبيانات لهذا الاختبار.',
    );

    expect(await database.pendingReviewCount(), 0);
    final approved = await database.searchApprovedContent(contentType: 'quran');
    expect(approved, hasLength(1));
    expect(approved.single.metadata['surahNumber'], 1);
    expect(await database.reviewEventCountFor(passage.id), 1);

    await expectLater(
      database.reviewPendingContent(
        contentId: passage.id,
        decision: 'approved',
        reviewerName: 'مراجع آخر',
        note: 'محاولة مراجعة مكررة للاختبار.',
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('does not approve Quran entries with malformed verse metadata', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);
    const passage = AttributedPassage(
      id: 'quran-invalid-test',
      contentType: 'quran',
      title: 'سجل قرآني غير مكتمل',
      text: 'نص محتوى للاختبار.',
      source: SourceReference(
        sourceTitle: 'مصدر اختبار',
        author: 'جهة الاختبار',
        edition: 'طبعة اختبار',
        rightsStatement: 'بيان الحقوق للاختبار',
        rightsStatus: 'open_license',
        licenseId: 'CC-BY-4.0',
        rightsEvidenceUrl: 'https://example.org/test-rights',
      ),
      metadata: {'surahNumber': 1, 'ayahs': []},
    );

    await database.importPassagesForReview([passage]);
    await expectLater(
      database.reviewPendingContent(
        contentId: passage.id,
        decision: 'approved',
        reviewerName: 'مراجع اختبار',
        note: 'لا ينبغي اعتماد البيانات البنيوية الناقصة.',
      ),
      throwsA(isA<FormatException>()),
    );
    expect(await database.pendingReviewCount(), 1);
    expect(await database.reviewEventCountFor(passage.id), 0);
  });

  test('queues bookmark and reading progress writes for account sync', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    await database.saveBookmark(
      id: 'sync-bookmark-1',
      targetType: 'quran_ayah',
      targetId: '1:2',
      title: 'علامة آية',
      position: 2,
    );
    await database.saveReadingProgress(
      scope: 'quran',
      targetId: 'surah:1',
      position: 4,
      totalUnits: 7,
    );

    final queued = await database.listSyncOutbox();
    expect(queued, hasLength(2));
    expect(queued.map((item) => item.entityType).toSet(), {
      'reading_bookmark',
      'reading_progress',
    });
    expect(queued.every((item) => RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(item.operationId)), isTrue);
    expect(await database.listSyncableReadingProgress(), hasLength(1));
  });

  test('coalesces local edits and preserves a newer queued edit after acknowledgement', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    await database.enqueueSyncOperation(
      entityType: 'favorite',
      recordId: 'favorite-quran',
      action: 'upsert',
      payload: {
        'id': 'favorite-quran',
        'title': 'القرآن',
        'category': 'quran',
        'route': '/quran',
        'description': '',
      },
    );
    final first = (await database.listSyncOutbox()).single;

    await database.enqueueSyncOperation(
      entityType: 'favorite',
      recordId: 'favorite-quran',
      action: 'upsert',
      payload: {
        'id': 'favorite-quran',
        'title': 'القرآن الكريم',
        'category': 'quran',
        'route': '/quran',
        'description': 'تعديل محلي أحدث',
      },
    );
    var pending = (await database.listSyncOutbox()).single;
    expect(pending.operationId, isNot(equals(first.operationId)));
    expect(pending.baseVersion, 0);
    expect(pending.payload?['title'], 'القرآن الكريم');

    await database.acknowledgeSyncOperation(
      operationId: first.operationId,
      entityType: first.entityType,
      recordId: first.recordId,
      serverVersion: 1,
    );
    pending = (await database.listSyncOutbox()).single;
    expect(pending.baseVersion, 1);

    final echoed = await database.applyRemoteSyncRecord(
      entityType: 'favorite',
      recordId: 'favorite-quran',
      action: 'upsert',
      payload: {
        'id': 'favorite-quran',
        'title': 'القرآن',
        'category': 'quran',
        'route': '/quran',
        'description': '',
      },
      serverVersion: 1,
    );
    expect(echoed, isFalse);
    expect(await database.syncOutboxCount(), 1);

    final newerRemote = await database.applyRemoteSyncRecord(
      entityType: 'favorite',
      recordId: 'favorite-quran',
      action: 'upsert',
      payload: {
        'id': 'favorite-quran',
        'title': 'نسخة خادم أحدث',
        'category': 'quran',
        'route': '/quran',
        'description': '',
      },
      serverVersion: 2,
    );
    expect(newerRemote, isTrue);
    expect(await database.syncOutboxCount(), 0);
  });

  test('applies remote progress and bookmarks without echoing them back', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    final progressApplied = await database.applyRemoteSyncRecord(
      entityType: 'reading_progress',
      recordId: 'quran::surah:2',
      action: 'upsert',
      payload: {
        'scope': 'quran',
        'targetId': 'surah:2',
        'position': 8,
        'totalUnits': 286,
      },
      serverVersion: 1,
    );
    expect(progressApplied, isTrue);
    final progress = await database.getReadingProgress(scope: 'quran', targetId: 'surah:2');
    expect(progress?.position, 8);

    final bookmarkApplied = await database.applyRemoteSyncRecord(
      entityType: 'reading_bookmark',
      recordId: 'remote-bookmark',
      action: 'upsert',
      payload: {
        'id': 'remote-bookmark',
        'targetType': 'quran_ayah',
        'targetId': '2:8',
        'title': 'آية محفوظة',
        'subtitle': null,
        'position': 8,
      },
      serverVersion: 1,
    );
    expect(bookmarkApplied, isTrue);
    expect(await database.syncOutboxCount(), 0);
    final bookmarks = await database.listBookmarks();
    expect(bookmarks.single.id, 'remote-bookmark');
  });

  test('binds local sync queue to one account and rejects accidental account switching', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    await database.bindSyncUser('user-one');
    await expectLater(database.bindSyncUser('user-two'), throwsA(isA<StateError>()));
    await database.resetSyncBinding(newUserId: 'user-two');
    expect(await database.getBoundSyncUserId(), 'user-two');
    expect(await database.syncOutboxCount(), 0);
  });

  test('updates and removes a bookmark without duplicating its target', () async {
    final database = await openDatabaseForTest();
    addTearDown(database.close);

    await database.saveBookmark(
      id: 'bookmark-one',
      targetType: 'book',
      targetId: 'book-12',
      title: 'كتاب تجريبي',
    );
    await database.saveBookmark(
      id: 'bookmark-two',
      targetType: 'book',
      targetId: 'book-12',
      title: 'عنوان محدث',
    );

    var bookmarks = await database.listBookmarks();
    expect(bookmarks, hasLength(1));
    expect(bookmarks.single.id, 'bookmark-two');
    expect(bookmarks.single.title, 'عنوان محدث');

    await database.deleteBookmark('bookmark-two');
    bookmarks = await database.listBookmarks();
    expect(bookmarks, isEmpty);
  });
}
