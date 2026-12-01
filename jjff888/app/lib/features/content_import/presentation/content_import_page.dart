import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/theme/app_colors.dart';
import '../application/content_import_service.dart';

class ContentImportPage extends ConsumerStatefulWidget {
  const ContentImportPage({super.key});

  @override
  ConsumerState<ContentImportPage> createState() => _ContentImportPageState();
}

class _ContentImportPageState extends ConsumerState<ContentImportPage> {
  final _controller = TextEditingController();
  bool _isImporting = false;
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    if (_isImporting) return;
    setState(() {
      _isImporting = true;
      _message = null;
    });

    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final count = await ContentImportService(database)
          .importJsonForReview(_controller.text);
      if (!mounted) return;
      ref.invalidate(pendingContentReviewCountProvider);
      setState(() {
        _isError = false;
        _message = 'تم استيراد $count سجل وإضافتها إلى قائمة المراجعة. لن تظهر للمستخدمين قبل اعتمادها تحريرياً.';
      });
      _controller.clear();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _message = error is ContentImportException
            ? error.message
            : 'تعذر إكمال الاستيراد. تحقق من قاعدة البيانات وصيغة الملف.';
      });
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount = ref.watch(pendingContentReviewCountProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('استيراد المحتوى'),
        leading: IconButton(
          tooltip: 'رجوع',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.30)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('بوابة إدخال المحتوى الموثّق', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 7),
                Text('تستقبل هذه المرحلة ملفات JSON فقط. كل سجل يحتاج بيانات كتابية وبيان حقوق ورابط دليل HTTPS. الاستيراد لا يعني اعتماد النص أو التحقق القانوني منه.'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.pending_actions, color: AppColors.gold),
              title: const Text('سجلات بانتظار المراجعة'),
              trailing: pendingCount.when(
                data: (count) => Text('$count', style: Theme.of(context).textTheme.titleLarge),
                loading: () => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                error: (_, __) => const Icon(Icons.error_outline),
              ),
              subtitle: const Text('افتح قائمة المراجعة للتحقق من النص والمصدر والحقوق'),
              onTap: () => context.push('/content-review'),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push('/content-review'),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('فتح قائمة المراجعة التحريرية'),
          ),
          const SizedBox(height: 14),
          Text('محتوى ملف JSON', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            minLines: 12,
            maxLines: 20,
            keyboardType: TextInputType.multiline,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              hintText: '{\n  "schemaVersion": 1,\n  "passages": [...]\n}',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _isImporting ? null : _import,
            icon: _isImporting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.file_download_outlined),
            label: Text(_isImporting ? 'جارٍ الاستيراد...' : 'استيراد إلى قائمة المراجعة'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: _isError
                    ? Theme.of(context).colorScheme.errorContainer
                    : Theme.of(context).colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(_message!),
            ),
          ],
          const SizedBox(height: 18),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('مخطط JSON المطلوب'),
            children: const [
              SelectableText('''{
  "schemaVersion": 1,
  "passages": [
    {
      "id": "unique-record-id",
      "contentType": "dua",
      "title": "عنوان المادة",
      "text": "النص بعد مراجعته من المصدر",
      "metadata": {
        "categoryKey": "morning_evening",
        "sequenceNumber": 1
      },
      "source": {
        "sourceTitle": "اسم الكتاب أو المصدر",
        "author": "اسم المؤلف",
        "edition": "بيانات الطبعة",
        "rightsStatement": "وصف واضح لحالة الحقوق",
        "rightsStatus": "open_license",
        "licenseId": "LICENSE-IDENTIFIER",
        "rightsEvidenceUrl": "https://example.org/rights",
        "publisher": "الناشر",
        "volume": 1,
        "page": 10,
        "chapter": "الباب",
        "url": "https://example.org/source"
      }
    }
  ]
}'''),
            ],
          ),
          const SizedBox(height: 8),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('تصنيفات الأدعية والزيارات'),
            children: const [
              SelectableText('''المادة من نوع dua:
categoryKey: daily | morning_evening | prayer_taqibat | munajat | occasions | general

المادة من نوع ziyarat:
categoryKey: ahl_albayt | weekdays | occasions | shrines | general

عند categoryKey = weekdays في الزيارات:
weekdayIndex: 1=السبت، 2=الأحد، 3=الاثنين، 4=الثلاثاء، 5=الأربعاء، 6=الخميس، 7=الجمعة

عند categoryKey = occasions:
occasionKey: معرف لاتيني مثل ramadan أو ashura

sequenceNumber: ترتيب اختياري موجب داخل التصنيف.
لا تُعتمد المادة قبل مطابقة النص مع النسخة المصدرية وفحص الحقوق يدوياً.'''),
            ],
          ),
          const SizedBox(height: 8),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('مخطط استيراد سورة قرآنية'),
            children: const [
              SelectableText('''{
  "contentType": "quran",
  "title": "اسم السورة",
  "text": "[النص الكامل المطابق للمصدر]",
  "metadata": {
    "surahNumber": 1,
    "revelationType": "meccan",
    "hasBasmala": true,
    "ayahs": [
      {
        "numberInSurah": 1,
        "numberInQuran": 1,
        "text": "[النص الأصلي للآية]"
      }
    ]
  }
}'''),
              SizedBox(height: 8),
              Text('هذا مقتطف توضيحي غير قابل للاستيراد بمفرده. يجب إكمال غلاف السجل وحقل source وفق المخطط أعلاه، واستبدال جميع العناصر بين الأقواس بنص وبيانات موثقة.'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'أنواع contentType المقبولة: quran، dua، ziyarat، book_excerpt، article، dhikr. يجب أن يكون رابط دليل الحقوق HTTPS. لا تستخدم بيانات المثال حرفياً ولا تُدخل نصاً لا تملك حق استخدامه.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
