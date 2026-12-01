import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/khazaen_database.dart';
import '../../../core/theme/app_colors.dart';
import '../application/audio_providers.dart';

class AudioDownloadsPage extends ConsumerWidget {
  const AudioDownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloads = ref.watch(approvedDownloadedAudioTracksProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('التنزيلات الصوتية')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(approvedDownloadedAudioTracksProvider);
          await ref.read(approvedDownloadedAudioTracksProvider.future);
        },
        child: downloads.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => ListView(children: const [SizedBox(height: 120), Center(child: Text('تعذر تحميل التنزيلات.'))]),
          data: (items) => items.isEmpty
              ? ListView(children: const [SizedBox(height: 110), Icon(Icons.download_for_offline_outlined, size: 50, color: AppColors.gold), SizedBox(height: 12), Center(child: Text('لا توجد تنزيلات مكتملة.'))])
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  itemBuilder: (context, index) => _DownloadTile(track: items[index]),
                ),
        ),
      ),
    );
  }
}

class _DownloadTile extends ConsumerWidget {
  const _DownloadTile({required this.track});
  final AudioTrackRecord track;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
    margin: const EdgeInsets.only(bottom: 9),
    child: ListTile(
      leading: const CircleAvatar(child: Icon(Icons.offline_pin_outlined)),
      title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${_size(track.downloadBytes)} • ${track.sourceTitle}', maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: IconButton(
        tooltip: 'حذف التنزيل',
        onPressed: () => _delete(context, ref),
        icon: const Icon(Icons.delete_outline_rounded),
      ),
    ),
  );

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الملف المحفوظ؟'),
        content: Text('سيُحذف الملف المحلي «${track.title}». لن يُحذف سجل المسار الأصلي.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final service = await ref.read(audioDownloadServiceProvider.future);
      await service.delete(track);
      ref.invalidate(approvedDownloadedAudioTracksProvider);
      ref.invalidate(approvedAudioTracksProvider(''));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف التنزيل المحلي.')));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر حذف الملف المحلي.')));
    }
  }
}

String _size(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
