part of '../typing_speed_view.dart';

extension _TypingSpeedInfo on _TypingSpeedViewState {
  void _showInfo() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.82,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, controller) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: ListView(
              controller: controller,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Dt.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(LucideIcons.keyboard,
                          color: Dt.accent, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CubicType Speed Checker',
                            style: appFont(
                                fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            'The plan behind this tool & how it works',
                            style: appFont(
                              fontSize: 12,
                              color: Theme.of(context).hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.target,
                  color: Colors.amber,
                  title: 'Why this tool exists',
                  body:
                      'A plain typing test is boring, and a boring test gets abandoned. '
                      'The idea was to turn speed into a race: you type, four cars run '
                      'on a track, and your speed decides how far your own car pulls '
                      'ahead of your own records.\n\n'
                      'The second goal is honesty. A raw speed number means nothing if '
                      'you can fake it — so the engine must be started by actually '
                      'typing, and every wrong keyword or wrong sentence visibly costs '
                      'speed and score.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.flame,
                  color: const Color(0xFFFF5A5F),
                  title: '1. Engine start — you must type to begin',
                  body:
                      'Nothing is measured until the engine is running. The moment you '
                      'start typing, the warm-up begins: the screen counts READY → 1 → '
                      '2 → 3 while smoke comes out of the silencer.\n\n'
                      'Each stage needs about 0.7 seconds AND at least 3 keystrokes, and '
                      'you may not pause longer than 0.9 seconds. If you stop typing '
                      'anywhere inside READY, 1, 2 or 3, the engine stalls, the warm-up '
                      'is thrown away and the test does not start — you have to ignite '
                      'it again.\n\n'
                      'This exists on purpose: without it anyone could sit idle, or '
                      'type one key and stop, and claim a "lowest speed" record. The '
                      'warm-up is the "get ready" phase, not a loophole.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.car,
                  color: const Color(0xFF60A5FA),
                  title: '2. The four cars',
                  body:
                      '• NOW — your present car. It follows your live speed in this run, '
                      'and the countdown/smoke belongs to it.\n'
                      '• PAST — the record right before the current one.\n'
                      '• LOW — your slowest saved record.\n'
                      '• BEST — your fastest saved record.\n\n'
                      'All four run on the same track at their own speeds, so one glance '
                      'tells you whether you are ahead of your past self, chasing your '
                      'best, or dragging behind your worst. A run only enters the '
                      'record book if you typed at least 10 words in at least 3 seconds.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.gauge,
                  color: const Color(0xFF34D399),
                  title: '3. What is measured',
                  body:
                      '• Live speed (rolling 3 s window) drives the present car, so it '
                      'reacts to bursts and pauses instead of lagging behind.\n'
                      '• Net speed in WPM (correct characters ÷ 5 per minute), plus raw speed.\n'
                      '• Words typed per second, per millisecond and per nanosecond.\n'
                      '• Sentences typed out of the total in the passage.\n'
                      '• Every wrong keyword — expected word vs what you actually typed.\n'
                      '• How many wrong sentences you produced.\n'
                      '• Accuracy and a score.\n\n'
                      'A word is only judged once you type a space after it, so the word '
                      'you are still typing never flashes red mid-word. Pasting text is '
                      'rejected — a pasted block is not typing. Warm-up typing is discarded '
                      'when GO fires, so the passage always starts clean.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.trendingDown,
                  color: Colors.orangeAccent,
                  title: '4. Mistakes cost speed and score',
                  body:
                      'Each wrong keyword removes 4% of your speed factor and each wrong '
                      'sentence removes another 10% (never below 35%). The car visibly '
                      'drops back because it drives on the penalized speed, and the score '
                      'falls with it. Writing a wrong sentence is the expensive mistake — '
                      'that is the point.',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.sparkles,
                  color: Dt.accent,
                  title: '5. Presets — meter, car, bike, plane',
                  body:
                      '• Analog Meter (basic): no vehicles at all — one analog meter whose '
                      'clock hand follows your typing live.\n'
                      '• Car: night highway, four lanes, exhaust smoke during warm-up.\n'
                      '• Bike: dirt trail through the hills, lighter and quicker off the '
                      'line.\n'
                      '• Plane: runway and open sky, speed scaled up, vehicles climb.\n\n'
                      'A car, a bike and a plane do not belong on the same road, so each '
                      'preset gets its own environment and its own speed scale. You can '
                      'also load a custom passage of your own (12+ words).',
                ),
                const SizedBox(height: 12),
                _infoCard(
                  icon: LucideIcons.shieldCheck,
                  color: Colors.purpleAccent,
                  title: '6. Privacy & limits',
                  body:
                      '• 100% on-device: passages, typing and records never leave your '
                      'device. Records are stored in app-private storage.\n'
                      '• Leaving the app during warm-up resets the engine; leaving during '
                      'a run ends and saves the run.\n'
                      '• Speed depends on your keyboard, device and language — compare '
                      'yourself with your own cars, not with other people.\n'
                      '• Bangla and English passages are both supported; word counting '
                      'follows the script you type in.',
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: FilledButton.styleFrom(
                      backgroundColor: Dt.accent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Got it',
                      style: appFont(
                          fontWeight: FontWeight.w800, fontSize: 13.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoCard({
    required IconData icon,
    required Color color,
    required String title,
    required String body,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: appFont(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: appFont(
              fontSize: 12,
              height: 1.48,
              color: Theme.of(context).hintColor,
            ),
          ),
        ],
      ),
    );
  }
}
