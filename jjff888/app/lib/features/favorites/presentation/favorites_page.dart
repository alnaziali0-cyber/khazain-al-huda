import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../audio/application/audio_providers.dart';
import '../application/favorites_controller.dart';
import '../domain/favorite_item.dart';

class FavoritesPage extends ConsumerStatefulWidget {
  const FavoritesPage({super.key});

  @override
  ConsumerState<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends ConsumerState<FavoritesPage> {
  static const _filters = ['الكل', 'الأعمال', 'القرآن', 'الأدعية', 'الزيارات', 'الأخرى'];
  String _selectedFilter = 'الكل';

  bool _matchesFilter(FavoriteItem item) {
    if (_selectedFilter == 'الكل') return true;
    final category = item.category.toLowerCase();
    final title = item.title.toLowerCase();
    final value = '$category $title';
    return switch (_selectedFilter) {
      'الأعمال' => value.contains('عمل') || value.contains('amal'),
      'القرآن' => value.contains('قرآن') || value.contains('quran'),
      'الأدعية' => value.contains('دعاء') || value.contains('أدعية') || value.contains('dua'),
      'الزيارات' => value.contains('زيارة') || value.contains('زيارات') || value.contains('ziyarat'),
      'الأخرى' => ![
          'قرآن', 'quran', 'دعاء', 'أدعية', 'dua', 'زيارة', 'زيارات', 'ziyarat', 'عمل', 'amal',
        ].any(value.contains),
      _ => true,
    };
  }

  Future<void> _clearFavorites(List<FavoriteItem> favorites) async {
    if (favorites.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف المفضلة'),
        content: Text('سيتم حذف ${favorites.length} عنصر من قائمة المفضلة. لا يشمل ذلك علامات القراءة أو الصوتيات المحفوظة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton.tonal(onPressed: () => Navigator.pop(context, true), child: const Text('حذف الجميع')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final controller = ref.read(favoritesProvider.notifier);
      for (final item in favorites) {
        await controller.remove(item.id);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف عناصر المفضلة.')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر حذف جميع العناصر.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(favoritesProvider);
    final filteredFavorites = favorites.where(_matchesFilter).toList(growable: false);
    final readingBookmarks = ref.watch(libraryReadingBookmarksProvider);
    final audioBookmarks = ref.watch(audioBookmarksProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('المفضلة'),
        actions: [
          if (favorites.isNotEmpty)
            IconButton(
              tooltip: 'حذف الجميع',
              onPressed: () => _clearFavorites(favorites),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(libraryReadingBookmarksProvider);
          ref.invalidate(audioBookmarksProvider);
          await Future.wait([
            ref.read(libraryReadingBookmarksProvider.future),
            ref.read(audioBookmarksProvider.future),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 7),
                itemBuilder: (context, index) {
                  final filter = _filters[index];
                  return ChoiceChip(
                    label: Text(filter),
                    selected: _selectedFilter == filter,
                    onSelected: (_) => setState(() => _selectedFilter = filter),
                    showCheckmark: false,
                    selectedColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.13),
                    side: BorderSide(
                      color: _selectedFilter == filter
                          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.45)
                          : Theme.of(context).dividerColor,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            if (filteredFavorites.isEmpty)
              _EmptyFavorites(
                hasOtherItems: _selectedFilter == 'الكل' || _selectedFilter == 'الأخرى',
                onExplore: () => context.go('/sections'),
              )
            else
              ...filteredFavorites.map((item) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => context.push(item.route),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.gold.withValues(alpha: 0.15),
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        child: const Icon(AppIcons.bookmark),
                      ),
                      title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        '${item.category}${item.description.isEmpty ? '' : ' • ${item.description}'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        tooltip: 'إزالة من المفضلة',
                        onPressed: () => ref.read(favoritesProvider.notifier).remove(item.id),
                        icon: const Icon(Icons.bookmark_remove_outlined),
                      ),
                    ),
                  )),
            if (_selectedFilter == 'الكل' || _selectedFilter == 'الأخرى') ...[
              const SizedBox(height: 18),
              Text('المسارات الصوتية المحفوظة', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              audioBookmarks.when(
                loading: () => const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
                error: (_, __) => const _InlineMessage(message: 'تعذر تحميل المفضلة الصوتية.'),
                data: (items) => items.isEmpty
                    ? const _InlineMessage(message: 'لم تحفظ مسارات صوتية بعد.')
                    : Column(
                        children: items.map((bookmark) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const CircleAvatar(child: Icon(AppIcons.audio)),
                            title: Text(bookmark.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(bookmark.subtitle ?? 'مسار صوتي محفوظ'),
                            onTap: () => context.go('/audio'),
                            trailing: IconButton(
                              tooltip: 'إزالة من المفضلة',
                              icon: const Icon(Icons.bookmark_remove_outlined),
                              onPressed: () async {
                                try {
                                  final database = await ref.read(khazaenDatabaseProvider.future);
                                  await database.deleteBookmark(bookmark.id);
                                  ref.invalidate(audioBookmarksProvider);
                                } catch (_) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر إزالة المسار من المفضلة.')));
                                }
                              },
                            ),
                          ),
                        )).toList(growable: false),
                      ),
              ),
              const SizedBox(height: 18),
              Text('علامات القراءة المحفوظة', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              readingBookmarks.when(
                loading: () => const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator())),
                error: (_, __) => const _InlineMessage(message: 'تعذر تحميل علامات القراءة.'),
                data: (items) => items.isEmpty
                    ? const _InlineMessage(message: 'لا توجد فصول محفوظة بعلامة مرجعية بعد.')
                    : Column(
                        children: items.map((bookmark) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: Color(0x1FA67C2E),
                              child: Icon(Icons.bookmark_added_outlined, color: AppColors.navy),
                            ),
                            title: Text(bookmark.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(bookmark.subtitle ?? 'كتاب محفوظ'),
                            trailing: IconButton(
                              tooltip: 'إزالة العلامة',
                              icon: const Icon(Icons.bookmark_remove_outlined),
                              onPressed: () async {
                                try {
                                  final database = await ref.read(khazaenDatabaseProvider.future);
                                  await database.deleteBookmark(bookmark.id);
                                  ref.invalidate(libraryReadingBookmarksProvider);
                                  ref.invalidate(libraryChapterBookmarkProvider(bookmark.targetId));
                                } catch (_) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر إزالة العلامة المرجعية.')));
                                }
                              },
                            ),
                            onTap: () => _openLibraryBookmark(bookmark.targetId),
                          ),
                        )).toList(growable: false),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openLibraryBookmark(String targetId) async {
    final parts = targetId.split('|');
    if (parts.length != 2 || parts.any((part) => part.isEmpty)) return;
    final bookId = Uri.decodeComponent(parts[0]);
    final chapterId = Uri.decodeComponent(parts[1]);
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final book = await database.getApprovedLibraryBookById(bookId);
      final chapter = await database.getApprovedLibraryChapterById(bookId: bookId, chapterId: chapterId);
      if (book == null || chapter == null) {
        ref.invalidate(libraryReadingBookmarksProvider);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لم يعد الكتاب أو الفصل متاحاً.')));
        return;
      }
      await database.saveReadingProgress(
        scope: 'library_book',
        targetId: bookId,
        position: chapter.number,
        totalUnits: book.chapterCount,
      );
      ref.invalidate(libraryBookProgressProvider(bookId));
      if (!mounted) return;
      context.push(Uri(path: '/library/chapter', queryParameters: {
        'bookId': bookId,
        'chapterId': chapterId,
      }).toString());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر فتح الفصل المحفوظ.')));
    }
  }
}

class _EmptyFavorites extends StatelessWidget {
  const _EmptyFavorites({required this.hasOtherItems, required this.onExplore});
  final bool hasOtherItems;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
        child: Column(
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(AppIcons.favorites, size: 36, color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 14),
            Text(
              hasOtherItems ? 'ليس لديك أي مفضلة هنا' : 'لا توجد عناصر في هذا التصنيف',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 7),
            Text(
              'يمكنك إضافة الأدعية والسور والزيارات إلى المفضلة من الأقسام الرئيسية للوصول السريع إليها.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onExplore,
              icon: const Icon(AppIcons.sections),
              label: const Text('استكشاف الأقسام'),
            ),
          ],
        ),
      );
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Text(message, style: Theme.of(context).textTheme.bodySmall),
        ),
      );
}
