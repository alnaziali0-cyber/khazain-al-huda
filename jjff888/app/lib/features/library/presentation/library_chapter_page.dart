import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/theme/app_colors.dart';

class LibraryChapterPage extends ConsumerWidget {
  const LibraryChapterPage({required this.bookId, required this.chapterId, super.key});
  final String bookId;
  final String chapterId;

  Future<void> _toggleBookmark(
    BuildContext context,
    WidgetRef ref,
    LibraryBookRecord book,
    LibraryChapterRecord chapter,
  ) async {
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final targetKey = '${Uri.encodeComponent(bookId)}|${Uri.encodeComponent(chapter.id)}';
      final bookmarks = await database.listBookmarks(targetType: 'library_chapter');
      final existing = bookmarks.where((item) => item.targetId == targetKey).firstOrNull;
      if (existing == null) {
        await database.saveBookmark(
          id: 'library_${chapter.id}',
          targetType: 'library_chapter',
          targetId: targetKey,
          title: chapter.title,
          subtitle: book.title,
          position: chapter.number,
        );
      } else {
        await database.deleteBookmark(existing.id);
      }
      ref.invalidate(libraryChapterBookmarkProvider('${Uri.encodeComponent(bookId)}|${Uri.encodeComponent(chapter.id)}'));
      ref.invalidate(libraryReadingBookmarksProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(existing == null ? 'أُضيف الفصل إلى العلامات المرجعية.' : 'أُزيلت العلامة المرجعية.')),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر تحديث العلامة المرجعية.')));
    }
  }

  Future<void> _openAdjacent(
    BuildContext context,
    WidgetRef ref,
    LibraryBookRecord book,
    LibraryChapterRecord next,
  ) async {
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      await database.saveReadingProgress(
        scope: 'library_book',
        targetId: book.id,
        position: next.number,
        totalUnits: book.chapterCount,
      );
      ref.invalidate(libraryBookProgressProvider(book.id));
      if (!context.mounted) return;
      context.push(Uri(path: '/library/chapter', queryParameters: {
        'bookId': book.id,
        'chapterId': next.id,
      }).toString());
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر حفظ موضع القراءة.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookAsync = ref.watch(approvedLibraryBookProvider(bookId));
    final chaptersAsync = ref.watch(approvedLibraryChaptersProvider(bookId));

    return Scaffold(
      appBar: AppBar(title: const Text('قارئ الكتاب')),
      body: bookAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const _ReaderMessage('تعذر تحميل بيانات الكتاب.'),
        data: (book) {
          if (book == null) return const _ReaderMessage('هذا الكتاب غير متاح أو لم يُعتمد للنشر.');
          return chaptersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const _ReaderMessage('تعذر تحميل فهرس الفصول.'),
            data: (chapters) {
              final index = chapters.indexWhere((item) => item.id == chapterId);
              if (index < 0) return const _ReaderMessage('الفصل غير موجود أو لم يعد متاحاً.');
              final chapter = chapters[index];
              final previous = index > 0 ? chapters[index - 1] : null;
              final next = index + 1 < chapters.length ? chapters[index + 1] : null;
              final bookmarkAsync = ref.watch(libraryChapterBookmarkProvider('${Uri.encodeComponent(bookId)}|${Uri.encodeComponent(chapter.id)}'));

              return Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                    color: AppColors.navy.withValues(alpha: 0.05),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.gold, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('الفصل ${chapter.number}: ${chapter.title}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        if (chapter.pageStart != null)
                          Text(_pageLabel(chapter), style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SelectionArea(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
                        children: [
                          Text(
                            chapter.title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, height: 1.5),
                          ),
                          const SizedBox(height: 22),
                          Text(
                            chapter.text,
                            textAlign: TextAlign.justify,
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 19, height: 2.05),
                          ),
                          const SizedBox(height: 26),
                          Divider(color: AppColors.gold.withValues(alpha: 0.35)),
                          Text(
                            'المصدر: ${book.sourceTitle} • ${book.author} • ${book.edition}',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: previous == null ? null : () => _openAdjacent(context, ref, book, previous),
                              icon: const Icon(Icons.chevron_right),
                              label: const Text('السابق'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            tooltip: 'إضافة أو إزالة علامة مرجعية',
                            onPressed: () => _toggleBookmark(context, ref, book, chapter),
                            icon: bookmarkAsync.when(
                              data: (bookmark) => Icon(bookmark == null ? Icons.bookmark_add_outlined : Icons.bookmark_added),
                              loading: () => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                              error: (_, __) => const Icon(Icons.bookmark_add_outlined),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: next == null ? null : () => _openAdjacent(context, ref, book, next),
                              icon: const Icon(Icons.chevron_left),
                              label: const Text('التالي'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  String _pageLabel(LibraryChapterRecord chapter) {
    if (chapter.pageEnd == null || chapter.pageEnd == chapter.pageStart) return 'صفحة ${chapter.pageStart}';
    return 'الصفحات ${chapter.pageStart}–${chapter.pageEnd}';
  }
}

class _ReaderMessage extends StatelessWidget {
  const _ReaderMessage(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.menu_book_outlined, size: 48, color: AppColors.gold),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
