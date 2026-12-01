import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../domain/quran_surah.dart';
import 'quran_repository.dart';

final quranRepositoryProvider = FutureProvider<QuranRepository>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return QuranRepository(database);
});

final quranCatalogProvider = FutureProvider.family<QuranCatalog, String>((ref, query) async {
  final repository = await ref.watch(quranRepositoryProvider.future);
  return repository.loadApprovedCatalog(query: query);
});

final quranLatestProgressProvider = FutureProvider<ReadingProgress?>((ref) async {
  final repository = await ref.watch(quranRepositoryProvider.future);
  return repository.latestReadingProgress();
});

final quranAyahBookmarksProvider = FutureProvider<List<ReadingBookmark>>((ref) async {
  final repository = await ref.watch(quranRepositoryProvider.future);
  return repository.listAyahBookmarks();
});

final quranSurahByContentIdProvider =
    FutureProvider.family<QuranSurah?, String>((ref, contentId) async {
  final repository = await ref.watch(quranRepositoryProvider.future);
  return repository.getApprovedSurah(contentId);
});
