part of '../cubic_repo_graph_view.dart';

extension _CubicRepoGraphHomeX on _CubicRepoGraphViewState {
  Widget _buildHome(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final recent = _recentSessions();
    final rateReset = _rateLimitResetMs;
    final rateRemaining = rateReset == null
        ? 0
        : ((rateReset - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // Hero card.
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Dt.hairline),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [const Color(0xFF1B1B1B), const Color(0xFF101010)]
                  : [const Color(0xFFFFF7F0), const Color(0xFFF5EEE4)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Dt.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(LucideIcons.gitBranch,
                        color: Dt.accent, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Surgical Codebase Mapping Engine',
                            style: appFont(
                                fontWeight: FontWeight.w800, fontSize: 16)),
                        Text('Inspect dependencies, architecture & secrets',
                            style: appFont(
                                fontSize: 12, color: Dt.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Load any public GitHub repository or ingest local files. Everything is analysed on-device — local files never leave your phone.',
                style: appFont(fontSize: 13, color: Dt.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final label in const [
                    'Dependency graph',
                    'Architecture insights',
                    'Security scan',
                    'Code inspector',
                    '5 layouts + 12 shapes',
                    '17 themes',
                    'Export PNG/SVG/PDF/JSON/MD',
                  ])
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Dt.accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(label,
                          style: appFont(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Dt.accent)),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_loading) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Dt.cardDark : Dt.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Dt.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _loadingMsg.isEmpty ? 'Working…' : _loadingMsg,
                        style: appFont(
                            fontSize: 13, fontWeight: FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text('${(_loadingPct * 100).round()}%',
                        style: appFont(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Dt.accent)),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _loadingPct <= 0 ? null : _loadingPct,
                    minHeight: 6,
                    backgroundColor: Dt.hairline,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'GitHub public API allows 60 unauthenticated requests/hour. Text files are capped at 200 per repository.',
                  style: appFont(fontSize: 11, color: Dt.textPlaceholder),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (_error != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.red.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.alertTriangle,
                        size: 16, color: Colors.redAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Could not load',
                          style: appFont(
                              fontWeight: FontWeight.w700,
                              color: Colors.redAccent,
                              fontSize: 13)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(_error!,
                    style: appFont(fontSize: 12.5, height: 1.4)),
                if (rateRemaining > 0 && _rateLimitResetMs != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'API exhausted — recovery in ${_formatCountdown(rateRemaining)}',
                    style: appFont(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Dt.accent),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _loading ? null : () => _loadFromGitHub(),
                      icon: const Icon(LucideIcons.refreshCw, size: 14),
                      label: const Text('Retry'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _loading ? null : _loadLocalFolder,
                      icon: const Icon(LucideIcons.folderOpen, size: 14),
                      label: const Text('Use local folder instead'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        // GitHub input.
        Text('GITHUB REPOSITORY',
            style: appFont(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Dt.textSecondary)),
        const SizedBox(height: 8),
        TextField(
          controller: _urlController,
          enabled: !_loading,
          style: appFont(fontSize: 14),
          textInputAction: TextInputAction.go,
          onSubmitted: (_) => _loadFromGitHub(),
          decoration: InputDecoration(
            hintText: 'github.com/owner/repo  or  owner/repo',
            hintStyle: appFont(fontSize: 13, color: Dt.textPlaceholder),
            prefixIcon: const Icon(LucideIcons.github, size: 18),
            filled: true,
            fillColor: isDark ? Dt.cardDark : Dt.card,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Dt.hairline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Dt.hairline),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _loading ? null : () => _loadFromGitHub(),
            icon: const Icon(LucideIcons.zap, size: 16),
            label: Text('Execute — map repository',
                style: appFont(
                    fontWeight: FontWeight.w700, color: Colors.white)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Dt.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final sample in const [
              'flutter/flutter',
              'dart-lang/sdk',
              'facebook/react',
            ])
              ActionChip(
                backgroundColor: isDark ? Dt.pillMutedDark : Dt.pillMuted,
                label: Text(sample,
                    style: appFont(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white70 : Dt.textPrimary)),
                onPressed: _loading
                    ? null
                    : () {
                        _urlController.text = sample;
                        _loadFromGitHub();
                      },
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text('LOCAL / DEMO',
            style: appFont(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Dt.textSecondary)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _loading ? null : _loadLocalFolder,
                icon: const Icon(LucideIcons.folderOpen, size: 16),
                label: const Text('Import folder'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _loading ? null : _loadLocalFiles,
                icon: const Icon(LucideIcons.filePlus2, size: 16),
                label: const Text('Select files'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _loading ? null : _loadDemo,
            icon: const Icon(LucideIcons.playCircle, size: 16),
            label: const Text('Initialize demo project'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Folder import works on desktop and Android via the system folder picker. Local ingestion never uploads code; files over 500 KB are listed but not read.',
          style: appFont(fontSize: 11, color: Dt.textPlaceholder, height: 1.35),
        ),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('RECENT SESSIONS',
              style: appFont(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Dt.textSecondary)),
          const SizedBox(height: 8),
          for (final r in recent)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                r['source'] == 'github'
                    ? LucideIcons.github
                    : r['source'] == 'demo'
                        ? LucideIcons.playCircle
                        : LucideIcons.folder,
                size: 18,
                color: Dt.accent,
              ),
              title: Text(r['name']?.toString() ?? 'Project',
                  style: appFont(fontSize: 13, fontWeight: FontWeight.w600)),
              subtitle: Text(
                r['source'] == 'github'
                    ? 'GitHub — tap to reload'
                    : 'Local/demo session',
                style: appFont(fontSize: 11, color: Dt.textPlaceholder),
              ),
              trailing: r['source'] == 'github'
                  ? const Icon(LucideIcons.refreshCw, size: 15)
                  : null,
              onTap: () {
                if (r['source'] == 'github') {
                  final name = r['name']?.toString() ?? '';
                  _urlController.text = name;
                  _loadFromGitHub(name);
                } else if (r['source'] == 'demo') {
                  _loadDemo();
                } else {
                  _loadLocalFolder();
                }
              },
            ),
        ],
      ],
    );
  }

  String _formatCountdown(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
