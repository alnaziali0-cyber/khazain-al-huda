import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:khazaen_al_huda/core/database/khazaen_database.dart';
import 'package:khazaen_al_huda/core/sync/sync_api_client.dart';
import 'package:khazaen_al_huda/features/content_delivery/application/content_delivery_sync_service.dart';

class _FakeDeliveryApi extends SyncApiClient {
  _FakeDeliveryApi(
    this.events, {
    this.pageLimit = 5,
    this.hasMoreOverride,
    this.statusCursorOverride,
  }) : super(baseUrl: 'https://content.example.test');

  final List<Map<String, dynamic>> events;
  final int pageLimit;
  final bool? hasMoreOverride;
  final int? statusCursorOverride;
  final requestedLimits = <int>[];

  @override
  Future<Map<String, dynamic>> fetchEditorialDeliveryStatus() async => {
        'server_cursor': statusCursorOverride ?? (events.isEmpty ? 0 : events.last['cursor']),
        'page_limit': pageLimit,
        'supported_content_types': ['quran', 'dua', 'ziyarat', 'library', 'audio', 'tasbih', 'article'],
      };

  @override
  Future<Map<String, dynamic>> fetchEditorialDeliveryChanges({
    required int afterCursor,
    int limit = 5,
  }) async {
    requestedLimits.add(limit);
    final page = events.where((item) => (item['cursor'] as int) > afterCursor).take(limit).toList();
    final nextCursor = page.isEmpty ? afterCursor : page.last['cursor'] as int;
    final serverCursor = events.isEmpty ? 0 : events.last['cursor'] as int;
    return {
      'changes': page,
      'next_cursor': nextCursor,
      'server_cursor': serverCursor,
      'has_more': hasMoreOverride ?? nextCursor < serverCursor,
    };
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('approved publication updates local content without deleting bookmarks, then withdrawal hides it', () async {
    const remoteId = '4c3a4206-3c66-49d7-b20d-e44907e47a21';
    final first = _event(
      cursor: 1,
      remoteId: remoteId,
      version: 1,
      title: 'عنصر اختباري',
      body: 'نص محلي أول للاختبار وليس دعاءً مأثوراً.',
    );
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);

    final firstResult = await ContentDeliverySyncService(
      database: database,
      api: _FakeDeliveryApi([first]),
    ).synchronize();

    expect(firstResult.applied, 1);
    expect(firstResult.finalCursor, 1);
    final localId = 'remote_$remoteId';
    var entries = await database.searchApprovedDevotionalContent(contentType: 'dua');
    expect(entries, hasLength(1));
    expect(entries.single.id, localId);
    expect(entries.single.text, contains('أول'));
    // Assert the exact snake_case + nested source_metadata.source API contract.
    expect(entries.single.sourceTitle, 'مصدر اختباري غير حقيقي');
    expect(entries.single.author, 'مؤلف اختبار');
    expect(entries.single.edition, 'طبعة اختبارية');
    expect(entries.single.sourceUrl, 'https://publisher.example.test/source');

    await database.saveBookmark(
      id: 'bookmark-remote-dua',
      targetType: 'content',
      targetId: localId,
      title: 'عنصر محفوظ',
    );

    final second = _event(
      cursor: 2,
      remoteId: remoteId,
      version: 2,
      title: 'عنصر اختباري محدّث',
      body: 'نص محلي ثانٍ للاختبار وليس دعاءً مأثوراً.',
    );
    final updateResult = await ContentDeliverySyncService(
      database: database,
      api: _FakeDeliveryApi([first, second]),
    ).synchronize();

    expect(updateResult.applied, 1);
    entries = await database.searchApprovedDevotionalContent(contentType: 'dua');
    expect(entries, hasLength(1));
    expect(entries.single.title, 'عنصر اختباري محدّث');
    expect(entries.single.text, contains('ثانٍ'));
    expect(await database.listBookmarks(targetType: 'content'), hasLength(1));

    final withdraw = _withdrawEvent(cursor: 3, remoteId: remoteId, version: 3);
    final withdrawResult = await ContentDeliverySyncService(
      database: database,
      api: _FakeDeliveryApi([first, second, withdraw]),
    ).synchronize();

    expect(withdrawResult.withdrawn, 1);
    expect(await database.searchApprovedDevotionalContent(contentType: 'dua'), isEmpty);
    expect(await database.remoteDeliveryCursor(), 3);
    expect(await database.listBookmarks(targetType: 'content'), hasLength(1));
  });

  test('checksum mismatch does not advance the local delivery cursor', () async {
    final event = _event(
      cursor: 1,
      remoteId: 'a2f4ec10-e795-4a10-8c28-84f70b0c71ed',
      version: 1,
      title: 'اختبار البصمة',
      body: 'محتوى اختبار.',
    )..['sha256'] = List<String>.filled(64, '0').join();
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);

    final service = ContentDeliverySyncService(
      database: database,
      api: _FakeDeliveryApi([event]),
    );

    await expectLater(service.synchronize(), throwsA(isA<ContentDeliveryException>()));
    expect(await database.remoteDeliveryCursor(), 0);
    expect(await database.searchApprovedDevotionalContent(contentType: 'dua'), isEmpty);
  });

  test('typed Quran, library and audio publications land in their domain tables', () async {
    final events = <Map<String, dynamic>>[
      _typedEvent(
        cursor: 1,
        remoteId: 'a4bba2c8-1895-40ad-8a8a-3abcc30a1280',
        type: 'quran',
        key: 'test-surah-1',
        title: 'سورة اختبارية',
        body: 'نص تجريبي غير قرآني لاختبار البيانات فقط.',
        metadata: {
          'surahNumber': 1,
          'ayahs': [
            {'numberInSurah': 1, 'numberInQuran': 1, 'text': 'آية اصطناعية للاختبار'},
          ],
          'hasBasmala': true,
        },
      ),
      _typedEvent(
        cursor: 2,
        remoteId: 'cb260e80-b3c2-4a04-a55b-cc305c8a19b4',
        type: 'library',
        key: 'test-book-1',
        title: 'كتاب اختباري',
        body: 'ملخص كتاب صناعي للاختبار.',
        metadata: {
          'book': {
            'category': 'test',
            'description': 'بيانات اختبار فقط',
            'language': 'ar',
            'chapters': [
              {'number': 1, 'title': 'الفصل الأول', 'text': 'نص الفصل الأول للاختبار.', 'pageStart': 1, 'pageEnd': 2},
            ],
          },
        },
      ),
      _typedEvent(
        cursor: 3,
        remoteId: '6d89c6f8-0ec7-4c64-9ef4-84f29f37b2e8',
        type: 'audio',
        key: 'test-audio-1',
        title: 'مقطع صوتي اختباري',
        body: 'بيانات وصفية للمقطع.',
        metadata: {
          'track': {
            'category': 'quran',
            'streamUrl': 'https://media.example.test/sample.mp3',
            'artist': 'قارئ اختباري',
            'collection': 'اختبارات',
            'durationMs': 30000,
            'mimeType': 'audio/mpeg',
          },
        },
      ),
    ];
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);
  
    final result = await ContentDeliverySyncService(
      database: database,
      api: _FakeDeliveryApi(events),
    ).synchronize();
  
    expect(result.applied, 3);
    expect(await database.searchApprovedContent(contentType: 'quran', limit: 5000), hasLength(1));
    final books = await database.searchApprovedLibraryBooks();
    expect(books, hasLength(1));
    final chapters = await database.listApprovedLibraryChapters(books.single.id);
    expect(chapters, hasLength(1));
    final tracks = await database.searchApprovedAudioTracks();
    expect(tracks, hasLength(1));
    expect(tracks.single.streamUrl, 'https://media.example.test/sample.mp3');
  });

  test('audio asset updates invalidate old offline files and withdraw removes it from queue', () async {
    const remoteId = 'a19a76d4-5c67-42b3-b855-0d020fba455a';
    const localId = 'remote_a19a76d4-5c67-42b3-b855-0d020fba455a';
    final oldHash = 'a' * 64;
    final newHash = 'b' * 64;
    final first = _typedEvent(
      cursor: 1,
      remoteId: remoteId,
      version: 1,
      type: 'audio',
      key: 'test-audio-asset',
      title: 'مسار اختبار محفوظ',
      body: 'بيانات وصفية صوتية للاختبار.',
      metadata: {
        'track': {
          'category': 'quran',
          'streamUrl': 'https://media.example.test/old.mp3',
          'durationMs': 30000,
          'mimeType': 'audio/mpeg',
          'sha256': oldHash,
        },
      },
    );
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);

    await ContentDeliverySyncService(database: database, api: _FakeDeliveryApi([first])).synchronize();
    await database.saveAudioQueue([localId]);
    await database.saveAudioPlaybackProgress(trackId: localId, positionMs: 12345);
    await database.updateAudioDownload(
      trackId: localId,
      status: 'downloaded',
      localPath: '/app/support/KhazaenAlHuda/audio/old.mp3',
      bytesWritten: 1200,
      totalBytes: 1200,
      checksumSha256: oldHash,
      expectedStreamUrl: 'https://media.example.test/old.mp3',
      expectedSha256: oldHash,
    );

    final second = _typedEvent(
      cursor: 2,
      remoteId: remoteId,
      version: 2,
      type: 'audio',
      key: 'test-audio-asset',
      title: 'مسار اختبار محدث',
      body: 'بيانات وصفية صوتية محدثة للاختبار.',
      metadata: {
        'track': {
          'category': 'quran',
          'streamUrl': 'https://media.example.test/new.mp3',
          'durationMs': 30000,
          'mimeType': 'audio/mpeg',
          'sha256': newHash,
        },
      },
    );
    final result = await ContentDeliverySyncService(
      database: database,
      api: _FakeDeliveryApi([first, second]),
    ).synchronize();

    expect(result.applied, 1);
    expect(await database.searchApprovedAudioTracks(downloadedOnly: true), isEmpty);
    expect(await database.getAudioPlaybackPosition(localId), 0);
    expect(await database.loadAudioQueue(), [localId]);
    final cleanup = await database.listPendingAudioFileCleanup();
    expect(cleanup, hasLength(1));
    expect(cleanup.single.trackId, localId);
    expect(cleanup.single.localPath, '/app/support/KhazaenAlHuda/audio/old.mp3');

    await expectLater(
      database.updateAudioDownload(
        trackId: localId,
        status: 'downloaded',
        localPath: '/app/support/KhazaenAlHuda/audio/stale.mp3',
        bytesWritten: 1200,
        totalBytes: 1200,
        checksumSha256: oldHash,
        expectedStreamUrl: 'https://media.example.test/old.mp3',
        expectedSha256: oldHash,
      ),
      throwsA(isA<StateError>()),
    );

    final withdrawal = _withdrawEvent(
      cursor: 3,
      remoteId: remoteId,
      version: 3,
      contentType: 'audio',
      contentKey: 'test-audio-asset',
    );
    await ContentDeliverySyncService(
      database: database,
      api: _FakeDeliveryApi([first, second, withdrawal]),
    ).synchronize();
    expect(await database.searchApprovedAudioTracks(), isEmpty);
    expect(await database.loadAudioQueue(), isEmpty);
  });

  test('negotiates a smaller server page limit and verifies has_more against the cursor', () async {
    final first = _typedEvent(
      cursor: 1,
      remoteId: 'a5a7b76a-6c1a-4c6e-8b1b-1a5a7b76a001',
      type: 'dua', key: 'dua-page-one', title: 'عنصر أول', body: 'نص اختباري أول',
      metadata: {'categoryKey': 'daily'},
    );
    final second = _typedEvent(
      cursor: 2,
      remoteId: 'b6b8c87b-7d2b-4d7f-9c2c-2b6b8c87b002',
      type: 'dua', key: 'dua-page-two', title: 'عنصر ثانٍ', body: 'نص اختباري ثانٍ',
      metadata: {'categoryKey': 'daily'},
    );
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);
    final api = _FakeDeliveryApi([first, second], pageLimit: 1);

    final summary = await ContentDeliverySyncService(database: database, api: api).synchronize();

    expect(api.requestedLimits, [1, 1]);
    expect(summary.applied, 2);
    expect(summary.finalCursor, 2);
    expect(summary.hasMore, isFalse);
  });


  test('continues pagination when the publication stream grows after the status snapshot', () async {
    final events = List.generate(6, (index) => _typedEvent(
      cursor: index + 1,
      remoteId: '${(index + 1).toString().padLeft(8, '0')}-0000-4000-8000-${(index + 1).toString().padLeft(12, '0')}',
      type: 'dua',
      key: 'dua-growing-stream-${index + 1}',
      title: 'عنصر ${index + 1}',
      body: 'محتوى اختباري ${index + 1}',
      metadata: {'categoryKey': 'daily'},
    ));
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);

    final summary = await ContentDeliverySyncService(
      database: database,
      api: _FakeDeliveryApi(events, statusCursorOverride: 5),
    ).synchronize();

    expect(summary.applied, 6);
    expect(summary.finalCursor, 6);
    expect(summary.serverCursor, 6);
    expect(summary.hasMore, isFalse);
  });

  test('rejects an inconsistent has_more flag without advancing the cursor', () async {
    final event = _typedEvent(
      cursor: 1,
      remoteId: 'c7c9d98c-8e3c-4e80-ad3d-3c7c9d98c003',
      type: 'dua', key: 'dua-invalid-page', title: 'اختبار', body: 'نص اختبار',
      metadata: {'categoryKey': 'daily'},
    );
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);

    await expectLater(
      ContentDeliverySyncService(
        database: database,
        api: _FakeDeliveryApi([event], hasMoreOverride: true),
      ).synchronize(),
      throwsA(isA<ContentDeliveryException>()),
    );
    expect(await database.remoteDeliveryCursor(), 0);
  });

  test('rejects server page limits above the negotiated safety maximum', () async {
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);

    await expectLater(
      ContentDeliverySyncService(
        database: database,
        api: _FakeDeliveryApi(const [], pageLimit: 6),
      ).synchronize(),
      throwsA(isA<ContentDeliveryException>()),
    );
    expect(await database.remoteDeliveryCursor(), 0);
  });

}

Map<String, dynamic> _event({
  required int cursor,
  required String remoteId,
  required int version,
  required String title,
  required String body,
}) {
  final payload = <String, Object?>{
    'id': remoteId,
    'content_type': 'dua',
    'content_key': 'dua-content-delivery-test',
    'title': title,
    'body': body,
    'source_metadata': {
      'source': {
        'source_name': 'مصدر اختباري غير حقيقي',
        'author': 'مؤلف اختبار',
        'edition': 'طبعة اختبارية',
        'locator': 'موضع اختبار',
        'rights_status': 'permission_granted',
        'rights_reference': 'PERMISSION-TEST-0001',
        'source_url': 'https://publisher.example.test/source',
        'license_url': 'https://publisher.example.test/rights',
      },
    },
    'content_metadata': {'categoryKey': 'general', 'sequenceNumber': 1},
    'version': version,
    'published_at': '2026-11-29T00:00:00+00:00',
  };
  final canonical = jsonEncode(_canonicalize(payload));
  return {
    'cursor': cursor,
    'content_id': remoteId,
    'content_type': 'dua',
    'content_key': 'dua-content-delivery-test',
    'action': 'publish',
    'version': version,
    'payload': payload,
    'sha256': sha256.convert(utf8.encode(canonical)).toString(),
    'created_at': '2026-11-29T00:00:00+00:00',
  };
}

Map<String, dynamic> _withdrawEvent({
  required int cursor,
  required String remoteId,
  required int version,
  String contentType = 'dua',
  String contentKey = 'dua-content-delivery-test',
}) {
  final payload = <String, Object?>{
    'id': remoteId,
    'content_type': contentType,
    'content_key': contentKey,
    'version': version,
  };
  final canonical = jsonEncode(_canonicalize(payload));
  return {
    'cursor': cursor,
    'content_id': remoteId,
    'content_type': contentType,
    'content_key': contentKey,
    'action': 'withdraw',
    'version': version,
    'payload': payload,
    'sha256': sha256.convert(utf8.encode(canonical)).toString(),
    'created_at': '2026-11-29T00:00:00+00:00',
  };
}

Object? _canonicalize(Object? value) {
  if (value is Map) {
    final keys = value.keys.whereType<String>().toList()..sort();
    return SplayTreeMap<String, Object?>.fromEntries(
      keys.map((key) => MapEntry(key, _canonicalize(value[key]))),
    );
  }
  if (value is List) return value.map(_canonicalize).toList(growable: false);
  return value;
}



Map<String, dynamic> _typedEvent({
  required int cursor,
  required String remoteId,
  int version = 1,
  required String type,
  required String key,
  required String title,
  required String body,
  required Map<String, Object?> metadata,
}) {
  final payload = <String, Object?>{
    'id': remoteId,
    'content_type': type,
    'content_key': key,
    'title': title,
    'body': body,
    'source_metadata': {
      'source': {
        'source_name': 'مصدر اصطناعي للاختبار',
        'author': 'مؤلف اختبار',
        'edition': 'نسخة اختبارية',
        'locator': 'موضع اختباري',
        'rights_status': 'permission_granted',
        'rights_reference': 'PERMISSION-TEST-0001',
        'source_url': 'https://publisher.example.test/source',
        'license_url': 'https://publisher.example.test/rights',
      },
    },
    'content_metadata': metadata,
    'version': version,
    'published_at': '2026-11-29T00:00:00+00:00',
  };
  final canonical = jsonEncode(_canonicalize(payload));
  return {
    'cursor': cursor,
    'content_id': remoteId,
    'content_type': type,
    'content_key': key,
    'action': 'publish',
    'version': version,
    'payload': payload,
    'sha256': sha256.convert(utf8.encode(canonical)).toString(),
    'created_at': '2026-11-29T00:00:00+00:00',
  };
}
