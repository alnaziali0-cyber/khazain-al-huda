import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/theme/app_colors.dart';
import '../application/audio_download_service.dart';
import '../application/audio_providers.dart';

class AudioPage extends ConsumerStatefulWidget {
  const AudioPage({super.key});

  @override
  ConsumerState<AudioPage> createState() => _AudioPageState();
}

class _AudioPageState extends ConsumerState<AudioPage> {
  String _query = '';
  String? _category;
  final Set<String> _downloading = {};
  final Map<String, _TrackDownloadProgress> _downloadProgress = {};
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restorePlayback());
  }

  Future<void> _restorePlayback() async {
    if (_restored || !mounted) return;
    _restored = true;
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final handler = ref.read(audioHandlerProvider);
      handler.configureProgressSaver((trackId, positionMs) =>
          database.saveAudioPlaybackProgress(trackId: trackId, positionMs: positionMs));
      handler.configureQueueSaver((trackIds, currentTrackId) =>
          database.saveAudioQueue(trackIds, currentTrackId: currentTrackId));
      final savedQueue = await ref.read(audioQueueRestoreProvider.future);
      final savedIndex = await database.loadAudioQueueCurrentIndex();
      if (!handler.hasCurrentTrack && savedQueue.isNotEmpty) {
        await handler.restoreQueue(savedQueue, initialIndex: savedIndex);
      }
    } catch (_) {
      // A database or platform audio service outage must not prevent browsing.
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  Future<void> _play(List<AudioTrackRecord> tracks, int index) async {
    if (tracks.isEmpty) return;
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final handler = ref.read(audioHandlerProvider);
      handler.configureProgressSaver((trackId, positionMs) =>
          database.saveAudioPlaybackProgress(trackId: trackId, positionMs: positionMs));
      handler.configureQueueSaver((trackIds, currentTrackId) =>
          database.saveAudioQueue(trackIds, currentTrackId: currentTrackId));
      await database.saveAudioQueue(
        tracks.map((track) => track.id).toList(),
        currentTrackId: tracks[index].id,
      );
      await handler.setQueueTracks(tracks, initialIndex: index, autoplay: true);
      if (!mounted) return;
      ref.invalidate(audioQueueRestoreProvider);
      await context.push('/audio/player');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تشغيل المسار: ${_friendlyError(error)}')),
      );
    }
  }

  Future<void> _toggleBookmark(AudioTrackRecord track) async {
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      final bookmarks = await database.listBookmarks(targetType: 'audio_track');
      final matches = bookmarks.where((item) => item.targetId == track.id).toList(growable: false);
      final existing = matches.isEmpty ? null : matches.first;
      if (existing != null) {
        await database.deleteBookmark(existing.id);
      } else {
        await database.saveBookmark(
          id: 'audio-${track.id}',
          targetType: 'audio_track',
          targetId: track.id,
          title: track.title,
          subtitle: '${track.artist.isEmpty ? track.sourceTitle : track.artist} • ${_categoryName(track.category)}',
        );
      }
      ref.invalidate(audioBookmarksProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(existing == null ? 'أُضيف إلى المفضلة.' : 'أُزيل من المفضلة.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تحديث المفضلة.')),
      );
    }
  }

  Future<void> _download(AudioTrackRecord track) async {
    if (_downloading.contains(track.id)) return;
    setState(() => _downloading.add(track.id));
    try {
      final service = await ref.read(audioDownloadServiceProvider.future);
      await service.download(track, onProgress: (received, total) {
        if (!mounted) return;
        setState(() => _downloadProgress[track.id] = _TrackDownloadProgress(received, total));
      });
      ref.invalidate(approvedAudioTracksProvider(_query));
      ref.invalidate(approvedDownloadedAudioTracksProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('اكتمل تنزيل «${track.title}».')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر التنزيل: ${_friendlyError(error)}')),
      );
    } finally {
      if (mounted) setState(() { _downloading.remove(track.id); _downloadProgress.remove(track.id); });
    }
  }

  Future<void> _cancelDownload(AudioTrackRecord track) async {
    try {
      final service = await ref.read(audioDownloadServiceProvider.future);
      await service.cancel(track.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر إلغاء التنزيل.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tracks = ref.watch(approvedAudioTracksProvider(_query));
    final pendingCount = ref.watch(pendingAudioTracksCountProvider);
    final bookmarks = ref.watch(audioBookmarksProvider);
    final bookmarksCount = bookmarks.whenData((items) => items.length);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الصوتيات'),
        actions: [
          IconButton(
            tooltip: 'قائمة التشغيل الحالية',
            onPressed: () => context.push('/audio/player'),
            icon: const Icon(Icons.graphic_eq_rounded),
          ),
          IconButton(
            tooltip: 'التنزيلات',
            onPressed: () => context.push('/audio/downloads'),
            icon: const Icon(Icons.download_for_offline_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(approvedAudioTracksProvider(_query));
          ref.invalidate(pendingAudioTracksCountProvider);
          ref.invalidate(approvedDownloadedAudioTracksProvider);
          await ref.read(approvedAudioTracksProvider(_query).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.navyDeep, AppColors.navy, AppColors.navySoft],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.headphones_rounded, color: AppColors.goldSoft, size: 34),
                  const SizedBox(height: 12),
                  const Text('المكتبة الصوتية', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  const Text('تلاوات وأدعية وزيارات من مصادر معتمدة ومرخصة.', style: TextStyle(color: Colors.white70, height: 1.45)),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HeroAction(label: 'المشغل', icon: Icons.play_circle_outline, onTap: () => context.push('/audio/player')),
                      _HeroAction(label: 'التنزيلات', icon: Icons.download_outlined, onTap: () => context.push('/audio/downloads')),
                      _HeroAction(label: 'استيراد', icon: Icons.add_to_drive_outlined, onTap: () => context.push('/audio/import')),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _InfoActionCard(
                    title: 'بانتظار المراجعة',
                    value: pendingCount,
                    icon: Icons.fact_check_outlined,
                    onTap: () => context.push('/audio/review'),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _InfoActionCard(
                    title: 'المحفوظات الصوتية',
                    value: bookmarksCount,
                    icon: Icons.bookmark_outline,
                    onTap: () => context.go('/favorites'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'ابحث بالعنوان أو القارئ أو المصدر',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty ? null : IconButton(
                  tooltip: 'مسح البحث',
                  onPressed: () { _searchController.clear(); setState(() => _query = ''); },
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _CategoryChip(label: 'الكل', value: null, selected: _category == null, onSelected: _selectCategory),
                _CategoryChip(label: 'القرآن', value: 'quran', selected: _category == 'quran', onSelected: _selectCategory),
                _CategoryChip(label: 'الأدعية', value: 'dua', selected: _category == 'dua', onSelected: _selectCategory),
                _CategoryChip(label: 'الزيارات', value: 'ziyarat', selected: _category == 'ziyarat', onSelected: _selectCategory),
                _CategoryChip(label: 'أخرى', value: 'other', selected: _category == 'other', onSelected: _selectCategory),
              ],
            ),
            const SizedBox(height: 14),
            Text('المسارات المعتمدة', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            tracks.when(
              loading: () => const Padding(padding: EdgeInsets.all(26), child: Center(child: CircularProgressIndicator())),
              error: (_, __) => _EmptyAudioState(
                title: 'تعذر تحميل الفهرس الصوتي',
                subtitle: 'تحقق من قاعدة البيانات ثم أعد المحاولة.',
                action: 'إعادة المحاولة',
                onTap: () => ref.invalidate(approvedAudioTracksProvider(_query)),
              ),
              data: (items) {
                final filtered = _category == null ? items : items.where((track) => track.category == _category).toList(growable: false);
                if (filtered.isEmpty) {
                  return _EmptyAudioState(
                    title: 'لا توجد مسارات صوتية معتمدة بعد',
                    subtitle: 'استورد بيانات مصدر موثقة ومرخصة، ثم أكمل المراجعة قبل إتاحة التشغيل.',
                    action: 'استيراد مسارات',
                    onTap: () => context.push('/audio/import'),
                  );
                }
                return Column(
                  children: [
                    ...filtered.asMap().entries.map((entry) => _AudioTrackTile(
                      track: entry.value,
                      busy: _downloading.contains(entry.value.id),
                      downloadProgress: _downloadProgress[entry.value.id],
                      bookmarked: bookmarks.whenOrNull(data: (values) => values.any((item) => item.targetId == entry.value.id)) ?? false,
                      onPlay: () => _play(filtered, entry.key),
                      onBookmark: () => _toggleBookmark(entry.value),
                      onDownload: entry.value.isDownloaded ? () => context.push('/audio/downloads') : () => _download(entry.value),
                      onCancelDownload: () => _cancelDownload(entry.value),
                      allowDownload: !kIsWeb,
                    )),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'تُعرض هنا المسارات التي اجتازت المراجعة فقط. اكتمال بيانات الترخيص لا يثبت وحده صحة الإذن؛ يجب مراجعة المصدر الأصلي قبل الاعتماد.',
              style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  void _selectCategory(String? value) => setState(() => _category = value);
}

class _AudioTrackTile extends StatelessWidget {
  const _AudioTrackTile({required this.track, required this.busy, required this.downloadProgress, required this.bookmarked, required this.onPlay, required this.onBookmark, required this.onDownload, required this.onCancelDownload, required this.allowDownload});
  final AudioTrackRecord track;
  final bool busy;
  final _TrackDownloadProgress? downloadProgress;
  final bool bookmarked;
  final VoidCallback onPlay;
  final VoidCallback onBookmark;
  final VoidCallback onDownload;
  final VoidCallback onCancelDownload;
  final bool allowDownload;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.gold.withValues(alpha: .14),
          child: Icon(_categoryIcon(track.category), color: AppColors.navy),
        ),
        title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${track.artist.isEmpty ? track.sourceTitle : track.artist} • ${_categoryName(track.category)}${track.durationMs == null ? '' : ' • ${_formatDuration(track.durationMs!)}'}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (busy && downloadProgress != null) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(value: downloadProgress!.fraction),
              const SizedBox(height: 3),
              Text(downloadProgress!.label, style: Theme.of(context).textTheme.labelSmall),
            ],
          ],
        ),
        onTap: onPlay,
        trailing: busy
            ? IconButton(tooltip: 'إلغاء التنزيل', onPressed: onCancelDownload, icon: const Icon(Icons.cancel_outlined))
            : PopupMenuButton<String>(
                tooltip: 'إجراءات المسار',
                onSelected: (value) {
                  if (value == 'play') onPlay();
                  if (value == 'bookmark') onBookmark();
                  if (value == 'download') onDownload();
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'play', child: ListTile(dense: true, leading: Icon(Icons.play_arrow), title: Text('تشغيل'))),
                  PopupMenuItem(value: 'bookmark', child: ListTile(dense: true, leading: Icon(bookmarked ? Icons.bookmark_remove_outlined : Icons.bookmark_add_outlined), title: Text(bookmarked ? 'إزالة من المفضلة' : 'إضافة للمفضلة'))),
                  PopupMenuItem(value: 'download', enabled: allowDownload, child: ListTile(dense: true, leading: Icon(track.isDownloaded ? Icons.folder_open : Icons.download), title: Text(track.isDownloaded ? 'عرض التنزيلات' : 'تنزيل للاستماع دون إنترنت'))),
                ],
              ),
        isThreeLine: true,
      ),
    ),
  );
}

class _HeroAction extends StatelessWidget {
  const _HeroAction({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ActionChip(
    avatar: Icon(icon, size: 18, color: AppColors.gold),
    label: Text(label, style: const TextStyle(color: Colors.white)),
    backgroundColor: Colors.white.withValues(alpha: .10),
    side: BorderSide(color: Colors.white.withValues(alpha: .18)),
    onPressed: onTap,
  );
}

class _InfoActionCard extends StatelessWidget {
  const _InfoActionCard({required this.title, required this.value, required this.icon, required this.onTap});
  final String title;
  final AsyncValue<int> value;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(children: [
          Icon(icon, color: AppColors.gold, size: 25),
          const SizedBox(width: 9),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 3),
            Text(value.when(data: (count) => '$count', loading: () => '…', error: (_, __) => '—'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ])),
        ]),
      ),
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.value, required this.selected, required this.onSelected});
  final String label;
  final String? value;
  final bool selected;
  final ValueChanged<String?> onSelected;
  @override
  Widget build(BuildContext context) => FilterChip(label: Text(label), selected: selected, onSelected: (_) => onSelected(value));
}

class _EmptyAudioState extends StatelessWidget {
  const _EmptyAudioState({required this.title, required this.subtitle, required this.action, required this.onTap});
  final String title, subtitle, action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
      const Icon(Icons.library_music_outlined, size: 42, color: AppColors.gold),
      const SizedBox(height: 10),
      Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(height: 1.4)),
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed: onTap, icon: const Icon(Icons.arrow_forward), label: Text(action)),
    ])),
  );
}

IconData _categoryIcon(String value) => switch (value) {
  'quran' => Icons.menu_book_rounded,
  'dua' => Icons.volunteer_activism_outlined,
  'ziyarat' => Icons.mosque_outlined,
  _ => Icons.library_music_outlined,
};

String _categoryName(String value) => switch (value) {
  'quran' => 'القرآن',
  'dua' => 'الأدعية',
  'ziyarat' => 'الزيارات',
  _ => 'أخرى',
};

String _formatDuration(int milliseconds) {
  final duration = Duration(milliseconds: milliseconds);
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  final hours = duration.inHours;
  return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
}

class _TrackDownloadProgress {
  const _TrackDownloadProgress(this.receivedBytes, this.totalBytes);
  final int receivedBytes;
  final int totalBytes;

  double? get fraction => totalBytes > 0
      ? (receivedBytes / totalBytes).clamp(0, 1).toDouble()
      : null;

  String get label => totalBytes > 0
      ? '${_formatBytes(receivedBytes)} / ${_formatBytes(totalBytes)}'
      : '${_formatBytes(receivedBytes)} تم تنزيلها';
}

String _formatBytes(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String _friendlyError(Object error) {
  final text = error.toString().replaceFirst('Exception: ', '').replaceFirst('Bad state: ', '');
  return text.length > 180 ? '${text.substring(0, 180)}…' : text;
}
