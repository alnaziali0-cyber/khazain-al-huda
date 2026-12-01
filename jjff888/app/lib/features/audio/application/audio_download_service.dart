import '../../../core/database/khazaen_database.dart';
import 'audio_download_platform_stub.dart'
    if (dart.library.io) 'audio_download_platform_io.dart' as platform;

class AudioDownloadService {
  AudioDownloadService(KhazaenDatabase database)
      : _implementation = platform.createAudioDownloadPlatform(database);

  final platform.AudioDownloadPlatform _implementation;

  Future<void> download(
    AudioTrackRecord track, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) => _implementation.download(track, onProgress: onProgress);

  Future<void> cancel(String trackId) => _implementation.cancel(trackId);
  Future<void> delete(AudioTrackRecord track) => _implementation.delete(track);
  Future<int> cleanupInvalidatedFiles() => _implementation.cleanupInvalidatedFiles();
}
