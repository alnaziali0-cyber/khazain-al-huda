import '../../../core/database/khazaen_database.dart';

AudioDownloadPlatform createAudioDownloadPlatform(KhazaenDatabase database) =>
    AudioDownloadPlatform(database);

class AudioDownloadPlatform {
  AudioDownloadPlatform(this._database);
  final KhazaenDatabase _database;

  Future<void> download(
    AudioTrackRecord track, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    throw UnsupportedError('التنزيل المحلي غير متاح في إصدار الويب حالياً.');
  }

  Future<void> cancel(String trackId) async {}
  Future<int> cleanupInvalidatedFiles() async => 0;

  Future<void> delete(AudioTrackRecord track) async {
    await _database.removeAudioDownload(track.id);
  }
}
