import 'dart:async';
import 'dart:math';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/database/khazaen_database.dart';

/// Single playback engine for the app. It is registered with audio_service
/// on Android/iOS/macOS/Web and Linux (MPRIS).
/// Windows uses the in-app just_audio controls without a system media session.
class KhazaenAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  KhazaenAudioHandler._(this._player) {
    _subscriptions.add(_player.playbackEventStream.listen(
      (_) => _broadcastState(),
      onError: (Object error, StackTrace stackTrace) {
        playbackState.add(playbackState.value.copyWith(
          processingState: AudioProcessingState.error,
          errorMessage: error.toString(),
        ));
      },
    ));
    _subscriptions.add(_player.currentIndexStream.listen(_handleCurrentIndex));
    _subscriptions.add(_player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        unawaited(_persistCurrentPosition(reset: true));
      }
      _broadcastState();
    }));
    _subscriptions.add(_player.errorStream.listen((error) {
      playbackState.add(playbackState.value.copyWith(
        processingState: AudioProcessingState.error,
        errorMessage: error.message,
      ));
    }));
  }

  final AudioPlayer _player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  StreamSubscription<Duration>? _positionSubscription;
  Future<void> Function(String trackId, int positionMs)? _progressSaver;
  Future<void> Function(List<String> trackIds, String? currentTrackId)? _queueSaver;
  String? _activeTrackId;
  List<AudioTrackRecord> _queueTracks = [];
  List<AudioTrackRecord> _unshuffledQueueTracks = [];
  bool _shuffleEnabled = false;
  DateTime _lastProgressWrite = DateTime.fromMillisecondsSinceEpoch(0);
  bool _disposed = false;

  static Future<KhazaenAudioHandler> initialize() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(AudioSessionConfiguration.music());
    } catch (_) {
      // Playback remains available even if the platform audio session API fails.
    }

    final handler = KhazaenAudioHandler._(AudioPlayer());
    final platformSupportsAudioService = kIsWeb ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;

    if (!platformSupportsAudioService) return handler;

    try {
      return await AudioService.init<KhazaenAudioHandler>(
        builder: () => handler,
        config: const AudioServiceConfig(
        androidNotificationChannelId: 'org.khazaen.alhuda.audio',
        androidNotificationChannelName: 'مشغل خزائن الهدى',
        androidNotificationChannelDescription: 'تشغيل التلاوات والأدعية والزيارات',
          androidNotificationOngoing: true,
          androidNotificationIcon: 'drawable/ic_audio_notification',
        ),
      );
    } catch (_) {
      return handler;
    }
  }

  AudioPlayer get player => _player;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  LoopMode get loopMode => _player.loopMode;
  bool get shuffleEnabled => _shuffleEnabled;
  bool get hasCurrentTrack => _activeTrackId != null;

  void configureQueueSaver(
    Future<void> Function(List<String> trackIds, String? currentTrackId) saver,
  ) {
    _queueSaver = saver;
  }

  void configureProgressSaver(
    Future<void> Function(String trackId, int positionMs) saver,
  ) {
    _progressSaver = saver;
    _positionSubscription ??= _player.positionStream.listen((position) {
      final now = DateTime.now();
      if (now.difference(_lastProgressWrite) < const Duration(seconds: 12)) return;
      _lastProgressWrite = now;
      unawaited(_persistPosition(position));
    });
  }

  Future<void> setQueueTracks(
    List<AudioTrackRecord> tracks, {
    int initialIndex = 0,
    bool autoplay = true,
  }) async {
    if (tracks.isEmpty) throw StateError('قائمة التشغيل فارغة.');
    if (tracks.length > 500) throw ArgumentError('قائمة التشغيل تتجاوز 500 مسار.');
    if (initialIndex < 0 || initialIndex >= tracks.length) {
      throw RangeError.index(initialIndex, tracks, 'initialIndex');
    }

    final previousId = _activeTrackId;
    if (previousId != null) await _persistCurrentPosition();

    _unshuffledQueueTracks = List<AudioTrackRecord>.of(tracks);
    _queueTracks = List<AudioTrackRecord>.of(tracks);
    _shuffleEnabled = false;
    await _player.setShuffleModeEnabled(false);
    final mediaItems = tracks.map(_toMediaItem).toList(growable: false);
    final sources = _buildSources(tracks, mediaItems);

    queue.add(mediaItems);
    final track = tracks[initialIndex];
    final savedMs = track.resumePositionMs;
    final position = track.durationMs != null && savedMs >= track.durationMs!
        ? Duration.zero
        : Duration(milliseconds: savedMs.clamp(0, 86400000).toInt());

    await _player.setAudioSources(
      sources,
      initialIndex: initialIndex,
      initialPosition: position,
      preload: true,
    );
    _activeTrackId = track.id;
    mediaItem.add(mediaItems[initialIndex]);
    // Persist the final selected item after the audio source list is committed.
    // This overwrites any transient currentIndex event from the previous queue.
    await _persistQueueSelection(initialIndex);
    _broadcastState();
    if (autoplay) await play(); // Handler.play schedules playback without awaiting the full track.
  }

  Future<void> restoreQueue(List<AudioTrackRecord> tracks, {int initialIndex = 0}) async {
    if (tracks.isEmpty) return;
    final safeIndex = initialIndex.clamp(0, tracks.length - 1).toInt();
    await setQueueTracks(tracks, initialIndex: safeIndex, autoplay: false);
  }

  List<AudioSource> _buildSources(
    List<AudioTrackRecord> tracks,
    List<MediaItem> mediaItems,
  ) {
    final sources = <AudioSource>[];
    for (var index = 0; index < tracks.length; index++) {
      final track = tracks[index];
      final mediaItem = mediaItems[index];
      if (track.isDownloaded && !kIsWeb) {
        sources.add(AudioSource.uri(Uri.file(track.localPath!), tag: mediaItem));
        continue;
      }
      final uri = Uri.tryParse(track.streamUrl);
      if (uri == null || uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
        throw StateError('رابط البث غير صالح للمسار: ${track.title}');
      }
      sources.add(AudioSource.uri(uri, tag: mediaItem));
    }
    return sources;
  }

  MediaItem _toMediaItem(AudioTrackRecord track) => MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artist.isEmpty ? 'خزائن الهدى' : track.artist,
        album: track.collection.isEmpty ? _categoryLabel(track.category) : track.collection,
        duration: track.durationMs == null ? null : Duration(milliseconds: track.durationMs!),
        artUri: track.artworkUrl == null ? null : Uri.tryParse(track.artworkUrl!),
        extras: {'trackId': track.id, 'category': track.category},
      );

  String _categoryLabel(String category) => switch (category) {
        'quran' => 'تلاوات القرآن الكريم',
        'dua' => 'الأدعية',
        'ziyarat' => 'الزيارات',
        _ => 'صوتيات خزائن الهدى',
      };

  void _handleCurrentIndex(int? index) {
    final items = queue.value;
    if (index == null || index < 0 || index >= items.length) {
      _activeTrackId = null;
      mediaItem.add(null);
      _broadcastState();
      return;
    }
    final next = items[index];
    _activeTrackId = next.id;
    mediaItem.add(next);
    unawaited(_persistQueueSelection(index));
    _broadcastState();
  }

  Future<void> _persistQueueSelection(int? index) async {
    final saver = _queueSaver;
    final items = queue.value;
    if (saver == null || items.isEmpty) return;
    final currentId = index != null && index >= 0 && index < items.length
        ? items[index].id
        : null;
    try {
      await saver(items.map((item) => item.id).toList(growable: false), currentId);
    } catch (_) {
      // A persistence failure must never interrupt live playback.
    }
  }

  Future<void> _persistPosition(Duration position) async {
    final id = _activeTrackId;
    final saver = _progressSaver;
    if (id == null || saver == null || position.isNegative) return;
    try {
      await saver(id, position.inMilliseconds);
    } catch (_) {
      // Playback must continue if local progress persistence fails.
    }
  }

  Future<void> _persistCurrentPosition({bool reset = false}) async {
    final id = _activeTrackId;
    if (id == null) return;
    await _persistPosition(reset ? Duration.zero : _player.position);
  }

  void _broadcastState() {
    if (_disposed) return;
    final index = _player.currentIndex;
    final canGoPrevious = index != null && index > 0;
    final canGoNext = index != null && index < queue.value.length - 1;
    final state = _player.processingState;
    final controls = <MediaControl>[
      if (canGoPrevious) MediaControl.skipToPrevious,
      if (_player.playing) MediaControl.pause else MediaControl.play,
      if (canGoNext) MediaControl.skipToNext,
      MediaControl.stop,
    ];
    final playControlIndex = canGoPrevious ? 1 : 0;
    final compactActionIndices = <int>[
      if (canGoPrevious) 0,
      playControlIndex,
      if (canGoNext) canGoPrevious ? 2 : 1,
    ];
    playbackState.add(PlaybackState(
      controls: controls,
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: compactActionIndices,
      processingState: switch (state) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: index,
      repeatMode: switch (_player.loopMode) {
        LoopMode.off => AudioServiceRepeatMode.none,
        LoopMode.one => AudioServiceRepeatMode.one,
        LoopMode.all => AudioServiceRepeatMode.all,
      },
      shuffleMode: _shuffleEnabled
          ? AudioServiceShuffleMode.all
          : AudioServiceShuffleMode.none,
    ));
  }

  @override
  Future<void> play() async {
    // just_audio's play() future resolves only when playback is paused/stopped
    // or the queue ends. The AudioHandler command must return immediately so
    // navigation and system media controls are not blocked for the track length.
    unawaited(_player.play().catchError((Object error) {
      playbackState.add(playbackState.value.copyWith(
        processingState: AudioProcessingState.error,
        errorMessage: error.toString(),
      ));
    }));
  }

  @override
  Future<void> pause() async {
    await _player.pause();
    await _persistCurrentPosition();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= queue.value.length) return;
    await _player.seek(Duration.zero, index: index);
  }

  @override
  Future<void> skipToNext() async {
    if (_player.hasNext) {
      await _persistCurrentPosition();
      await _player.seekToNext();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_player.hasPrevious) {
      await _persistCurrentPosition();
      if (_player.position > const Duration(seconds: 3)) {
        await _player.seek(Duration.zero);
      } else {
        await _player.seekToPrevious();
      }
    } else {
      await _player.seek(Duration.zero);
    }
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    await _player.setLoopMode(switch (repeatMode) {
      AudioServiceRepeatMode.one => LoopMode.one,
      AudioServiceRepeatMode.all || AudioServiceRepeatMode.group => LoopMode.all,
      _ => LoopMode.off,
    });
    _broadcastState();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final enabled = shuffleMode != AudioServiceShuffleMode.none;
    if (enabled == _shuffleEnabled || _queueTracks.length < 2) {
      _shuffleEnabled = enabled;
      _broadcastState();
      return;
    }

    final currentIndex = _player.currentIndex;
    final currentId = currentIndex != null && currentIndex >= 0 && currentIndex < _queueTracks.length
        ? _queueTracks[currentIndex].id
        : _activeTrackId;
    final currentPosition = _player.position;
    final wasPlaying = _player.playing;
    final previousQueue = List<AudioTrackRecord>.of(_queueTracks);
    final previousUnshuffled = List<AudioTrackRecord>.of(_unshuffledQueueTracks);
    final previousShuffleMode = _shuffleEnabled;

    if (enabled) {
      _unshuffledQueueTracks = List<AudioTrackRecord>.of(_queueTracks);
      final reordered = List<AudioTrackRecord>.of(_queueTracks);
      AudioTrackRecord? current;
      if (currentId != null) {
        final selected = reordered.indexWhere((track) => track.id == currentId);
        if (selected >= 0) current = reordered.removeAt(selected);
      }
      reordered.shuffle(Random());
      _queueTracks = [if (current != null) current, ...reordered];
    } else {
      _queueTracks = List<AudioTrackRecord>.of(_unshuffledQueueTracks);
    }

    final nextIndex = currentId == null
        ? 0
        : _queueTracks.indexWhere((track) => track.id == currentId).clamp(0, _queueTracks.length - 1).toInt();
    try {
      await _player.setShuffleModeEnabled(false);
      final mediaItems = _queueTracks.map(_toMediaItem).toList(growable: false);
      queue.add(mediaItems);
      _shuffleEnabled = enabled;
      await _player.setAudioSources(
        _buildSources(_queueTracks, mediaItems),
        initialIndex: nextIndex,
        initialPosition: currentPosition,
        preload: true,
      );
      _activeTrackId = _queueTracks[nextIndex].id;
      mediaItem.add(mediaItems[nextIndex]);
      await _persistQueueSelection(nextIndex);
      _broadcastState();
      if (wasPlaying) await play();
    } catch (_) {
      _queueTracks = previousQueue;
      _unshuffledQueueTracks = previousUnshuffled;
      _shuffleEnabled = previousShuffleMode;
      queue.add(_queueTracks.map(_toMediaItem).toList(growable: false));
      _broadcastState();
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    await _persistCurrentPosition();
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    await _persistCurrentPosition();
    await super.onTaskRemoved();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _persistCurrentPosition();
    await _positionSubscription?.cancel();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _player.dispose();
  }
}
