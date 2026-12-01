import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/khazaen_database.dart';

AudioDownloadPlatform createAudioDownloadPlatform(KhazaenDatabase database) =>
    AudioDownloadPlatform(database);

class AudioDownloadPlatform {
  AudioDownloadPlatform(this._database) : _dio = Dio();

  static const int maxDownloadBytes = 500 * 1024 * 1024;
  final KhazaenDatabase _database;
  final Dio _dio;
  final Map<String, CancelToken> _active = {};
  final Map<String, Completer<void>> _activeCompletion = {};

  Future<void> download(
    AudioTrackRecord track, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    if (kIsWeb) throw UnsupportedError('التنزيل المحلي غير متاح على الويب.');
    if (track.reviewStatus != 'approved') {
      throw StateError('لا يمكن تنزيل ملف صوتي غير معتمد.');
    }
    final uri = Uri.tryParse(track.streamUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      throw ArgumentError('مصدر التنزيل يجب أن يستخدم HTTPS صالحاً.');
    }
    if (_active.containsKey(track.id)) throw StateError('هذا المسار قيد التنزيل بالفعل.');

    final support = await getApplicationSupportDirectory();
    final downloadDirectory = Directory(p.join(support.path, 'KhazaenAlHuda', 'audio'));
    await downloadDirectory.create(recursive: true);

    final safeId = sha256.convert(utf8.encode(track.id)).toString();
    final extension = _extensionFor(uri, track.mimeType);
    final destination = File(p.join(downloadDirectory.path, '$safeId$extension'));
    final temporary = File('${destination.path}.part');
    if (await temporary.exists()) await temporary.delete();

    final token = CancelToken();
    final completion = Completer<void>();
    File? completedFile;
    _active[track.id] = token;
    _activeCompletion[track.id] = completion;

    try {
      await _database.updateAudioDownload(
        trackId: track.id,
        status: 'downloading',
        localPath: temporary.path,
        bytesWritten: 0,
        expectedStreamUrl: track.streamUrl,
        expectedSha256: track.expectedSha256,
      );
      final response = await _dio.download(
        uri.toString(),
        temporary.path,
        cancelToken: token,
        deleteOnError: true,
        options: Options(
          followRedirects: true,
          maxRedirects: 4,
          receiveTimeout: const Duration(minutes: 12),
          headers: const {'Accept': 'audio/*, application/octet-stream'},
        ),
        onReceiveProgress: (received, total) {
          if (received > maxDownloadBytes || (total > 0 && total > maxDownloadBytes)) {
            token.cancel('تجاوز الملف الحد الأقصى البالغ 500 ميغابايت.');
            return;
          }
          onProgress?.call(received, total);
        },
      );

      if (response.statusCode == null || response.statusCode! < 200 || response.statusCode! >= 300) {
        throw StateError('فشل خادم الصوت بإرجاع حالة HTTP ${response.statusCode}.');
      }
      if (response.realUri.scheme.toLowerCase() != 'https') {
        throw StateError('رُفض التحويل إلى مصدر غير مشفر.');
      }
      final contentType = response.headers.value('content-type')
          ?.split(';')
          .first
          .trim()
          .toLowerCase();
      if (!_isAudioContentTypeAllowed(contentType)) {
        throw StateError('نوع الملف الذي أعاده الخادم ليس نوعاً صوتياً مسموحاً.');
      }
      final bytes = await temporary.length();
      if (bytes <= 0 || bytes > maxDownloadBytes) {
        throw StateError('حجم الملف غير صالح أو يتجاوز 500 ميغابايت.');
      }
      final checksum = await sha256.bind(temporary.openRead()).first;
      final expected = track.expectedSha256?.trim().toLowerCase();
      if (expected != null && expected.isNotEmpty && checksum.toString() != expected) {
        throw StateError('فشل التحقق من SHA-256؛ لم يتم اعتماد الملف المنزّل.');
      }

      if (await destination.exists()) await destination.delete();
      completedFile = await temporary.rename(destination.path);
      await _database.updateAudioDownload(
        trackId: track.id,
        status: 'downloaded',
        localPath: completedFile.path,
        bytesWritten: bytes,
        totalBytes: bytes,
        checksumSha256: checksum.toString(),
        expectedStreamUrl: track.streamUrl,
        expectedSha256: track.expectedSha256,
      );
    } catch (error) {
      if (await temporary.exists()) await temporary.delete();
      if (completedFile != null && await completedFile.exists()) {
        await completedFile.delete();
      }
      final reason = token.isCancelled ? 'تم إلغاء التنزيل.' : error.toString();
      try {
        await _database.updateAudioDownload(
          trackId: track.id,
          status: 'failed',
          failureReason: reason.length > 500 ? reason.substring(0, 500) : reason,
          expectedStreamUrl: track.streamUrl,
          expectedSha256: track.expectedSha256,
        );
      } catch (_) {
        // Preserve the original I/O or checksum failure if the DB is also down.
      }
      rethrow;
    } finally {
      _active.remove(track.id);
      _activeCompletion.remove(track.id);
      if (!completion.isCompleted) completion.complete();
    }
  }

  Future<void> cancel(String trackId) async {
    _active[trackId]?.cancel('User cancelled the download.');
  }

  /// Deletes cached audio whose publication was updated or withdrawn.
  /// Paths are accepted only below the app-owned audio directory; failed
  /// deletions remain queued for a later retry rather than being forgotten.
  Future<int> cleanupInvalidatedFiles() async {
    final tasks = await _database.listPendingAudioFileCleanup(limit: 100);
    if (tasks.isEmpty) return 0;

    final support = await getApplicationSupportDirectory();
    final root = p.normalize(p.join(support.path, 'KhazaenAlHuda', 'audio'));
    var cleaned = 0;
    for (final task in tasks) {
      await cancel(task.trackId);
      final activeCompletion = _activeCompletion[task.trackId];
      if (activeCompletion != null) {
        try {
          await activeCompletion.future.timeout(const Duration(seconds: 20));
        } on TimeoutException {
          await _database.failAudioFileCleanup(task.id, 'انتهت مهلة إيقاف التنزيل الجاري.');
          continue;
        }
      }

      try {
        final candidate = p.normalize(task.localPath);
        if (!p.isAbsolute(candidate) || !p.isWithin(root, candidate)) {
          throw StateError('رُفض حذف ملف خارج مجلد الصوتيات الخاص بالتطبيق.');
        }
        final file = File(candidate);
        if (await file.exists()) await file.delete();
        await _database.completeAudioFileCleanup(task.id);
        cleaned++;
      } on Object catch (error) {
        await _database.failAudioFileCleanup(task.id, error);
      }
    }
    return cleaned;
  }

  Future<void> delete(AudioTrackRecord track) async {
    await cancel(track.id);
    final localPath = track.localPath;
    if (_active.containsKey(track.id)) {
      throw StateError('أُلغي التنزيل الجاري؛ أعد المحاولة بعد انتهاء الإلغاء.');
    }
    if (localPath != null && localPath.isNotEmpty) {
      final support = await getApplicationSupportDirectory();
      final root = p.normalize(p.join(support.path, 'KhazaenAlHuda', 'audio'));
      final candidate = p.normalize(localPath);
      if (p.isWithin(root, candidate) && await File(candidate).exists()) {
        await File(candidate).delete();
      }
    }
    await _database.removeAudioDownload(track.id);
  }

  String _extensionFor(Uri uri, String mimeType) {
    const allowed = {'.mp3', '.m4a', '.aac', '.ogg', '.opus', '.wav', '.flac', '.mp4', '.webm'};
    final pathExtension = p.extension(uri.path).toLowerCase();
    if (allowed.contains(pathExtension)) return pathExtension;
    return switch (mimeType.toLowerCase()) {
      'audio/mpeg' => '.mp3',
      'audio/mp4' => '.m4a',
      'audio/aac' => '.aac',
      'audio/ogg' => '.ogg',
      'audio/opus' => '.opus',
      'audio/wav' || 'audio/x-wav' => '.wav',
      'audio/flac' => '.flac',
      'video/mp4' => '.mp4',
      _ => throw StateError('تعذر تحديد امتداد صوتي موثوق لهذا الملف؛ أضف امتداداً أو MIME واضحاً إلى بيانات المسار.'),
    };
  }

  bool _isAudioContentTypeAllowed(String? value) {
    if (value == null || value.isEmpty) return false;
    return value.startsWith('audio/') ||
        value == 'application/octet-stream' ||
        value == 'video/mp4';
  }
}
