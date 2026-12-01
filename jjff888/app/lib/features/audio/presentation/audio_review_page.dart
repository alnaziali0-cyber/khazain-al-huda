import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/theme/app_colors.dart';
import '../application/audio_providers.dart';

class AudioReviewPage extends ConsumerWidget {
  const AudioReviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingAudioTracksProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('مراجعة المسارات الصوتية')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(pendingAudioTracksProvider);
          ref.invalidate(pendingAudioTracksCountProvider);
          await ref.read(pendingAudioTracksProvider.future);
        },
        child: pending.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => ListView(children: const [SizedBox(height: 120), Center(child: Text('تعذر تحميل قائمة المراجعة.'))]),
          data: (items) => items.isEmpty
              ? ListView(children: const [SizedBox(height: 110), Icon(Icons.fact_check_outlined, size: 50, color: AppColors.gold), SizedBox(height: 12), Center(child: Text('لا توجد مسارات بانتظار المراجعة.'))])
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  itemBuilder: (context, index) => _PendingAudioCard(track: items[index]),
                ),
        ),
      ),
    );
  }
}

class _PendingAudioCard extends ConsumerWidget {
  const _PendingAudioCard({required this.track});
  final AudioTrackRecord track;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const CircleAvatar(backgroundColor: Color(0x1FCE9333), child: Icon(Icons.music_note_rounded, color: AppColors.navy)),
          const SizedBox(width: 10),
          Expanded(child: Text(track.title, style: const TextStyle(fontWeight: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis)),
          Chip(label: Text(_categoryName(track.category))),
        ]),
        const SizedBox(height: 10),
        _MetaLine(label: 'الفنان / القارئ', value: track.artist.isEmpty ? 'غير محدد' : track.artist),
        _MetaLine(label: 'المجموعة', value: track.collection.isEmpty ? 'غير محددة' : track.collection),
        _MetaLine(label: 'المصدر', value: track.sourceTitle),
        _MetaLine(label: 'المؤلف / القارئ', value: track.author),
        _MetaLine(label: 'الطبعة / الإصدار', value: track.edition),
        _MetaLine(label: 'بيان الحقوق', value: track.rightsStatement),
        _MetaLine(label: 'دليل الحقوق', value: track.rightsEvidenceUrl ?? 'غير متوفر'),
        _MetaLine(label: 'رابط الصوت', value: track.streamUrl),
        if (track.expectedSha256 != null) _MetaLine(label: 'SHA-256', value: track.expectedSha256!),
        const SizedBox(height: 8),
        const Text('يجب فتح دليل الحقوق ومراجعة إذن البث والتنزيل والاستماع إلى الملف قبل الاعتماد. تعبئة الحقول أو وجود رابط HTTPS لا تثبت قانونية الاستخدام.', style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.5)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(onPressed: () => _review(context, ref, track, 'approved'), icon: const Icon(Icons.check_rounded), label: const Text('اعتماد بعد التحقق')),
          OutlinedButton.icon(onPressed: () => _review(context, ref, track, 'rejected'), icon: const Icon(Icons.close_rounded), label: const Text('رفض')),
        ]),
      ]),
    ),
  );

  Future<void> _review(BuildContext context, WidgetRef ref, AudioTrackRecord track, String decision) async {
    final result = await _reviewDialog(context, decision);
    if (result == null || !context.mounted) return;
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      await database.reviewPendingAudioTrack(
        trackId: track.id,
        decision: decision,
        reviewerName: result.$1,
        note: result.$2,
      );
      ref.invalidate(pendingAudioTracksProvider);
      ref.invalidate(pendingAudioTracksCountProvider);
      ref.invalidate(approvedAudioTracksProvider(''));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(decision == 'approved' ? 'تم اعتماد المسار.' : 'تم رفض المسار.')));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ قرار المراجعة: $error')));
    }
  }
}

Future<(String, String)?> _reviewDialog(BuildContext context, String decision) async {
  final reviewer = TextEditingController();
  final note = TextEditingController();
  final result = await showDialog<(String, String)>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(decision == 'approved' ? 'اعتماد المسار' : 'رفض المسار'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: reviewer, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'اسم المراجع')),
        const SizedBox(height: 10),
        TextField(controller: note, minLines: 2, maxLines: 4, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'سبب القرار / نتيجة التحقق', helperText: '8 أحرف على الأقل')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
        FilledButton(onPressed: () {
          if (reviewer.text.trim().length < 2 || note.text.trim().length < 8) return;
          Navigator.pop(dialogContext, (reviewer.text.trim(), note.text.trim()));
        }, child: const Text('حفظ القرار')),
      ],
    ),
  );
  reviewer.dispose();
  note.dispose();
  return result;
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 112, child: Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12))),
      Expanded(child: SelectableText(value, style: const TextStyle(fontSize: 12, height: 1.35))),
    ]),
  );
}

String _categoryName(String value) => switch (value) { 'quran' => 'القرآن', 'dua' => 'أدعية', 'ziyarat' => 'زيارات', _ => 'أخرى' };
