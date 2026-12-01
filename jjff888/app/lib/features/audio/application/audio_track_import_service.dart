import '../../../core/audio/audio_track_payload.dart';
import '../../../core/database/khazaen_database.dart';

class AudioTrackImportService {
  AudioTrackImportService(this._database);

  final KhazaenDatabase _database;
  final AudioTrackManifestParser _parser = AudioTrackManifestParser();

  Future<int> importJsonForReview(String rawJson) async {
    final tracks = _parser.parse(rawJson);
    try {
      return await _database.importAudioTracksForReview(tracks);
    } on AudioImportException {
      rethrow;
    } catch (error) {
      throw AudioImportException('تعذر حفظ حزمة الصوتيات: $error');
    }
  }
}
