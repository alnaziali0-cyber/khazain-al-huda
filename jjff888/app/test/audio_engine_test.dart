import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:khazaen_al_huda/core/audio/audio_track_payload.dart';
import 'package:khazaen_al_huda/core/content/source_reference.dart';
import 'package:khazaen_al_huda/core/database/khazaen_database.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<KhazaenDatabase> openTestDatabase() =>
      KhazaenDatabase.openAtPath(inMemoryDatabasePath);

  AudioTrackPayload testTrack({String id = 'audio-test-001'}) => AudioTrackPayload(
        id: id,
        title: 'مسار صوتي اختباري',
        artist: 'قارئ اختباري',
        collection: 'مجموعة اختبار',
        category: 'quran',
        streamUrl: 'https://media.example.org/audio.mp3',
        durationMs: 120000,
        mimeType: 'audio/mpeg',
        source: const SourceReference(
          sourceTitle: 'ناشر اختباري',
          author: 'قارئ اختباري',
          edition: 'نسخة اختبار 1',
          rightsStatement: 'بيان حقوق مخصص لاختبار قاعدة البيانات فقط',
          rightsStatus: 'open_license',
          licenseId: 'CC-BY-4.0',
          rightsEvidenceUrl: 'https://media.example.org/rights',
        ),
      );

  test('audio tracks remain pending until a reviewer approves them', () async {
    final database = await openTestDatabase();
    addTearDown(database.close);

    await database.importAudioTracksForReview([testTrack()]);
    expect(await database.pendingAudioTrackCount(), 1);
    expect(await database.searchApprovedAudioTracks(), isEmpty);

    await database.reviewPendingAudioTrack(
      trackId: 'audio-test-001',
      decision: 'approved',
      reviewerName: 'مراجع اختبار',
      note: 'مراجعة بيانات المصدر والحقوق لأغراض الاختبار فقط.',
    );

    final approved = await database.searchApprovedAudioTracks();
    expect(approved, hasLength(1));
    expect(approved.single.reviewStatus, 'approved');
    expect(await database.pendingAudioTrackCount(), 0);
    expect(await database.audioReviewEventCountFor('audio-test-001'), 1);
  });

  test('queue persists the active index and playback position', () async {
    final database = await openTestDatabase();
    addTearDown(database.close);

    await database.importAudioTracksForReview([
      testTrack(id: 'audio-one'),
      testTrack(id: 'audio-two'),
    ]);
    for (final id in ['audio-one', 'audio-two']) {
      await database.reviewPendingAudioTrack(
        trackId: id,
        decision: 'approved',
        reviewerName: 'مراجع اختبار',
        note: 'اعتماد اختباري بعد التحقق من البيانات الهيكلية فقط.',
      );
    }

    await database.saveAudioQueue(['audio-one', 'audio-two'], currentTrackId: 'audio-two');
    expect(await database.loadAudioQueue(), ['audio-one', 'audio-two']);
    expect(await database.loadAudioQueueCurrentIndex(), 1);

    await database.saveAudioPlaybackProgress(trackId: 'audio-two', positionMs: 45789);
    expect(await database.getAudioPlaybackPosition('audio-two'), 45789);
  });

  test('completed download requires a path and SHA-256 checksum', () async {
    final database = await openTestDatabase();
    addTearDown(database.close);

    await database.importAudioTracksForReview([testTrack()]);
    await database.reviewPendingAudioTrack(
      trackId: 'audio-test-001',
      decision: 'approved',
      reviewerName: 'مراجع اختبار',
      note: 'اعتماد اختباري بعد مراجعة بيانات المصدر والحقوق.',
    );

    await expectLater(
      database.updateAudioDownload(
        trackId: 'audio-test-001',
        status: 'downloaded',
      ),
      throwsArgumentError,
    );
    await database.updateAudioDownload(
      trackId: 'audio-test-001',
      status: 'downloaded',
      localPath: '/test/audio.mp3',
      bytesWritten: 4096,
      totalBytes: 4096,
      checksumSha256: 'a' * 64,
    );
    final downloaded = await database.searchApprovedAudioTracks(downloadedOnly: true);
    expect(downloaded, hasLength(1));
    expect(downloaded.single.isDownloaded, isTrue);
  });

  test('invalid queue IDs roll back without replacing the previous queue', () async {
    final database = await openTestDatabase();
    addTearDown(database.close);

    await database.importAudioTracksForReview([testTrack()]);
    await database.reviewPendingAudioTrack(
      trackId: 'audio-test-001',
      decision: 'approved',
      reviewerName: 'مراجع اختبار',
      note: 'اعتماد اختباري بعد مراجعة بيانات المصدر والحقوق.',
    );
    await database.saveAudioQueue(['audio-test-001']);

    await expectLater(
      database.saveAudioQueue(['missing-track']),
      throwsA(isA<StateError>()),
    );
    expect(await database.loadAudioQueue(), ['audio-test-001']);
  });
}
