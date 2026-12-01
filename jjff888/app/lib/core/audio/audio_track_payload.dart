import 'dart:convert';

import '../content/source_reference.dart';

const allowedAudioCategories = <String>{'quran', 'dua', 'ziyarat', 'other'};

class AudioTrackPayload {
  const AudioTrackPayload({
    required this.id,
    required this.title,
    required this.category,
    required this.streamUrl,
    required this.source,
    this.artist = '',
    this.collection = '',
    this.durationMs,
    this.artworkUrl,
    this.mimeType = 'application/octet-stream',
    this.expectedSha256,
  });

  final String id;
  final String title;
  final String artist;
  final String collection;
  final String category;
  final String streamUrl;
  final int? durationMs;
  final String? artworkUrl;
  final String mimeType;
  final String? expectedSha256;
  final SourceReference source;

  bool get isReadyForReview {
    final stream = Uri.tryParse(streamUrl.trim());
    final art = artworkUrl == null || artworkUrl!.trim().isEmpty
        ? null
        : Uri.tryParse(artworkUrl!.trim());
    final streamIsHttps = stream != null &&
        stream.scheme.toLowerCase() == 'https' &&
        stream.host.isNotEmpty &&
        stream.userInfo.isEmpty;
    final artIsValid = art == null ||
        (art.scheme.toLowerCase() == 'https' &&
            art.host.isNotEmpty &&
            art.userInfo.isEmpty);
    final checksum = expectedSha256?.trim();

    return id.trim().isNotEmpty &&
        id.trim().length <= 160 &&
        title.trim().isNotEmpty &&
        title.trim().length <= 300 &&
        artist.trim().length <= 200 &&
        collection.trim().length <= 200 &&
        allowedAudioCategories.contains(category) &&
        streamIsHttps &&
        artIsValid &&
        (durationMs == null || (durationMs! > 0 && durationMs! <= 86400000)) &&
        (checksum == null || checksum.isEmpty || RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(checksum)) &&
        mimeType.trim().length <= 120 &&
        source.isPublishable &&
        source.hasRightsEvidence;
  }
}

class AudioImportException implements Exception {
  const AudioImportException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Parses a bounded manifest. This is structural validation only; a human
/// rights and source review remains mandatory before publishing any track.
class AudioTrackManifestParser {
  static const maxPayloadBytes = 5 * 1024 * 1024;
  static const maxTracks = 500;

  List<AudioTrackPayload> parse(String rawJson) {
    if (rawJson.trim().isEmpty) {
      throw const AudioImportException('ألصق حزمة JSON أولاً.');
    }
    if (utf8.encode(rawJson).length > maxPayloadBytes) {
      throw const AudioImportException('حجم حزمة الصوتيات يتجاوز 5 ميغابايت.');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (error) {
      throw AudioImportException('ملف JSON غير صالح: ${error.message}');
    }
    if (decoded is! Map) {
      throw const AudioImportException('يجب أن يكون جذر الملف كائناً.');
    }
    final root = Map<String, Object?>.from(decoded);
    if (root['schemaVersion'] != 1) {
      throw const AudioImportException('إصدار مخطط الصوتيات غير مدعوم؛ المطلوب 1.');
    }
    final rawTracks = root['tracks'];
    if (rawTracks is! List || rawTracks.isEmpty || rawTracks.length > maxTracks) {
      throw const AudioImportException('الحقل tracks يجب أن يحتوي من 1 إلى 500 مسار.');
    }

    final result = <AudioTrackPayload>[];
    final ids = <String>{};
    for (var index = 0; index < rawTracks.length; index++) {
      final raw = rawTracks[index];
      if (raw is! Map) {
        throw AudioImportException('السجل رقم ${index + 1} ليس كائناً صالحاً.');
      }
      final map = Map<String, Object?>.from(raw);
      final sourceRaw = map['source'];
      if (sourceRaw is! Map) {
        throw AudioImportException('بيانات المصدر مفقودة في السجل رقم ${index + 1}.');
      }
      final duration = map['durationMs'];
      if (duration != null && duration is! int) {
        throw AudioImportException('durationMs يجب أن يكون عدداً صحيحاً في السجل رقم ${index + 1}.');
      }
      final source = SourceReference.fromJson(Map<String, Object?>.from(sourceRaw));
      final track = AudioTrackPayload(
        id: _requiredString(map, 'id', index),
        title: _requiredString(map, 'title', index),
        artist: _optionalString(map, 'artist', index),
        collection: _optionalString(map, 'collection', index),
        category: _requiredString(map, 'category', index),
        streamUrl: _requiredString(map, 'streamUrl', index),
        durationMs: duration as int?,
        artworkUrl: _optionalString(map, 'artworkUrl', index).isEmpty
            ? null
            : _optionalString(map, 'artworkUrl', index),
        mimeType: _optionalString(map, 'mimeType', index).isEmpty
            ? 'application/octet-stream'
            : _optionalString(map, 'mimeType', index),
        expectedSha256: _optionalString(map, 'sha256', index).isEmpty
            ? null
            : _optionalString(map, 'sha256', index),
        source: source,
      );
      if (!track.isReadyForReview) {
        throw AudioImportException(
          'السجل رقم ${index + 1} غير مكتمل: تحقق من التصنيف ورابط HTTPS وبيانات الحقوق ودليل المصدر.',
        );
      }
      if (!ids.add(track.id)) {
        throw AudioImportException('معرّف مكرر داخل الحزمة: ${track.id}');
      }
      result.add(track);
    }
    return List.unmodifiable(result);
  }

  String _requiredString(Map<String, Object?> map, String key, int index) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw AudioImportException('الحقل $key مطلوب في السجل رقم ${index + 1}.');
    }
    return value.trim();
  }

  String _optionalString(Map<String, Object?> map, String key, int index) {
    final value = map[key];
    if (value == null) return '';
    if (value is! String) {
      throw AudioImportException('الحقل $key يجب أن يكون نصاً في السجل رقم ${index + 1}.');
    }
    return value.trim();
  }
}
