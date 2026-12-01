import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../quran/application/quran_providers.dart';
import '../../quran/domain/quran_surah.dart';
import '../../../core/content/devotional_content_metadata.dart';
import '../../devotional/application/devotional_providers.dart';

class ContentReviewPage extends ConsumerWidget {
  const ContentReviewPage({super.key});

  Future<void> _review(
    BuildContext context,
    WidgetRef ref,
    PendingReviewEntry item,
    String decision,
  ) async {
    final reviewerController = TextEditingController();
    final noteController = TextEditingController();
    final result = await showDialog<_ReviewDecision>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(decision == 'approved' ? 'اعتماد المادة بعد المراجعة' : 'رفض المادة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'أدخل اسم المراجع وسبب القرار. هذه مراجعة تحريرية محلية وليست تسجيل دخول أو إثباتاً مستقلاً لصحة النص أو الحقوق.',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reviewerController,
                maxLength: 80,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'اسم المراجع',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteController,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات التحقق والقرار',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: decision == 'rejected'
                ? FilledButton.styleFrom(backgroundColor: Theme.of(dialogContext).colorScheme.error)
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(
              _ReviewDecision(
                reviewer: reviewerController.text,
                note: noteController.text,
              ),
            ),
            child: Text(decision == 'approved' ? 'تأكيد الاعتماد' : 'تأكيد الرفض'),
          ),
        ],
      ),
    );
    reviewerController.dispose();
    noteController.dispose();
    if (result == null || !context.mounted) return;
    if (decision == 'approved' && item.contentType == 'quran') {
      try {
        QuranSurah.parseMetadata(item.metadata);
      } on FormatException catch (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('لا يمكن اعتماد سجل القرآن: ${error.message}')),
        );
        return;
      }
    }
    if (decision == 'approved' &&
        (item.contentType == 'dua' || item.contentType == 'ziyarat')) {
      try {
        DevotionalContentMetadata.fromJson(item.contentType, item.metadata);
      } on FormatException catch (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('لا يمكن اعتماد المادة قبل استكمال بيانات التصنيف: ${error.message}')),
        );
        return;
      }
    }

    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      await database.reviewPendingContent(
        contentId: item.id,
        decision: decision,
        reviewerName: result.reviewer,
        note: result.note,
      );
      ref.invalidate(pendingContentReviewProvider);
      ref.invalidate(pendingContentReviewCountProvider);
      ref.invalidate(approvedLibrarySearchProvider(''));
      ref.invalidate(quranCatalogProvider(''));
      ref.invalidate(quranLatestProgressProvider);
      ref.invalidate(devotionalEntriesProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(decision == 'approved' ? 'تم اعتماد المادة محلياً.' : 'تم رفض المادة وإخفاؤها من المحتوى العام.'),
        ),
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
    final pending = ref.watch(pendingContentReviewProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('المراجعة التحريرية'),
        leading: IconButton(
          tooltip: 'رجوع',
          onPressed: () => context.pop(),
          icon: const Icon(AppIcons.arrowBack),
        ),
        actions: [
          IconButton(
            tooltip: 'تحديث القائمة',
            onPressed: () {
              ref.invalidate(pendingContentReviewProvider);
              ref.invalidate(pendingContentReviewCountProvider);
            },
            icon: const Icon(AppIcons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(pendingContentReviewProvider);
          await ref.read(pendingContentReviewProvider.future);
        },
        child: pending.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => ListView(
            children: const [
              SizedBox(height: 100),
              Center(child: Text('تعذر تحميل قائمة المراجعة.')),
            ],
          ),
          data: (items) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.28)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(AppIcons.shield, color: AppColors.gold),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'لا تعتمد المادة إلا بعد مطابقة النص مع الأصل الموثوق وفحص بيانات الطبعة والترخيص. هذا السجل محلي على الجهاز ولا يوفر صلاحيات مستخدمين أو اعتماداً قانونياً آلياً.',
                        style: TextStyle(height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text('مواد بانتظار المراجعة (${items.length})', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (items.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Icon(AppIcons.check, size: 42, color: AppColors.gold),
                        SizedBox(height: 10),
                        Text('لا توجد مواد معلقة', style: TextStyle(fontWeight: FontWeight.w800)),
                        SizedBox(height: 5),
                        Text('ستظهر هنا السجلات التي تستوردها للمراجعة.', textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                )
              else
                ...items.map(
                  (item) => _PendingReviewCard(
                    item: item,
                    onApprove: () => _review(context, ref, item, 'approved'),
                    onReject: () => _review(context, ref, item, 'rejected'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingReviewCard extends StatelessWidget {
  const _PendingReviewCard({
    required this.item,
    required this.onApprove,
    required this.onReject,
  });

  final PendingReviewEntry item;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final typeLabel = switch (item.contentType) {
      'quran' => 'القرآن الكريم',
      'dua' => 'دعاء',
      'ziyarat' => 'زيارة',
      'book_excerpt' => 'مقتطف كتاب',
      'article' => 'مقالة',
      'dhikr' => 'ذكر',
      _ => item.contentType,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.gold.withValues(alpha: 0.15),
          child: const Icon(AppIcons.book, color: AppColors.navy),
        ),
        title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text('$typeLabel • ${item.sourceTitle}'),
        childrenPadding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
        children: [
          _MetadataLine(label: 'المؤلف', value: item.author),
          _MetadataLine(label: 'الطبعة', value: item.edition),
          _MetadataLine(label: 'الناشر', value: item.publisher ?? 'غير محدد'),
          _MetadataLine(label: 'المجلد', value: item.volume?.toString() ?? 'غير محدد'),
          _MetadataLine(label: 'الصفحة', value: item.page?.toString() ?? 'غير محدد'),
          _MetadataLine(label: 'الباب', value: item.chapter ?? 'غير محدد'),
          _MetadataLine(label: 'بيان الحقوق', value: item.rightsStatement),
          _MetadataLine(label: 'مسار الحقوق', value: item.rightsStatus ?? 'غير محدد'),
          _MetadataLine(label: 'معرف الترخيص', value: item.licenseId ?? 'غير متوفر'),
          _MetadataLine(label: 'دليل الحقوق', value: item.rightsEvidenceUrl ?? 'غير متوفر'),
          _MetadataLine(label: 'رابط المصدر', value: item.sourceUrl ?? 'غير متوفر'),
          if (item.contentType == 'dua' || item.contentType == 'ziyarat') ...[
            _MetadataLine(label: 'مفتاح التصنيف', value: item.metadata['categoryKey']?.toString() ?? 'غير محدد'),
            _MetadataLine(label: 'معرف المناسبة', value: item.metadata['occasionKey']?.toString() ?? 'غير محدد'),
            _MetadataLine(label: 'اسم المناسبة', value: item.metadata['occasionLabel']?.toString() ?? 'غير محدد'),
            _MetadataLine(label: 'يوم الأسبوع (1 السبت – 7 الجمعة)', value: item.metadata['weekdayIndex']?.toString() ?? 'غير محدد'),
          ],
          const Divider(height: 22),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('معاينة النص', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 6),
          SelectionArea(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(item.text, maxLines: 12, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.8)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onReject,
                  icon: const Icon(Icons.block_outlined),
                  label: const Text('رفض'),
                  style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onApprove,
                  icon: const Icon(AppIcons.check),
                  label: const Text('اعتماد'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetadataLine extends StatelessWidget {
  const _MetadataLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 104, child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700))),
            Expanded(child: SelectableText(value, style: Theme.of(context).textTheme.bodySmall)),
          ],
        ),
      );
}

class _ReviewDecision {
  const _ReviewDecision({required this.reviewer, required this.note});
  final String reviewer;
  final String note;
}
