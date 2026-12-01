import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../application/quran_providers.dart';
import '../domain/quran_surah.dart';

class QuranPage extends ConsumerStatefulWidget {
  const QuranPage({super.key});

  @override
  ConsumerState<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends ConsumerState<QuranPage> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openReader(String contentId, {int? ayah}) {
    final uri = Uri(
      path: '/quran/reader',
      queryParameters: {
        'id': contentId,
        if (ayah != null && ayah > 0) 'ayah': '$ayah',
      },
    );
    context.push(uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(quranCatalogProvider(_query));
    final latestProgress = ref.watch(quranLatestProgressProvider);
    final bookmarks = ref.watch(quranAyahBookmarksProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('القرآن الكريم'),
        actions: [
          IconButton(
            tooltip: 'تحديث الفهرس',
            onPressed: () {
              ref.invalidate(quranCatalogProvider(_query));
              ref.invalidate(quranLatestProgressProvider);
              ref.invalidate(quranAyahBookmarksProvider);
            },
            icon: const Icon(AppIcons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(quranCatalogProvider(_query));
          ref.invalidate(quranLatestProgressProvider);
          ref.invalidate(quranAyahBookmarksProvider);
          await ref.read(quranCatalogProvider(_query).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('فهرس السور', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 3),
                      Text(
                        'اختر سورة للقراءة من المحتوى المعتمد محلياً.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.navy.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(AppIcons.quran, color: AppColors.navy, size: 24),
                ),
              ],
            ),
            const SizedBox(height: 14),
            latestProgress.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const SizedBox.shrink(),
              data: (progress) => progress == null
                  ? const SizedBox.shrink()
                  : Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: AppColors.goldSoft,
                          child: Icon(AppIcons.history, color: AppColors.navy),
                        ),
                        title: const Text('متابعة القراءة', style: TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('آخر موضع محفوظ: الآية ${progress.position + 1}'),
                        trailing: const Icon(AppIcons.chevron),
                        onTap: () => _openReader(
                          progress.targetId,
                          ayah: progress.position + 1,
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value.trim()),
              decoration: InputDecoration(
                prefixIcon: const Icon(AppIcons.search),
                hintText: 'ابحث باسم السورة أو ضمن النص المعتمد',
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح البحث',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(AppIcons.close),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'فهرس السور المعتمدة',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            catalog.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => _LoadError(
                message: 'تعذر تحميل فهرس القرآن من قاعدة البيانات المحلية.',
                onRetry: () => ref.invalidate(quranCatalogProvider(_query)),
              ),
              data: (result) => Column(
                children: [
                  if (_query.isEmpty || result.surahs.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        _query.isEmpty
                            ? 'المعتمد ${result.availableSurahCount} من ${QuranCatalog.expectedSurahCount} سورة'
                            : 'نتائج البحث: ${result.surahs.length}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (result.invalidRecordCount > 0 || result.duplicateSurahNumbers.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'تم إخفاء ${result.invalidRecordCount} سجل غير صالح أو مكرر. أرقام السور المكررة: ${result.duplicateSurahNumbers.isEmpty ? 'لا يوجد' : result.duplicateSurahNumbers.join('، ')}.',
                      ),
                    ),
                  if (_query.isEmpty && result.missingSurahNumbers.isNotEmpty && result.surahs.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'الفهرس غير مكتمل بعد. السور التي لم تُعتمد: ${result.missingSurahNumbers.join('، ')}.',
                      ),
                    ),
                  if (result.surahs.isEmpty && _query.isNotEmpty)
                    _NoQuranSearchResults(
                      query: _query,
                      onClear: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    )
                  else if (result.surahs.isEmpty)
                    _EmptyQuran(
                      isDark: isDark,
                      onImport: () => context.push('/content-import'),
                    )
                  else
                    ...result.surahs.map(
                      (surah) => _SurahCard(
                        surah: surah,
                        onTap: () => _openReader(surah.contentId),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'علامات الآيات',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                bookmarks.when(
                  data: (items) => Text('${items.length}', style: Theme.of(context).textTheme.labelLarge),
                  loading: () => const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  error: (_, __) => const Icon(Icons.error_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            bookmarks.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const Text('تعذر تحميل العلامات المحفوظة.'),
              data: (items) => items.isEmpty
                  ? const Card(
                      child: Padding(
                        padding: EdgeInsets.all(15),
                        child: Text('ستظهر هنا الآيات التي تحفظها كعلامات مرجعية.'),
                      ),
                    )
                  : Column(
                      children: items.map((item) {
                        final marker = '|ayah:';
                        final splitAt = item.targetId.lastIndexOf(marker);
                        if (splitAt < 1) return const SizedBox.shrink();
                        final contentId = item.targetId.substring(0, splitAt);
                        final ayah = int.tryParse(item.targetId.substring(splitAt + marker.length));
                        if (ayah == null) return const SizedBox.shrink();
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(AppIcons.bookmark, color: AppColors.gold),
                            title: Text(item.title),
                            subtitle: Text(item.subtitle ?? 'الآية $ayah'),
                            trailing: const Icon(AppIcons.chevron),
                            onTap: () => _openReader(contentId, ayah: ayah),
                          ),
                        );
                      }).toList(growable: false),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SurahCard extends StatelessWidget {
  const _SurahCard({required this.surah, required this.onTap});
  final QuranSurah surah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${surah.number}',
                  style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(surah.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(
                      '${surah.ayahs.length} آية${_revelationLabel(surah.revelationType)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const Icon(AppIcons.chevron, color: AppColors.gold, size: 19),
            ],
          ),
        ),
      ),
    );
  }

  String _revelationLabel(String? value) => switch (value) {
        'meccan' => ' • مكية',
        'medinan' => ' • مدنية',
        _ => '',
      };
}

class _NoQuranSearchResults extends StatelessWidget {
  const _NoQuranSearchResults({required this.query, required this.onClear});
  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              const Icon(AppIcons.search, size: 40),
              const SizedBox(height: 10),
              Text('لا توجد نتائج لعبارة «$query»', textAlign: TextAlign.center),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onClear,
                icon: const Icon(AppIcons.close),
                label: const Text('مسح البحث'),
              ),
            ],
          ),
        ),
      );
}

class _EmptyQuran extends StatelessWidget {
  const _EmptyQuran({required this.isDark, required this.onImport});
  final bool isDark;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(19),
          child: Column(
            children: [
              Icon(AppIcons.quran, size: 46, color: isDark ? AppColors.goldSoft : AppColors.navy),
              const SizedBox(height: 12),
              const Text('لم تتم إضافة المصحف بعد', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 7),
              const Text(
                'لا توجد سور معتمدة في قاعدة البيانات. استورد حزمة قرآنية موثقة، ثم راجع النص والرسم والمصدر قبل اعتمادها.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onImport,
                icon: const Icon(AppIcons.add),
                label: const Text('استيراد حزمة للمراجعة'),
              ),
            ],
          ),
        ),
      );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(AppIcons.refresh),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
}
