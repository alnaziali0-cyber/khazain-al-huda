import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/theme/app_colors.dart';

class LibraryReviewPage extends ConsumerWidget {
  const LibraryReviewPage({super.key});

  Future<void> _review(
    BuildContext context,
    WidgetRef ref,
    PendingLibraryBook book,
    String decision,
  ) async {
    final result = await showDialog<_LibraryReviewDecision>(
      context: context,
      builder: (dialogContext) => const _LibraryReviewDialog(),
    );
    if (result == null || !context.mounted) return;

    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      await database.reviewPendingLibraryBook(
        bookId: book.id,
        decision: decision,
        reviewerName: result.reviewer,
        note: result.note,
      );
      ref.invalidate(pendingLibraryBooksProvider);
      ref.invalidate(pendingLibraryBookCountProvider);
      ref.invalidate(approvedLibraryBooksProvider);
      ref.invalidate(approvedLibraryChaptersProvider(book.id));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(decision == 'approved' ? 'تم اعتماد الكتاب محلياً.' : 'تم رفض الكتاب وإخفاؤه من الفهرس.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      final message = error is ArgumentError || error is StateError
          ? error.toString()
          : 'تعذر حفظ قرار المراجعة في قاعدة البيانات.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingLibraryBooksProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('مراجعة الكتب'),
        leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () {
              ref.invalidate(pendingLibraryBooksProvider);
              ref.invalidate(pendingLibraryBookCountProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(pendingLibraryBooksProvider);
          await ref.read(pendingLibraryBooksProvider.future);
        },
        child: pending.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => ListView(
            children: const [SizedBox(height: 100), Center(child: Text('تعذر تحميل قائمة مراجعة الكتب.'))],
          ),
          data: (books) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.26)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.shield_outlined, color: AppColors.gold),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'افحص النص والطبعة ومصدر النشر وبيان الحقوق قبل الاعتماد. وجود رابط دليل الحقوق لا يثبت وحده صحة الترخيص. هذه مراجعة محلية على الجهاز وليست صلاحيات إدارية آمنة متعددة المستخدمين.',
                        style: TextStyle(height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 15),
              Text('كتب معلقة (${books.length})', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (books.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Icon(Icons.verified_outlined, color: AppColors.gold, size: 44),
                        SizedBox(height: 10),
                        Text('قائمة المراجعة فارغة', style: TextStyle(fontWeight: FontWeight.w800)),
                        SizedBox(height: 5),
                        Text('ستظهر الكتب المستوردة هنا قبل نشرها.', textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                )
              else
                ...books.map((book) => _PendingLibraryBookCard(
                      book: book,
                      onApprove: () => _review(context, ref, book, 'approved'),
                      onReject: () => _review(context, ref, book, 'rejected'),
                    )),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingLibraryBookCard extends ConsumerWidget {
  const _PendingLibraryBookCard({required this.book, required this.onApprove, required this.onReject});
  final PendingLibraryBook book;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  Future<void> _showChapter(BuildContext context, LibraryChapterRecord chapter) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('الفصل ${chapter.number}: ${chapter.title}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: SelectableText(chapter.text, style: const TextStyle(height: 1.8)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('إغلاق')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chapters = ref.watch(pendingLibraryChaptersProvider(book.id));
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(book.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('${book.author} • ${book.edition}'),
            Text('${book.category} • ${book.chapterCount} فصل'),
            Text('المصدر: ${book.sourceTitle}'),
            if (book.publisher?.trim().isNotEmpty == true) Text('الناشر: ${book.publisher}'),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('فحص محتوى الفصول'),
              subtitle: const Text('افتح كل فصل لمراجعة النص قبل اتخاذ القرار'),
              children: [
                chapters.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(14),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, __) => const ListTile(title: Text('تعذر تحميل نصوص الفصول.')),
                  data: (items) => Column(
                    children: items.map((chapter) => ListTile(
                      dense: true,
                      leading: CircleAvatar(radius: 15, child: Text('${chapter.number}', style: const TextStyle(fontSize: 11))),
                      title: Text(chapter.title),
                      subtitle: Text(chapter.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: const Icon(Icons.open_in_full, size: 18),
                      onTap: () => _showChapter(context, chapter),
                    )).toList(growable: false),
                  ),
                ),
              ],
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('بيانات الحقوق والدليل'),
              children: [
                ListTile(dense: true, title: const Text('بيان الحقوق'), subtitle: Text(book.rightsStatement)),
                ListTile(dense: true, title: const Text('نوع التصريح'), subtitle: Text(book.rightsStatus ?? 'غير محدد')),
                if (book.licenseId != null) ListTile(dense: true, title: const Text('معرّف الترخيص'), subtitle: Text(book.licenseId!)),
                if (book.rightsEvidenceUrl != null) ListTile(dense: true, title: const Text('رابط دليل الحقوق'), subtitle: SelectableText(book.rightsEvidenceUrl!)),
                if (book.sourceUrl != null) ListTile(dense: true, title: const Text('رابط المصدر'), subtitle: SelectableText(book.sourceUrl!)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onReject,
                    icon: const Icon(Icons.block_outlined),
                    label: const Text('رفض'),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onApprove,
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('اعتماد'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryReviewDialog extends StatefulWidget {
  const _LibraryReviewDialog();

  @override
  State<_LibraryReviewDialog> createState() => _LibraryReviewDialogState();
}

class _LibraryReviewDialogState extends State<_LibraryReviewDialog> {
  final _reviewerController = TextEditingController();
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _reviewerController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('بيانات قرار المراجعة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('أدخل اسم المراجع وملاحظة توضح فحص النص والمصدر والحقوق.'),
              const SizedBox(height: 12),
              TextField(
                controller: _reviewerController,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'اسم المراجع', prefixIcon: Icon(Icons.person_outline)),
              ),
              TextField(
                controller: _noteController,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                decoration: const InputDecoration(labelText: 'ملاحظة المراجعة', alignLabelWithHint: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_LibraryReviewDecision(
              reviewer: _reviewerController.text,
              note: _noteController.text,
            )),
            child: const Text('حفظ القرار'),
          ),
        ],
      );
}

class _LibraryReviewDecision {
  const _LibraryReviewDecision({required this.reviewer, required this.note});
  final String reviewer;
  final String note;
}
