import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import 'khazaen_audio_handler.dart';
import 'audio_download_service.dart';

final audioHandlerProvider = Provider<KhazaenAudioHandler>((ref) {
  throw StateError('Audio handler must be initialized in main().');
});


final audioDownloadServiceProvider = FutureProvider<AudioDownloadService>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return AudioDownloadService(database);
});

final approvedAudioTracksProvider =
    FutureProvider.family<List<AudioTrackRecord>, String>((ref, query) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.searchApprovedAudioTracks(query: query);
});

final approvedDownloadedAudioTracksProvider =
    FutureProvider<List<AudioTrackRecord>>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.searchApprovedAudioTracks(downloadedOnly: true);
});

final pendingAudioTracksProvider =
    FutureProvider<List<AudioTrackRecord>>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.listPendingAudioTracks();
});

final pendingAudioTracksCountProvider = FutureProvider<int>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.pendingAudioTrackCount();
});

final audioQueueRestoreProvider = FutureProvider<List<AudioTrackRecord>>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  final ids = await database.loadAudioQueue();
  return database.getApprovedAudioTracksByIds(ids);
});

final audioBookmarksProvider = FutureProvider<List<ReadingBookmark>>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.listBookmarks(targetType: 'audio_track');
});
