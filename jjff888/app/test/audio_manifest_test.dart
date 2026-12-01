import 'package:flutter_test/flutter_test.dart';
import 'package:khazaen_al_huda/core/audio/audio_track_payload.dart';

void main() {
  const parser = AudioTrackManifestParser();

  String manifest({String streamUrl = 'https://media.publisher.example/audio.mp3', String category = 'quran'}) => '''
  {
    "schemaVersion": 1,
    "tracks": [
      {
        "id": "test-audio-001",
        "title": "مسار اختبار",
        "artist": "قارئ اختبار",
        "collection": "مجموعة اختبار",
        "category": "$category",
        "streamUrl": "$streamUrl",
        "durationMs": 120000,
        "mimeType": "audio/mpeg",
        "source": {
          "sourceTitle": "ناشر اختبار",
          "author": "قارئ اختبار",
          "edition": "نسخة اختبار 1",
          "rightsStatement": "بيان ترخيص معلن للاختبار وليس تصريحاً حقيقياً للنشر",
          "rightsStatus": "open_license",
          "licenseId": "CC-BY-4.0",
          "rightsEvidenceUrl": "https://media.publisher.example/rights"
        }
      }
    ]
  }
  ''';

  test('parses a valid audio manifest for editorial review', () {
    final tracks = parser.parse(manifest());
    expect(tracks, hasLength(1));
    expect(tracks.single.id, 'test-audio-001');
    expect(tracks.single.isReadyForReview, isTrue);
  });

  test('rejects insecure stream URLs', () {
    expect(
      () => parser.parse(manifest(streamUrl: 'http://media.publisher.example/audio.mp3')),
      throwsA(isA<AudioImportException>()),
    );
  });

  test('rejects unknown audio categories', () {
    expect(
      () => parser.parse(manifest(category: 'executable')),
      throwsA(isA<AudioImportException>()),
    );
  });

  test('rejects missing rights evidence', () {
    final invalid = manifest().replaceAll(
      '"rightsEvidenceUrl": "https://media.publisher.example/rights"',
      '"rightsEvidenceUrl": ""',
    );
    expect(() => parser.parse(invalid), throwsA(isA<AudioImportException>()));
  });

  test('rejects duplicate IDs in one manifest', () {
    final singleTrack = manifest().split('"tracks": [').last.split(']')[0];
    final duplicated = '''{"schemaVersion":1,"tracks":[$singleTrack,$singleTrack]}''';
    expect(() => parser.parse(duplicated), throwsA(isA<AudioImportException>()));
  });
}
