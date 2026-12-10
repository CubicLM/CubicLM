/// CubicFiles — media metadata probing and video frame thumbnails.
///
/// Both use short-lived media_kit [Player] instances (paused): probing
/// reads duration / resolution / audio bitrate for the Properties sheet,
/// thumbnails seek to an early frame and screenshot it to the app cache.
/// Work is strictly serialised (one player at a time) and every failure
/// degrades to "unknown"/icon fallback — probing must never break the
/// file list.
library;

import 'dart:async';
import 'dart:io';

import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';

import 'file_ops.dart';
import 'fs_entry.dart';

class MediaProbe {
  final Duration duration;
  final int? width;
  final int? height;
  final double? audioBitrateKbps;
  final int? audioSampleRate;
  final int? audioChannels;

  const MediaProbe({
    this.duration = Duration.zero,
    this.width,
    this.height,
    this.audioBitrateKbps,
    this.audioSampleRate,
    this.audioChannels,
  });

  bool get hasVideo => width != null && height != null && width! > 0;
}

class MediaProbeService {
  MediaProbeService._();

  static final MediaProbeService instance = MediaProbeService._();

  final Map<String, MediaProbe?> _probeCache = {};
  final Map<String, Future<String?>> _thumbCache = {};
  Future<String?> _queue = Future<String?>.value(null);
  bool _mediaKitReady = false;

  void _ensureMediaKit() {
    if (_mediaKitReady) return;
    MediaKit.ensureInitialized();
    _mediaKitReady = true;
  }

  Future<MediaProbe?> probe(FsEntry entry) {
    final key =
        '${entry.path}|${entry.sizeBytes}|${entry.modified.microsecondsSinceEpoch}';
    if (_probeCache.containsKey(key)) {
      return Future<MediaProbe?>.value(_probeCache[key]);
    }
    return _enqueue<MediaProbe?>(() async {
      final result = await _probe(entry);
      _probeCache[key] = result;
      return result;
    });
  }

  /// JPEG thumbnail file path for [entry], or null when unavailable.
  Future<String?> thumbnailFor(FsEntry entry) {
    final key = videoThumbFileName(entry);
    return _thumbCache.putIfAbsent(
        key, () => _enqueue(() => _thumbnail(entry, key)));
  }

  Future<T?> _enqueue<T>(Future<T?> Function() work) {
    final run = _queue.then((_) => work());
    // Keep the chain alive even if one job throws.
    _queue = run.then((_) => null, onError: (_) => null);
    return run;
  }

  Future<MediaProbe?> _probe(FsEntry entry) async {
    Player? player;
    try {
      _ensureMediaKit();
      player = Player();
      await player.open(Media(entry.path), play: false);
      await _waitForDuration(player);
      final state = player.state;
      final bitrate = state.audioBitrate;
      return MediaProbe(
        duration: state.duration,
        width: state.width ?? state.videoParams.w,
        height: state.height ?? state.videoParams.h,
        audioBitrateKbps: bitrate == null ? null : bitrate / 1000,
        audioSampleRate: state.audioParams.sampleRate,
        audioChannels: state.audioParams.channelCount,
      );
    } catch (_) {
      return null;
    } finally {
      try {
        await player?.dispose();
      } catch (_) {}
    }
  }

  Future<String?> _thumbnail(FsEntry entry, String fileName) async {
    Player? player;
    try {
      final temp = await getTemporaryDirectory();
      final dir =
          Directory('${temp.path}${Platform.pathSeparator}fm_video_thumbs');
      await dir.create(recursive: true);
      final out = File('${dir.path}${Platform.pathSeparator}$fileName');
      if (await out.exists() && await out.length() > 0) return out.path;

      _ensureMediaKit();
      player = Player();
      // Attach a video controller so mpv has a VO to screenshot from.
      final controller = VideoController(player);
      assert(controller.player == player);
      await player.open(Media(entry.path), play: false);
      final duration = await _waitForDuration(player);
      if (duration > const Duration(seconds: 4)) {
        await player.seek(const Duration(seconds: 2));
      } else if (duration > const Duration(seconds: 1)) {
        await player.seek(const Duration(milliseconds: 500));
      }
      // Give the decoder a moment to present the seeked frame.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final bytes = await player.screenshot(format: 'image/jpeg');
      if (bytes == null || bytes.isEmpty) return null;
      await out.writeAsBytes(bytes, flush: true);
      return out.path;
    } catch (_) {
      return null;
    } finally {
      try {
        await player?.dispose();
      } catch (_) {}
    }
  }

  Future<Duration> _waitForDuration(Player player) async {
    var duration = Duration.zero;
    for (var i = 0; i < 20; i++) {
      try {
        duration = player.state.duration;
      } catch (_) {
        break;
      }
      if (duration > Duration.zero) break;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return duration;
  }

  /// Drop cached probe results (e.g. after the file changed on disk).
  void invalidate(FsEntry entry) {
    final key =
        '${entry.path}|${entry.sizeBytes}|${entry.modified.microsecondsSinceEpoch}';
    _probeCache.remove(key);
    _thumbCache.remove(videoThumbFileName(entry));
  }
}
