/// CubicFiles — in-app music player service.
///
/// One long-lived [AudioPlayer] (just_audio) owned by a GetX service, so
/// playback keeps going while the user navigates around CubicFiles (mini
/// player) and even other app tabs. On Android/iOS the player also runs
/// through just_audio_background for notification/lockscreen controls
/// and background playback (lazily initialised before the first load so
/// desktop builds and the app's other audioplayers-based sounds are
/// unaffected). The queue, current index and last position persist in
/// Hive and are restored (paused) on next launch. Lyrics come from a
/// sibling `.lrc` file when present; artwork from a sibling
/// `cover.jpg` / `folder.jpg` / `albumart.jpg` when present.
library;

import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../app_log_service.dart';
import '../hive_service.dart';
import 'fs_entry.dart';
import 'media_helpers.dart';

class MusicPlayerService extends GetxService {
  static const _kQueue = 'fm_music_queue';
  static const _kIndex = 'fm_music_index';
  static const _kPositionMs = 'fm_music_position_ms';

  /// Lazily register the singleton (permanent, so the mini player keeps
  /// working after CubicFiles is popped).
  static MusicPlayerService ensureRegistered() {
    if (Get.isRegistered<MusicPlayerService>()) {
      return Get.find<MusicPlayerService>();
    }
    // Kick background-audio setup now; the first transport call awaits
    // the same future before touching the platform player.
    unawaited(ensureBackgroundInit());
    return Get.put(MusicPlayerService(), permanent: true);
  }

  static Future<void>? _backgroundInitFuture;
  static bool backgroundReady = false;

  /// Initialise just_audio_background on Android/iOS (notification +
  /// lockscreen + background playback). Desktop platforms keep plain
  /// just_audio. Failures are swallowed: foreground playback must keep
  /// working even if the audio-service setup is unavailable.
  static Future<void> ensureBackgroundInit() {
    return _backgroundInitFuture ??= _initBackground();
  }

  static Future<void> _initBackground() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.cubiclm.audio.playback',
        androidNotificationChannelName: 'CubicFiles music',
        androidNotificationOngoing: true,
      );
      backgroundReady = true;
    } catch (e) {
      backgroundReady = false;
      try {
        if (Get.isRegistered<AppLogService>()) {
          Get.find<AppLogService>()
              .warning('[CubicFiles Music] background init failed', details: e);
        }
      } catch (_) {}
    }
  }

  /// MediaItem tag for the background notification/lockscreen. Also used
  /// as the source tag on desktop (ignored there).
  static MediaItem mediaItemFor(FsEntry entry) {
    final fileName = fmBasename(entry.path);
    final dot = fileName.lastIndexOf('.');
    final title = dot > 0 ? fileName.substring(0, dot) : fileName;
    final parentPath = Directory(entry.path).parent.path;
    final album = fmBasename(parentPath);
    final art = albumArtFor(entry);
    return MediaItem(
      id: entry.path,
      title: title.isEmpty ? 'Unknown track' : title,
      album: album.isEmpty ? null : album,
      artist: album.isEmpty ? null : album,
      artUri: art == null ? null : Uri.file(art),
    );
  }

  final AudioPlayer _player = AudioPlayer();

  final queue = <FsEntry>[].obs;
  final currentIndex = (-1).obs;
  final isPlaying = false.obs;
  final isLoading = false.obs;
  final position = Duration.zero.obs;
  final duration = Duration.zero.obs;
  final shuffle = false.obs;
  final loopMode = LoopMode.off.obs;
  final speed = 1.0.obs;
  final error = RxnString();
  final lyrics = <LrcLine>[].obs;
  final sleepTimerEnd = Rxn<DateTime>();

  Timer? _sleepTimer;
  DateTime _lastPositionSave = DateTime.now();
  bool _restored = false;
  String? _pendingResumePath;
  Duration _pendingResumePosition = Duration.zero;

  FsEntry? get current =>
      currentIndex.value >= 0 && currentIndex.value < queue.length
          ? queue[currentIndex.value]
          : null;

  HiveService? get _hive =>
      Get.isRegistered<HiveService>() ? Get.find<HiveService>() : null;

  @override
  void onInit() {
    super.onInit();
    unawaited(_restore());
    _player.playerStateStream.listen((state) {
      isPlaying.value = state.playing;
      if (state.processingState == ProcessingState.completed) {
        // Concatenating source advances automatically except for the
        // single-loop case; keep UI in sync via currentIndexStream.
        if (loopMode.value == LoopMode.off &&
            currentIndex.value >= queue.length - 1) {
          isPlaying.value = false;
        }
      }
    });
    _player.positionStream.listen((pos) {
      position.value = pos;
      final now = DateTime.now();
      if (now.difference(_lastPositionSave).inSeconds >= 5) {
        _lastPositionSave = now;
        unawaited(_persistPosition(pos));
      }
    });
    _player.durationStream.listen((d) {
      if (d != null && d > Duration.zero) duration.value = d;
    });
    _player.currentIndexStream.listen((index) {
      if (index != null && index != currentIndex.value) {
        currentIndex.value = index;
        unawaited(_onTrackChanged(queue.length > index ? queue[index] : null));
      }
    });
  }

  Future<void> _restore() async {
    if (_restored) return;
    _restored = true;
    try {
      final raw = _hive?.getSetting<List>(_kQueue) ?? const [];
      final restored = <FsEntry>[];
      for (final p in raw) {
        final path = p.toString();
        final file = File(path);
        if (!file.existsSync()) continue;
        restored.add(FsEntry(
          name: fmBasename(path),
          path: path,
          isDir: false,
          sizeBytes: file.lengthSync(),
          modified: file.lastModifiedSync(),
        ));
      }
      if (restored.isEmpty) return;
      queue.assignAll(restored);
      final idx = _hive?.getSetting<int>(_kIndex) ?? 0;
      currentIndex.value = idx.clamp(0, restored.length - 1);
      final posMs = _hive?.getSetting<int>(_kPositionMs) ?? 0;
      if (posMs > 0) {
        position.value = Duration(milliseconds: posMs);
        _pendingResumePath = restored[currentIndex.value].path;
        _pendingResumePosition = position.value;
      }
      unawaited(_onTrackChanged(current));
    } catch (e) {
      _log('restore failed', e);
    }
  }

  Future<void> _persist() async {
    try {
      await _hive?.setSetting(_kQueue, queue.map((e) => e.path).toList());
      await _hive?.setSetting(_kIndex, currentIndex.value);
    } catch (_) {}
  }

  Future<void> _persistPosition(Duration pos) async {
    try {
      await _hive?.setSetting(_kPositionMs, pos.inMilliseconds);
    } catch (_) {}
  }

  Future<void> _onTrackChanged(FsEntry? entry) async {
    duration.value = Duration.zero;
    position.value = Duration.zero;
    if (entry == null) {
      lyrics.clear();
      return;
    }
    await _persist();
    await _loadLyrics(entry);
  }

  Future<void> _loadLyrics(FsEntry entry) async {
    lyrics.clear();
    try {
      final lrc = siblingMediaFile(entry.path, const ['lrc']);
      if (lrc == null) return;
      final content = await File(lrc).readAsString();
      lyrics.assignAll(parseLrc(content));
    } catch (_) {}
  }

  /// Sibling file with the same stem (cover art, lyrics, subtitles…).
  static String? siblingMediaFile(
    String mediaPath,
    List<String> extensions, {
    bool caseInsensitiveNames = false,
  }) {
    final file = File(mediaPath);
    final dir = file.parent.path;
    final fileName = fmBasename(mediaPath);
    final dot = fileName.lastIndexOf('.');
    final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
    for (final ext in extensions) {
      final candidate = '$dir${Platform.pathSeparator}$stem.$ext';
      if (File(candidate).existsSync()) return candidate;
    }
    if (caseInsensitiveNames) return null;
    return null;
  }

  /// Album artwork next to [entry], if any convention-named cover exists.
  static String? albumArtFor(FsEntry entry) {
    final dir = Directory(entry.path).parent.path;
    for (final name in const [
      'cover.jpg',
      'folder.jpg',
      'albumart.jpg',
      'cover.png',
      'folder.png',
    ]) {
      final candidate = '$dir${Platform.pathSeparator}$name';
      if (File(candidate).existsSync()) return candidate;
    }
    return siblingMediaFile(entry.path, const ['jpg', 'png']);
  }

  /// Replace the queue with [files] and start at [startIndex]. Restored
  /// position only applies when resuming the very same entry.
  Future<void> playFiles(List<FsEntry> files, int startIndex) async {
    if (files.isEmpty) return;
    error.value = null;
    isLoading.value = true;
    try {
      // Must run before the first platform activation so the background
      // wrapper owns the platform (playing MediaItem-tagged sources).
      await ensureBackgroundInit();
      queue.assignAll(files);
      currentIndex.value = startIndex.clamp(0, files.length - 1);
      final sources = [
        for (final f in files) AudioSource.file(f.path, tag: mediaItemFor(f)),
      ];
      final resumePos =
          (_restored && _pendingResumePath == files[currentIndex.value].path)
              ? _pendingResumePosition
              : Duration.zero;
      _pendingResumePath = null;
      _pendingResumePosition = Duration.zero;
      await _player.setAudioSources(
        sources,
        initialIndex: currentIndex.value,
        initialPosition: resumePos,
      );
      await _player.setShuffleModeEnabled(shuffle.value);
      await _player.setLoopMode(loopMode.value);
      await _player.setSpeed(speed.value);
      await _player.play();
      _restored = false;
      await _onTrackChanged(current);
      await _persist();
    } catch (e) {
      error.value = 'Could not play this audio file';
      _log('playFiles failed', e);
      rethrow;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> playIndex(int index) async {
    if (index < 0 || index >= queue.length) return;
    await ensureBackgroundInit();
    if (_player.sequence.isEmpty) {
      // Restored queue that was never loaded into the player yet.
      try {
        await playFiles(queue.toList(), index);
      } catch (_) {}
      return;
    }
    error.value = null;
    try {
      await _player.seek(Duration.zero, index: index);
      await _player.play();
    } catch (e) {
      error.value = 'Could not play this audio file';
      _log('playIndex failed', e);
    }
  }

  Future<void> togglePlay() async {
    await ensureBackgroundInit();
    if (_player.playing) {
      await _player.pause();
      await _persistPosition(position.value);
    } else if (_player.sequence.isEmpty && queue.isNotEmpty) {
      try {
        await playFiles(queue.toList(), currentIndex.value);
      } catch (_) {}
    } else {
      await _player.play();
    }
  }

  Future<void> seekNext() async {
    if (queue.isEmpty) return;
    await ensureBackgroundInit();
    if (_player.sequence.isEmpty) {
      await playIndex((currentIndex.value + 1) % queue.length);
      return;
    }
    if (_player.hasNext) {
      await _player.seekToNext();
    } else if (loopMode.value == LoopMode.all) {
      await playIndex(0);
    }
  }

  Future<void> seekPrevious() async {
    if (queue.isEmpty) return;
    await ensureBackgroundInit();
    if (_player.sequence.isEmpty) {
      await playIndex((currentIndex.value - 1 + queue.length) % queue.length);
      return;
    }
    if (position.value > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
    } else if (_player.hasPrevious) {
      await _player.seekToPrevious();
    } else if (loopMode.value == LoopMode.all) {
      await playIndex(queue.length - 1);
    }
  }

  Future<void> seekTo(Duration pos) async {
    await ensureBackgroundInit();
    if (_player.sequence.isEmpty) return;
    await _player.seek(pos);
    position.value = pos;
  }

  Future<void> setSpeedValue(double value) async {
    await ensureBackgroundInit();
    speed.value = value;
    await _player.setSpeed(value);
  }

  Future<void> toggleShuffle() async {
    await ensureBackgroundInit();
    shuffle.value = !shuffle.value;
    await _player.setShuffleModeEnabled(shuffle.value);
  }

  /// none → all → one → none
  Future<void> cycleRepeat() async {
    await ensureBackgroundInit();
    loopMode.value = switch (loopMode.value) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    await _player.setLoopMode(loopMode.value);
  }

  /// Pause playback after [after] (null cancels the timer).
  void setSleepTimer(Duration? after) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepTimerEnd.value = null;
    if (after == null || after <= Duration.zero) return;
    sleepTimerEnd.value = DateTime.now().add(after);
    _sleepTimer = Timer(after, () {
      unawaited(_player.pause());
      sleepTimerEnd.value = null;
      _sleepTimer = null;
    });
  }

  Duration? get sleepTimerRemaining {
    final end = sleepTimerEnd.value;
    if (end == null) return null;
    final diff = end.difference(DateTime.now());
    return diff > Duration.zero ? diff : null;
  }

  Future<void> stop() async {
    await _player.stop();
    isPlaying.value = false;
    position.value = Duration.zero;
  }

  Future<void> clearQueue() async {
    await stop();
    queue.clear();
    currentIndex.value = -1;
    lyrics.clear();
    await _persist();
  }

  /// Remove a queued entry (music UI has its own local refresh in that
  /// case; playback of a removed current track is stopped).
  Future<void> removeAt(int index) async {
    if (index < 0 || index >= queue.length) return;
    final wasCurrent = index == currentIndex.value;
    queue.removeAt(index);
    if (queue.isEmpty) {
      currentIndex.value = -1;
      await stop();
    } else if (wasCurrent) {
      await stop();
      currentIndex.value = currentIndex.value.clamp(0, queue.length - 1);
    } else if (index < currentIndex.value) {
      currentIndex.value -= 1;
    }
    await _persist();
  }

  void _log(String message, Object error) {
    try {
      if (Get.isRegistered<AppLogService>()) {
        Get.find<AppLogService>()
            .warning('[CubicFiles Music] $message', details: error);
      }
    } catch (_) {}
  }

  @override
  void onClose() {
    _sleepTimer?.cancel();
    _player.dispose();
    super.onClose();
  }
}
