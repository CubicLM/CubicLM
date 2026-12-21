part of 'cli_sheets.dart';

class _CliOpSheet extends StatefulWidget {
  final CliManifest manifest;
  final String title;
  final CliOpRunner runner;

  const _CliOpSheet(
      {required this.manifest, required this.title, required this.runner});

  @override
  State<_CliOpSheet> createState() => _CliOpSheetState();
}

class _Step {
  final String id;
  final String label;
  String state = 'wait'; // run | ok | fail | wait
  String detail = '';
  _Step(this.id, this.label);
}

class _CliOpSheetState extends State<_CliOpSheet> {
  final steps = <_Step>[
    _Step('check-device', 'Checking device'),
    _Step('check-runtime', 'Checking required runtime'),
    _Step('install-package', 'Installing package'),
    _Step('verify-binary', 'Verifying executable'),
    _Step('detect-version', 'Detecting version'),
  ];
  bool _cancelled = false;
  bool _done = false;
  bool _failed = false;
  String? _version;
  String _error = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  void _onStep(String id, String state, String detail) {
    if (!mounted) return;
    setState(() {
      for (final s in steps) {
        if (s.id == id) {
          s.state = state;
          s.detail = detail;
        }
      }
    });
  }

  Future<void> _run() async {
    final c = Get.find<AgentController>();
    try {
      final v = await widget.runner(
        _onStep,
        (line) => c.term('  $line'),
        () => _cancelled,
      );
      if (!mounted) return;
      setState(() {
        _done = true;
        _version = v;
      });
      c.term('✓ ${widget.manifest.displayName} ready${v?.isNotEmpty == true ? ' ($v)' : ''}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _error = '$e';
      });
      Get.find<AgentController>()
          .term('✗ ${widget.manifest.displayName}: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final running = !_done && !_failed;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AppSheetHeader(
              title: widget.title,
              onClose: () => Navigator.pop(context)),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final s in steps)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      SizedBox(
                        width: 20,
                        child: s.state == 'run'
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2))
                            : Text(
                                s.state == 'ok'
                                    ? '✓'
                                    : s.state == 'fail'
                                        ? '✗'
                                        : '·',
                                style: GoogleFonts.firaCode(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: s.state == 'ok'
                                        ? const Color(0xFF4ADE80)
                                        : s.state == 'fail'
                                            ? AppColors.error
                                            : Theme.of(context)
                                                .hintColor),
                              ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(s.label,
                                  style:
                                      GoogleFonts.plusJakartaSans(
                                          fontSize: 13.5,
                                          fontWeight:
                                              FontWeight.w600)),
                              if (s.detail.isNotEmpty)
                                Text(s.detail,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.firaCode(
                                        fontSize: 10.5,
                                        color: Theme.of(context)
                                            .hintColor)),
                            ]),
                      ),
                    ]),
                  ),
                if (_failed) ...[
                  const SizedBox(height: 8),
                  Text(_error,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5, color: AppColors.error)),
                ],
                if (_done && _version?.isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  Text('Version detected: $_version',
                      style: GoogleFonts.firaCode(
                          fontSize: 12,
                          color: const Color(0xFF4ADE80))),
                ],
                if (_done && widget.manifest.authNote.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(widget.manifest.authNote,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          color: Theme.of(context).hintColor)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (running)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => setState(() => _cancelled = true),
                child: const Text('Cancel'),
              ),
            )
          else if (_done)
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Dt.accent),
                  onPressed: () {
                    Navigator.pop(context);
                    Get.find<AgentController>()
                        .openCli(widget.manifest.id);
                  },
                  child: Text('Open ${widget.manifest.displayName}'),
                ),
              ),
            ])
          else
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () => setState(() {
                    _failed = false;
                    _cancelled = false;
                    for (final s in steps) {
                      s.state = 'wait';
                      s.detail = '';
                    }
                    _run();
                  }),
                  child: const Text('Retry'),
                ),
              ),
            ]),
        ]),
      ),
    );
  }
}

// ── CLI details ──

