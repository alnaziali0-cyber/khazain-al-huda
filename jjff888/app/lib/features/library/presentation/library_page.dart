import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/theme/app_colors.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(approvedLibraryBooksProvider(_query));
    final excerpts = ref.watch(approvedLibraryExcerptsProvider(_query));
    final pendingBooks = ref.watch(pendingLibraryBookCountProvider);
    final pendingEntries = ref.watch(pendingContentReviewCountProvider);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المكتبة الإسلامية'),
        actions: [
          IconButton(
            tooltip: 'استيراد كتاب',
            onPressed: () => context.push('/library/import'),
            icon: const Icon(Icons.note_add_outlined),
          ),
          IconButton(
            tooltip: 'مراجعة الكتب',
            onPressed: () => context.push('/library/review'),
            icon: const Icon(Icons.fact_check_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(approvedLibraryBooksProvider(_query));
          ref.invalidate(pendingLibraryBookCountProvider);
          await ref.read(approvedLibraryBooksProvider(_query).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: AppColors.navy.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.22)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.local_library_outlined, color: AppColors.gold, size: 27),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'مكتبة محلية منظمة حسب الكتاب والفصل. لا يظهر الكتاب إلا بعد مراجعة بياناته ومصدره وحقوق استخدامه واعتماده.',
                      style: TextStyle(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _QueueCard(
                    title: 'كتب بانتظار المراجعة',
                    value: pendingBooks,
                    icon: Icons.menu_book_outlined,
                    onTap: () => context.push('/library/review'),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _QueueCard(
                    title: 'مواد عامة معلقة',
                    value: pendingEntries,
                    icon: Icons.pending_actions_outlined,
                    onTap: () => context.push('/content-review'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              onChanged: (value) => setState(() => _query = value.trim()),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'ابحث بعنوان الكتاب أو المؤلف أو الفصل',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح البحث',
                        onPressed: () => setState(() => _query = ''),
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'الكتب المعتمدة',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            books.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => _LibraryMessage(
                icon: Icons.storage_outlined,
                title: 'تعذر تحميل فهرس المكتبة',
                message: 'تحقق من قاعدة البيانات وإعداد المنصة ثم أعد المحاولة.',
                actionLabel: 'إعادة المحاولة',
                onAction: () => ref.invalidate(approvedLibraryBooksProvider(_query)),
              ),
              data: (items) => items.isEmpty
                  ? _LibraryMessage(
                      icon: Icons.menu_book_outlined,
                      title: 'لا توجد كتب معتمدة بعد',
                      message: 'استورد حزمة كتب موثقة، ثم راجعها واعتمدها قبل إتاحتها للقراءة.',
                      actionLabel: 'استيراد كتاب',
                      onAction: () => context.push('/library/import'),
                    )
                  : Column(
                      children: items
                          .map((book) => _LibraryBookCard(book: book))
                          .toList(growable: false),
                    ),
            ),
            const SizedBox(height: 20),
            Text(
              'مقتطفات الكتب المعتمدة',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            excerpts.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const Text('تعذر تحميل المقتطفات المعتمدة.'),
              data: (items) => items.isEmpty
                  ? Text('لا توجد مقتطفات منفصلة معتمدة.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant))
                  : Column(
                      children: items.map((item) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(Icons.article_outlined, color: AppColors.gold),
                          title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text('${item.sourceTitle} • ${item.author}', maxLines: 2, overflow: TextOverflow.ellipsis),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () => context.push('/content?id=${Uri.encodeQueryComponent(item.id)}'),
                        ),
                      )).toList(growable: false),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueCard extends StatelessWidget {
  const _QueueCard({required this.title, required this.value, required this.icon, required this.onTap});
  final String title;
  final AsyncValue<int> value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                Icon(icon, color: AppColors.gold, size: 25),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 3),
                      value.when(
                        data: (count) => Text('$count', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                        loading: () => const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)),
                        error: (_, __) => const Icon(Icons.error_outline, size: 17),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _LibraryBookCard extends StatelessWidget {
  const _LibraryBookCard({required this.book});
  final LibraryBookRecord book;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 9),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          leading: CircleAvatar(
            backgroundColor: AppColors.gold.withValues(alpha: 0.15),
            child: const Icon(Icons.menu_book_rounded, color: AppColors.navy),
          ),
          title: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            '${book.author} • ${book.edition}\n${book.category} • ${book.chapterCount} فصل',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_left),
          onTap: () => context.push('/library/book?bookId=${Uri.encodeQueryComponent(book.id)}'),
        ),
      );
}

class _LibraryMessage extends StatelessWidget {
  const _LibraryMessage({required this.icon, required this.title, required this.message, required this.actionLabel, required this.onAction});
  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              Icon(icon, size: 45, color: AppColors.gold),
              const SizedBox(height: 10),
              Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: onAction, icon: const Icon(Icons.arrow_forward), label: Text(actionLabel)),
            ],
          ),
        ),
      );
}
