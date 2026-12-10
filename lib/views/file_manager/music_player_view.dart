/// CubicFiles — music player screen + persistent mini player.
///
/// The screen talks to the singleton [MusicPlayerService]: artwork,
/// seek bar, shuffle/repeat/speed, sleep timer, synced `.lrc` lyrics
/// and the play queue. [FmMiniPlayer] docks above the file-list bottom
/// bar whenever a queue exists so playback survives navigation.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/media_helpers.dart';
import '../../services/file_manager/music_player_service.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

String _titleOf(FsEntry e) {
  final dot = e.name.lastIndexOf('.');
  return dot > 0 ? e.name.substring(0, dot) : e.name;
}

String _artistOf(FsEntry e) {
  final parent = Directory(e.path)
      .parent
      .path
      .replaceAll('\\', '/')
      .split('/')
      .where((p) => p.isNotEmpty)
      .toList();
  return parent.isEmpty ? 'Unknown album' : parent.last;
}

Widget _artwork(FsEntry entry, double size) {
  final art = MusicPlayerService.albumArtFor(entry);
  if (art != null) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.08),
      child: Image.file(
        File(art),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: 512,
        errorBuilder: (_, __, ___) => _artPlaceholder(size),
      ),
    );
  }
  return _artPlaceholder(size);
}

Widget _artPlaceholder(double size) {
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.08),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF97316), Color(0xFFEC4899)],
      ),
    ),
    child:
        Icon(Icons.music_note_rounded, color: Colors.white, size: size * 0.45),
  );
}

class MusicPlayerView extends StatefulWidget {
  const MusicPlayerView({super.key});

  @override
  State<MusicPlayerView> createState() => _MusicPlayerViewState();
}

class _MusicPlayerViewState extends State<MusicPlayerView> {
  late final MusicPlayerService _music = MusicPlayerService.ensureRegistered();
  bool _showLyrics = false;
  bool _showQueue = false;
  double _dragPositionMs = -1;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final current = _music.current;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Now Playing'),
          actions: [
            if (current != null)
              IconButton(
                tooltip: 'Share',
                icon: const Icon(LucideIcons.share2, size: 20),
                onPressed: () async {
                  try {
                    await Share.shareXFiles([XFile(current.path)]);
                  } catch (_) {}
                },
              ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'external' && current != null) {
                  OpenFile.open(current.path);
                } else if (v == 'stop') {
                  _music.stop();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'external', child: Text('Open in external app')),
                PopupMenuItem(value: 'stop', child: Text('Stop playback')),
              ],
            ),
          ],
        ),
        body: current == null
            ? const Center(child: Text('Nothing is queued'))
            : _body(context, current),
      );
    });
  }

  Widget _body(BuildContext context, FsEntry current) {
    final duration = _music.duration.value;
    final position = _dragPositionMs >= 0
        ? Duration(milliseconds: _dragPositionMs.round())
        : _music.position.value;
    final lyricIdx = lyricIndexAt(_music.lyrics, _music.position.value);
    final repeatIcon = switch (_music.loopMode.value) {
      LoopMode.one => LucideIcons.repeat1,
      LoopMode.all => LucideIcons.repeat,
      LoopMode.off => LucideIcons.repeat,
    };
    final repeatColor = _music.loopMode.value == LoopMode.off
        ? Theme.of(context).hintColor
        : Dt.accent;
    final sleep = _music.sleepTimerRemaining;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        if (_music.error.value != null) ...[
          Card(
            color: Colors.red.withValues(alpha: 0.12),
            child: ListTile(
              leading: const Icon(Icons.error_outline_rounded,
                  color: Colors.redAccent),
              title: Text(_music.error.value!),
              trailing: TextButton(
                onPressed: () => OpenFile.open(current.path),
                child: const Text('External app'),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Center(child: _artwork(current, 240)),
        const SizedBox(height: 22),
        Text(_titleOf(current),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(_artistOf(current),
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
                color: Theme.of(context).hintColor, fontSize: 13)),
        const SizedBox(height: 8),
        Text(
          '${formatBytes(current.sizeBytes)} · ${current.extension.toUpperCase()}'
          '${_music.queue.length > 1 ? ' · ${_music.currentIndex.value + 1}/${_music.queue.length}' : ''}',
          textAlign: TextAlign.center,
          style: GoogleFonts.firaCode(
              fontSize: 11, color: Theme.of(context).hintColor),
        ),
        const SizedBox(height: 10),
        Slider(
          value: duration.inMilliseconds <= 0
              ? 0
              : position.inMilliseconds
                  .clamp(0, duration.inMilliseconds)
                  .toDouble(),
          max: duration.inMilliseconds <= 0
              ? 1
              : duration.inMilliseconds.toDouble(),
          onChanged: duration.inMilliseconds <= 0
              ? null
              : (v) => setState(() => _dragPositionMs = v),
          onChangeEnd: (v) async {
            await _music.seekTo(Duration(milliseconds: v.round()));
            setState(() => _dragPositionMs = -1);
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(formatDuration(position),
                  style: GoogleFonts.firaCode(fontSize: 11.5)),
              Text('-${formatDuration(duration - position)}',
                  style: GoogleFonts.firaCode(
                      fontSize: 11.5, color: Theme.of(context).hintColor)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              tooltip: 'Shuffle',
              icon: Icon(LucideIcons.shuffle,
                  color: _music.shuffle.value
                      ? Dt.accent
                      : Theme.of(context).hintColor),
              onPressed: _music.toggleShuffle,
            ),
            IconButton(
              iconSize: 36,
              icon: const Icon(Icons.skip_previous_rounded),
              onPressed: _music.seekPrevious,
            ),
            IconButton(
              iconSize: 64,
              icon: Icon(
                _music.isLoading.value
                    ? Icons.hourglass_empty_rounded
                    : _music.isPlaying.value
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_filled_rounded,
                color: Dt.accent,
              ),
              onPressed: _music.togglePlay,
            ),
            IconButton(
              iconSize: 36,
              icon: const Icon(Icons.skip_next_rounded),
              onPressed: _music.seekNext,
            ),
            IconButton(
              tooltip: 'Repeat',
              icon: Icon(repeatIcon, color: repeatColor),
              onPressed: _music.cycleRepeat,
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton.icon(
              onPressed: () => _speedMenu(context),
              icon: const Icon(LucideIcons.gauge, size: 16),
              label: Text('${_music.speed.value}x'),
            ),
            TextButton.icon(
              onPressed: () => _sleepMenu(context),
              icon: const Icon(LucideIcons.moon, size: 16),
              label: Text(sleep == null
                  ? 'Sleep timer'
                  : 'Ends in ${formatDuration(sleep)}'),
            ),
            TextButton.icon(
              onPressed: _music.lyrics.isEmpty
                  ? null
                  : () => setState(() => _showLyrics = !_showLyrics),
              icon: const Icon(LucideIcons.mic2, size: 16),
              label: const Text('Lyrics'),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _showQueue = !_showQueue),
              icon: const Icon(LucideIcons.listMusic, size: 16),
              label: Text('Queue (${_music.queue.length})'),
            ),
          ],
        ),
        if (_music.error.value == null && _music.lyrics.isNotEmpty) ...[
          const SizedBox(height: 8),
          if (_showLyrics) _lyricsPanel(lyricIdx),
        ],
        if (_showQueue) ...[
          const SizedBox(height: 16),
          Text('Up next',
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 8),
          ...[
            for (var i = 0; i < _music.queue.length; i++)
              ListTile(
                dense: true,
                leading: _artwork(_music.queue[i], 40),
                title: Text(_titleOf(_music.queue[i]),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(_artistOf(_music.queue[i]),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: i == _music.currentIndex.value
                    ? const Icon(Icons.equalizer_rounded, color: Dt.accent)
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        tooltip: 'Remove from queue',
                        onPressed: () async {
                          await _music.removeAt(i);
                          if (mounted) setState(() {});
                        },
                      ),
                onTap: () => _music.playIndex(i),
              ),
          ],
        ],
      ],
    );
  }

  Widget _lyricsPanel(int active) {
    final lines = _music.lyrics;
    final center = active < 0 ? 0 : active;
    final start = (center - 2).clamp(0, lines.length - 1);
    final end = (center + 2).clamp(0, lines.length - 1);
    return SizedBox(
      height: 170,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = start; i <= end; i++)
            InkWell(
              onTap: () => _music.seekTo(lines[i].time),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  lines[i].text.isEmpty ? '…' : lines[i].text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: i == active ? 17 : 14,
                    fontWeight: i == active ? FontWeight.w800 : FontWeight.w500,
                    color:
                        i == active ? Dt.accent : Theme.of(context).hintColor,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _speedMenu(BuildContext context) async {
    final picked = await showModalBottomSheet<double>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final r in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
              ListTile(
                title: Text('${r}x'),
                trailing: (r - _music.speed.value).abs() < 0.01
                    ? const Icon(Icons.check_rounded, color: Dt.accent)
                    : null,
                onTap: () => Navigator.pop(ctx, r),
              ),
          ],
        ),
      ),
    );
    if (picked != null) await _music.setSpeedValue(picked);
  }

  Future<void> _sleepMenu(BuildContext context) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
                title: Text('Sleep timer'),
                subtitle: Text('Pause playback automatically')),
            for (final mins in const [5, 10, 15, 30, 45, 60])
              ListTile(
                title: Text('$mins minutes'),
                onTap: () => Navigator.pop(ctx, mins),
              ),
            ListTile(
              title: const Text('Off'),
              trailing: _music.sleepTimerRemaining == null
                  ? const Icon(Icons.check_rounded, color: Dt.accent)
                  : null,
              onTap: () => Navigator.pop(ctx, -1),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (picked == null) return;
    _music.setSleepTimer(picked < 0 ? null : Duration(minutes: picked));
    setState(() {});
    AppSnackbar.showTop(
      picked < 0 ? 'Sleep timer off' : 'Sleep timer set',
      picked < 0 ? '' : 'Playback pauses in $picked minutes',
      logHistory: false,
    );
  }
}

/// Docked mini player shown in CubicFiles while a queue exists.
class FmMiniPlayer extends StatelessWidget {
  const FmMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<MusicPlayerService>()) {
      return const SizedBox.shrink();
    }
    final music = Get.find<MusicPlayerService>();
    return Obx(() {
      final current = music.current;
      if (current == null) return const SizedBox.shrink();
      final duration = music.duration.value;
      final fraction = duration.inMilliseconds <= 0
          ? 0.0
          : (music.position.value.inMilliseconds / duration.inMilliseconds)
              .clamp(0.0, 1.0);
      return Material(
        color: Theme.of(context).cardColor,
        child: InkWell(
          onTap: () => Get.to(() => const MusicPlayerView()),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: fraction,
                minHeight: 2.5,
                backgroundColor: Colors.transparent,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                child: Row(
                  children: [
                    _artwork(current, 42),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_titleOf(current),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13, fontWeight: FontWeight.w700)),
                          Text(_artistOf(current),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  color: Theme.of(context).hintColor)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_previous_rounded),
                      onPressed: music.seekPrevious,
                    ),
                    IconButton(
                      icon: Icon(
                        music.isPlaying.value
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_filled_rounded,
                        color: Dt.accent,
                        size: 36,
                      ),
                      onPressed: music.togglePlay,
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_next_rounded),
                      onPressed: music.seekNext,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
