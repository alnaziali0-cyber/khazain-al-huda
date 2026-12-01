import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../application/quran_providers.dart';
import '../domain/quran_surah.dart';

class QuranReaderPage extends ConsumerWidget {
  const QuranReaderPage({
    required this.contentId,
    this.initialAyah,
    super.key,
  });

  final String contentId;
  final int? initialAyah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(quranSurahByContentIdProvider(contentId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('قارئ القرآن'),
        leading: IconButton(
          tooltip: 'رجوع',
          onPressed: () => context.pop(),
          icon: const Icon(AppIcons.arrowBack),
        ),
      ),
      body: content.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const _ReaderMessage(
          icon: AppIcons.offline,
          message: 'تعذر تحميل السورة من قاعدة البيانات المحلية.',
        ),
        data: (surah) {
          if (surah == null) {
            return const _ReaderMessage(
              icon: AppIcons.verified,
              message: 'السورة غير موجودة أو غير معتمدة أو تحمل رقماً مكرراً في الفهرس.',
            );
          }
          return _QuranReaderBody(
            surah: surah,
            initialAyah: initialAyah,
          );
        },
      ),
    );
  }
}

class _QuranReaderBody extends ConsumerStatefulWidget {
  const _QuranReaderBody({required this.surah, this.initialAyah});
  final QuranSurah surah;
  final int? initialAyah;

  @override
  ConsumerState<_QuranReaderBody> createState() => _QuranReaderBodyState();
}

class _QuranReaderBodyState extends ConsumerState<_QuranReaderBody> {
  late final List<GlobalKey> _ayahKeys;
  int _selectedIndex = 0;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _ayahKeys = List<GlobalKey>.generate(
      widget.surah.ayahs.length,
      (_) => GlobalKey(),
      growable: false,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreReadingPosition());
  }

  Future<void> _restoreReadingPosition() async {
    try {
      final repository = await ref.read(quranRepositoryProvider.future);
      final progress = await repository.readingProgressFor(widget.surah.contentId);
      final requested = widget.initialAyah != null && widget.initialAyah! > 0
          ? widget.initialAyah! - 1
          : progress?.position ?? 0;
      final index = requested.clamp(0, widget.surah.ayahs.length - 1).toInt();
      if (!mounted) return;
      setState(() => _selectedIndex = index);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final targetContext = _ayahKeys[index].currentContext;
        if (targetContext != null) {
          Scrollable.ensureVisible(
            targetContext,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            alignment: 0.15,
          );
        }
      });
    } catch (_) {
      // The reader remains usable even if a stored progress record is unreadable.
    }
  }

  Future<void> _savePosition() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final repository = await ref.read(quranRepositoryProvider.future);
      await repository.saveReadingPosition(
        surah: widget.surah,
        ayahIndex: _selectedIndex,
      );
      ref.invalidate(quranLatestProgressProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ موضع القراءة عند الآية ${_selectedIndex + 1}.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر حفظ موضع القراءة. حاول مرة أخرى.')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _bookmarkSelectedAyah() async {
    try {
      final repository = await ref.read(quranRepositoryProvider.future);
      await repository.bookmarkAyah(
        surah: widget.surah,
        ayahIndex: _selectedIndex,
      );
      ref.invalidate(quranAyahBookmarksProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('أُضيفت الآية ${_selectedIndex + 1} إلى العلامات.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إضافة العلامة المرجعية.')),
      );
    }
  }

  Future<void> _copySelectedAyah() async {
    final ayah = widget.surah.ayahs[_selectedIndex];
    await Clipboard.setData(ClipboardData(text: ayah.text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ نص الآية.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surah = widget.surah;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navyDeep, AppColors.navySoft],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text(
                  surah.name,
                  style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 5),
                Text(
                  'السورة ${surah.number} • ${surah.ayahs.length} آية',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 9),
                Text(
                  'المصدر: ${surah.sourceTitle} • المؤلف: ${surah.author}\nالطبعة: ${surah.edition}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'الآية المحددة: ${_selectedIndex + 1}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'نسخ الآية',
                    onPressed: _copySelectedAyah,
                    icon: const Icon(AppIcons.copy),
                  ),
                  IconButton(
                    tooltip: 'إضافة علامة',
                    onPressed: _bookmarkSelectedAyah,
                    icon: const Icon(AppIcons.bookmark, color: AppColors.gold),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _isSaving ? null : _savePosition,
                    icon: _isSaving
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(AppIcons.check),
                    label: const Text('حفظ'),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: SelectionArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: Column(
                children: List<Widget>.generate(surah.ayahs.length, (index) {
                  final ayah = surah.ayahs[index];
                  final selected = index == _selectedIndex;
                  return KeyedSubtree(
                    key: _ayahKeys[index],
                    child: Card(
                      margin: const EdgeInsets.only(bottom: 9),
                      color: selected
                          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.09)
                          : null,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => setState(() => _selectedIndex = index),
                        child: Padding(
                          padding: const EdgeInsets.all(17),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 15,
                                    backgroundColor: AppColors.gold.withValues(alpha: 0.18),
                                    foregroundColor: AppColors.navy,
                                    child: Text('${ayah.numberInSurah}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                  ),
                                  const Spacer(),
                                  if (selected)
                                    const Icon(AppIcons.check, size: 18, color: AppColors.gold),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Text(
                                ayah.text,
                                textAlign: TextAlign.justify,
                                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                  fontSize: 25,
                                  height: 2.05,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }, growable: false),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReaderMessage extends StatelessWidget {
  const _ReaderMessage({required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: Theme.of(context).colorScheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
