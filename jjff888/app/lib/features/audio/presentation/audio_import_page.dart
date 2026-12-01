import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/audio/audio_track_payload.dart';
import '../../../core/database/database_providers.dart';
import '../application/audio_providers.dart';
import '../application/audio_track_import_service.dart';

class AudioImportPage extends ConsumerStatefulWidget {
  const AudioImportPage({super.key});

  @override
  ConsumerState<AudioImportPage> createState() => _AudioImportPageState();
}

class _AudioImportPageState extends ConsumerState<AudioImportPage> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _error = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() { _busy = true; _message = null; });
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final count = await AudioTrackImportService(database).importJsonForReview(_controller.text);
      ref.invalidate(pendingAudioTracksProvider);
      ref.invalidate(pendingAudioTracksCountProvider);
      if (!mounted) return;
      setState(() { _error = false; _message = 'تم إدراج $count مساراً في قائمة المراجعة. لم يُنشر أو يُشغّل أي مسار تلقائياً.'; });
      _controller.clear();
    } on AudioImportException catch (error) {
      if (!mounted) return;
      setState(() { _error = true; _message = error.message; });
    } on DatabaseException catch (error) {
      if (!mounted) return;
      setState(() { _error = true; _message = 'تعذر حفظ الحزمة بسبب تعارض في قاعدة البيانات: $error'; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _error = true; _message = 'تعذر استيراد الحزمة. تحقق من JSON وحقول المصدر والحقوق.'; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('استيراد الصوتيات')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: .45), borderRadius: BorderRadius.circular(16)),
        child: const Text('أدخل بيانات المسارات من مزود تملك حق استخدام محتواه. يجب أن تكون روابط الصوت والأعمال الفنية عبر HTTPS، مع بيان ترخيص ودليل حقوق. جميع المسارات تدخل المراجعة أولاً، ولا يجري تشغيلها أو تنزيلها تلقائياً.', style: TextStyle(height: 1.5)),
      ),
      const SizedBox(height: 14),
      TextField(controller: _controller, minLines: 12, maxLines: 24, autocorrect: false, enableSuggestions: false, decoration: const InputDecoration(border: OutlineInputBorder(), alignLabelWithHint: true, hintText: 'ألصق manifest بصيغة JSON هنا...')),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _busy ? null : _import, icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.playlist_add_rounded), label: Text(_busy ? 'جارٍ الاستيراد...' : 'استيراد إلى المراجعة')),
      if (_message != null) ...[
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: _error ? Theme.of(context).colorScheme.errorContainer : Theme.of(context).colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(14)), child: Text(_message!)),
      ],
      const SizedBox(height: 14),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('مخطط JSON المطلوب'),
        children: const [
          SelectableText('''{
  "schemaVersion": 1,
  "tracks": [
    {
      "id": "unique-audio-id",
      "title": "Track title",
      "artist": "Reciter or performer",
      "collection": "Album or series",
      "category": "quran",
      "streamUrl": "https://YOUR-LICENSED-HOST/audio.mp3",
      "durationMs": 3600000,
      "mimeType": "audio/mpeg",
      "sha256": "64-character-hex-checksum",
      "source": {
        "sourceTitle": "Publisher/source",
        "author": "Creator or reciter",
        "edition": "Release/version details",
        "rightsStatement": "Explicit rights statement",
        "rightsStatus": "open_license",
        "licenseId": "LICENSE-ID",
        "rightsEvidenceUrl": "https://YOUR-HOST/rights"
      }
    }
  ]
}'''),
          SizedBox(height: 8),
          Text('الفئات المسموحة: quran / dua / ziyarat / other. الحد 5 MB و500 مسار. الروابط أعلاه أمثلة هيكلية فقط؛ استبدل نطاقات YOUR-HOST بمزود حقيقي تملك تصريح استخدامه.'),
        ],
      ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('قبل الاعتماد'),
        children: const [
          ListTile(leading: Icon(Icons.verified_outlined), title: Text('تحقق من حق البث والتنزيل وإعادة التوزيع، وليس الاستماع فقط.')),
          ListTile(leading: Icon(Icons.fingerprint_outlined), title: Text('أضف SHA-256 من الناشر لتأكيد سلامة الملف عند التنزيل.')),
          ListTile(leading: Icon(Icons.fact_check_outlined), title: Text('استمع إلى الملف وتحقق من عنوانه ومدته وحقوقه قبل الاعتماد.')),
        ],
      ),
      TextButton.icon(onPressed: () => context.push('/audio/review'), icon: const Icon(Icons.fact_check_outlined), label: const Text('فتح قائمة المراجعة')),
    ]),
  );
}
