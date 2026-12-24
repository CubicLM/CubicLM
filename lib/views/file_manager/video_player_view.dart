/// CubicFiles — internal video player (media_kit / mpv).
///
/// Plays the opened file with folder playlist navigation, seek bar,
/// playback speed, audio-track picker, external subtitle auto-load,
/// fullscreen rotation, and per-file resume position (Hive). MKV/AVI/
/// WebM/HEVC etc. work through mpv where the platform players fail;
/// any decode error offers an external-app fallback.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/media_helpers.dart';
import '../../services/file_manager/music_player_service.dart';
import '../../services/hive_service.dart';
import '../../utils/app_snackbar.dart';
import '../../theme/design_tokens.dart';

class VideoPlayerView extends StatefulWidget {
  final List<FsEntry> videos;
  final int initialIndex;
  final Future<void> Function(String path)? onExternal;

  const VideoPlayerView({
    super.key,
    required this.videos,
    this.initialIndex = 0,
    this.onExternal,
  });

  @override
  State<VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _VideoPlayerViewState extends State<VideoPlayerView> {
  late final List<FsEntry> _videos = List.of(widget.videos);
  late int _index;
  late final Player _player;
  late final VideoController _controller;
  final List<StreamSubscription<dynamic>> _subs = [];

  bool _playing = false;
  bool _buffering = false;
  bool _controlsVisible = true;
  bool _fullscreen = false;
  bool _subtitleOn = true;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _rate = 1.0;
  String? _error;
  Tracks _tracks = const Tracks();
  Timer? _hideTimer;

  HiveService? get _hive =>
      Get.isRegistered<HiveService>() ? Get.find<HiveService>() : null;

  FsEntry get _current => _videos[_index];

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _videos.length - 1);
    MediaKit.ensureInitialized();
    _player = Player();
    _controller = VideoController(_player);
    _subs.add(_player.stream.playing.listen((v) {
      if (mounted) setState(() => _playing = v);
    }));
    _subs.add(_player.stream.buffering.listen((v) {
      if (mounted) setState(() => _buffering = v);
    }));
    _subs.add(_player.stream.position.listen((v) {
      if (mounted) setState(() => _position = v);
    }));
    _subs.add(_player.stream.duration.listen((v) {
      if (mounted) setState(() => _duration = v);
    }));
    _subs.add(_player.stream.rate.listen((v) {
      if (mounted) setState(() => _rate = v);
    }));
    _subs.add(_player.stream.tracks.listen((v) {
      if (mounted) setState(() => _tracks = v);
    }));
    _subs.add(_player.stream.error.listen((e) {
      if (mounted && e.trim().isNotEmpty) {
        setState(() => _error = 'Playback error: $e');
      }
    }));
    _subs.add(_player.stream.completed.listen((done) {
      if (done && mounted) _onCompleted();
    }));
    unawaited(_openCurrent());
    _scheduleHideControls();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    unawaited(_savePosition());
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _player.dispose();
    if (_fullscreen) _restoreOrientations();
    super.dispose();
  }

  String _positionKey(String path) => 'fm_video_pos_$path';

  Future<void> _savePosition() async {
    if (_duration <= Duration.zero) return;
    final remaining = _duration - _position;
    try {
      if (remaining < const Duration(seconds: 10) ||
          _position < const Duration(seconds: 5)) {
        await _hive?.setSetting(_positionKey(_current.path), 0);
      } else {
        await _hive?.setSetting(
            _positionKey(_current.path), _position.inMilliseconds);
      }
    } catch (_) {}
  }

  Future<void> _openCurrent({bool autoplay = true}) async {
    setState(() {
      _error = null;
      _position = Duration.zero;
      _duration = Duration.zero;
    });
    try {
      await _player.open(
        Playlist([Media(_current.path)], index: 0),
        play: autoplay,
      );
      await _maybeLoadSiblingSubtitle();
      // Duration arrives asynchronously via stream — wait briefly for it
      // so a saved resume position is not lost to the race.
      for (var i = 0; i < 10 && _duration <= Duration.zero && mounted; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      final saved = _hive?.getSetting<int>(_positionKey(_current.path)) ?? 0;
      if (saved > 5000 && _duration > Duration.zero) {
        final target = Duration(milliseconds: saved);
        if (target < _duration - const Duration(seconds: 5)) {
          await _player.seek(target);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not play this video.\n$e');
    }
  }

  Future<void> _onCompleted() async {
    if (_index < _videos.length - 1) {
      await _jumpTo(_index + 1);
    }
  }

  Future<void> _jumpTo(int index) async {
    if (index < 0 || index >= _videos.length || index == _index) return;
    await _savePosition();
    setState(() => _index = index);
    await _openCurrent();
    _scheduleHideControls();
  }

  Future<void> _maybeLoadSiblingSubtitle() async {
    if (!_subtitleOn) return;
    final srt = MusicPlayerService.siblingMediaFile(
        _current.path, const ['srt', 'vtt', 'ass', 'sub']);
    if (srt == null) return;
    try {
      await _player
          .setSubtitleTrack(SubtitleTrack.uri(Uri.file(srt).toString()));
    } catch (_) {}
  }

  void _scheduleHideControls() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _playing) setState(() => _controlsVisible = false);
    });
  }

  void _pokeControls() {
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    _scheduleHideControls();
  }

  void _toggleFullscreen() {
    setState(() => _fullscreen = !_fullscreen);
    if (_fullscreen) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      _restoreOrientations();
    }
    _pokeControls();
  }

  void _restoreOrientations() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  Future<void> _openExternal() async {
    await _player.pause();
    if (widget.onExternal != null) {
      await widget.onExternal!(_current.path);
      return;
    }
    try {
      await OpenFile.open(_current.path);
    } catch (_) {
      if (mounted) {
        AppSnackbar.showTop('No app can open this file', _current.name,
            logHistory: false);
      }
    }
  }

  Future<void> _share() async {
    try {
      await Share.shareXFiles([XFile(_current.path)]);
    } catch (_) {}
  }

  String _trackLabel(AudioTrack track, int fallback) {
    final title = track.title?.trim();
    if (title != null && title.isNotEmpty) return title;
    final lang = track.language?.trim();
    if (lang != null && lang.isNotEmpty) return lang;
    return 'Track ${fallback + 1}';
  }

  String _fmt(Duration d) => formatDuration(d);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: GestureDetector(
              onTap: () {
                _player.playOrPause();
                _pokeControls();
              },
              onDoubleTap: () {
                final target = _position +
                    (_position < _duration * 0.5
                        ? const Duration(seconds: 10)
                        : const Duration(seconds: -10));
                _player.seek(target < Duration.zero ? Duration.zero : target);
                _pokeControls();
              },
              child: Video(controller: _controller, fit: BoxFit.contain),
            ),
          ),
          if (_buffering && !_playing)
            const Center(child: CircularProgressIndicator(color: Colors.white)),
          if (_error != null) _errorOverlay(),
          if (_controlsVisible && _error == null)
            Positioned.fill(
              child: Column(
                children: [
                  _topBar(),
                  const Spacer(),
                  _centerControls(),
                  _bottomControls(),
                ],
              ),
            ),
          if (!_controlsVisible && _error == null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(child: _topBar(compact: true)),
            ),
        ],
      ),
    );
  }

  Widget _errorOverlay() {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.65),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: Colors.white70, size: 52),
                const SizedBox(height: 14),
                Text(_error!,
                    textAlign: TextAlign.center,
                    style: appFont(
                        color: Colors.white, height: 1.5)),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _openExternal,
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Open in external app'),
                ),
                TextButton(
                  onPressed: () => Get.back(),
                  child: const Text('Back',
                      style: TextStyle(color: Colors.white70)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar({bool compact = false}) {
    return SafeArea(
      bottom: false,
      child: Container(
        decoration: compact
            ? null
            : BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.7),
                    Colors.transparent,
                  ],
                ),
              ),
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () async {
                await _savePosition();
                if (mounted) Get.back();
              },
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_current.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appFont(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                  Text('${_index + 1} / ${_videos.length}',
                      style: GoogleFonts.firaCode(
                          color: Colors.white60, fontSize: 10.5)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Share',
              icon:
                  const Icon(LucideIcons.share2, color: Colors.white, size: 20),
              onPressed: _share,
            ),
            _speedMenu(),
            _audioTrackMenu(),
            IconButton(
              tooltip: _subtitleOn ? 'Subtitles on' : 'Subtitles off',
              icon: Icon(
                _subtitleOn
                    ? Icons.closed_caption_rounded
                    : Icons.closed_caption_off_rounded,
                color: Colors.white,
                size: 20,
              ),
              onPressed: () async {
                setState(() => _subtitleOn = !_subtitleOn);
                if (_subtitleOn) {
                  await _maybeLoadSiblingSubtitle();
                } else {
                  await _player.setSubtitleTrack(SubtitleTrack.no());
                }
                _pokeControls();
              },
            ),
            if (_videos.length > 1)
              IconButton(
                tooltip: 'Playlist',
                icon:
                    const Icon(Icons.queue_music_rounded, color: Colors.white),
                onPressed: _showPlaylist,
              ),
            IconButton(
              tooltip: _fullscreen ? 'Exit fullscreen' : 'Fullscreen',
              icon: Icon(
                  _fullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  color: Colors.white),
              onPressed: _toggleFullscreen,
            ),
          ],
        ),
      ),
    );
  }

  Widget _speedMenu() {
    return PopupMenuButton<double>(
      icon: Text('${_rate}x',
          style: GoogleFonts.firaCode(color: Colors.white, fontSize: 13)),
      onSelected: (v) async {
        await _player.setRate(v);
        _pokeControls();
      },
      itemBuilder: (_) => [
        for (final r in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
          PopupMenuItem(
            value: r,
            child: Row(
              children: [
                if ((r - _rate).abs() < 0.01)
                  const Icon(Icons.check_rounded, size: 16)
                else
                  const SizedBox(width: 16),
                const SizedBox(width: 8),
                Text('${r}x'),
              ],
            ),
          ),
      ],
    );
  }

  Widget _audioTrackMenu() {
    if (_tracks.audio.length <= 1) return const SizedBox.shrink();
    return PopupMenuButton<AudioTrack>(
      icon: const Icon(Icons.audiotrack_rounded, color: Colors.white, size: 20),
      onSelected: (track) async {
        await _player.setAudioTrack(track);
        _pokeControls();
      },
      itemBuilder: (_) => [
        for (var i = 0; i < _tracks.audio.length; i++)
          PopupMenuItem(
            value: _tracks.audio[i],
            child: Text(_trackLabel(_tracks.audio[i], i)),
          ),
      ],
    );
  }

  Widget _centerControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          iconSize: 40,
          icon: const Icon(Icons.replay_10_rounded, color: Colors.white),
          onPressed: () async {
            final t = _position - const Duration(seconds: 10);
            await _player.seek(t < Duration.zero ? Duration.zero : t);
            _pokeControls();
          },
        ),
        const SizedBox(width: 12),
        IconButton(
          iconSize: 52,
          icon: Icon(
            _playing
                ? Icons.pause_circle_filled_rounded
                : Icons.play_circle_filled_rounded,
            color: Colors.white,
          ),
          onPressed: () {
            _player.playOrPause();
            _pokeControls();
          },
        ),
        const SizedBox(width: 12),
        IconButton(
          iconSize: 40,
          icon: const Icon(Icons.forward_10_rounded, color: Colors.white),
          onPressed: () async {
            final t = _position + const Duration(seconds: 10);
            await _player.seek(t > _duration ? _duration : t);
            _pokeControls();
          },
        ),
      ],
    );
  }

  Widget _bottomControls() {
    final maxMs = _duration.inMilliseconds.toDouble();
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              Colors.black.withValues(alpha: 0.7),
              Colors.transparent,
            ],
          ),
        ),
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(_fmt(_position),
                    style: GoogleFonts.firaCode(
                        color: Colors.white, fontSize: 11.5)),
                Expanded(
                  child: Slider(
                    value: maxMs <= 0
                        ? 0
                        : _position.inMilliseconds
                            .clamp(0, _duration.inMilliseconds)
                            .toDouble(),
                    max: maxMs <= 0 ? 1 : maxMs,
                    activeColor: Colors.white,
                    inactiveColor: Colors.white24,
                    onChanged: maxMs <= 0
                        ? null
                        : (v) => setState(() =>
                            _position = Duration(milliseconds: v.round())),
                    onChangeEnd: (v) {
                      _player.seek(Duration(milliseconds: v.round()));
                      _pokeControls();
                    },
                  ),
                ),
                Text(_fmt(_duration),
                    style: GoogleFonts.firaCode(
                        color: Colors.white70, fontSize: 11.5)),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: _index > 0 ? () => _jumpTo(_index - 1) : null,
                  icon: const Icon(Icons.skip_previous_rounded,
                      color: Colors.white),
                  label: const Text('Previous',
                      style: TextStyle(color: Colors.white)),
                ),
                TextButton.icon(
                  onPressed: _openExternal,
                  icon: const Icon(Icons.open_in_new_rounded,
                      color: Colors.white, size: 18),
                  label: const Text('External app',
                      style: TextStyle(color: Colors.white)),
                ),
                TextButton.icon(
                  onPressed: _index < _videos.length - 1
                      ? () => _jumpTo(_index + 1)
                      : null,
                  icon:
                      const Icon(Icons.skip_next_rounded, color: Colors.white),
                  label:
                      const Text('Next', style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showPlaylist() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: _videos.length,
          itemBuilder: (_, i) => ListTile(
            leading: Icon(
              i == _index
                  ? Icons.play_circle_filled_rounded
                  : Icons.movie_outlined,
              color: i == _index ? Theme.of(ctx).colorScheme.primary : null,
            ),
            title: Text(_videos[i].name,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
                '${formatBytes(_videos[i].sizeBytes)} · ${formatModified(_videos[i].modified)}'),
            onTap: () {
              Navigator.pop(ctx);
              _jumpTo(i);
            },
          ),
        ),
      ),
    );
    _pokeControls();
  }
}
