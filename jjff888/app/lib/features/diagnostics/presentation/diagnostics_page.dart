import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_info.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/theme/app_colors.dart';

final localDatabaseDiagnosticsProvider =
    FutureProvider.autoDispose<LocalDatabaseDiagnostics>((ref) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.runIntegrityDiagnostics();
});

class DiagnosticsPage extends ConsumerWidget {
  const DiagnosticsPage({super.key});

  String get _platform {
    if (kIsWeb) return 'Web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
  }

  Future<void> _copyReport(
    BuildContext context,
    LocalDatabaseDiagnostics report,
    bool apiConfigured,
  ) async {
    final text = <String>[
      'Khazaen Al-Huda diagnostics',
      'App version: ${KhazaenAppInfo.version}',
      'Platform: $_platform',
      'SQLite schema: ${report.schemaVersion}',
      'SQLite quick_check: ${report.integrityOk ? 'ok' : 'failed'}',
      'Foreign-key violations: ${report.foreignKeyViolations}',
      'Approved content: ${report.approvedContent}',
      'Pending content: ${report.pendingContent}',
      'Approved books: ${report.approvedBooks}',
      'Pending books: ${report.pendingBooks}',
      'Approved audio tracks: ${report.approvedAudioTracks}',
      'Pending audio tracks: ${report.pendingAudioTracks}',
      'Downloaded audio tracks: ${report.downloadedAudioTracks}',
      'Pending sync operations: ${report.pendingSyncOperations}',
      'Content delivery cursor: ${report.remoteDeliveryCursor}',
      'API base URL configured: $apiConfigured',
      'Checked at: ${report.checkedAt.toIso8601String()}',
    ].join('\n');

    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ تقرير فني لا يتضمن نصوصك أو بيانات حسابك.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diagnostics = ref.watch(localDatabaseDiagnosticsProvider);
    final api = ref.watch(syncApiClientProvider);
    final theme = Theme.of(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تشخيص التطبيق'),
          actions: [
            IconButton(
              tooltip: 'إعادة الفحص',
              onPressed: () => ref.invalidate(localDatabaseDiagnosticsProvider),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: diagnostics.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _DiagnosticsError(
            message: 'تعذر إكمال فحص قاعدة البيانات: $error',
            onRetry: () => ref.invalidate(localDatabaseDiagnosticsProvider),
          ),
          data: (report) => RefreshIndicator(
            onRefresh: () async { await ref.refresh(localDatabaseDiagnosticsProvider.future); },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.health_and_safety_outlined, color: AppColors.goldSoft, size: 32),
                      const SizedBox(height: 10),
                      const Text(
                        'فحص محلي يحترم الخصوصية',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'الإصدار ${KhazaenAppInfo.version} • $_platform',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'لا يرفع هذا الفحص نصوص الكتب أو القرآن أو الأدعية أو بيانات الحساب. جميع أرقام المحتوى المعروضة محلية ومجمّعة.',
                        style: TextStyle(color: Colors.white70, height: 1.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: 'قاعدة البيانات المحلية',
                  trailing: _StatusChip(
                    label: report.isHealthy ? 'سليمة' : 'تحتاج مراجعة',
                    healthy: report.isHealthy,
                  ),
                  children: [
                    _DiagnosticRow(label: 'إصدار المخطط', value: 'v${report.schemaVersion}'),
                    _DiagnosticRow(label: 'SQLite quick_check', value: report.integrityOk ? 'OK' : 'FAILED'),
                    _DiagnosticRow(label: 'مخالفات المفاتيح الخارجية', value: '${report.foreignKeyViolations}'),
                    _DiagnosticRow(label: 'آخر فحص', value: _formatTime(report.checkedAt)),
                  ],
                ),
                const SizedBox(height: 12),
                _SectionCard(
                  title: 'حالة المحتوى المحلي',
                  children: [
                    _DiagnosticRow(label: 'مواد معتمدة', value: '${report.approvedContent}'),
                    _DiagnosticRow(label: 'مواد بانتظار المراجعة', value: '${report.pendingContent}'),
                    _DiagnosticRow(label: 'كتب معتمدة', value: '${report.approvedBooks}'),
                    _DiagnosticRow(label: 'كتب بانتظار المراجعة', value: '${report.pendingBooks}'),
                    _DiagnosticRow(label: 'مسارات صوتية معتمدة', value: '${report.approvedAudioTracks}'),
                    _DiagnosticRow(label: 'مسارات صوتية بانتظار المراجعة', value: '${report.pendingAudioTracks}'),
                    _DiagnosticRow(label: 'تنزيلات صوتية مكتملة', value: '${report.downloadedAudioTracks}'),
                  ],
                ),
                const SizedBox(height: 12),
                _SectionCard(
                  title: 'المزامنة والخدمات',
                  children: [
                    _DiagnosticRow(label: 'عمليات مزامنة معلّقة', value: '${report.pendingSyncOperations}'),
                    _DiagnosticRow(label: 'مؤشر تحديثات المحتوى', value: '${report.remoteDeliveryCursor}'),
                    _DiagnosticRow(
                      label: 'عنوان API',
                      value: api.isConfigured ? 'مهيّأ' : 'غير مهيّأ',
                      valueColor: api.isConfigured ? Colors.green : theme.colorScheme.error,
                    ),
                    if (!api.isConfigured)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(api.configurationMessage, style: theme.textTheme.bodySmall),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _copyReport(context, report, api.isConfigured),
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('نسخ التقرير الفني الآمن'),
                ),
                const SizedBox(height: 8),
                Text(
                  'هذا فحص سلامة محلي محدود، ولا يختبر اتصال الخادم أو صحة النصوص الدينية أو أذونات الأجهزة أو صلاحية ملفات الصوت.',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime value) {
    final local = value.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} $hour:$minute';
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children, this.trailing});

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                  if (trailing != null) trailing!,
                ],
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        ),
      );
}

class _DiagnosticRow extends StatelessWidget {
  const _DiagnosticRow({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: valueColor),
              ),
            ),
          ],
        ),
      );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.healthy});

  final String label;
  final bool healthy;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: (healthy ? Colors.green : Theme.of(context).colorScheme.error).withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: healthy ? Colors.green.shade800 : Theme.of(context).colorScheme.error,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}

class _DiagnosticsError extends StatelessWidget {
  const _DiagnosticsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.warning_amber_rounded, size: 42),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
            ],
          ),
        ),
      );
}
