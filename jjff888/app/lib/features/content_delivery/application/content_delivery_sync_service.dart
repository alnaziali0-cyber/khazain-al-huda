import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../core/audio/audio_track_payload.dart';
import '../../../core/content/devotional_content_metadata.dart';
import '../../../core/content/library_book_payload.dart';
import '../../../core/content/quran_content_metadata.dart';
import '../../../core/content/remote_editorial_change.dart';
import '../../../core/content/source_reference.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/sync/sync_api_client.dart';

class ContentDeliveryException implements Exception {
  const ContentDeliveryException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ContentDeliverySyncSummary {
  const ContentDeliverySyncSummary({
    required this.applied,
    required this.withdrawn,
    required this.skipped,
    required this.finalCursor,
    required this.serverCursor,
    required this.hasMore,
  });
  final int applied;
  final int withdrawn;
  final int skipped;
  final int finalCursor;
  final int serverCursor;
  final bool hasMore;
}

/// User-initiated delivery of approved public editorial content only.
class ContentDeliverySyncService {
  ContentDeliverySyncService({required KhazaenDatabase database, required SyncApiClient api})
      : _database = database,
        _api = api;

  // Publication snapshots may contain a full book. Keep response pages small
  // to bound memory use even when every event carries a near-maximum payload.
  static const pageSize = 5;
  static const maxPagesPerRun = 20;
  static const maxEventPayloadBytes = 5 * 1024 * 1024;

  final KhazaenDatabase _database;
  final SyncApiClient _api;

  Future<ContentDeliverySyncSummary> synchronize({
    void Function(int cursor, int serverCursor)? onProgress,
  }) async {
    final status = await _api.fetchEditorialDeliveryStatus();
    var serverCursor = _requiredInt(status, 'server_cursor', min: 0);
    final advertisedPageLimit = _requiredInt(status, 'page_limit', min: 1);
    if (advertisedPageLimit > pageSize) {
      throw const ContentDeliveryException('حد الصفحة المعلن من الخادم يتجاوز الحد الآمن للعميل.');
    }
    final rawSupportedTypes = status['supported_content_types'];
    if (rawSupportedTypes is! List || rawSupportedTypes.isEmpty || rawSupportedTypes.any(
      (value) => value is! String || value.trim().isEmpty || value.length > 40,
    )) {
      throw const ContentDeliveryException('قائمة أنواع المحتوى المعلنة من الخادم غير صالحة.');
    }
    final negotiatedPageSize = advertisedPageLimit < pageSize ? advertisedPageLimit : pageSize;
    var cursor = await _database.remoteDeliveryCursor();
    if (cursor > serverCursor) {
      throw const ContentDeliveryException(
        'مؤشر المحتوى المحلي أحدث من مؤشر الخادم. لا يمكن إعادة ضبطه تلقائياً حتى لا تُحذف نسخة محلية أحدث.',
      );
    }
    var applied = 0;
    var withdrawn = 0;
    var skipped = 0;
    var pages = 0;

    while (cursor < serverCursor && pages < maxPagesPerRun) {
      final page = await _api.fetchEditorialDeliveryChanges(afterCursor: cursor, limit: negotiatedPageSize);
      final pageServerCursor = _requiredInt(page, 'server_cursor', min: cursor);
      final nextCursor = _requiredInt(page, 'next_cursor', min: cursor);
      final hasMore = page['has_more'];
      final rawChanges = page['changes'];
      if (hasMore is! bool || rawChanges is! List || rawChanges.length > negotiatedPageSize) {
        throw const ContentDeliveryException('تنسيق صفحة تحديث المحتوى غير صالح.');
      }
      if (pageServerCursor < serverCursor) {
        throw const ContentDeliveryException('تغيّر مؤشر الخادم إلى قيمة أقدم أثناء التنزيل.');
      }
      // The publication stream may grow while pagination is in progress. Follow
      // the newest cursor returned by each page instead of stopping at the
      // status snapshot fetched before the first page.
      if (pageServerCursor > serverCursor) serverCursor = pageServerCursor;
      if (rawChanges.isEmpty) {
        if (nextCursor != cursor || hasMore || cursor < pageServerCursor) {
          throw const ContentDeliveryException('أعاد الخادم صفحة فارغة مع وجود تغييرات لم تُسلّم.');
        }
        break;
      }

      final changes = <RemoteEditorialChange>[];
      var previousEventCursor = cursor;
      for (final raw in rawChanges) {
        if (raw is! Map) throw const ContentDeliveryException('يوجد حدث غير صالح في صفحة المحتوى.');
        final event = Map<String, dynamic>.from(raw);
        final eventCursor = _requiredInt(event, 'cursor', min: 1);
        if (eventCursor <= previousEventCursor) {
          throw const ContentDeliveryException('ترتيب أحداث النشر غير صحيح.');
        }
        previousEventCursor = eventCursor;
        changes.add(_parseEvent(event));
      }
      if (nextCursor != previousEventCursor) {
        throw const ContentDeliveryException('مؤشر الصفحة لا يطابق آخر حدث مستلم.');
      }
      if (nextCursor > pageServerCursor) {
        throw const ContentDeliveryException('مؤشر الصفحة يتجاوز مؤشر الخادم.');
      }
      if (hasMore != (nextCursor < pageServerCursor)) {
        throw const ContentDeliveryException('إشارة وجود صفحات إضافية لا تطابق مؤشر الخادم.');
      }

      final result = await _database.applyRemoteEditorialChanges(changes: changes, nextCursor: nextCursor);
      applied += result.applied;
      withdrawn += result.withdrawn;
      skipped += result.skipped;
      cursor = result.cursor;
      pages++;
      onProgress?.call(cursor, serverCursor);
      if (!hasMore) break;
    }

    return ContentDeliverySyncSummary(
      applied: applied,
      withdrawn: withdrawn,
      skipped: skipped,
      finalCursor: cursor,
      serverCursor: serverCursor,
      hasMore: cursor < serverCursor,
    );
  }

  RemoteEditorialChange _parseEvent(Map<String, dynamic> event) {
    final cursor = _requiredInt(event, 'cursor', min: 1);
    final remoteId = _requiredString(event, 'content_id', maxLength: 36);
    final contentType = _requiredString(event, 'content_type', maxLength: 40);
    final contentKey = _requiredString(event, 'content_key', maxLength: 180);
    final action = _requiredString(event, 'action', maxLength: 20);
    final version = _requiredInt(event, 'version', min: 1);
    final payloadRaw = event['payload'];
    if (payloadRaw is! Map) throw const ContentDeliveryException('بيانات حدث المحتوى مفقودة.');
    final payload = Map<String, dynamic>.from(payloadRaw);
    if (utf8.encode(_canonicalJson(payload)).length > maxEventPayloadBytes) {
      throw const ContentDeliveryException('حجم سجل النشر يتجاوز 5 ميغابايت.');
    }
    final expectedHash = _requiredString(event, 'sha256', maxLength: 64).toLowerCase();
    final actualHash = sha256.convert(utf8.encode(_canonicalJson(payload))).toString();
    if (expectedHash != actualHash) {
      throw const ContentDeliveryException('فشل التحقق من بصمة SHA-256 لسجل المحتوى.');
    }
    if (payload['id'] != remoteId || payload['content_type'] != contentType ||
        payload['content_key'] != contentKey || payload['version'] != version) {
      throw const ContentDeliveryException('حقول الحدث لا تطابق بيانات الحزمة المنشورة.');
    }
    if (action == 'withdraw') {
      return RemoteEditorialChange(
        cursor: cursor, remoteId: remoteId, contentType: contentType,
        contentKey: contentKey, action: action, version: version, contentHash: actualHash,
      );
    }
    if (action != 'publish') throw const ContentDeliveryException('نوع حدث النشر غير مدعوم.');

    try {
      final title = _requiredString(payload, 'title', maxLength: 300);
      final body = _requiredString(payload, 'body', maxLength: 500000);
      final source = _parseSource(payload['source_metadata']);
      final contentRaw = payload['content_metadata'];
      final metadata = contentRaw is Map ? Map<String, Object?>.from(contentRaw) : <String, Object?>{};
      final localId = 'remote_$remoteId';
      AttributedPassage? passage;
      LibraryBookPayload? book;
      AudioTrackPayload? audio;

      switch (contentType) {
        case 'quran':
          QuranContentMetadata.fromJson(metadata);
          passage = AttributedPassage(id: localId, contentType: 'quran', title: title, text: body,
              source: source, metadata: metadata);
          break;
        case 'dua':
        case 'ziyarat':
          DevotionalContentMetadata.fromJson(contentType, metadata);
          passage = AttributedPassage(id: localId, contentType: contentType, title: title, text: body,
              source: source, metadata: metadata);
          break;
        case 'article':
          passage = AttributedPassage(id: localId, contentType: 'article', title: title, text: body,
              source: source, metadata: metadata);
          break;
        case 'tasbih':
          passage = AttributedPassage(id: localId, contentType: 'dhikr', title: title, text: body,
              source: source, metadata: metadata);
          break;
        case 'library':
          book = _parseBook(localId, title, source, metadata);
          break;
        case 'audio':
          audio = _parseAudio(localId, title, source, metadata);
          break;
        default:
          return RemoteEditorialChange(
            cursor: cursor, remoteId: remoteId, contentType: contentType, contentKey: contentKey,
            action: 'ignore', version: version, contentHash: actualHash,
            ignoredReason: 'Unsupported content type: $contentType',
          );
      }
      return RemoteEditorialChange(
        cursor: cursor, remoteId: remoteId, contentType: contentType, contentKey: contentKey,
        action: 'publish', version: version, contentHash: actualHash,
        passage: passage, book: book, audioTrack: audio,
      );
    } on Object catch (error) {
      // A malformed legacy publication is isolated. A later corrected version
      // can be delivered without blocking the entire global cursor.
      return RemoteEditorialChange(
        cursor: cursor, remoteId: remoteId, contentType: contentType, contentKey: contentKey,
        action: 'ignore', version: version, contentHash: actualHash, ignoredReason: error.toString(),
      );
    }
  }

  SourceReference _parseSource(Object? raw) {
    if (raw is! Map) throw const FormatException('بيانات المصدر غير موجودة.');
    final wrapper = Map<String, dynamic>.from(raw);
    // The server contract intentionally wraps bibliographic fields under
    // source_metadata.source. Accept the direct form only for older snapshots.
    final nestedSource = wrapper['source'];
    final source = nestedSource is Map
        ? Map<String, dynamic>.from(nestedSource)
        : wrapper;

    String requiredSourceString(String key) {
      final value = source[key];
      if (value is! String || value.trim().isEmpty || value.length > 500) {
        throw FormatException('حقل المصدر $key مفقود أو خارج الحد المسموح.');
      }
      return value.trim();
    }

    String? optionalString(String key) {
      final value = source[key];
      if (value == null || value == '') return null;
      final maxLength = key.endsWith('_url') ? 2048 : 500;
      if (value is! String || value.trim().isEmpty || value.length > maxLength) {
        throw FormatException('حقل المصدر $key غير صالح.');
      }
      return value.trim();
    }

    final sourceName = requiredSourceString('source_name');
    final sourceAuthor = requiredSourceString('author');
    final sourceEdition = requiredSourceString('edition');
    final sourceLocator = requiredSourceString('locator');
    final sourceUrl = optionalString('source_url');
    final licenseUrl = optionalString('license_url');
    final rightsStatus = optionalString('rights_status');
    final rightsReference = requiredSourceString('rights_reference');
    if (rightsReference.length < 5) {
      throw const FormatException('مرجع الحقوق قصير جداً ولا يعرّف إذن الاستخدام.');
    }
    for (final value in [sourceUrl, licenseUrl]) {
      if (value == null) continue;
      final uri = Uri.tryParse(value);
      if (uri == null || uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        throw const FormatException('روابط المصدر والحقوق يجب أن تكون HTTPS دون بيانات دخول مضمّنة.');
      }
      try {
        if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
          throw const FormatException('منفذ رابط المصدر أو الحقوق غير صالح.');
        }
      } on FormatException {
        throw const FormatException('منفذ رابط المصدر أو الحقوق غير صالح.');
      }
    }
    const allowedRights = {
      'public_domain', 'open_license', 'permission_granted', 'first_party',
    };
    if (rightsStatus == null || !allowedRights.contains(rightsStatus)) {
      throw const FormatException('حالة حقوق المصدر غير مدعومة.');
    }
    final evidenceUrl = licenseUrl ?? sourceUrl;
    final result = SourceReference(
      sourceTitle: sourceName,
      author: sourceAuthor,
      edition: sourceEdition,
      rightsStatement: rightsReference ?? '',
      chapter: sourceLocator,
      url: sourceUrl,
      rightsStatus: rightsStatus,
      licenseId: rightsStatus == 'open_license' || rightsStatus == 'first_party'
          ? rightsReference
          : null,
      rightsEvidenceUrl: evidenceUrl,
    );
    if (!result.isPublishable || !result.hasRightsEvidence) {
      throw const FormatException('بيانات المصدر أو دليل الحقوق غير مكتمل محلياً.');
    }
    return result;
  }

  LibraryBookPayload _parseBook(String localId, String title, SourceReference source,
      Map<String, Object?> metadata) {
    final rawBook = metadata['book'];
    if (rawBook is! Map) throw const FormatException('بيانات الكتاب غير موجودة.');
    final book = Map<String, Object?>.from(rawBook);
    final rawChapters = book['chapters'];
    if (rawChapters is! List || rawChapters.isEmpty || rawChapters.length > 500) {
      throw const FormatException('فصول الكتاب غير صالحة.');
    }
    final chapters = <LibraryChapterPayload>[];
    for (final raw in rawChapters) {
      if (raw is! Map) throw const FormatException('سجل فصل غير صالح.');
      final map = Map<String, Object?>.from(raw);
      final number = map['number'];
      final chapterTitle = map['title'];
      final text = map['text'];
      if (number is! int || number < 1 || chapterTitle is! String || chapterTitle.trim().isEmpty ||
          chapterTitle.length > 300 || text is! String || text.trim().isEmpty || text.length > 200000 ||
          (map['pageStart'] != null && (map['pageStart'] is! int || (map['pageStart'] as int) < 1)) ||
          (map['pageEnd'] != null && (map['pageEnd'] is! int || (map['pageEnd'] as int) < 1))) {
        throw const FormatException('حقول الفصل أو أرقام الصفحات غير صالحة.');
      }
      chapters.add(LibraryChapterPayload(
        id: '$localId-chapter-$number', number: number, title: chapterTitle, text: text,
        pageStart: map['pageStart'] as int?, pageEnd: map['pageEnd'] as int?,
      ));
    }
    chapters.sort((a, b) => a.number.compareTo(b.number));
    for (var index = 0; index < chapters.length; index++) {
      if (chapters[index].number != index + 1) throw const FormatException('ترقيم فصول الكتاب غير متسلسل.');
      if (chapters[index].pageStart != null && chapters[index].pageEnd != null &&
          chapters[index].pageEnd! < chapters[index].pageStart!) {
        throw const FormatException('نطاق صفحات الفصل غير صحيح.');
      }
    }
    final category = book['category'];
    if (category is! String || category.trim().isEmpty) throw const FormatException('تصنيف الكتاب مطلوب.');
    final description = book['description'];
    final language = book['language'];
    return LibraryBookPayload(
      id: localId, title: title, category: category.trim(),
      description: description is String ? description : '',
      language: language is String && language.trim().isNotEmpty ? language.trim() : 'ar',
      source: source, chapters: List.unmodifiable(chapters),
    );
  }

  AudioTrackPayload _parseAudio(String localId, String title, SourceReference source,
      Map<String, Object?> metadata) {
    final rawTrack = metadata['track'];
    if (rawTrack is! Map) throw const FormatException('بيانات المسار الصوتي غير موجودة.');
    final track = Map<String, Object?>.from(rawTrack);
    final category = track['category'];
    final streamUrl = track['streamUrl'];
    final duration = track['durationMs'];
    if (category is! String || streamUrl is! String || (duration != null && duration is! int)) {
      throw const FormatException('حقول المسار الصوتي غير صالحة.');
    }
    final payload = AudioTrackPayload(
      id: localId, title: title,
      artist: track['artist'] is String ? track['artist'] as String : '',
      collection: track['collection'] is String ? track['collection'] as String : '',
      category: category, streamUrl: streamUrl, durationMs: duration as int?,
      artworkUrl: track['artworkUrl'] is String ? track['artworkUrl'] as String : null,
      mimeType: track['mimeType'] is String ? track['mimeType'] as String : 'application/octet-stream',
      expectedSha256: track['sha256'] is String ? track['sha256'] as String : null,
      source: source,
    );
    if (!payload.isReadyForReview) throw const FormatException('بيانات الصوت أو رابط HTTPS أو الحقوق غير صالحة.');
    return payload;
  }

  String _canonicalJson(Object? value) => jsonEncode(_canonicalize(value));

  Object? _canonicalize(Object? value) {
    if (value is Map) {
      final keys = value.keys.whereType<String>().toList()..sort();
      return Map<String, Object?>.fromEntries(
        keys.map((key) => MapEntry(key, _canonicalize(value[key]))),
      );
    }
    if (value is List) return value.map(_canonicalize).toList(growable: false);
    return value;
  }

  String _requiredString(Map<String, dynamic> value, String key, {required int maxLength}) {
    final raw = value[key];
    if (raw is! String || raw.trim().isEmpty || raw.length > maxLength) {
      throw ContentDeliveryException('حقل $key مفقود أو خارج الحد المسموح.');
    }
    return raw.trim();
  }

  int _requiredInt(Map<String, dynamic> value, String key, {required int min}) {
    final raw = value[key];
    if (raw is! num || raw != raw.round() || raw < min) {
      throw ContentDeliveryException('حقل $key يجب أن يكون عدداً صحيحاً لا يقل عن $min.');
    }
    return raw.toInt();
  }
}
