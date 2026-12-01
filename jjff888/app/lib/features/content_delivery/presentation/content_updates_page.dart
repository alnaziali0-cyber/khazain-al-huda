import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/sync/sync_api_client.dart';
import '../../../core/sync/sync_providers.dart';
import '../../audio/application/audio_providers.dart';
import '../application/content_delivery_sync_service.dart';

class ContentUpdatesPage extends ConsumerStatefulWidget {
  const ContentUpdatesPage({super.key});

  @override
  ConsumerState<ContentUpdatesPage> createState() => _ContentUpdatesPageState();
}

class _ContentUpdatesPageState extends ConsumerState<ContentUpdatesPage> {
  int? _cursor;
  bool _loadingCursor = true;
  bool _isSyncing = false;
  String? _error;
  String? _notice;
  int _progressCursor = 0;
  int _serverCursor = 0;
  ContentDeliverySyncSummary? _lastSummary;

  @override
  void initState() {
    super.initState();
    _loadCursor();
  }

  Future<void> _loadCursor() async {
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final value = await database.remoteDeliveryCursor();
      if (!mounted) return;
      setState(() {
        _cursor = value;
        _progressCursor = value;
        _loadingCursor = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingCursor = false;
        _error = 'تعذر قراءة مؤشر تحديثات المحتوى المحلي: $error';
      });
    }
  }

  Future<void> _synchronize() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تنزيل تحديثات المحتوى؟'),
        content: const Text(
          'سيجلب التطبيق المواد التي اعتمدها فريق التحرير فقط، مثل القرآن والأدعية والزيارات والكتب والصوتيات، ويحفظها محلياً. '
          'لا تُرسل هذه العملية مفضلاتك أو علامات القراءة أو موقعك إلى الخادم.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('متابعة'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isSyncing = true;
      _error = null;
      _notice = null;
      _lastSummary = null;
    });

    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final api = ref.read(syncApiClientProvider);
      final service = ContentDeliverySyncService(database: database, api: api);
      final result = await service.synchronize(
        onProgress: (cursor, serverCursor) {
          if (!mounted) return;
          setState(() {
            _progressCursor = cursor;
            _serverCursor = serverCursor;
          });
        },
      );
      var cleanedAudioFiles = 0;
      try {
        final downloads = await ref.read(audioDownloadServiceProvider.future);
        cleanedAudioFiles = await downloads.cleanupInvalidatedFiles();
      } on Object {
        // Publication state has already committed. Failed file cleanup remains
        // in the persistent queue and is retried on a later content update.
      }
      if (!mounted) return;
      // Content repositories watch this shared provider. Invalidating it after
      // the transaction commits refreshes every cached catalogue on return.
      ref.invalidate(khazaenDatabaseProvider);
      setState(() {
        _cursor = result.finalCursor;
        _progressCursor = result.finalCursor;
        _serverCursor = result.serverCursor;
        _lastSummary = result;
        _notice = result.hasMore
            ? 'تم تطبيق الدفعة الحالية. توجد تحديثات إضافية؛ اضغط متابعة المزامنة لإكمالها.'
            : 'اكتملت مزامنة المحتوى المعتمد${cleanedAudioFiles > 0 ? '، وحُذف $cleanedAudioFiles ملف صوتي قديم' : ''}.';
      });
    } on SyncApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on ContentDeliveryException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = 'تعذر إكمال تحديث المحتوى. تحقق من الاتصال ثم أعد المحاولة.\n$error');
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.watch(syncApiClientProvider);
    final theme = Theme.of(context);
    final configured = api.isConfigured;
    final remaining = _serverCursor > _progressCursor
        ? _serverCursor - _progressCursor
        : 0;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('تحديثات المحتوى')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  colors: [AppColors.navyDeep, AppColors.navy, AppColors.navySoft],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.cloud_download_outlined, color: AppColors.goldSoft, size: 34),
                  SizedBox(height: 12),
                  Text(
                    'مكتبتك تتجدد بمراجعة موثوقة',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 19),
                  ),
                  SizedBox(height: 7),
                  Text(
                    'تصل المواد بعد اعتمادها تحريرياً، ثم تُتحقق بنيتها وبصمتها قبل حفظها في قاعدة البيانات المحلية.',
                    style: TextStyle(color: Colors.white70, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('حالة الاتصال', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(configured ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                            color: configured ? Colors.green : theme.colorScheme.error),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            configured ? 'عنوان خادم المحتوى مضبوط' : api.configurationMessage,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('آخر مؤشر محفوظ'),
                        Text(_loadingCursor ? '...' : (_cursor?.toString() ?? 'غير متاح'),
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                    if (_isSyncing) ...[
                      const SizedBox(height: 16),
                      LinearProgressIndicator(
                        value: _serverCursor > 0 ? (_progressCursor / _serverCursor).clamp(0.0, 1.0).toDouble() : null,
                      ),
                      const SizedBox(height: 8),
                      Text('تمت معالجة $_progressCursor من $_serverCursor حدثاً'),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: configured && !_isSyncing && !_loadingCursor ? _synchronize : null,
              icon: _isSyncing
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.sync_rounded),
              label: Text(_isSyncing ? 'جارٍ جلب التحديثات...' : 'مزامنة المحتوى المعتمد'),
            ),
            if (_notice != null) ...[
              const SizedBox(height: 12),
              _StatusPanel(message: _notice!, color: Colors.green, icon: Icons.check_circle_outline),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              _StatusPanel(message: _error!, color: theme.colorScheme.error, icon: Icons.error_outline),
            ],
            if (_lastSummary != null) ...[
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ملخص العملية', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      _MetricRow(label: 'مواد جديدة أو محدّثة', value: _lastSummary!.applied),
                      _MetricRow(label: 'مواد تم سحبها', value: _lastSummary!.withdrawn),
                      _MetricRow(label: 'مواد تخطّاها التحقق', value: _lastSummary!.skipped),
                      _MetricRow(label: 'أحداث متبقية', value: remaining),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ما الذي تتم مزامنته؟', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    const _ContentTypeRow(icon: Icons.menu_book_outlined, label: 'القرآن الكريم وبيانات السور والآيات'),
                    const _ContentTypeRow(icon: Icons.volunteer_activism_outlined, label: 'الأدعية والزيارات'),
                    const _ContentTypeRow(icon: Icons.library_books_outlined, label: 'الكتب والفصول'),
                    const _ContentTypeRow(icon: Icons.headphones_outlined, label: 'الصوتيات وبيانات المسارات'),
                    const _ContentTypeRow(icon: Icons.article_outlined, label: 'المقالات والأذكار المعتمدة'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'التحقق البنيوي وبصمة SHA-256 لا يثبتان صحة النص الديني أو صحة ادعاء حقوق النشر. تستمر مسؤولية التدقيق العلمي والقانوني على فريق التحرير قبل الاعتماد.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(label), Text('$value', style: const TextStyle(fontWeight: FontWeight.w800))],
        ),
      );
}

class _ContentTypeRow extends StatelessWidget {
  const _ContentTypeRow({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppColors.gold),
            const SizedBox(width: 10),
            Expanded(child: Text(label)),
          ],
        ),
      );
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.message, required this.color, required this.icon});
  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 9),
            Expanded(child: Text(message, style: TextStyle(color: color, height: 1.45))),
          ],
        ),
      );
}
