import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'khazaen_database.dart';

/// Shared database connection for application features.
final khazaenDatabaseProvider = FutureProvider<KhazaenDatabase>((ref) async {
  final database = await KhazaenDatabase.openDefault();
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

final approvedLibrarySearchProvider =
    FutureProvider.family<List<StoredContentEntry>, String>((ref, query) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.searchApprovedContent(query: query);
});

final pendingContentReviewCountProvider = FutureProvider<int>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.pendingReviewCount();
});

final approvedContentByIdProvider =
    FutureProvider.family<StoredContentEntry?, String>((ref, id) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.getApprovedContentById(id);
});


final pendingContentReviewProvider = FutureProvider<List<PendingReviewEntry>>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.listPendingContentReview();
});

final approvedLibraryBooksProvider =
    FutureProvider.family<List<LibraryBookRecord>, String>((ref, query) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.searchApprovedLibraryBooks(query: query);
});

final approvedLibraryBookProvider =
    FutureProvider.family<LibraryBookRecord?, String>((ref, bookId) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.getApprovedLibraryBookById(bookId);
});

final approvedLibraryChaptersProvider =
    FutureProvider.family<List<LibraryChapterRecord>, String>((ref, bookId) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.listApprovedLibraryChapters(bookId);
});

final pendingLibraryBooksProvider = FutureProvider<List<PendingLibraryBook>>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.listPendingLibraryBooks();
});

final pendingLibraryBookCountProvider = FutureProvider<int>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.pendingLibraryBookCount();
});

final libraryBookProgressProvider =
    FutureProvider.family<ReadingProgress?, String>((ref, bookId) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.getReadingProgress(scope: 'library_book', targetId: bookId);
});

final libraryChapterBookmarkProvider =
    FutureProvider.family<ReadingBookmark?, String>((ref, chapterId) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  final bookmarks = await database.listBookmarks(targetType: 'library_chapter');
  for (final bookmark in bookmarks) {
    if (bookmark.targetId == chapterId) return bookmark;
  }
  return null;
});

final pendingLibraryChaptersProvider =
    FutureProvider.family<List<LibraryChapterRecord>, String>((ref, bookId) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.listPendingLibraryChapters(bookId);
});

final approvedLibraryExcerptsProvider =
    FutureProvider.family<List<StoredContentEntry>, String>((ref, query) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.searchApprovedContent(query: query, contentType: 'book_excerpt');
});

final libraryReadingBookmarksProvider = FutureProvider<List<ReadingBookmark>>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.listBookmarks(targetType: 'library_chapter');
});
