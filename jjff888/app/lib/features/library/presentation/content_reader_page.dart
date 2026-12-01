import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/theme/app_colors.dart';

class ContentReaderPage extends ConsumerWidget {
  const ContentReaderPage({required this.contentId, super.key});
  final String contentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(approvedContentByIdProvider(contentId));
    return Scaffold(
      appBar: AppBar(title: const Text('قارئ المحتوى')),
      body: content.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('تعذر تحميل المادة من قاعدة البيانات.')),
        data: (item) => item == null
            ? const Center(child: Text('المادة غير موجودة أو لم تُعتمد للنشر.'))
            : _ReaderBody(item: item),
      ),
    );
  }
}

class _ReaderBody extends StatelessWidget {
  const _ReaderBody({required this.item});
  final StoredContentEntry item;

  String _weekdayLabel(int index) => switch (index) {
        1 => 'السبت',
        2 => 'الأحد',
        3 => 'الاثنين',
        4 => 'الثلاثاء',
        5 => 'الأربعاء',
        6 => 'الخميس',
        7 => 'الجمعة',
        _ => 'غير محدد',
      };

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
        children: [
          Text(item.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('بيانات المصدر', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('المصدر: ${item.sourceTitle}'),
                Text('المؤلف: ${item.author}'),
                Text('الطبعة: ${item.edition}'),
                if (item.publisher != null && item.publisher!.isNotEmpty) Text('الناشر: ${item.publisher}'),
                if (item.volume != null) Text('المجلد: ${item.volume}'),
                if (item.page != null) Text('الصفحة: ${item.page}'),
                if (item.chapter != null && item.chapter!.isNotEmpty) Text('الباب: ${item.chapter}'),
                if (item.sourceUrl != null && item.sourceUrl!.isNotEmpty) SelectableText('رابط المصدر: ${item.sourceUrl}'),
                if (item.categoryKey != null) Text('التصنيف: ${item.categoryKey}'),
                if (item.occasionKey != null) Text('المناسبة: ${(item.metadata['occasionLabel'] as String?) ?? item.occasionKey}'),
                if (item.weekdayIndex != null) Text('اليوم: ${_weekdayLabel(item.weekdayIndex!)}'),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text(
            item.text,
            textAlign: TextAlign.justify,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 2.0, fontSize: 19),
          ),
        ],
      ),
    );
  }
}
