import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/content/library_book_payload.dart';
import '../application/library_import_service.dart';

class LibraryImportPage extends ConsumerStatefulWidget {
  const LibraryImportPage({super.key});

  @override
  ConsumerState<LibraryImportPage> createState() => _LibraryImportPageState();
}

class _LibraryImportPageState extends ConsumerState<LibraryImportPage> {
  final _payloadController = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _payloadController.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final count = await LibraryImportService(database).importJsonForReview(_payloadController.text);
      ref.invalidate(pendingLibraryBooksProvider);
      ref.invalidate(pendingLibraryBookCountProvider);
      if (!mounted) return;
      setState(() {
        _isError = false;
        _message = 'تم إدراج $count كتاب في قائمة المراجعة. لم يُنشر أي كتاب تلقائياً.';
      });
      _payloadController.clear();
    } on LibraryImportException catch (error) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _message = error.message;
      });
    } on DatabaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _message = 'تعذر حفظ الحزمة؛ ربما يوجد معرّف كتاب أو فصل مستخدم مسبقاً. التفاصيل: ${error.toString()}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _message = 'تعذر استيراد الحزمة. تحقق من تنسيق JSON وسلامة قاعدة البيانات.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('استيراد الكتب'),
        leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'هذا الاستيراد مخصص لحزم JSON منظّمة. يجب أن تتضمن بيانات الكتاب والفصول والمصدر وبيان الحقوق ودليل HTTPS. إدخال البيانات لا يثبت ملكية الحقوق؛ جميع الكتب تنتقل إلى مراجعة بشرية.',
              style: TextStyle(height: 1.5),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _payloadController,
            minLines: 12,
            maxLines: 24,
            keyboardType: TextInputType.multiline,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              hintText: 'ألصق حزمة JSON هنا...',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _busy ? null : _import,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.file_download_outlined),
            label: Text(_busy ? 'جارٍ الاستيراد...' : 'استيراد إلى قائمة المراجعة'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: _isError ? colorScheme.errorContainer : colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(_message!),
            ),
          ],
          const SizedBox(height: 12),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('مخطط حزمة الكتاب'),
            children: const [
              SelectableText('''{
  "schemaVersion": 1,
  "books": [
    {
      "id": "book-unique-id",
      "title": "عنوان الكتاب",
      "category": "حديث / عقائد / أخلاق",
      "description": "وصف مختصر اختياري",
      "language": "ar",
      "source": {
        "sourceTitle": "اسم المصدر أو الطبعة المعتمدة",
        "author": "اسم المؤلف",
        "edition": "بيانات الطبعة",
        "rightsStatement": "بيان واضح لحالة حقوق الاستخدام",
        "rightsStatus": "open_license",
        "licenseId": "CC-BY-4.0",
        "rightsEvidenceUrl": "https://publisher.example/rights",
        "publisher": "الناشر",
        "url": "https://publisher.example/book"
      },
      "chapters": [
        {
          "id": "book-unique-id-chapter-1",
          "number": 1,
          "title": "عنوان الفصل الأول",
          "text": "النص الكامل للفصل",
          "pageStart": 1,
          "pageEnd": 12
        }
      ]
    }
  ]
}'''),
              SizedBox(height: 10),
              Text('الحدود: 5 ميغابايت، 100 كتاب، 500 فصل للكتاب، 5000 فصل إجمالاً، ترقيم فصول متسلسل يبدأ من 1. لا تستخدم بيانات المثال حرفياً.'),
            ],
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('شروط اعتماد الكتاب'),
            children: const [
              ListTile(leading: Icon(Icons.fact_check_outlined), title: Text('مطابقة النص مع النسخة الأصلية المعتمدة.')),
              ListTile(leading: Icon(Icons.menu_book_outlined), title: Text('التحقق من المؤلف والناشر والطبعة وترقيم الصفحات.')),
              ListTile(leading: Icon(Icons.gavel_outlined), title: Text('مراجعة الترخيص أو الإذن الفعلي، لا الاكتفاء بوجود رابط.')),
              ListTile(leading: Icon(Icons.history_outlined), title: Text('تسجيل قرار المراجع وسبب الاعتماد أو الرفض.')),
            ],
          ),
        ],
      ),
    );
  }
}
