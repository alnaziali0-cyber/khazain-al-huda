import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/theme/app_colors.dart';
import '../application/audio_providers.dart';
import '../application/khazaen_audio_handler.dart';

class AudioPlayerPage extends ConsumerStatefulWidget {
  const AudioPlayerPage({super.key});

  @override
  ConsumerState<AudioPlayerPage> createState() => _AudioPlayerPageState();
}

class _AudioPlayerPageState extends ConsumerState<AudioPlayerPage> {
  bool _seeking = false;
  double _seekValue = 0;

  @override
  Widget build(BuildContext context) {
    final handler = ref.watch(audioHandlerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('مشغل الصوتيات')),
      body: SafeArea(
        child: StreamBuilder<MediaItem?>(
          stream: handler.mediaItem,
          builder: (context, itemSnapshot) {
            final item = itemSnapshot.data;
            if (item == null) {
              return const _PlayerEmptyState();
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
              children: [
                Container(
                  height: 240,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.navyDeep, AppColors.navy, AppColors.navySoft],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Center(
                    child: item.artUri == null
                        ? const Icon(Icons.graphic_eq_rounded, size: 92, color: AppColors.goldSoft)
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Image.network(
                              item.artUri.toString(),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(Icons.graphic_eq_rounded, size: 92, color: AppColors.goldSoft),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(item.title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 7),
                Text('${item.artist ?? 'خزائن الهدى'}${item.album == null ? '' : ' • ${item.album}'}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 24),
                _ProgressControl(handler: handler, seeking: _seeking, seekValue: _seekValue, onSeekStart: (value) => setState(() { _seeking = true; _seekValue = value; }), onSeekChange: (value) => setState(() => _seekValue = value), onSeekEnd: (value) async { setState(() => _seeking = false); await handler.seek(Duration(milliseconds: value.round())); }),
                const SizedBox(height: 18),
                StreamBuilder<PlaybackState>(
                  stream: handler.playbackState,
                  builder: (context, snapshot) {
                    final state = snapshot.data;
                    final isPlaying = state?.playing ?? false;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          tooltip: handler.shuffleEnabled ? 'إيقاف التشغيل العشوائي' : 'تشغيل عشوائي',
                          onPressed: () => handler.setShuffleMode(handler.shuffleEnabled ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all),
                          icon: Icon(Icons.shuffle_rounded, color: handler.shuffleEnabled ? AppColors.gold : null),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(onPressed: handler.skipToPrevious, icon: const Icon(Icons.skip_previous_rounded, size: 32)),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 70,
                          height: 70,
                          child: FilledButton(
                            style: FilledButton.styleFrom(shape: const CircleBorder(), padding: EdgeInsets.zero, backgroundColor: AppColors.navy),
                            onPressed: state == null ? null : () => isPlaying ? handler.pause() : handler.play(),
                            child: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 38, color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(onPressed: handler.skipToNext, icon: const Icon(Icons.skip_next_rounded, size: 32)),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: _repeatLabel(handler.player.loopMode),
                          onPressed: () async {
                            final next = switch (handler.player.loopMode) {
                              LoopMode.off => AudioServiceRepeatMode.all,
                              LoopMode.all => AudioServiceRepeatMode.one,
                              LoopMode.one => AudioServiceRepeatMode.none,
                            };
                            await handler.setRepeatMode(next);
                            if (mounted) setState(() {});
                          },
                          icon: Icon(_repeatIcon(handler.player.loopMode), color: handler.player.loopMode == LoopMode.off ? null : AppColors.gold),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () => _showQueue(context, handler),
                  icon: const Icon(Icons.queue_music_rounded),
                  label: const Text('قائمة التشغيل'),
                ),
                const SizedBox(height: 8),
                const Text('التشغيل الخلفي وأزرار شاشة القفل تعتمد على إعدادات المنصة وأذوناتها. قد يختلف الدعم بين Android وiOS والويب وسطح المكتب.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.45, fontSize: 12)),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showQueue(BuildContext context, KhazaenAudioHandler handler) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .65,
          child: StreamBuilder<List<MediaItem>>(
            stream: handler.queue,
            initialData: handler.queue.value,
            builder: (context, snapshot) {
              final items = snapshot.data ?? const <MediaItem>[];
              if (items.isEmpty) return const Center(child: Text('قائمة التشغيل فارغة.'));
              return ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) => ListTile(
                  leading: const Icon(Icons.music_note_rounded),
                  title: Text(items[index].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(items[index].artist ?? 'خزائن الهدى'),
                  onTap: () {
                    handler.skipToQueueItem(index);
                    Navigator.of(context).pop();
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ProgressControl extends StatelessWidget {
  const _ProgressControl({required this.handler, required this.seeking, required this.seekValue, required this.onSeekStart, required this.onSeekChange, required this.onSeekEnd});
  final KhazaenAudioHandler handler;
  final bool seeking;
  final double seekValue;
  final ValueChanged<double> onSeekStart;
  final ValueChanged<double> onSeekChange;
  final ValueChanged<double> onSeekEnd;

  @override
  Widget build(BuildContext context) => StreamBuilder<Duration>(
    stream: handler.positionStream,
    initialData: handler.player.position,
    builder: (context, positionSnapshot) {
      final position = positionSnapshot.data ?? Duration.zero;
      return StreamBuilder<Duration?>(
        stream: handler.durationStream,
        initialData: handler.player.duration,
        builder: (context, durationSnapshot) {
          final duration = durationSnapshot.data ?? Duration.zero;
          final maximum = duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0;
          final value = seeking ? seekValue.clamp(0, maximum).toDouble() : position.inMilliseconds.clamp(0, maximum).toDouble();
          return Column(children: [
            Slider(
              value: value,
              max: maximum,
              onChangeStart: duration.inMilliseconds <= 0 ? null : (_) => onSeekStart(value),
              onChanged: duration.inMilliseconds <= 0 ? null : onSeekChange,
              onChangeEnd: duration.inMilliseconds <= 0 ? null : onSeekEnd,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(_format(position), style: Theme.of(context).textTheme.labelSmall),
                Text(_format(duration), style: Theme.of(context).textTheme.labelSmall),
              ]),
            ),
          ]);
        },
      );
    },
  );
}

class _PlayerEmptyState extends StatelessWidget {
  const _PlayerEmptyState();
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.queue_music_rounded, size: 64, color: AppColors.gold),
      const SizedBox(height: 14),
      const Text('لا يوجد مسار قيد التشغيل', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 7),
      const Text('اختر مساراً معتمداً من مكتبة الصوتيات لإضافته إلى قائمة التشغيل.', textAlign: TextAlign.center),
      const SizedBox(height: 14),
      FilledButton.icon(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.library_music), label: const Text('استكشاف الصوتيات')),
    ])),
  );
}

String _format(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
}

String _repeatLabel(LoopMode mode) => switch (mode) { LoopMode.off => 'بدون تكرار', LoopMode.all => 'تكرار القائمة', LoopMode.one => 'تكرار المسار' };
IconData _repeatIcon(LoopMode mode) => mode == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded;
