import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/theme/app_colors.dart';

class LibraryBookPage extends ConsumerWidget {
  const LibraryBookPage({required this.bookId, super.key});
  final String bookId;

  Future<void> _openChapter(
    BuildContext context,
    WidgetRef ref,
    LibraryBookRecord book,
    LibraryChapterRecord chapter,
  ) async {
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      await database.saveReadingProgress(
        scope: 'library_book',
        targetId: book.id,
        position: chapter.number,
        totalUnits: book.chapterCount,
      );
      ref.invalidate(libraryBookProgressProvider(book.id));
      if (!context.mounted) return;
      context.push(Uri(path: '/library/chapter', queryParameters: {
        'bookId': book.id,
        'chapterId': chapter.id,
      }).toString());
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر حفظ موضع القراءة أو فتح الفصل.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookAsync = ref.watch(approvedLibraryBookProvider(bookId));
    final chaptersAsync = ref.watch(approvedLibraryChaptersProvider(bookId));
    final progressAsync = ref.watch(libraryBookProgressProvider(bookId));

    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل الكتاب')),
      body: bookAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const _BookUnavailable(message: 'تعذر تحميل بيانات الكتاب.'),
        data: (book) {
          if (book == null) return const _BookUnavailable(message: 'الكتاب غير موجود أو لم يُعتمد للنشر.');
          return chaptersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const _BookUnavailable(message: 'تعذر تحميل فصول الكتاب.'),
            data: (chapters) {
              if (chapters.isEmpty) return const _BookUnavailable(message: 'لا توجد فصول منشورة لهذا الكتاب.');
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.navyDeep, AppColors.navySoft],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.menu_book_rounded, color: AppColors.goldSoft, size: 34),
                        const SizedBox(height: 14),
                        Text(book.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text('${book.author} • ${book.edition}', style: const TextStyle(color: Colors.white70)),
                        const SizedBox(height: 7),
                        Text('${book.category} • ${chapters.length} فصل', style: const TextStyle(color: Colors.white70)),
                      ],
                    ),
                  ),
                  if (book.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(book.description, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.6)),
                  ],
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('بيانات المصدر', style: TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 7),
                          Text('المصدر: ${book.sourceTitle}'),
                          Text('المؤلف: ${book.author}'),
                          Text('الطبعة: ${book.edition}'),
                          if (book.publisher?.trim().isNotEmpty == true) Text('الناشر: ${book.publisher}'),
                        ],
                      ),
                    ),
                  ),
                  progressAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                    data: (progress) {
                      if (progress == null) return const SizedBox.shrink();
                      LibraryChapterRecord? resumeChapter;
                      for (final chapter in chapters) {
                        if (chapter.number == progress.position) {
                          resumeChapter = chapter;
                          break;
                        }
                      }
                      final targetChapter = resumeChapter;
                      if (targetChapter == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: FilledButton.icon(
                          onPressed: () => _openChapter(context, ref, book, targetChapter),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text('متابعة القراءة — الفصل ${targetChapter.number}'),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  Text('فهرس الفصول', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  ...chapters.map((chapter) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.gold.withValues(alpha: 0.14),
                            child: Text('${chapter.number}', style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.bold)),
                          ),
                          title: Text(chapter.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text(_pageLabel(chapter)),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () => _openChapter(context, ref, book, chapter),
                        ),
                      )),
                ],
              );
            },
          );
        },
      ),
    );
  }

  String _pageLabel(LibraryChapterRecord chapter) {
    if (chapter.pageStart == null) return 'الفصل ${chapter.number}';
    if (chapter.pageEnd == null || chapter.pageEnd == chapter.pageStart) return 'صفحة ${chapter.pageStart}';
    return 'الصفحات ${chapter.pageStart}–${chapter.pageEnd}';
  }
}

class _BookUnavailable extends StatelessWidget {
  const _BookUnavailable({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.library_books_outlined, size: 48, color: AppColors.gold),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
