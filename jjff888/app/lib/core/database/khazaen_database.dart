import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../content/quran_content_metadata.dart';
import '../content/devotional_content_metadata.dart';
import '../content/library_book_payload.dart';
import '../content/source_reference.dart';
import '../audio/audio_track_payload.dart';
import '../content/remote_editorial_change.dart';
import 'database_platform_initializer.dart';

const _databaseFileName = 'khazaen_al_huda.db';
const _schemaVersion = 9;
const _allowedContentTypes = <String>{
  'quran',
  'dua',
  'ziyarat',
  'book_excerpt',
  'article',
  'dhikr',
};

Map<String, Object?> _decodeMetadata(Object? value) {
  if (value is! String || value.isEmpty) return const <String, Object?>{};
  final decoded = jsonDecode(value);
  return decoded is Map
      ? Map<String, Object?>.from(decoded)
      : const <String, Object?>{};
}

class StoredContentEntry {
  const StoredContentEntry({
    required this.id,
    required this.contentType,
    required this.title,
    required this.text,
    required this.sourceTitle,
    required this.author,
    required this.edition,
    required this.reviewStatus,
    required this.createdAt,
    this.metadata = const <String, Object?>{},
    this.categoryKey,
    this.occasionKey,
    this.weekdayIndex,
    this.sequenceNumber,
    this.publisher,
    this.volume,
    this.page,
    this.chapter,
    this.sourceUrl,
  });

  final String id;
  final String contentType;
  final String title;
  final String text;
  final String sourceTitle;
  final String author;
  final String edition;
  final String reviewStatus;
  final DateTime createdAt;
  final Map<String, Object?> metadata;
  final String? categoryKey;
  final String? occasionKey;
  final int? weekdayIndex;
  final int? sequenceNumber;
  final String? publisher;
  final int? volume;
  final int? page;
  final String? chapter;
  final String? sourceUrl;

  factory StoredContentEntry.fromJoinedMap(Map<String, Object?> row) {
    final rawMetadata = row['metadata_json'];
    final decodedMetadata = rawMetadata is String ? jsonDecode(rawMetadata) : const <String, Object?>{};
    return StoredContentEntry(
      id: row['id'] as String,
      contentType: row['content_type'] as String,
      title: row['title'] as String,
      text: row['body'] as String,
      sourceTitle: row['source_title'] as String,
      author: row['source_author'] as String,
      edition: row['source_edition'] as String,
      reviewStatus: row['review_status'] as String,
      createdAt: DateTime.parse(row['created_at'] as String),
      metadata: decodedMetadata is Map
          ? Map<String, Object?>.from(decodedMetadata)
          : const <String, Object?>{},
      categoryKey: row['category_key'] as String?,
      occasionKey: row['occasion_key'] as String?,
      weekdayIndex: (row['weekday_index'] as num?)?.toInt(),
      sequenceNumber: (row['sequence_number'] as num?)?.toInt(),
      publisher: row['source_publisher'] as String?,
      volume: (row['source_volume'] as num?)?.toInt(),
      page: (row['source_page'] as num?)?.toInt(),
      chapter: row['source_chapter'] as String?,
      sourceUrl: row['source_url'] as String?,
    );
  }
}

class PendingReviewEntry {
  const PendingReviewEntry({
    required this.id,
    required this.contentType,
    required this.title,
    required this.text,
    required this.sourceTitle,
    required this.author,
    required this.edition,
    required this.rightsStatement,
    required this.metadata,
    required this.rightsStatus,
    required this.licenseId,
    required this.rightsEvidenceUrl,
    required this.sourceUrl,
    required this.createdAt,
    this.publisher,
    this.volume,
    this.page,
    this.chapter,
  });

  final String id;
  final String contentType;
  final String title;
  final String text;
  final String sourceTitle;
  final String author;
  final String edition;
  final String rightsStatement;
  final Map<String, Object?> metadata;
  final String? rightsStatus;
  final String? licenseId;
  final String? rightsEvidenceUrl;
  final String? sourceUrl;
  final DateTime createdAt;
  final String? publisher;
  final int? volume;
  final int? page;
  final String? chapter;

  factory PendingReviewEntry.fromMap(Map<String, Object?> row) => PendingReviewEntry(
        id: row['id'] as String,
        contentType: row['content_type'] as String,
        title: row['title'] as String,
        text: row['body'] as String,
        metadata: _decodeMetadata(row['metadata_json']),
        sourceTitle: row['source_title'] as String,
        author: row['source_author'] as String,
        edition: row['source_edition'] as String,
        rightsStatement: row['rights_statement'] as String,
        rightsStatus: row['rights_status'] as String?,
        licenseId: row['license_id'] as String?,
        rightsEvidenceUrl: row['rights_evidence_url'] as String?,
        sourceUrl: row['source_url'] as String?,
        createdAt: DateTime.parse(row['created_at'] as String),
        publisher: row['source_publisher'] as String?,
        volume: (row['source_volume'] as num?)?.toInt(),
        page: (row['source_page'] as num?)?.toInt(),
        chapter: row['source_chapter'] as String?,
      );
}

class ReadingBookmark {
  const ReadingBookmark({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.title,
    this.subtitle,
    this.position,
    required this.createdAt,
  });

  final String id;
  final String targetType;
  final String targetId;
  final String title;
  final String? subtitle;
  final int? position;
  final DateTime createdAt;

  factory ReadingBookmark.fromMap(Map<String, Object?> row) {
    return ReadingBookmark(
      id: row['id'] as String,
      targetType: row['target_type'] as String,
      targetId: row['target_id'] as String,
      title: row['title'] as String,
      subtitle: row['subtitle'] as String?,
      position: row['position'] as int?,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }
}

class ReadingProgress {
  const ReadingProgress({
    required this.scope,
    required this.targetId,
    required this.position,
    this.totalUnits,
    required this.updatedAt,
  });

  final String scope;
  final String targetId;
  final int position;
  final int? totalUnits;
  final DateTime updatedAt;

  factory ReadingProgress.fromMap(Map<String, Object?> row) {
    return ReadingProgress(
      scope: row['scope'] as String,
      targetId: row['target_id'] as String,
      position: row['position'] as int,
      totalUnits: row['total_units'] as int?,
      updatedAt: DateTime.parse(row['updated_at'] as String),
    );
  }
}


class LibraryBookRecord {
  const LibraryBookRecord({
    required this.id,
    required this.title,
    required this.author,
    required this.edition,
    required this.category,
    required this.description,
    required this.language,
    required this.sourceTitle,
    required this.chapterCount,
    required this.reviewStatus,
    this.publisher,
  });

  final String id;
  final String title;
  final String author;
  final String edition;
  final String category;
  final String description;
  final String language;
  final String sourceTitle;
  final int chapterCount;
  final String reviewStatus;
  final String? publisher;

  factory LibraryBookRecord.fromMap(Map<String, Object?> row) => LibraryBookRecord(
        id: row['id'] as String,
        title: row['title'] as String,
        author: row['source_author'] as String,
        edition: row['source_edition'] as String,
        category: row['category'] as String,
        description: row['description'] as String,
        language: row['language'] as String,
        sourceTitle: row['source_title'] as String,
        chapterCount: (row['chapter_count'] as num).toInt(),
        reviewStatus: row['review_status'] as String,
        publisher: row['source_publisher'] as String?,
      );
}

class LibraryChapterRecord {
  const LibraryChapterRecord({
    required this.id,
    required this.bookId,
    required this.number,
    required this.title,
    required this.text,
    this.pageStart,
    this.pageEnd,
  });

  final String id;
  final String bookId;
  final int number;
  final String title;
  final String text;
  final int? pageStart;
  final int? pageEnd;

  factory LibraryChapterRecord.fromMap(Map<String, Object?> row) => LibraryChapterRecord(
        id: row['id'] as String,
        bookId: row['book_id'] as String,
        number: (row['chapter_number'] as num).toInt(),
        title: row['title'] as String,
        text: row['body'] as String,
        pageStart: row['page_start'] as int?,
        pageEnd: row['page_end'] as int?,
      );
}


class AudioTrackRecord {
  const AudioTrackRecord({
    required this.id,
    required this.title,
    required this.artist,
    required this.collection,
    required this.category,
    required this.streamUrl,
    required this.mimeType,
    required this.sourceTitle,
    required this.author,
    required this.edition,
    required this.rightsStatement,
    required this.reviewStatus,
    required this.createdAt,
    this.durationMs,
    this.artworkUrl,
    this.expectedSha256,
    this.rightsStatus,
    this.licenseId,
    this.rightsEvidenceUrl,
    this.downloadStatus,
    this.localPath,
    this.downloadBytes = 0,
    this.downloadTotalBytes,
    this.resumePositionMs = 0,
  });

  final String id;
  final String title;
  final String artist;
  final String collection;
  final String category;
  final String streamUrl;
  final String mimeType;
  final String sourceTitle;
  final String author;
  final String edition;
  final String rightsStatement;
  final String reviewStatus;
  final DateTime createdAt;
  final int? durationMs;
  final String? artworkUrl;
  final String? expectedSha256;
  final String? rightsStatus;
  final String? licenseId;
  final String? rightsEvidenceUrl;
  final String? downloadStatus;
  final String? localPath;
  final int downloadBytes;
  final int? downloadTotalBytes;
  final int resumePositionMs;

  bool get isDownloaded => downloadStatus == 'downloaded' && localPath?.isNotEmpty == true;

  factory AudioTrackRecord.fromMap(Map<String, Object?> row) => AudioTrackRecord(
        id: row['id'] as String,
        title: row['title'] as String,
        artist: row['artist'] as String? ?? '',
        collection: row['collection'] as String? ?? '',
        category: row['category'] as String,
        streamUrl: row['stream_url'] as String,
        mimeType: row['mime_type'] as String? ?? 'application/octet-stream',
        sourceTitle: row['source_title'] as String,
        author: row['source_author'] as String,
        edition: row['source_edition'] as String,
        rightsStatement: row['rights_statement'] as String,
        reviewStatus: row['review_status'] as String,
        createdAt: DateTime.parse(row['created_at'] as String),
        durationMs: (row['duration_ms'] as num?)?.toInt(),
        artworkUrl: row['artwork_url'] as String?,
        expectedSha256: row['expected_sha256'] as String?,
        rightsStatus: row['rights_status'] as String?,
        licenseId: row['license_id'] as String?,
        rightsEvidenceUrl: row['rights_evidence_url'] as String?,
        downloadStatus: row['download_status'] as String?,
        localPath: row['local_path'] as String?,
        downloadBytes: (row['download_bytes'] as num?)?.toInt() ?? 0,
        downloadTotalBytes: (row['download_total_bytes'] as num?)?.toInt(),
        resumePositionMs: (row['resume_position_ms'] as num?)?.toInt() ?? 0,
      );
}

class AudioFileCleanupTask {
  const AudioFileCleanupTask({
    required this.id,
    required this.trackId,
    required this.localPath,
    required this.reason,
  });

  final int id;
  final String trackId;
  final String localPath;
  final String reason;

  factory AudioFileCleanupTask.fromMap(Map<String, Object?> row) => AudioFileCleanupTask(
        id: (row['id'] as num).toInt(),
        trackId: row['track_id'] as String,
        localPath: row['local_path'] as String,
        reason: row['reason'] as String,
      );
}

class PendingLibraryBook extends LibraryBookRecord {
  const PendingLibraryBook({
    required super.id,
    required super.title,
    required super.author,
    required super.edition,
    required super.category,
    required super.description,
    required super.language,
    required super.sourceTitle,
    required super.chapterCount,
    required super.reviewStatus,
    super.publisher,
    required this.rightsStatement,
    required this.rightsStatus,
    required this.licenseId,
    required this.rightsEvidenceUrl,
    required this.sourceUrl,
    required this.createdAt,
  });

  final String rightsStatement;
  final String? rightsStatus;
  final String? licenseId;
  final String? rightsEvidenceUrl;
  final String? sourceUrl;
  final DateTime createdAt;

  factory PendingLibraryBook.fromMap(Map<String, Object?> row) => PendingLibraryBook(
        id: row['id'] as String,
        title: row['title'] as String,
        author: row['source_author'] as String,
        edition: row['source_edition'] as String,
        category: row['category'] as String,
        description: row['description'] as String,
        language: row['language'] as String,
        sourceTitle: row['source_title'] as String,
        chapterCount: (row['chapter_count'] as num).toInt(),
        reviewStatus: row['review_status'] as String,
        publisher: row['source_publisher'] as String?,
        rightsStatement: row['rights_statement'] as String,
        rightsStatus: row['rights_status'] as String?,
        licenseId: row['license_id'] as String?,
        rightsEvidenceUrl: row['rights_evidence_url'] as String?,
        sourceUrl: row['source_url'] as String?,
        createdAt: DateTime.parse(row['created_at'] as String),
      );
}

class SyncOutboxItem {
  const SyncOutboxItem({
    required this.operationId,
    required this.entityType,
    required this.recordId,
    required this.action,
    required this.baseVersion,
    required this.createdAt,
    this.payload,
    this.attemptCount = 0,
  });

  final String operationId;
  final String entityType;
  final String recordId;
  final String action;
  final int baseVersion;
  final DateTime createdAt;
  final Map<String, Object?>? payload;
  final int attemptCount;

  factory SyncOutboxItem.fromMap(Map<String, Object?> row) {
    final rawPayload = row['payload_json'];
    final decoded = rawPayload is String ? jsonDecode(rawPayload) : null;
    return SyncOutboxItem(
      operationId: row['operation_id'] as String,
      entityType: row['entity_type'] as String,
      recordId: row['record_id'] as String,
      action: row['action'] as String,
      baseVersion: (row['base_version'] as num).toInt(),
      createdAt: DateTime.parse(row['created_at'] as String),
      payload: decoded is Map ? Map<String, Object?>.from(decoded) : null,
      attemptCount: (row['attempt_count'] as num).toInt(),
    );
  }
}

class RemoteDeliveryApplyResult {
  const RemoteDeliveryApplyResult({required this.applied, required this.withdrawn, required this.skipped, required this.cursor});
  final int applied;
  final int withdrawn;
  final int skipped;
  final int cursor;
}

/// Privacy-safe local database diagnostics. It exposes aggregate counts only;
/// no religious text, user identifiers, file paths or account data are returned.
class LocalDatabaseDiagnostics {
  const LocalDatabaseDiagnostics({
    required this.schemaVersion,
    required this.integrityOk,
    required this.foreignKeyViolations,
    required this.approvedContent,
    required this.pendingContent,
    required this.approvedBooks,
    required this.pendingBooks,
    required this.approvedAudioTracks,
    required this.pendingAudioTracks,
    required this.downloadedAudioTracks,
    required this.pendingSyncOperations,
    required this.remoteDeliveryCursor,
    required this.checkedAt,
  });

  final int schemaVersion;
  final bool integrityOk;
  final int foreignKeyViolations;
  final int approvedContent;
  final int pendingContent;
  final int approvedBooks;
  final int pendingBooks;
  final int approvedAudioTracks;
  final int pendingAudioTracks;
  final int downloadedAudioTracks;
  final int pendingSyncOperations;
  final int remoteDeliveryCursor;
  final DateTime checkedAt;

  bool get isHealthy => integrityOk && foreignKeyViolations == 0;
}

/// Single SQLite connection owner. Open once and inject through Riverpod.
class KhazaenDatabase {
  KhazaenDatabase._(this._database);

  final Database _database;
  bool _closed = false;

  static Future<KhazaenDatabase> openDefault() async {
    await DatabasePlatformInitializer.configure();
    final String path;
    if (kIsWeb) {
      path = _databaseFileName;
    } else {
      final databaseDirectory = await getDatabasesPath();
      path = p.join(databaseDirectory, _databaseFileName);
    }
    return openAtPath(path);
  }

  /// Allows tests to select a deterministic path (including `:memory:`).
  static Future<KhazaenDatabase> openAtPath(String path) async {
    final database = await openDatabase(
      path,
      version: _schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        await db.execute('PRAGMA busy_timeout = 5000');
      },
      onCreate: _createSchema,
      onUpgrade: _upgradeSchema,
    );
    return KhazaenDatabase._(database);
  }

  static Future<void> _createSchema(Database db, int version) async {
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
        content_type TEXT NOT NULL CHECK (
          content_type IN ('quran', 'dua', 'ziyarat', 'book_excerpt', 'article', 'dhikr')
        ),
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        metadata_json TEXT NOT NULL DEFAULT '{}',
        category_key TEXT,
        occasion_key TEXT,
        weekday_index INTEGER CHECK (weekday_index IS NULL OR weekday_index BETWEEN 1 AND 7),
        sequence_number INTEGER CHECK (sequence_number IS NULL OR sequence_number > 0),
        source_id TEXT NOT NULL,
        review_status TEXT NOT NULL DEFAULT 'pending_review'
          CHECK (review_status IN ('pending_review', 'approved', 'rejected')),
        reviewed_at TEXT,
        reviewed_by TEXT,
        review_note TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (source_id) REFERENCES source_references(id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE reading_bookmarks (
        id TEXT PRIMARY KEY NOT NULL,
        target_type TEXT NOT NULL,
        target_id TEXT NOT NULL,
        title TEXT NOT NULL,
        subtitle TEXT,
        position INTEGER CHECK (position IS NULL OR position >= 0),
        created_at TEXT NOT NULL,
        UNIQUE (target_type, target_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE reading_progress (
        scope TEXT NOT NULL,
        target_id TEXT NOT NULL,
        position INTEGER NOT NULL CHECK (position >= 0),
        total_units INTEGER CHECK (total_units IS NULL OR total_units >= 0),
        updated_at TEXT NOT NULL,
        PRIMARY KEY (scope, target_id),
        CHECK (total_units IS NULL OR position <= total_units)
      )
    ''');

    await db.execute('''
      CREATE TABLE content_review_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        content_id TEXT NOT NULL,
        decision TEXT NOT NULL CHECK (decision IN ('approved', 'rejected')),
        reviewer_name TEXT NOT NULL,
        note TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (content_id) REFERENCES content_entries(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_content_review_type ON content_entries(review_status, content_type)',
    );
    await db.execute(
      'CREATE INDEX idx_content_title ON content_entries(title COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX idx_content_devotional_catalog ON content_entries(content_type, review_status, category_key, weekday_index, sequence_number, title COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX idx_source_title ON source_references(source_title COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX idx_review_events_content ON content_review_events(content_id, created_at DESC)',
    );
    await _createLibrarySchema(db);
    await _createAudioSchema(db);
    await _createAudioCleanupSchema(db);
    await _createSyncSchema(db);
    await _createRemoteDeliverySchema(db);
  }

  static Future<void> _createSyncSchema(Database db) async {
    await db.execute('''
      CREATE TABLE sync_outbox (
        operation_id TEXT PRIMARY KEY NOT NULL,
        entity_type TEXT NOT NULL CHECK (entity_type IN ('favorite', 'reading_progress', 'reading_bookmark', 'tasbih_state')),
        record_id TEXT NOT NULL,
        action TEXT NOT NULL CHECK (action IN ('upsert', 'delete')),
        payload_json TEXT,
        base_version INTEGER NOT NULL DEFAULT 0 CHECK (base_version >= 0),
        created_at TEXT NOT NULL,
        attempt_count INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count >= 0),
        last_error TEXT,
        UNIQUE (entity_type, record_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_record_versions (
        entity_type TEXT NOT NULL,
        record_id TEXT NOT NULL,
        server_version INTEGER NOT NULL CHECK (server_version >= 0),
        updated_at TEXT NOT NULL,
        PRIMARY KEY (entity_type, record_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_metadata (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_sync_outbox_created ON sync_outbox(created_at)');
  }

  static Future<void> _createAudioCleanupSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE audio_file_cleanup_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        track_id TEXT NOT NULL,
        local_path TEXT NOT NULL,
        reason TEXT NOT NULL CHECK (reason IN ('asset_updated', 'publication_withdrawn')),
        attempt_count INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count >= 0),
        last_error TEXT,
        created_at TEXT NOT NULL,
        UNIQUE (track_id, local_path)
      )
    ''');
    await db.execute('CREATE INDEX idx_audio_cleanup_created ON audio_file_cleanup_queue(created_at ASC)');
  }

  static Future<void> _createRemoteDeliverySchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE remote_delivery_state (
        state_key TEXT PRIMARY KEY NOT NULL,
        state_value TEXT NOT NULL
      )
    ''');
    await db.insert('remote_delivery_state', {'state_key': 'cursor', 'state_value': '0'});
    await db.execute('''
      CREATE TABLE remote_delivery_items (
        remote_id TEXT PRIMARY KEY NOT NULL,
        remote_type TEXT NOT NULL,
        local_id TEXT NOT NULL,
        remote_version INTEGER NOT NULL CHECK (remote_version > 0),
        content_hash TEXT NOT NULL,
        is_published INTEGER NOT NULL CHECK (is_published IN (0, 1)),
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_remote_delivery_published ON remote_delivery_items(is_published, remote_type)');
  }

  static Future<void> _createLibrarySchema(Database db) async {
    await db.execute('''
      CREATE TABLE library_books (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        language TEXT NOT NULL DEFAULT 'ar',
        source_id TEXT NOT NULL,
        review_status TEXT NOT NULL DEFAULT 'pending_review'
          CHECK (review_status IN ('pending_review', 'approved', 'rejected')),
        reviewed_at TEXT,
        reviewed_by TEXT,
        review_note TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (source_id) REFERENCES source_references(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE TABLE library_chapters (
        id TEXT PRIMARY KEY NOT NULL,
        book_id TEXT NOT NULL,
        chapter_number INTEGER NOT NULL CHECK (chapter_number > 0),
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        page_start INTEGER CHECK (page_start IS NULL OR page_start > 0),
        page_end INTEGER CHECK (page_end IS NULL OR page_end > 0),
        UNIQUE (book_id, chapter_number),
        FOREIGN KEY (book_id) REFERENCES library_books(id) ON DELETE CASCADE,
        CHECK (page_start IS NULL OR page_end IS NULL OR page_end >= page_start)
      )
    ''');
    await db.execute('''
      CREATE TABLE library_review_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id TEXT NOT NULL,
        decision TEXT NOT NULL CHECK (decision IN ('approved', 'rejected')),
        reviewer_name TEXT NOT NULL,
        note TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (book_id) REFERENCES library_books(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('CREATE INDEX idx_library_books_status_category ON library_books(review_status, category)');
    await db.execute('CREATE INDEX idx_library_books_title ON library_books(title COLLATE NOCASE)');
    await db.execute('CREATE INDEX idx_library_chapters_book_number ON library_chapters(book_id, chapter_number)');
    await db.execute('CREATE INDEX idx_library_review_events_book ON library_review_events(book_id, created_at DESC)');
  }


  static Future<void> _createAudioSchema(Database db, {bool includeCurrentTrack = true}) async {
    await db.execute('''
      CREATE TABLE audio_tracks (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        artist TEXT NOT NULL DEFAULT '',
        collection TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL CHECK (category IN ('quran', 'dua', 'ziyarat', 'other')),
        stream_url TEXT NOT NULL,
        duration_ms INTEGER CHECK (duration_ms IS NULL OR duration_ms BETWEEN 1 AND 86400000),
        artwork_url TEXT,
        mime_type TEXT NOT NULL DEFAULT 'application/octet-stream',
        expected_sha256 TEXT,
        source_id TEXT NOT NULL,
        review_status TEXT NOT NULL DEFAULT 'pending_review'
          CHECK (review_status IN ('pending_review', 'approved', 'rejected')),
        reviewed_at TEXT,
        reviewed_by TEXT,
        review_note TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (source_id) REFERENCES source_references(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE TABLE audio_review_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        track_id TEXT NOT NULL,
        decision TEXT NOT NULL CHECK (decision IN ('approved', 'rejected')),
        reviewer_name TEXT NOT NULL,
        note TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (track_id) REFERENCES audio_tracks(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE audio_downloads (
        track_id TEXT PRIMARY KEY NOT NULL,
        status TEXT NOT NULL CHECK (status IN ('downloading', 'downloaded', 'failed')),
        local_path TEXT,
        bytes_written INTEGER NOT NULL DEFAULT 0 CHECK (bytes_written >= 0),
        total_bytes INTEGER CHECK (total_bytes IS NULL OR total_bytes >= 0),
        checksum_sha256 TEXT,
        failure_reason TEXT,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (track_id) REFERENCES audio_tracks(id) ON DELETE CASCADE,
        CHECK (status != 'downloaded' OR (local_path IS NOT NULL AND checksum_sha256 IS NOT NULL))
      )
    ''');
    await db.execute('''
      CREATE TABLE audio_playback_progress (
        track_id TEXT PRIMARY KEY NOT NULL,
        position_ms INTEGER NOT NULL CHECK (position_ms >= 0),
        updated_at TEXT NOT NULL,
        FOREIGN KEY (track_id) REFERENCES audio_tracks(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE audio_queue_items (
        position INTEGER PRIMARY KEY CHECK (position >= 0),
        track_id TEXT NOT NULL UNIQUE,
        ${includeCurrentTrack ? 'is_current INTEGER NOT NULL DEFAULT 0 CHECK (is_current IN (0, 1)),' : ''}
        created_at TEXT NOT NULL,
        FOREIGN KEY (track_id) REFERENCES audio_tracks(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('CREATE INDEX idx_audio_tracks_review_category ON audio_tracks(review_status, category, title COLLATE NOCASE)');
    await db.execute('CREATE INDEX idx_audio_tracks_title ON audio_tracks(title COLLATE NOCASE)');
    await db.execute('CREATE INDEX idx_audio_review_events_track ON audio_review_events(track_id, created_at DESC)');
    await db.execute('CREATE INDEX idx_audio_downloads_status ON audio_downloads(status, updated_at DESC)');
    if (includeCurrentTrack) {
      await db.execute('CREATE UNIQUE INDEX idx_audio_queue_single_current ON audio_queue_items(is_current) WHERE is_current = 1');
    }
  }

  static Future<void> _upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Migrations run in order inside sqflite's upgrade transaction.
    if (oldVersion < 1 && newVersion >= 1) {
      await _createSchema(db, newVersion);
      return;
    }
    if (oldVersion < 2 && newVersion >= 2) {
      await db.execute('ALTER TABLE content_entries ADD COLUMN reviewed_at TEXT');
      await db.execute('ALTER TABLE content_entries ADD COLUMN reviewed_by TEXT');
      await db.execute('ALTER TABLE content_entries ADD COLUMN review_note TEXT');
      await db.execute('''
        CREATE TABLE content_review_events (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          content_id TEXT NOT NULL,
          decision TEXT NOT NULL CHECK (decision IN ('approved', 'rejected')),
          reviewer_name TEXT NOT NULL,
          note TEXT NOT NULL,
          created_at TEXT NOT NULL,
          FOREIGN KEY (content_id) REFERENCES content_entries(id) ON DELETE CASCADE
        )
      ''');
      await db.execute(
        'CREATE INDEX idx_review_events_content ON content_review_events(content_id, created_at DESC)',
      );
    }
    if (oldVersion < 3 && newVersion >= 3) {
      await _createLibrarySchema(db);
    }
    if (oldVersion < 4 && newVersion >= 4) {
      await db.execute('ALTER TABLE content_entries ADD COLUMN category_key TEXT');
      await db.execute('ALTER TABLE content_entries ADD COLUMN occasion_key TEXT');
      await db.execute('ALTER TABLE content_entries ADD COLUMN weekday_index INTEGER CHECK (weekday_index IS NULL OR weekday_index BETWEEN 1 AND 7)');
      await db.execute('ALTER TABLE content_entries ADD COLUMN sequence_number INTEGER CHECK (sequence_number IS NULL OR sequence_number > 0)');
      await db.execute(
        'CREATE INDEX idx_content_devotional_catalog ON content_entries(content_type, review_status, category_key, weekday_index, sequence_number, title COLLATE NOCASE)',
      );
      // Existing approved devotional rows predate the structured taxonomy.
      // Re-queue them so classification is validated and the review event is
      // recorded again; old rows are never silently exposed in the new catalog.
      await db.execute("""
        UPDATE content_entries
        SET review_status = 'pending_review',
            reviewed_at = NULL,
            reviewed_by = NULL,
            review_note = 'Requires Build 07 devotional metadata review'
        WHERE content_type IN ('dua', 'ziyarat')
          AND review_status = 'approved'
      """);
    }
    if (oldVersion < 5 && newVersion >= 5) {
      // Add the original audio tables first. Version 6 adds queue restoration
      // state separately so both v4 and v5 installations migrate safely.
      await _createAudioSchema(db, includeCurrentTrack: false);
    }
    if (oldVersion < 6 && newVersion >= 6) {
      await db.execute('ALTER TABLE audio_queue_items ADD COLUMN is_current INTEGER NOT NULL DEFAULT 0 CHECK (is_current IN (0, 1))');
      await db.execute('UPDATE audio_queue_items SET is_current = 1 WHERE position = (SELECT MIN(position) FROM audio_queue_items)');
      await db.execute('CREATE UNIQUE INDEX idx_audio_queue_single_current ON audio_queue_items(is_current) WHERE is_current = 1');
    }
    if (oldVersion < 7 && newVersion >= 7) {
      await _createSyncSchema(db);
    }
    if (oldVersion < 8 && newVersion >= 8) {
      await _createRemoteDeliverySchema(db);
    }
    if (oldVersion < 9 && newVersion >= 9) {
      await _createAudioCleanupSchema(db);
    }
  }

  String _newSyncOperationId() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    // RFC 4122 UUID v4; the API validates operation_id as a UUID.
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<void> _enqueueSyncOperation(
    Transaction txn, {
    required String entityType,
    required String recordId,
    required String action,
    required Map<String, Object?>? payload,
    required String createdAt,
  }) async {
    final pending = await txn.query(
      'sync_outbox',
      columns: ['base_version'],
      where: 'entity_type = ? AND record_id = ?',
      whereArgs: [entityType, recordId],
      limit: 1,
    );
    final versionRows = await txn.query(
      'sync_record_versions',
      columns: ['server_version'],
      where: 'entity_type = ? AND record_id = ?',
      whereArgs: [entityType, recordId],
      limit: 1,
    );
    final baseVersion = pending.isNotEmpty
        ? (pending.first['base_version'] as num).toInt()
        : versionRows.isNotEmpty
            ? (versionRows.first['server_version'] as num).toInt()
            : 0;
    await txn.insert(
      'sync_outbox',
      {
        'operation_id': _newSyncOperationId(),
        'entity_type': entityType,
        'record_id': recordId,
        'action': action,
        'payload_json': payload == null ? null : jsonEncode(payload),
        'base_version': baseVersion,
        'created_at': createdAt,
        'attempt_count': 0,
        'last_error': null,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> enqueueSyncOperation({
    required String entityType,
    required String recordId,
    required String action,
    required Map<String, Object?>? payload,
  }) async {
    _ensureOpen();
    const allowed = {'favorite', 'reading_progress', 'reading_bookmark', 'tasbih_state'};
    if (!allowed.contains(entityType) || recordId.trim().isEmpty ||
        (action != 'upsert' && action != 'delete') ||
        (action == 'upsert' && payload == null) ||
        (action == 'delete' && payload != null)) {
      throw ArgumentError('Invalid sync operation.');
    }
    final createdAt = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) => _enqueueSyncOperation(
          txn,
          entityType: entityType,
          recordId: recordId.trim(),
          action: action,
          payload: payload,
          createdAt: createdAt,
        ));
  }

  Future<List<SyncOutboxItem>> listSyncOutbox({int limit = 100}) async {
    _ensureOpen();
    if (limit < 1 || limit > 100) throw ArgumentError.value(limit, 'limit');
    final rows = await _database.query('sync_outbox', orderBy: 'created_at ASC', limit: limit);
    return rows.map(SyncOutboxItem.fromMap).toList(growable: false);
  }

  Future<int> syncOutboxCount() async {
    _ensureOpen();
    final rows = await _database.rawQuery('SELECT COUNT(*) AS count FROM sync_outbox');
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<void> markSyncOperationFailure(String operationId, String message) async {
    _ensureOpen();
    await _database.rawUpdate(
      'UPDATE sync_outbox SET attempt_count = attempt_count + 1, last_error = ? WHERE operation_id = ?',
      [message.length > 300 ? message.substring(0, 300) : message, operationId],
    );
  }

  Future<void> acknowledgeSyncOperation({
    required String operationId,
    required String entityType,
    required String recordId,
    required int serverVersion,
  }) async {
    _ensureOpen();
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      await txn.insert(
        'sync_record_versions',
        {'entity_type': entityType, 'record_id': recordId, 'server_version': serverVersion, 'updated_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      final pending = await txn.query(
        'sync_outbox', columns: ['operation_id'],
        where: 'entity_type = ? AND record_id = ?', whereArgs: [entityType, recordId], limit: 1,
      );
      if (pending.isEmpty) return;
      if (pending.first['operation_id'] == operationId) {
        await txn.delete('sync_outbox', where: 'operation_id = ?', whereArgs: [operationId]);
      } else {
        // A newer local edit arrived while the previous operation was in flight.
        await txn.update(
          'sync_outbox', {'base_version': serverVersion, 'last_error': null},
          where: 'entity_type = ? AND record_id = ?', whereArgs: [entityType, recordId],
        );
      }
    });
  }

  Future<bool> applyRemoteSyncRecord({
    required String entityType,
    required String recordId,
    required String action,
    required Map<String, Object?>? payload,
    required int serverVersion,
  }) async {
    _ensureOpen();
    const allowedEntities = {'favorite', 'reading_progress', 'reading_bookmark', 'tasbih_state'};
    if (!allowedEntities.contains(entityType) || recordId.trim().isEmpty || recordId.length > 160) {
      throw ArgumentError('Invalid remote sync record identity.');
    }
    if (action != 'upsert' && action != 'delete') throw ArgumentError('Invalid remote sync action.');
    if ((action == 'delete' && payload != null) || (action == 'upsert' && payload == null)) {
      throw ArgumentError('Remote sync payload does not match its action.');
    }
    if (serverVersion < 0) throw ArgumentError.value(serverVersion, 'serverVersion');
    if (entityType == 'tasbih_state' && recordId != 'main') {
      throw FormatException('Invalid remote Tasbih record ID.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    return _database.transaction((txn) async {
      final pending = await txn.query(
        'sync_outbox',
        columns: ['base_version'],
        where: 'entity_type = ? AND record_id = ?',
        whereArgs: [entityType, recordId],
        limit: 1,
      );
      final knownRows = await txn.query(
        'sync_record_versions',
        columns: ['server_version'],
        where: 'entity_type = ? AND record_id = ?',
        whereArgs: [entityType, recordId],
        limit: 1,
      );
      final knownVersion = knownRows.isEmpty
          ? -1
          : (knownRows.first['server_version'] as num).toInt();
      // Ignore stale replayed events; never move the per-record version backwards.
      final isStale = serverVersion < knownVersion;
      // A change at exactly the local operation's base version is the server
      // acknowledgement baseline, not a newer remote edit. Preserve the newer
      // local payload and its pending operation in that case.
      final shouldApply = !isStale && (pending.isEmpty ||
          (pending.first['base_version'] as num).toInt() != serverVersion);

      if (shouldApply && entityType == 'reading_progress') {
        if (action == 'delete') {
          final delimiter = recordId.indexOf('::');
          if (delimiter <= 0 || delimiter == recordId.length - 2) {
            throw FormatException('Invalid remote reading progress key.');
          }
          final scope = recordId.substring(0, delimiter);
          final targetId = recordId.substring(delimiter + 2);
          if (!{'quran', 'library_book'}.contains(scope)) {
            throw FormatException('Unsupported remote reading progress scope.');
          }
          await txn.delete(
            'reading_progress',
            where: 'scope = ? AND target_id = ?',
            whereArgs: [scope, targetId],
          );
        } else {
          final data = payload!;
          final scope = data['scope'];
          final targetId = data['targetId'];
          final position = data['position'];
          final totalUnits = data['totalUnits'];
          if (scope is! String || !{'quran', 'library_book'}.contains(scope) ||
              targetId is! String || targetId.isEmpty || targetId.length > 160 ||
              recordId != '$scope::$targetId' || position is! int || position < 0 ||
              (totalUnits != null && totalUnits is! int) ||
              (totalUnits is int && totalUnits < position)) {
            throw FormatException('Invalid remote reading progress payload.');
          }
          await txn.insert('reading_progress', {
            'scope': scope, 'target_id': targetId, 'position': position,
            'total_units': totalUnits, 'updated_at': now,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      } else if (shouldApply && entityType == 'reading_bookmark') {
        if (action == 'delete') {
          await txn.delete('reading_bookmarks', where: 'id = ?', whereArgs: [recordId]);
        } else {
          final data = payload!;
          if (data['id'] is! String || data['id'] != recordId ||
              data['targetType'] is! String ||
              !{'quran_ayah', 'quran_surah', 'library_chapter', 'audio_track'}.contains(data['targetType']) ||
              data['targetId'] is! String || (data['targetId'] as String).isEmpty ||
              (data['targetId'] as String).length > 200 ||
              data['title'] is! String || (data['title'] as String).isEmpty ||
              (data['title'] as String).length > 300 ||
              (data['subtitle'] != null && (data['subtitle'] is! String || (data['subtitle'] as String).length > 300)) ||
              (data['position'] != null && (data['position'] is! int || (data['position'] as int) < 0))) {
            throw FormatException('Invalid remote bookmark payload.');
          }
          await txn.insert('reading_bookmarks', {
            'id': data['id'], 'target_type': data['targetType'], 'target_id': data['targetId'],
            'title': data['title'], 'subtitle': data['subtitle'], 'position': data['position'],
            'created_at': now,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      } else if (shouldApply && entityType == 'favorite' && action == 'upsert') {
        final route = payload?['route'];
        if (payload == null || payload['id'] != recordId || payload['title'] is! String ||
            (payload['title'] as String).isEmpty || (payload['title'] as String).length > 300 ||
            payload['category'] is! String || (payload['category'] as String).isEmpty ||
            (payload['category'] as String).length > 80 || route is! String ||
            route.length > 300 || !route.startsWith('/') || route.startsWith('//') ||
            route.contains('://') || route.contains('\\') ||
            route.split('?').first.split('/').any((part) => part == '..')) {
          throw FormatException('Invalid remote favorite payload.');
        }
      } else if (shouldApply && entityType == 'tasbih_state' && action == 'upsert') {
        final count = payload?['count'];
        if (count is! int || count < 0 || count > 999999) {
          throw FormatException('Invalid remote Tasbih payload.');
        }
      }

      if (!isStale) {
        await txn.insert('sync_record_versions', {
          'entity_type': entityType, 'record_id': recordId,
          'server_version': serverVersion, 'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (shouldApply) {
        await txn.delete('sync_outbox', where: 'entity_type = ? AND record_id = ?', whereArgs: [entityType, recordId]);
      }
      return shouldApply;
    });
  }

  Future<int> getSyncCursor(String userId) async {
    _ensureOpen();
    final rows = await _database.query('sync_metadata', columns: ['value'], where: 'key = ?', whereArgs: ['cursor:$userId'], limit: 1);
    return rows.isEmpty ? 0 : int.tryParse(rows.first['value'] as String) ?? 0;
  }

  Future<void> setSyncCursor(String userId, int cursor) async {
    _ensureOpen();
    if (userId.trim().isEmpty || cursor < 0) throw ArgumentError('Invalid sync cursor.');
    await _database.insert('sync_metadata', {'key': 'cursor:$userId', 'value': cursor.toString()}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getBoundSyncUserId() async {
    _ensureOpen();
    final rows = await _database.query('sync_metadata', columns: ['value'], where: 'key = ?', whereArgs: const ['bound_user_id'], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> bindSyncUser(String userId) async {
    _ensureOpen();
    final existing = await getBoundSyncUserId();
    if (existing != null && existing != userId) throw StateError('SYNC_ACCOUNT_MISMATCH');
    await _database.insert('sync_metadata', {'key': 'bound_user_id', 'value': userId}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> resetSyncBinding({required String newUserId}) async {
    _ensureOpen();
    if (newUserId.trim().isEmpty) throw ArgumentError('A user ID is required.');
    await _database.transaction((txn) async {
      await txn.delete('sync_outbox');
      await txn.delete('sync_record_versions');
      await txn.delete('sync_metadata', where: "key LIKE 'cursor:%'");
      await txn.insert('sync_metadata', {'key': 'bound_user_id', 'value': newUserId}, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  /// Remove only the remote-account binding and pending sync metadata. Local content,
  /// bookmarks, favourites and downloaded media remain on this device.
  Future<void> clearSyncBinding() async {
    _ensureOpen();
    await _database.transaction((txn) async {
      await txn.delete('sync_outbox');
      await txn.delete('sync_record_versions');
      await txn.delete('sync_metadata', where: "key = 'bound_user_id' OR key LIKE 'cursor:%'");
    });
  }

  void _ensureOpen() {
    if (_closed) throw StateError('KhazaenDatabase has already been closed.');
  }

  Future<int> importPassagesForReview(List<AttributedPassage> passages) async {
    _ensureOpen();
    if (passages.isEmpty) {
      throw const ContentImportException('لا توجد سجلات للاستيراد.');
    }
    if (passages.length > 5000) {
      throw const ContentImportException('تتجاوز الحزمة الحد الأقصى وهو 5000 سجل.');
    }

    final ids = <String>{};
    for (var index = 0; index < passages.length; index++) {
      final passage = passages[index];
      if (!passage.isReadyForReview) {
        throw ContentImportException(
          'السجل رقم ${index + 1} ناقص: تحقق من المعرف والعنوان والنص وبيانات المصدر وحقوق الاستخدام ودليلها.',
        );
      }
      if (!_allowedContentTypes.contains(passage.contentType)) {
        throw ContentImportException(
          'نوع المحتوى غير مدعوم في السجل رقم ${index + 1}.',
        );
      }
      if (passage.id.length > 160 || passage.title.length > 300) {
        throw ContentImportException(
          'المعرف أو العنوان أطول من الحد المسموح في السجل رقم ${index + 1}.',
        );
      }
      if (passage.text.length > 200000) {
        throw ContentImportException(
          'النص يتجاوز 200 ألف حرف في السجل رقم ${index + 1}.',
        );
      }
      if (!ids.add(passage.id)) {
        throw ContentImportException('معرف مكرر داخل الحزمة: ${passage.id}');
      }
      if ((passage.contentType == 'dua' || passage.contentType == 'ziyarat') &&
          passage.metadata.containsKey('categoryKey')) {
        try {
          DevotionalContentMetadata.fromJson(passage.contentType, passage.metadata);
        } on FormatException catch (error) {
          throw ContentImportException('بيانات التصنيف غير صحيحة في السجل رقم ${index + 1}: ${error.message}');
        }
      }
    }

    final now = DateTime.now().toUtc().toIso8601String();
    return _database.transaction((txn) async {
      for (final passage in passages) {
        final source = passage.source;
        final sourceId = _sourceFingerprint(source);
        await txn.insert(
          'source_references',
          {
            'id': sourceId,
            'source_title': source.sourceTitle.trim(),
            'author': source.author.trim(),
            'edition': source.edition.trim(),
            'rights_statement': source.rightsStatement.trim(),
            'rights_status': source.rightsStatus?.trim(),
            'license_id': source.licenseId?.trim(),
            'rights_evidence_url': source.rightsEvidenceUrl?.trim(),
            'publisher': source.publisher?.trim(),
            'volume': source.volume,
            'page': source.page,
            'chapter': source.chapter?.trim(),
            'source_url': source.url?.trim(),
            'accessed_at': source.accessedAt?.toUtc().toIso8601String(),
            'created_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        await txn.insert('content_entries', {
          'id': passage.id.trim(),
          'content_type': passage.contentType,
          'title': passage.title.trim(),
          'body': passage.text.trim(),
          'metadata_json': jsonEncode(passage.metadata),
          'category_key': passage.metadata['categoryKey'] is String ? passage.metadata['categoryKey'] as String : null,
          'occasion_key': passage.metadata['occasionKey'] is String ? passage.metadata['occasionKey'] as String : null,
          'weekday_index': passage.metadata['weekdayIndex'] is num ? (passage.metadata['weekdayIndex'] as num).toInt() : null,
          'sequence_number': passage.metadata['sequenceNumber'] is num ? (passage.metadata['sequenceNumber'] as num).toInt() : null,
          'source_id': sourceId,
          // Never auto-publish imported material based on user-supplied claims.
          'review_status': 'pending_review',
          'created_at': now,
          'updated_at': now,
        });
      }
      return passages.length;
    });
  }

  String _sourceFingerprint(SourceReference source) {
    final identity = jsonEncode(source.toJson());
    return 'src_${base64Url.encode(utf8.encode(identity))}';
  }

  Future<int> importLibraryBooksForReview(List<LibraryBookPayload> books) async {
    _ensureOpen();
    if (books.isEmpty) throw const LibraryImportException('لا توجد كتب للاستيراد.');
    if (books.length > 100) throw const LibraryImportException('الحد الأعلى للاستيراد هو 100 كتاب.');

    final bookIds = <String>{};
    final chapterIds = <String>{};
    var chapterTotal = 0;
    for (var bookIndex = 0; bookIndex < books.length; bookIndex++) {
      final book = books[bookIndex];
      if (book.id.trim().isEmpty ||
          book.title.trim().isEmpty ||
          book.category.trim().isEmpty ||
          !book.source.isPublishable ||
          !book.source.hasRightsEvidence ||
          book.chapters.isEmpty) {
        throw LibraryImportException('بيانات الكتاب رقم ${bookIndex + 1} غير مكتملة.');
      }
      if (!bookIds.add(book.id)) throw LibraryImportException('معرّف كتاب مكرر: ${book.id}');
      final chapterNumbers = <int>{};
      for (final chapter in book.chapters) {
        if (chapter.id.trim().isEmpty ||
            chapter.title.trim().isEmpty ||
            chapter.text.trim().isEmpty ||
            chapter.number < 1 ||
            chapter.text.length > 200000) {
          throw LibraryImportException('بيانات فصل غير صالحة في الكتاب «${book.title}».');
        }
        if (!chapterIds.add(chapter.id)) throw LibraryImportException('معرّف فصل مكرر: ${chapter.id}');
        if (!chapterNumbers.add(chapter.number)) {
          throw LibraryImportException('رقم فصل مكرر في الكتاب «${book.title}».');
        }
        if (chapter.pageStart != null && chapter.pageEnd != null && chapter.pageEnd! < chapter.pageStart!) {
          throw LibraryImportException('نطاق الصفحات غير صحيح في الكتاب «${book.title}».');
        }
      }
      final ordered = book.chapters.map((chapter) => chapter.number).toList()..sort();
      for (var index = 0; index < ordered.length; index++) {
        if (ordered[index] != index + 1) {
          throw LibraryImportException('ترقيم فصول الكتاب «${book.title}» يجب أن يبدأ من 1 ويتتابع دون فجوات.');
        }
      }
      chapterTotal += book.chapters.length;
    }
    if (chapterTotal > 5000) throw const LibraryImportException('الحد الأعلى هو 5000 فصل في الحزمة.');

    final now = DateTime.now().toUtc().toIso8601String();
    return _database.transaction((txn) async {
      for (final book in books) {
        final source = book.source;
        final sourceId = _sourceFingerprint(source);
        await txn.insert(
          'source_references',
          {
            'id': sourceId,
            'source_title': source.sourceTitle.trim(),
            'author': source.author.trim(),
            'edition': source.edition.trim(),
            'rights_statement': source.rightsStatement.trim(),
            'rights_status': source.rightsStatus?.trim(),
            'license_id': source.licenseId?.trim(),
            'rights_evidence_url': source.rightsEvidenceUrl?.trim(),
            'publisher': source.publisher?.trim(),
            'volume': source.volume,
            'page': source.page,
            'chapter': source.chapter?.trim(),
            'source_url': source.url?.trim(),
            'accessed_at': source.accessedAt?.toUtc().toIso8601String(),
            'created_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        await txn.insert('library_books', {
          'id': book.id.trim(),
          'title': book.title.trim(),
          'category': book.category.trim(),
          'description': book.description.trim(),
          'language': book.language.trim().isEmpty ? 'ar' : book.language.trim(),
          'source_id': sourceId,
          'review_status': 'pending_review',
          'created_at': now,
          'updated_at': now,
        });
        for (final chapter in book.chapters) {
          await txn.insert('library_chapters', {
            'id': chapter.id.trim(),
            'book_id': book.id.trim(),
            'chapter_number': chapter.number,
            'title': chapter.title.trim(),
            'body': chapter.text.trim(),
            'page_start': chapter.pageStart,
            'page_end': chapter.pageEnd,
          });
        }
      }
      return books.length;
    });
  }

  String _libraryBookSelect({required bool pending}) => '''
    SELECT b.id, b.title, b.category, b.description, b.language, b.review_status,
           s.source_title, s.author AS source_author, s.edition AS source_edition,
           s.publisher AS source_publisher,
           (SELECT COUNT(*) FROM library_chapters c WHERE c.book_id = b.id) AS chapter_count
           ${pending ? ', s.rights_statement, s.rights_status, s.license_id, s.rights_evidence_url, s.source_url, b.created_at' : ''}
    FROM library_books b
    INNER JOIN source_references s ON s.id = b.source_id
  ''';

  Future<List<LibraryBookRecord>> searchApprovedLibraryBooks({
    String query = '',
    String? category,
    int limit = 100,
  }) async {
    _ensureOpen();
    final safeLimit = limit.clamp(1, 1000).toInt();
    final where = <String>["b.review_status = 'approved'"];
    final args = <Object?>[];
    final normalizedCategory = category?.trim() ?? '';
    if (normalizedCategory.isNotEmpty) {
      where.add('b.category = ?');
      args.add(normalizedCategory);
    }
    final normalizedQuery = query.trim();
    if (normalizedQuery.isNotEmpty) {
      final escaped = normalizedQuery
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      final pattern = '%$escaped%';
      where.add(r'''(
        b.title LIKE ? ESCAPE '\' OR
        s.author LIKE ? ESCAPE '\' OR
        s.source_title LIKE ? ESCAPE '\' OR
        b.category LIKE ? ESCAPE '\' OR
        EXISTS (
          SELECT 1 FROM library_chapters c
          WHERE c.book_id = b.id AND (c.title LIKE ? ESCAPE '\' OR c.body LIKE ? ESCAPE '\')
        )
      )''');
      args.addAll([pattern, pattern, pattern, pattern, pattern, pattern]);
    }
    final rows = await _database.rawQuery(
      '''${_libraryBookSelect(pending: false)} WHERE ${where.join(' AND ')} ORDER BY b.title COLLATE NOCASE ASC LIMIT ?''',
      [...args, safeLimit],
    );
    return rows.map(LibraryBookRecord.fromMap).toList(growable: false);
  }

  Future<LibraryBookRecord?> getApprovedLibraryBookById(String bookId) async {
    _ensureOpen();
    final rows = await _database.rawQuery(
      '''${_libraryBookSelect(pending: false)} WHERE b.id = ? AND b.review_status = 'approved' LIMIT 1''',
      [bookId],
    );
    return rows.isEmpty ? null : LibraryBookRecord.fromMap(rows.first);
  }

  Future<List<LibraryChapterRecord>> listApprovedLibraryChapters(String bookId) async {
    _ensureOpen();
    final rows = await _database.rawQuery('''
      SELECT c.id, c.book_id, c.chapter_number, c.title, c.body, c.page_start, c.page_end
      FROM library_chapters c
      INNER JOIN library_books b ON b.id = c.book_id
      WHERE c.book_id = ? AND b.review_status = 'approved'
      ORDER BY c.chapter_number ASC
    ''', [bookId]);
    return rows.map(LibraryChapterRecord.fromMap).toList(growable: false);
  }

  Future<LibraryChapterRecord?> getApprovedLibraryChapterById({
    required String bookId,
    required String chapterId,
  }) async {
    _ensureOpen();
    final rows = await _database.rawQuery('''
      SELECT c.id, c.book_id, c.chapter_number, c.title, c.body, c.page_start, c.page_end
      FROM library_chapters c
      INNER JOIN library_books b ON b.id = c.book_id
      WHERE c.book_id = ? AND c.id = ? AND b.review_status = 'approved'
      LIMIT 1
    ''', [bookId, chapterId]);
    return rows.isEmpty ? null : LibraryChapterRecord.fromMap(rows.first);
  }

  Future<List<PendingLibraryBook>> listPendingLibraryBooks({int limit = 100}) async {
    _ensureOpen();
    final safeLimit = limit.clamp(1, 500).toInt();
    final rows = await _database.rawQuery(
      '''${_libraryBookSelect(pending: true)} WHERE b.review_status = 'pending_review' ORDER BY b.created_at ASC LIMIT ?''',
      [safeLimit],
    );
    return rows.map(PendingLibraryBook.fromMap).toList(growable: false);
  }

  Future<List<LibraryChapterRecord>> listPendingLibraryChapters(String bookId) async {
    _ensureOpen();
    final rows = await _database.rawQuery('''
      SELECT c.id, c.book_id, c.chapter_number, c.title, c.body, c.page_start, c.page_end
      FROM library_chapters c
      INNER JOIN library_books b ON b.id = c.book_id
      WHERE c.book_id = ? AND b.review_status = 'pending_review'
      ORDER BY c.chapter_number ASC
    ''', [bookId]);
    return rows.map(LibraryChapterRecord.fromMap).toList(growable: false);
  }

  Future<int> pendingLibraryBookCount() async {
    _ensureOpen();
    final result = await _database.rawQuery(
      "SELECT COUNT(*) AS count FROM library_books WHERE review_status = 'pending_review'",
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> reviewPendingLibraryBook({
    required String bookId,
    required String decision,
    required String reviewerName,
    required String note,
  }) async {
    _ensureOpen();
    final normalizedDecision = decision.trim().toLowerCase();
    final reviewer = reviewerName.trim();
    final reviewNote = note.trim();
    if (normalizedDecision != 'approved' && normalizedDecision != 'rejected') {
      throw ArgumentError.value(decision, 'decision', 'Must be approved or rejected.');
    }
    if (bookId.trim().isEmpty || reviewer.length < 2 || reviewer.length > 80) {
      throw ArgumentError('Book ID and reviewer name (2–80 characters) are required.');
    }
    if (reviewNote.length < 8 || reviewNote.length > 1000) {
      throw ArgumentError('Review note must contain 8–1000 characters.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      final rows = await txn.rawQuery('''
        SELECT b.id, b.title, b.category, b.review_status,
               s.source_title, s.author, s.edition, s.rights_statement,
               s.rights_status, s.license_id, s.rights_evidence_url
        FROM library_books b
        INNER JOIN source_references s ON s.id = b.source_id
        WHERE b.id = ?
        LIMIT 1
      ''', [bookId.trim()]);
      if (rows.isEmpty) throw StateError('الكتاب غير موجود في قاعدة البيانات أو مصدره مفقود.');
      final bookRow = rows.single;
      if (bookRow['review_status'] != 'pending_review') {
        throw StateError('تمت مراجعة هذا الكتاب مسبقاً.');
      }
      if (normalizedDecision == 'approved') {
        final source = SourceReference(
          sourceTitle: bookRow['source_title'] as String,
          author: bookRow['author'] as String,
          edition: bookRow['edition'] as String,
          rightsStatement: bookRow['rights_statement'] as String,
          rightsStatus: bookRow['rights_status'] as String?,
          licenseId: bookRow['license_id'] as String?,
          rightsEvidenceUrl: bookRow['rights_evidence_url'] as String?,
        );
        if ((bookRow['title'] as String).trim().isEmpty ||
            (bookRow['category'] as String).trim().isEmpty ||
            !source.isPublishable ||
            !source.hasRightsEvidence) {
          throw StateError('لا يمكن اعتماد الكتاب قبل استكمال بيانات المصدر والحقوق ودليل HTTPS.');
        }
        final chapterSummary = await txn.rawQuery('''
          SELECT COUNT(*) AS chapter_count,
                 MIN(chapter_number) AS min_number,
                 MAX(chapter_number) AS max_number,
                 SUM(CASE WHEN TRIM(title) = '' OR TRIM(body) = '' THEN 1 ELSE 0 END) AS invalid_count
          FROM library_chapters
          WHERE book_id = ?
        ''', [bookId.trim()]);
        final summary = chapterSummary.single;
        final count = (summary['chapter_count'] as num).toInt();
        final minimum = (summary['min_number'] as num?)?.toInt();
        final maximum = (summary['max_number'] as num?)?.toInt();
        final invalidCount = (summary['invalid_count'] as num?)?.toInt() ?? 0;
        if (count < 1 || minimum != 1 || maximum != count || invalidCount > 0) {
          throw StateError('لا يمكن اعتماد الكتاب: تحقق من وجود الفصول واكتمال النصوص وتسلسل الترقيم.');
        }
      }
      final updatedRows = await txn.update(
        'library_books',
        {
          'review_status': normalizedDecision,
          'reviewed_at': now,
          'reviewed_by': reviewer,
          'review_note': reviewNote,
          'updated_at': now,
        },
        where: 'id = ? AND review_status = ?',
        whereArgs: [bookId.trim(), 'pending_review'],
      );
      if (updatedRows != 1) throw StateError('تغيرت حالة الكتاب أثناء المراجعة؛ حدّث القائمة ثم أعد المحاولة.');
      await txn.insert('library_review_events', {
        'book_id': bookId.trim(),
        'decision': normalizedDecision,
        'reviewer_name': reviewer,
        'note': reviewNote,
        'created_at': now,
      });
    });
  }

  Future<int> libraryReviewEventCountFor(String bookId) async {
    _ensureOpen();
    final result = await _database.rawQuery(
      'SELECT COUNT(*) AS count FROM library_review_events WHERE book_id = ?',
      [bookId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<StoredContentEntry>> searchApprovedContent({
    String query = '',
    String? contentType,
    int limit = 100,
  }) async {
    _ensureOpen();
    final safeLimit = limit.clamp(1, 5000).toInt();
    final where = <String>[
      "e.review_status = 'approved'",
      "(e.content_type NOT IN ('dua', 'ziyarat') OR e.category_key IS NOT NULL)",
    ];
    final args = <Object?>[];

    if (contentType != null && contentType.trim().isNotEmpty) {
      if (!_allowedContentTypes.contains(contentType)) {
        throw ArgumentError.value(contentType, 'contentType', 'Unsupported type');
      }
      where.add('e.content_type = ?');
      args.add(contentType);
    }

    final normalizedQuery = query.trim();
    if (normalizedQuery.isNotEmpty) {
      final escaped = normalizedQuery
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      where.add("(e.title LIKE ? ESCAPE '\\' OR e.body LIKE ? ESCAPE '\\')");
      args
        ..add('%$escaped%')
        ..add('%$escaped%');
    }

    final rows = await _database.rawQuery(
      '''
      SELECT e.id, e.content_type, e.title, e.body, e.metadata_json, e.category_key, e.occasion_key,
             e.weekday_index, e.sequence_number, e.review_status, e.created_at,
             s.source_title AS source_title, s.author AS source_author,
             s.edition AS source_edition, s.publisher AS source_publisher,
             s.volume AS source_volume, s.page AS source_page,
             s.chapter AS source_chapter, s.source_url AS source_url
      FROM content_entries e
      INNER JOIN source_references s ON s.id = e.source_id
      WHERE ${where.join(' AND ')}
      ORDER BY e.title COLLATE NOCASE ASC
      LIMIT ?
      ''',
      [...args, safeLimit],
    );
    return rows.map(StoredContentEntry.fromJoinedMap).toList(growable: false);
  }

  Future<List<StoredContentEntry>> searchApprovedDevotionalContent({
    required String contentType,
    String query = '',
    String? categoryKey,
    String? occasionKey,
    int? weekdayIndex,
    int limit = 5000,
  }) async {
    _ensureOpen();
    if (contentType != 'dua' && contentType != 'ziyarat') {
      throw ArgumentError.value(contentType, 'contentType', 'Expected dua or ziyarat.');
    }
    if (weekdayIndex != null && (weekdayIndex < 1 || weekdayIndex > 7)) {
      throw RangeError.range(weekdayIndex, 1, 7, 'weekdayIndex');
    }
    final safeLimit = limit.clamp(1, 5000).toInt();
    final where = <String>[
      "e.review_status = 'approved'",
      'e.content_type = ?',
      'e.category_key IS NOT NULL',
    ];
    final args = <Object?>[contentType];
    if (categoryKey != null && categoryKey.trim().isNotEmpty) {
      where.add('e.category_key = ?');
      args.add(categoryKey.trim());
    }
    if (occasionKey != null && occasionKey.trim().isNotEmpty) {
      where.add('e.occasion_key = ?');
      args.add(occasionKey.trim());
    }
    if (weekdayIndex != null) {
      where.add('e.weekday_index = ?');
      args.add(weekdayIndex);
    }
    final normalizedQuery = query.trim();
    if (normalizedQuery.isNotEmpty) {
      final escaped = normalizedQuery
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      where.add("(e.title LIKE ? ESCAPE '\\' OR e.body LIKE ? ESCAPE '\\')");
      args
        ..add('%$escaped%')
        ..add('%$escaped%');
    }
    final rows = await _database.rawQuery(
      '''
      SELECT e.id, e.content_type, e.title, e.body, e.metadata_json,
             e.category_key, e.occasion_key, e.weekday_index, e.sequence_number,
             e.review_status, e.created_at,
             s.source_title AS source_title, s.author AS source_author,
             s.edition AS source_edition, s.publisher AS source_publisher,
             s.volume AS source_volume, s.page AS source_page,
             s.chapter AS source_chapter, s.source_url AS source_url
      FROM content_entries e
      INNER JOIN source_references s ON s.id = e.source_id
      WHERE ${where.join(' AND ')}
      ORDER BY COALESCE(e.sequence_number, 2147483647) ASC, e.title COLLATE NOCASE ASC
      LIMIT ?
      ''',
      [...args, safeLimit],
    );
    return rows.map(StoredContentEntry.fromJoinedMap).toList(growable: false);
  }

  Future<StoredContentEntry?> getApprovedContentById(String id) async {
    _ensureOpen();
    final rows = await _database.rawQuery(
      '''
      SELECT e.id, e.content_type, e.title, e.body, e.metadata_json, e.category_key, e.occasion_key,
             e.weekday_index, e.sequence_number, e.review_status, e.created_at,
             s.source_title AS source_title, s.author AS source_author,
             s.edition AS source_edition, s.publisher AS source_publisher,
             s.volume AS source_volume, s.page AS source_page,
             s.chapter AS source_chapter, s.source_url AS source_url
      FROM content_entries e
      INNER JOIN source_references s ON s.id = e.source_id
      WHERE e.id = ? AND e.review_status = 'approved'
        AND (e.content_type NOT IN ('dua', 'ziyarat') OR e.category_key IS NOT NULL)
      LIMIT 1
      ''',
      [id],
    );
    return rows.isEmpty ? null : StoredContentEntry.fromJoinedMap(rows.first);
  }

  Future<List<PendingReviewEntry>> listPendingContentReview({int limit = 100}) async {
    _ensureOpen();
    final safeLimit = limit.clamp(1, 5000).toInt();
    final rows = await _database.rawQuery(
      '''
      SELECT e.id, e.content_type, e.title, e.body, e.created_at,
             e.metadata_json, s.source_title, s.author AS source_author, s.edition AS source_edition,
             s.rights_statement, s.rights_status, s.license_id,
             s.rights_evidence_url, s.source_url, s.publisher AS source_publisher,
             s.volume AS source_volume, s.page AS source_page, s.chapter AS source_chapter
      FROM content_entries e
      INNER JOIN source_references s ON s.id = e.source_id
      WHERE e.review_status = 'pending_review'
      ORDER BY e.created_at ASC
      LIMIT ?
      ''',
      [safeLimit],
    );
    return rows.map(PendingReviewEntry.fromMap).toList(growable: false);
  }

  /// Records a local human editorial decision. This is an audit trail, not
  /// account authentication or independent legal/textual verification.
  Future<void> reviewPendingContent({
    required String contentId,
    required String decision,
    required String reviewerName,
    required String note,
  }) async {
    _ensureOpen();
    final normalizedDecision = decision.trim().toLowerCase();
    final normalizedReviewer = reviewerName.trim();
    final normalizedNote = note.trim();
    if (normalizedDecision != 'approved' && normalizedDecision != 'rejected') {
      throw ArgumentError.value(decision, 'decision', 'Must be approved or rejected.');
    }
    if (contentId.trim().isEmpty || normalizedReviewer.length < 2 || normalizedReviewer.length > 80) {
      throw ArgumentError('Content ID and reviewer name (2–80 characters) are required.');
    }
    if (normalizedNote.length < 8 || normalizedNote.length > 1000) {
      throw ArgumentError('Review note must contain 8–1000 characters.');
    }

    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      final existing = await txn.query(
        'content_entries',
        columns: ['id', 'review_status', 'content_type'],
        where: 'id = ?',
        whereArgs: [contentId.trim()],
        limit: 1,
      );
      if (existing.isEmpty) {
        throw StateError('المادة غير موجودة في قاعدة البيانات.');
      }
      if (existing.first['review_status'] != 'pending_review') {
        throw StateError('تمت مراجعة هذه المادة مسبقاً.');
      }
      if (normalizedDecision == 'approved' && existing.first['content_type'] == 'quran') {
        final metadataRows = await txn.query(
          'content_entries',
          columns: ['metadata_json'],
          where: 'id = ?',
          whereArgs: [contentId.trim()],
          limit: 1,
        );
        final metadata = _decodeMetadata(metadataRows.single['metadata_json']);
        QuranContentMetadata.fromJson(metadata);
      }
      if (normalizedDecision == 'approved' &&
          (existing.first['content_type'] == 'dua' || existing.first['content_type'] == 'ziyarat')) {
        final metadataRows = await txn.query(
          'content_entries',
          columns: ['metadata_json'],
          where: 'id = ?',
          whereArgs: [contentId.trim()],
          limit: 1,
        );
        final metadata = _decodeMetadata(metadataRows.single['metadata_json']);
        final devotional = DevotionalContentMetadata.fromJson(
          existing.first['content_type'] as String,
          metadata,
        );
        await txn.update(
          'content_entries',
          {
            'category_key': devotional.categoryKey,
            'occasion_key': devotional.occasionKey,
            'weekday_index': devotional.weekdayIndex,
            'sequence_number': devotional.sequenceNumber,
          },
          where: 'id = ?',
          whereArgs: [contentId.trim()],
        );
      }
      await txn.update(
        'content_entries',
        {
          'review_status': normalizedDecision,
          'reviewed_at': now,
          'reviewed_by': normalizedReviewer,
          'review_note': normalizedNote,
          'updated_at': now,
        },
        where: 'id = ? AND review_status = ?',
        whereArgs: [contentId.trim(), 'pending_review'],
      );
      await txn.insert('content_review_events', {
        'content_id': contentId.trim(),
        'decision': normalizedDecision,
        'reviewer_name': normalizedReviewer,
        'note': normalizedNote,
        'created_at': now,
      });
    });
  }

  Future<int> reviewEventCountFor(String contentId) async {
    _ensureOpen();
    final result = await _database.rawQuery(
      'SELECT COUNT(*) AS count FROM content_review_events WHERE content_id = ?',
      [contentId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<ReadingProgress?> getLatestReadingProgress({required String scope}) async {
    _ensureOpen();
    final rows = await _database.query(
      'reading_progress',
      where: 'scope = ?',
      whereArgs: [scope],
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : ReadingProgress.fromMap(rows.first);
  }

  Future<int> pendingReviewCount() async {
    _ensureOpen();
    final result = await _database.rawQuery(
      "SELECT COUNT(*) AS count FROM content_entries WHERE review_status = 'pending_review'",
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> deletePendingContent(String id) async {
    _ensureOpen();
    await _database.delete(
      'content_entries',
      where: "id = ? AND review_status = 'pending_review'",
      whereArgs: [id],
    );
  }

  Future<void> saveBookmark({
    required String id,
    required String targetType,
    required String targetId,
    required String title,
    String? subtitle,
    int? position,
  }) async {
    _ensureOpen();
    if ([id, targetType, targetId, title].any((value) => value.trim().isEmpty)) {
      throw ArgumentError('Bookmark ID, type, target and title are required.');
    }
    if (position != null && position < 0) {
      throw ArgumentError.value(position, 'position', 'Must be >= 0');
    }
    final normalizedId = id.trim();
    final normalizedType = targetType.trim();
    final normalizedTarget = targetId.trim();
    final createdAt = DateTime.now().toUtc().toIso8601String();
    final payload = <String, Object?>{
      'id': normalizedId,
      'targetType': normalizedType,
      'targetId': normalizedTarget,
      'title': title.trim(),
      'subtitle': subtitle?.trim(),
      'position': position,
    };
    await _database.transaction((txn) async {
      await txn.insert(
        'reading_bookmarks',
        {
          'id': normalizedId,
          'target_type': normalizedType,
          'target_id': normalizedTarget,
          'title': title.trim(),
          'subtitle': subtitle?.trim(),
          'position': position,
          'created_at': createdAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _enqueueSyncOperation(
        txn,
        entityType: 'reading_bookmark',
        recordId: normalizedId,
        action: 'upsert',
        payload: payload,
        createdAt: createdAt,
      );
    });
  }

  Future<List<ReadingBookmark>> listBookmarks({String? targetType}) async {
    _ensureOpen();
    final rows = await _database.query(
      'reading_bookmarks',
      where: targetType == null ? null : 'target_type = ?',
      whereArgs: targetType == null ? null : [targetType],
      orderBy: 'created_at DESC',
    );
    return rows.map(ReadingBookmark.fromMap).toList(growable: false);
  }

  Future<void> deleteBookmark(String id) async {
    _ensureOpen();
    await _database.transaction((txn) async {
      final rows = await txn.query(
        'reading_bookmarks',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return;
      await txn.delete('reading_bookmarks', where: 'id = ?', whereArgs: [id]);
      await _enqueueSyncOperation(
        txn,
        entityType: 'reading_bookmark',
        recordId: id,
        action: 'delete',
        payload: null,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      );
    });
  }

  Future<void> saveReadingProgress({
    required String scope,
    required String targetId,
    required int position,
    int? totalUnits,
  }) async {
    _ensureOpen();
    if (scope.trim().isEmpty || targetId.trim().isEmpty) {
      throw ArgumentError('Progress scope and target ID are required.');
    }
    if (position < 0 || (totalUnits != null && totalUnits < position)) {
      throw ArgumentError('Progress position is outside the valid range.');
    }
    final normalizedScope = scope.trim();
    final normalizedTarget = targetId.trim();
    final updatedAt = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      await txn.insert(
        'reading_progress',
        {
          'scope': normalizedScope,
          'target_id': normalizedTarget,
          'position': position,
          'total_units': totalUnits,
          'updated_at': updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _enqueueSyncOperation(
        txn,
        entityType: 'reading_progress',
        recordId: '$normalizedScope::$normalizedTarget',
        action: 'upsert',
        payload: {
          'scope': normalizedScope,
          'targetId': normalizedTarget,
          'position': position,
          'totalUnits': totalUnits,
        },
        createdAt: updatedAt,
      );
    });
  }

  Future<ReadingProgress?> getReadingProgress({
    required String scope,
    required String targetId,
  }) async {
    _ensureOpen();
    final rows = await _database.query(
      'reading_progress',
      where: 'scope = ? AND target_id = ?',
      whereArgs: [scope, targetId],
      limit: 1,
    );
    return rows.isEmpty ? null : ReadingProgress.fromMap(rows.first);
  }

  /// Returns only reading scopes supported by the account-sync API.
  Future<List<ReadingProgress>> listSyncableReadingProgress() async {
    _ensureOpen();
    final rows = await _database.query(
      'reading_progress',
      where: 'scope IN (?, ?)',
      whereArgs: const ['quran', 'library_book'],
      orderBy: 'updated_at ASC',
    );
    return rows.map(ReadingProgress.fromMap).toList(growable: false);
  }


  static const String _audioTrackSelect = '''
    SELECT t.*, s.source_title, s.author AS source_author,
           s.edition AS source_edition, s.rights_statement,
           s.rights_status, s.license_id, s.rights_evidence_url,
           d.status AS download_status, d.local_path,
           d.bytes_written AS download_bytes, d.total_bytes AS download_total_bytes,
           p.position_ms AS resume_position_ms
    FROM audio_tracks t
    INNER JOIN source_references s ON s.id = t.source_id
    LEFT JOIN audio_downloads d ON d.track_id = t.id
    LEFT JOIN audio_playback_progress p ON p.track_id = t.id
  ''';

  Future<int> importAudioTracksForReview(List<AudioTrackPayload> tracks) async {
    _ensureOpen();
    if (tracks.isEmpty) throw const AudioImportException('لا توجد مسارات صوتية للاستيراد.');
    if (tracks.length > 500) throw const AudioImportException('الحد الأعلى لحزمة الصوتيات هو 500 مسار.');
    final ids = <String>{};
    for (var index = 0; index < tracks.length; index++) {
      final track = tracks[index];
      if (!track.isReadyForReview) {
        throw AudioImportException('بيانات المسار رقم ${index + 1} غير مكتملة أو أن رابط الصوت أو دليل الحقوق غير صالح.');
      }
      if (!ids.add(track.id)) throw AudioImportException('معرّف صوت مكرر داخل الحزمة: ${track.id}');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    return _database.transaction((txn) async {
      for (final track in tracks) {
        final source = track.source;
        final sourceId = _sourceFingerprint(source);
        await txn.insert('source_references', {
          'id': sourceId,
          'source_title': source.sourceTitle.trim(),
          'author': source.author.trim(),
          'edition': source.edition.trim(),
          'rights_statement': source.rightsStatement.trim(),
          'rights_status': source.rightsStatus?.trim(),
          'license_id': source.licenseId?.trim(),
          'rights_evidence_url': source.rightsEvidenceUrl?.trim(),
          'publisher': source.publisher?.trim(),
          'volume': source.volume,
          'page': source.page,
          'chapter': source.chapter?.trim(),
          'source_url': source.url?.trim(),
          'accessed_at': source.accessedAt?.toUtc().toIso8601String(),
          'created_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.insert('audio_tracks', {
          'id': track.id.trim(),
          'title': track.title.trim(),
          'artist': track.artist.trim(),
          'collection': track.collection.trim(),
          'category': track.category,
          'stream_url': track.streamUrl.trim(),
          'duration_ms': track.durationMs,
          'artwork_url': track.artworkUrl?.trim(),
          'mime_type': track.mimeType.trim().isEmpty ? 'application/octet-stream' : track.mimeType.trim().toLowerCase(),
          'expected_sha256': track.expectedSha256?.trim().toLowerCase(),
          'source_id': sourceId,
          'review_status': 'pending_review',
          'created_at': now,
          'updated_at': now,
        });
      }
      return tracks.length;
    });
  }

  Future<List<AudioTrackRecord>> searchApprovedAudioTracks({
    String query = '',
    String? category,
    bool downloadedOnly = false,
    int limit = 200,
  }) async {
    _ensureOpen();
    const allowedCategories = {'quran', 'dua', 'ziyarat', 'other'};
    if (category != null && category.isNotEmpty && !allowedCategories.contains(category)) {
      throw ArgumentError.value(category, 'category');
    }
    final where = <String>["t.review_status = 'approved'"];
    final args = <Object?>[];
    if (category != null && category.isNotEmpty) {
      where.add('t.category = ?');
      args.add(category);
    }
    if (downloadedOnly) where.add("d.status = 'downloaded' AND d.local_path IS NOT NULL");
    final normalizedQuery = query.trim();
    if (normalizedQuery.isNotEmpty) {
      final escaped = normalizedQuery
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      final pattern = '%$escaped%';
      where.add("(t.title LIKE ? ESCAPE '\\' OR t.artist LIKE ? ESCAPE '\\' OR t.collection LIKE ? ESCAPE '\\' OR s.source_title LIKE ? ESCAPE '\\' OR s.author LIKE ? ESCAPE '\\')");
      args.addAll([pattern, pattern, pattern, pattern, pattern]);
    }
    final rows = await _database.rawQuery(
      '''$_audioTrackSelect WHERE ${where.join(' AND ')} ORDER BY t.title COLLATE NOCASE ASC LIMIT ?''',
      [...args, limit.clamp(1, 1000).toInt()],
    );
    return rows.map(AudioTrackRecord.fromMap).toList(growable: false);
  }

  Future<List<AudioTrackRecord>> getApprovedAudioTracksByIds(List<String> ids) async {
    _ensureOpen();
    if (ids.isEmpty) return const [];
    if (ids.length > 500) throw ArgumentError.value(ids.length, 'ids', 'Maximum 500 items.');
    final placeholders = List.filled(ids.length, '?').join(',');
    final rows = await _database.rawQuery(
      '''$_audioTrackSelect WHERE t.review_status = 'approved' AND t.id IN ($placeholders)''', ids,
    );
    final byId = {for (final row in rows) row['id'] as String: AudioTrackRecord.fromMap(row)};
    return ids.map((id) => byId[id]).whereType<AudioTrackRecord>().toList(growable: false);
  }

  Future<List<AudioTrackRecord>> listPendingAudioTracks({int limit = 100}) async {
    _ensureOpen();
    final rows = await _database.rawQuery(
      '''$_audioTrackSelect WHERE t.review_status = 'pending_review' ORDER BY t.created_at ASC LIMIT ?''',
      [limit.clamp(1, 500).toInt()],
    );
    return rows.map(AudioTrackRecord.fromMap).toList(growable: false);
  }

  Future<int> pendingAudioTrackCount() async {
    _ensureOpen();
    final rows = await _database.rawQuery("SELECT COUNT(*) AS count FROM audio_tracks WHERE review_status = 'pending_review'");
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<void> reviewPendingAudioTrack({
    required String trackId,
    required String decision,
    required String reviewerName,
    required String note,
  }) async {
    _ensureOpen();
    final normalizedDecision = decision.trim().toLowerCase();
    final reviewer = reviewerName.trim();
    final reviewNote = note.trim();
    if (!{'approved', 'rejected'}.contains(normalizedDecision)) throw ArgumentError.value(decision, 'decision');
    if (trackId.trim().isEmpty || reviewer.length < 2 || reviewer.length > 80 || reviewNote.length < 8 || reviewNote.length > 1000) {
      throw ArgumentError('Track ID, reviewer name (2–80) and note (8–1000) are required.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      final rows = await txn.rawQuery('''
        SELECT t.id, t.title, t.category, t.stream_url,
               s.source_title, s.author, s.edition, s.rights_statement,
               s.rights_status, s.license_id, s.rights_evidence_url
        FROM audio_tracks t INNER JOIN source_references s ON s.id = t.source_id
        WHERE t.id = ? AND t.review_status = 'pending_review' LIMIT 1
      ''', [trackId.trim()]);
      if (rows.isEmpty) throw StateError('المسار غير موجود أو تمت مراجعته مسبقاً.');
      if (normalizedDecision == 'approved') {
        final row = rows.single;
        final source = SourceReference(
          sourceTitle: row['source_title'] as String,
          author: row['author'] as String,
          edition: row['edition'] as String,
          rightsStatement: row['rights_statement'] as String,
          rightsStatus: row['rights_status'] as String?,
          licenseId: row['license_id'] as String?,
          rightsEvidenceUrl: row['rights_evidence_url'] as String?,
        );
        final uri = Uri.tryParse(row['stream_url'] as String);
        if ((row['title'] as String).trim().isEmpty ||
            !{'quran', 'dua', 'ziyarat', 'other'}.contains(row['category']) ||
            uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty ||
            !source.isPublishable || !source.hasRightsEvidence) {
          throw StateError('لا يمكن اعتماد المسار قبل التحقق من مصدره وحقوق استخدامه ورابط HTTPS وبياناته.');
        }
      }
      final changed = await txn.update('audio_tracks', {
        'review_status': normalizedDecision,
        'reviewed_at': now,
        'reviewed_by': reviewer,
        'review_note': reviewNote,
        'updated_at': now,
      }, where: "id = ? AND review_status = 'pending_review'", whereArgs: [trackId.trim()]);
      if (changed != 1) throw StateError('تغيرت حالة المسار أثناء المراجعة.');
      await txn.insert('audio_review_events', {
        'track_id': trackId.trim(),
        'decision': normalizedDecision,
        'reviewer_name': reviewer,
        'note': reviewNote,
        'created_at': now,
      });
    });
  }

  Future<int> audioReviewEventCountFor(String trackId) async {
    _ensureOpen();
    final rows = await _database.rawQuery('SELECT COUNT(*) AS count FROM audio_review_events WHERE track_id = ?', [trackId]);
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<void> updateAudioDownload({
    required String trackId,
    required String status,
    String? localPath,
    int bytesWritten = 0,
    int? totalBytes,
    String? checksumSha256,
    String? failureReason,
    String? expectedStreamUrl,
    String? expectedSha256,
  }) async {
    _ensureOpen();
    const statuses = {'downloading', 'downloaded', 'failed'};
    if (!statuses.contains(status) || trackId.trim().isEmpty || bytesWritten < 0 || (totalBytes != null && totalBytes < 0)) {
      throw ArgumentError('Invalid audio download state.');
    }
    if (status == 'downloaded' && (localPath == null || localPath.trim().isEmpty || checksumSha256 == null || checksumSha256.trim().isEmpty)) {
      throw ArgumentError('A completed download requires a file path and SHA-256 checksum.');
    }
    await _database.transaction((txn) async {
      final rows = await txn.query(
        'audio_tracks',
        columns: ['id', 'review_status', 'stream_url', 'expected_sha256'],
        where: 'id = ?',
        whereArgs: [trackId.trim()],
        limit: 1,
      );
      if (rows.isEmpty || rows.single['review_status'] != 'approved') {
        throw StateError('لا يمكن تنزيل مادة غير معتمدة أو غير موجودة.');
      }
      if (expectedStreamUrl != null &&
          (rows.single['stream_url'] != expectedStreamUrl || rows.single['expected_sha256'] != expectedSha256)) {
        throw StateError('تغير مصدر المسار الصوتي أثناء التنزيل؛ أُلغيت النسخة القديمة.');
      }
      await txn.insert('audio_downloads', {
        'track_id': trackId.trim(), 'status': status, 'local_path': localPath,
        'bytes_written': bytesWritten, 'total_bytes': totalBytes, 'checksum_sha256': checksumSha256,
        'failure_reason': failureReason, 'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<List<AudioFileCleanupTask>> listPendingAudioFileCleanup({int limit = 50}) async {
    _ensureOpen();
    final rows = await _database.query(
      'audio_file_cleanup_queue',
      orderBy: 'created_at ASC, id ASC',
      limit: limit.clamp(1, 200).toInt(),
    );
    return rows.map(AudioFileCleanupTask.fromMap).toList(growable: false);
  }

  Future<void> completeAudioFileCleanup(int id) async {
    _ensureOpen();
    await _database.delete('audio_file_cleanup_queue', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> failAudioFileCleanup(int id, Object error) async {
    _ensureOpen();
    final message = error.toString();
    await _database.rawUpdate(
      'UPDATE audio_file_cleanup_queue SET attempt_count = attempt_count + 1, last_error = ? WHERE id = ?',
      [message.length > 500 ? message.substring(0, 500) : message, id],
    );
  }

  Future<void> removeAudioDownload(String trackId) async {
    _ensureOpen();
    await _database.delete('audio_downloads', where: 'track_id = ?', whereArgs: [trackId]);
  }

  Future<void> saveAudioPlaybackProgress({required String trackId, required int positionMs}) async {
    _ensureOpen();
    if (trackId.trim().isEmpty || positionMs < 0) throw ArgumentError('Invalid audio playback position.');
    await _database.insert('audio_playback_progress', {
      'track_id': trackId.trim(), 'position_ms': positionMs,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> getAudioPlaybackPosition(String trackId) async {
    _ensureOpen();
    final rows = await _database.query('audio_playback_progress', columns: ['position_ms'], where: 'track_id = ?', whereArgs: [trackId], limit: 1);
    return rows.isEmpty ? 0 : (rows.single['position_ms'] as num).toInt();
  }

  Future<void> saveAudioQueue(List<String> trackIds, {String? currentTrackId}) async {
    _ensureOpen();
    if (trackIds.length > 500 || trackIds.toSet().length != trackIds.length) {
      throw ArgumentError('Audio queue must contain up to 500 unique tracks.');
    }
    final activeId = currentTrackId ?? (trackIds.isEmpty ? null : trackIds.first);
    if (activeId != null && !trackIds.contains(activeId)) {
      throw ArgumentError('The active track must exist in the queue.');
    }
    await _database.transaction((txn) async {
      for (final id in trackIds) {
        final rows = await txn.query('audio_tracks', columns: ['id'], where: "id = ? AND review_status = 'approved'", whereArgs: [id], limit: 1);
        if (rows.isEmpty) throw StateError('لا يمكن إضافة مسار غير معتمد إلى قائمة التشغيل.');
      }
      await txn.delete('audio_queue_items');
      final now = DateTime.now().toUtc().toIso8601String();
      for (var index = 0; index < trackIds.length; index++) {
        await txn.insert('audio_queue_items', {
          'position': index,
          'track_id': trackIds[index],
          'is_current': trackIds[index] == activeId ? 1 : 0,
          'created_at': now,
        });
      }
    });
  }

  Future<int> loadAudioQueueCurrentIndex() async {
    _ensureOpen();
    // The queue provider filters tracks whose approval was revoked. Return the
    // current track's index within that filtered queue, not its old raw slot.
    final rows = await _database.rawQuery('''
      SELECT (
        SELECT COUNT(*)
        FROM audio_queue_items earlier
        INNER JOIN audio_tracks earlier_track ON earlier_track.id = earlier.track_id
        WHERE earlier.position < current_item.position
          AND earlier_track.review_status = 'approved'
      ) AS filtered_index
      FROM audio_queue_items current_item
      INNER JOIN audio_tracks current_track ON current_track.id = current_item.track_id
      WHERE current_item.is_current = 1
        AND current_track.review_status = 'approved'
      LIMIT 1
    ''');
    return rows.isEmpty ? 0 : (rows.single['filtered_index'] as num).toInt();
  }

  Future<List<String>> loadAudioQueue() async {
    _ensureOpen();
    final rows = await _database.rawQuery('''
      SELECT q.track_id FROM audio_queue_items q
      INNER JOIN audio_tracks t ON t.id = q.track_id
      WHERE t.review_status = 'approved' ORDER BY q.position ASC
    ''');
    return rows.map((row) => row['track_id'] as String).toList(growable: false);
  }

  Future<int> remoteDeliveryCursor() async {
    _ensureOpen();
    final rows = await _database.query(
      'remote_delivery_state',
      columns: ['state_value'],
      where: 'state_key = ?',
      whereArgs: ['cursor'],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return int.tryParse(rows.single['state_value'] as String? ?? '') ?? 0;
  }

  /// Applies a complete feed page atomically with its cursor. A malformed event
  /// or any SQLite failure rolls back every content change and the page cursor.
  Future<RemoteDeliveryApplyResult> applyRemoteEditorialChanges({
    required List<RemoteEditorialChange> changes,
    required int nextCursor,
  }) async {
    _ensureOpen();
    if (changes.length > 100) throw ArgumentError('A delivery page cannot exceed 100 changes.');
    if (nextCursor < 0) throw ArgumentError.value(nextCursor, 'nextCursor');
    var applied = 0;
    var withdrawn = 0;
    var skipped = 0;
    final now = DateTime.now().toUtc().toIso8601String();

    await _database.transaction((txn) async {
      final cursorRows = await txn.query(
        'remote_delivery_state',
        columns: ['state_value'],
        where: 'state_key = ?',
        whereArgs: ['cursor'],
        limit: 1,
      );
      final currentCursor = cursorRows.isEmpty
          ? 0
          : (int.tryParse(cursorRows.single['state_value'] as String? ?? '') ?? 0);
      if (nextCursor < currentCursor) {
        throw StateError('Content delivery cursor cannot move backwards.');
      }

      var previousCursor = currentCursor;
      for (final change in changes) {
        if (change.cursor <= previousCursor) {
          throw StateError('Delivery events must be strictly ordered after the stored cursor.');
        }
        if (change.cursor > nextCursor) {
          throw StateError('Delivery event cursor exceeds the page cursor.');
        }
        previousCursor = change.cursor;
        final existingRows = await txn.query(
          'remote_delivery_items',
          where: 'remote_id = ?',
          whereArgs: [change.remoteId],
          limit: 1,
        );
        final existing = existingRows.isEmpty ? null : existingRows.single;
        if (existing != null && existing['remote_type'] != change.contentType) {
          throw StateError('A remote editorial ID cannot change its content type.');
        }
        if (existing != null && (existing['remote_version'] as num).toInt() > change.version) {
          skipped++;
          continue;
        }
        if (existing != null && (existing['remote_version'] as num).toInt() == change.version) {
          if (existing['content_hash'] != change.contentHash) {
            throw StateError('The same remote content version arrived with a different checksum.');
          }
          if ((existing['is_published'] as num).toInt() == (change.isPublish ? 1 : 0)) {
            skipped++;
            continue;
          }
        }

        final localId = existing?['local_id'] as String? ?? _remoteLocalId(change.remoteId);
        if (change.isWithdraw) {
          await _withdrawRemoteRecord(txn, change.contentType, localId);
          withdrawn++;
        } else if (change.isIgnore) {
          if (existing != null && (existing['is_published'] as num).toInt() == 1) {
            await _withdrawRemoteRecord(txn, change.contentType, localId);
            withdrawn++;
          }
          skipped++;
        } else if (change.isPublish) {
          final passage = change.passage;
          final book = change.book;
          final audio = change.audioTrack;
          final payloadCount = [passage, book, audio].where((value) => value != null).length;
          if (payloadCount != 1) {
            throw StateError('A publish event must contain exactly one validated typed payload.');
          }
          if (passage != null) {
            await _upsertRemotePassage(txn, localId, passage, now);
          } else if (book != null) {
            await _upsertRemoteBook(txn, localId, book, now);
          } else if (audio != null) {
            await _upsertRemoteAudio(txn, localId, audio, now);
          }
          applied++;
        } else {
          throw StateError('Unsupported remote editorial action: ${change.action}');
        }

        final values = {
          'remote_id': change.remoteId,
          'remote_type': change.contentType,
          'local_id': localId,
          'remote_version': change.version,
          'content_hash': change.contentHash,
          'is_published': change.isPublish ? 1 : 0,
          'updated_at': now,
        };
        if (existing == null) {
          await txn.insert('remote_delivery_items', values);
        } else {
          await txn.update('remote_delivery_items', values,
              where: 'remote_id = ?', whereArgs: [change.remoteId]);
        }
      }

      await txn.insert(
        'remote_delivery_state',
        {'state_key': 'cursor', 'state_value': nextCursor.toString()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    return RemoteDeliveryApplyResult(
      applied: applied,
      withdrawn: withdrawn,
      skipped: skipped,
      cursor: nextCursor,
    );
  }

  String _remoteLocalId(String remoteId) => 'remote_$remoteId';

  Future<String> _ensureRemoteSource(Transaction txn, SourceReference source, String now) async {
    final sourceId = _sourceFingerprint(source);
    await txn.insert('source_references', {
      'id': sourceId,
      'source_title': source.sourceTitle.trim(),
      'author': source.author.trim(),
      'edition': source.edition.trim(),
      'rights_statement': source.rightsStatement.trim(),
      'rights_status': source.rightsStatus?.trim(),
      'license_id': source.licenseId?.trim(),
      'rights_evidence_url': source.rightsEvidenceUrl?.trim(),
      'publisher': source.publisher?.trim(),
      'volume': source.volume,
      'page': source.page,
      'chapter': source.chapter?.trim(),
      'source_url': source.url?.trim(),
      'accessed_at': source.accessedAt?.toUtc().toIso8601String(),
      'created_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    return sourceId;
  }

  Future<void> _upsertRemotePassage(
    Transaction txn,
    String localId,
    AttributedPassage passage,
    String now,
  ) async {
    final sourceId = await _ensureRemoteSource(txn, passage.source, now);
    final devotional = (passage.contentType == 'dua' || passage.contentType == 'ziyarat')
        ? DevotionalContentMetadata.fromJson(passage.contentType, passage.metadata)
        : null;
    final category = devotional?.categoryKey ?? (passage.metadata['categoryKey'] as String?);
    final occasion = devotional?.occasionKey;
    final weekday = devotional?.weekdayIndex;
    final sequence = devotional?.sequenceNumber ?? (passage.metadata['sequenceNumber'] as int?);
    final existing = await txn.query('content_entries', columns: ['id'], where: 'id = ?', whereArgs: [localId], limit: 1);
    final values = {
      'id': localId,
      'content_type': passage.contentType,
      'title': passage.title.trim(),
      'body': passage.text.trim(),
      'metadata_json': jsonEncode(passage.metadata),
      'category_key': category,
      'occasion_key': occasion,
      'weekday_index': weekday,
      'sequence_number': sequence,
      'source_id': sourceId,
      'review_status': 'approved',
      'reviewed_at': now,
      'reviewed_by': 'remote_editorial_publication',
      'review_note': 'Published by the configured editorial server; source and rights claims still require independent governance.',
      'updated_at': now,
    };
    if (existing.isEmpty) {
      await txn.insert('content_entries', {...values, 'created_at': now});
    } else {
      await txn.update('content_entries', values, where: 'id = ?', whereArgs: [localId]);
    }
  }

  Future<void> _upsertRemoteBook(
    Transaction txn,
    String localId,
    LibraryBookPayload book,
    String now,
  ) async {
    final sourceId = await _ensureRemoteSource(txn, book.source, now);
    final existing = await txn.query('library_books', columns: ['id'], where: 'id = ?', whereArgs: [localId], limit: 1);
    final values = {
      'id': localId,
      'title': book.title.trim(),
      'category': book.category.trim(),
      'description': book.description.trim(),
      'language': book.language.trim().isEmpty ? 'ar' : book.language.trim(),
      'source_id': sourceId,
      'review_status': 'approved',
      'reviewed_at': now,
      'reviewed_by': 'remote_editorial_publication',
      'review_note': 'Published by the configured editorial server; source and rights claims still require independent governance.',
      'updated_at': now,
    };
    if (existing.isEmpty) {
      await txn.insert('library_books', {...values, 'created_at': now});
    } else {
      await txn.update('library_books', values, where: 'id = ?', whereArgs: [localId]);
    }
    final keepIds = <String>[];
    for (final chapter in book.chapters) {
      final chapterId = '${localId}_chapter_${chapter.number}';
      keepIds.add(chapterId);
      final chapterRows = await txn.query('library_chapters', columns: ['id'], where: 'id = ?', whereArgs: [chapterId], limit: 1);
      final chapterValues = {
        'id': chapterId,
        'book_id': localId,
        'chapter_number': chapter.number,
        'title': chapter.title.trim(),
        'body': chapter.text.trim(),
        'page_start': chapter.pageStart,
        'page_end': chapter.pageEnd,
      };
      if (chapterRows.isEmpty) {
        await txn.insert('library_chapters', chapterValues);
      } else {
        await txn.update('library_chapters', chapterValues, where: 'id = ?', whereArgs: [chapterId]);
      }
    }
    final oldChapters = await txn.query('library_chapters', columns: ['id'], where: 'book_id = ?', whereArgs: [localId]);
    for (final row in oldChapters) {
      final oldId = row['id'] as String;
      if (keepIds.contains(oldId)) continue;
      await txn.delete('reading_bookmarks', where: 'target_type = ? AND target_id = ?', whereArgs: ['library_chapter', oldId]);
      await txn.delete('reading_progress', where: 'target_id = ?', whereArgs: [oldId]);
      await txn.delete('library_chapters', where: 'id = ?', whereArgs: [oldId]);
    }
  }

  Future<void> _queueInvalidatedAudioDownload(
    Transaction txn,
    String localId,
    String reason,
    String now,
  ) async {
    final rows = await txn.query(
      'audio_downloads',
      columns: ['local_path'],
      where: 'track_id = ?',
      whereArgs: [localId],
    );
    for (final row in rows) {
      final path = row['local_path'];
      if (path is String && path.trim().isNotEmpty) {
        await txn.insert(
          'audio_file_cleanup_queue',
          {
            'track_id': localId,
            'local_path': path,
            'reason': reason,
            'created_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
    await txn.delete('audio_downloads', where: 'track_id = ?', whereArgs: [localId]);
  }

  Future<void> _upsertRemoteAudio(
    Transaction txn,
    String localId,
    AudioTrackPayload track,
    String now,
  ) async {
    final sourceId = await _ensureRemoteSource(txn, track.source, now);
    final existing = await txn.query(
      'audio_tracks',
      columns: ['id', 'stream_url', 'expected_sha256'],
      where: 'id = ?',
      whereArgs: [localId],
      limit: 1,
    );
    if (existing.isNotEmpty &&
        (existing.single['stream_url'] != track.streamUrl.trim() ||
            existing.single['expected_sha256'] != track.expectedSha256?.trim().toLowerCase())) {
      await _queueInvalidatedAudioDownload(txn, localId, 'asset_updated', now);
      await txn.delete('audio_playback_progress', where: 'track_id = ?', whereArgs: [localId]);
    }
    final values = {
      'id': localId,
      'title': track.title.trim(),
      'artist': track.artist.trim(),
      'collection': track.collection.trim(),
      'category': track.category,
      'stream_url': track.streamUrl.trim(),
      'duration_ms': track.durationMs,
      'artwork_url': track.artworkUrl?.trim(),
      'mime_type': track.mimeType.trim().isEmpty ? 'application/octet-stream' : track.mimeType.trim().toLowerCase(),
      'expected_sha256': track.expectedSha256?.trim().toLowerCase(),
      'source_id': sourceId,
      'review_status': 'approved',
      'reviewed_at': now,
      'reviewed_by': 'remote_editorial_publication',
      'review_note': 'Published by the configured editorial server; source and rights claims still require independent governance.',
      'updated_at': now,
    };
    if (existing.isEmpty) {
      await txn.insert('audio_tracks', {...values, 'created_at': now});
    } else {
      await txn.update('audio_tracks', values, where: 'id = ?', whereArgs: [localId]);
    }
  }

  Future<void> _withdrawRemoteRecord(Transaction txn, String type, String localId) async {
    if (type == 'library') {
      await txn.update('library_books', {'review_status': 'rejected'}, where: 'id = ?', whereArgs: [localId]);
    } else if (type == 'audio') {
      final now = DateTime.now().toUtc().toIso8601String();
      await _queueInvalidatedAudioDownload(txn, localId, 'publication_withdrawn', now);
      await txn.delete('audio_playback_progress', where: 'track_id = ?', whereArgs: [localId]);
      await txn.delete('audio_queue_items', where: 'track_id = ?', whereArgs: [localId]);
      await txn.update('audio_tracks', {'review_status': 'rejected'}, where: 'id = ?', whereArgs: [localId]);
    } else {
      final localType = type == 'tasbih' ? 'dhikr' : type;
      await txn.update('content_entries', {'review_status': 'rejected'}, where: 'id = ? AND content_type = ?', whereArgs: [localId, localType]);
    }
  }

  /// Runs local, read-only SQLite integrity checks and returns aggregate counts.
  /// No user content or identifying information is included in the result.
  Future<LocalDatabaseDiagnostics> runIntegrityDiagnostics() async {
    _ensureOpen();

    final quickCheckRows = await _database.rawQuery('PRAGMA quick_check(1)');
    final quickCheckValue = quickCheckRows.isEmpty
        ? null
        : quickCheckRows.first.values.first?.toString().toLowerCase();
    final foreignKeyRows = await _database.rawQuery('PRAGMA foreign_key_check');

    Future<int> count(String table, {String? statusColumn, String? status}) async {
      final where = statusColumn == null ? '' : ' WHERE $statusColumn = ?';
      final rows = await _database.rawQuery(
        'SELECT COUNT(*) AS aggregate_count FROM $table$where',
        statusColumn == null ? const [] : [status],
      );
      return (rows.first['aggregate_count'] as num?)?.toInt() ?? 0;
    }

    final schemaVersion = await _database.getVersion();
    final approvedContent = await count('content_entries', statusColumn: 'review_status', status: 'approved');
    final pendingContent = await count('content_entries', statusColumn: 'review_status', status: 'pending_review');
    final approvedBooks = await count('library_books', statusColumn: 'review_status', status: 'approved');
    final pendingBooks = await count('library_books', statusColumn: 'review_status', status: 'pending_review');
    final approvedAudio = await count('audio_tracks', statusColumn: 'review_status', status: 'approved');
    final pendingAudio = await count('audio_tracks', statusColumn: 'review_status', status: 'pending_review');
    final downloadedAudio = await count('audio_downloads', statusColumn: 'status', status: 'downloaded');
    final syncPending = await syncOutboxCount();
    final deliveryCursor = await remoteDeliveryCursor();

    return LocalDatabaseDiagnostics(
      schemaVersion: schemaVersion,
      integrityOk: quickCheckValue == 'ok',
      foreignKeyViolations: foreignKeyRows.length,
      approvedContent: approvedContent,
      pendingContent: pendingContent,
      approvedBooks: approvedBooks,
      pendingBooks: pendingBooks,
      approvedAudioTracks: approvedAudio,
      pendingAudioTracks: pendingAudio,
      downloadedAudioTracks: downloadedAudio,
      pendingSyncOperations: syncPending,
      remoteDeliveryCursor: deliveryCursor,
      checkedAt: DateTime.now().toUtc(),
    );
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _database.close();
  }
}

class ContentImportException implements Exception {
  const ContentImportException(this.message);
  final String message;

  @override
  String toString() => message;
}
