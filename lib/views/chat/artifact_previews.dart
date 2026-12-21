part of 'artifact_renderer.dart';

extension _ArtifactPreviews on _ArtifactRendererState {
  Widget _body(
      BuildContext context, bool isDark, String content, String? type) {
    if (_showChart) return _chartPreview(content, isDark);
    if (_showDiff) return _diffView(isDark);
    if (!_showPreview) return _codeView(context, isDark, content, type);

    switch (type) {
      case 'html':
        return _htmlPreview(content);
      case 'mermaid':
        return _mermaidPreview(content, isDark);
      case 'csv':
      case 'table':
        return _tablePreview(content, isDark);
      case 'javascript':
      case 'js':
        return _jsConsolePreview(content, isDark);
      case 'markdown':
      case 'md':
      case 'text':
      case 'doc':
      case 'document':
      default:
        return _markdownPreview(context, isDark, content);
    }
  }

  Widget _chartPreview(String content, bool isDark) {
    final chartHtml = '''
      <!DOCTYPE html>
      <html>
      <head>
        <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
        <style>
          body { background: transparent; padding: 20px; font-family: sans-serif; }
          #container { width: 100%; height: 400px; }
        </style>
      </head>
      <body>
        <div id="container"><canvas id="canvas"></canvas></div>
        <script>
          try {
            const raw = `${content.replaceAll('`', '\\`')}`;
            const lines = raw.trim().split('\\n');
            const labels = lines[0].split(/[|,]/).map(s => s.trim());
            const dataPoints = lines.slice(1).map(l => l.split(/[|,]/).map(s => s.trim()));
            
            const datasets = labels.slice(1).map((label, i) => ({
              label: label,
              data: dataPoints.map(row => parseFloat(row[i+1]) || 0),
              borderColor: ['#3B82F6', '#10B981', '#F59E0B', '#EF4444'][i % 4],
              backgroundColor: ['#3B82F622', '#10B98122', '#F59E0B22', '#EF444422'][i % 4],
              tension: 0.3
            }));

            new Chart(document.getElementById('canvas'), {
              type: 'line',
              data: {
                labels: dataPoints.map(row => row[0]),
                datasets: datasets
              },
              options: {
                responsive: true,
                maintainAspectRatio: false,
                plugins: {
                  legend: { labels: { color: '${isDark ? "#ffffff" : "#000000"}' } }
                },
                scales: {
                  y: { grid: { color: '${isDark ? "#ffffff11" : "#00000011"}' }, ticks: { color: '${isDark ? "#ffffff88" : "#00000088"}' } },
                  x: { grid: { color: '${isDark ? "#ffffff11" : "#00000011"}' }, ticks: { color: '${isDark ? "#ffffff88" : "#00000088"}' } }
                }
              }
            });
          } catch(e) {
            document.body.innerHTML = '<div style="color:red">Error parsing data for chart: ' + e.message + '</div>';
          }
        </script>
      </body>
      </html>
    ''';

    return InAppWebView(
      initialData: InAppWebViewInitialData(data: chartHtml),
      initialSettings: InAppWebViewSettings(transparentBackground: true),
    );
  }

  Widget _diffView(bool isDark) {
    if (_currentIndex == 0) {
      return const Center(child: Text('No previous version to compare.'));
    }
    final oldText = widget.versions[_currentIndex - 1]['content'] ?? '';
    final newText = widget.versions[_currentIndex]['content'] ?? '';

    final oldLines = oldText.split('\n');
    final newLines = newText.split('\n');

    return Container(
      color: isDark ? const Color(0xFF0F0F1A) : const Color(0xFFF9F9F9),
      child: ListView.builder(
        itemCount: max(oldLines.length, newLines.length),
        itemBuilder: (context, i) {
          final o = i < oldLines.length ? oldLines[i] : null;
          final n = i < newLines.length ? newLines[i] : null;

          if (o == n) {
            return _diffLine(i + 1, n ?? '', Colors.transparent, isDark);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (o != null)
                _diffLine(i + 1, o, Colors.red.withValues(alpha: 0.15), isDark,
                    prefix: '-'),
              if (n != null)
                _diffLine(i + 1, n, Colors.green.withValues(alpha: 0.15), isDark,
                    prefix: '+'),
            ],
          );
        },
      ),
    );
  }

  Widget _diffLine(int num, String text, Color bg, bool isDark,
      {String prefix = ' '}) {
    final clr = prefix == '+'
        ? Colors.green
        : (prefix == '-' ? Colors.red : Dt.textSecondary);
    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Text('$num',
                textAlign: TextAlign.right,
                style: GoogleFonts.firaCode(fontSize: 10, color: Dt.textMuted)),
          ),
          const SizedBox(width: 8),
          Text(prefix,
              style: GoogleFonts.firaCode(
                  fontSize: 13, color: clr, fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.firaCode(
                fontSize: 13,
                height: 1.5,
                color: isDark ? AppColors.textPrimary : Dt.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _htmlPreview(String content) {
    return InAppWebView(
      initialData: InAppWebViewInitialData(
        // Same real-origin requirement as the full page: games using
        // localStorage break on an opaque origin.
        baseUrl: WebUri('https://localhost/'),
        data: content,
        mimeType: 'text/html',
        encoding: 'utf-8',
      ),
      initialSettings: InAppWebViewSettings(
        transparentBackground: true,
        supportZoom: true,
        javaScriptEnabled: true,
        domStorageEnabled: true,
      ),
      onWebViewCreated: (ctrl) => _webController = ctrl,
      onConsoleMessage: (ctrl, msg) {
        if (mounted) {
          applyState(() {
            _consoleOutput += '${msg.message}\n';
          });
        }
      },
    );
  }

  Widget _mermaidPreview(String content, bool isDark) {
    return InAppWebView(
      initialData: InAppWebViewInitialData(data: _mermaidHtml(content, isDark)),
      initialSettings:
          InAppWebViewSettings(transparentBackground: true, supportZoom: true),
      onWebViewCreated: (ctrl) => _webController = ctrl,
    );
  }

  String _mermaidHtml(String content, bool isDark) {
    final themeName = isDark ? 'dark' : 'default';
    return '''<!DOCTYPE html>
<html>
<head>
  <script src="https://cdn.jsdelivr.net/npm/mermaid/dist/mermaid.min.js"></script>
  <style>
    body { background: transparent; display: flex; justify-content: center; padding: 20px; }
    .mermaid { visibility: hidden; }
  </style>
</head>
<body>
  <div class="mermaid">
    $content
  </div>
  <script>
    mermaid.initialize({ startOnLoad: true, theme: '$themeName' });
    window.addEventListener('load', function() {
      document.querySelector('.mermaid').style.visibility = 'visible';
    });
  </script>
</body>
</html>''';
  }

  Widget _tablePreview(String content, bool isDark) {
    final lines = content.trim().split('\n');
    if (lines.isEmpty) return const Center(child: Text('Empty Table'));

    final rows = lines
        .map((l) => l.split(RegExp(r',|\|')).map((e) => e.trim()).toList())
        .toList();
    final header = rows.first;
    final data = rows.skip(1).toList();

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.black.withValues(alpha: 0.05)),
          columns: header
              .map((h) => DataColumn(
                  label: Text(h,
                      style: const TextStyle(fontWeight: FontWeight.bold))))
              .toList(),
          rows: data
              .map((r) =>
                  DataRow(cells: r.map((c) => DataCell(Text(c))).toList()))
              .toList(),
        ),
      ),
    );
  }

  Widget _jsConsolePreview(String content, bool isDark) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(LucideIcons.terminal,
                  size: 16, color: AppColors.primary),
              const SizedBox(width: 8),
              Text('Interactive Console',
                  style:
                      GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: _isRunning ? null : _runCode,
                icon: _isRunning
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(LucideIcons.play, size: 14),
                label: const Text('Run'),
                style: ElevatedButton.styleFrom(
                    visualDensity: VisualDensity.compact),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: isDark
                ? Colors.black.withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.02),
            child: SelectableText(
              _consoleOutput.isEmpty
                  ? '// Click "Run" to see output'
                  : _consoleOutput,
              style: GoogleFonts.firaCode(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black87),
            ),
          ),
        ),
      ],
    );
  }

  /// Compact header icon button (40px targets instead of Material's
  /// 48px) so the 6-7 action buttons + title fit 360dp chat bubbles
  /// without a RenderFlex overflow.

  Widget _markdownPreview(BuildContext context, bool isDark, String content) {
    final textColor = isDark ? AppColors.textPrimary : Dt.textPrimary;
    final secondaryTextColor = isDark ? AppColors.textSecondary : Dt.textSecondary;

    final baseStyle = GoogleFonts.plusJakartaSans(
      fontSize: 15,
      height: 1.6,
      color: textColor,
    );

    return Container(
      color: isDark ? Dt.canvasDark : Dt.canvas,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: MarkdownBody(
          data: content,
          selectable: true,
          styleSheet: MarkdownStyleSheet(
            p: baseStyle,
            pPadding: const EdgeInsets.only(bottom: 12),
            h1: baseStyle.copyWith(
                fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: -0.5, height: 1.3),
            h2: baseStyle.copyWith(fontSize: 19, fontWeight: FontWeight.bold, height: 1.3),
            h3: baseStyle.copyWith(fontSize: 17, fontWeight: FontWeight.bold, height: 1.3),
            h4: baseStyle.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
            strong: baseStyle.copyWith(fontWeight: FontWeight.bold),
            em: baseStyle.copyWith(fontStyle: FontStyle.italic),
            listBullet: baseStyle.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold),
            listIndent: 24,
            blockquote: baseStyle.copyWith(color: secondaryTextColor, fontSize: 14),
            blockquoteDecoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
              border: const Border(left: BorderSide(color: AppColors.primary, width: 3)),
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
            ),
            blockquotePadding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
            code: GoogleFonts.firaCode(
              fontSize: 13,
              color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
              backgroundColor: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
            codeblockDecoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E2E) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08),
              ),
            ),
            codeblockPadding: const EdgeInsets.all(14),
          ),
        ),
      ),
    );
  }

  Widget _codeView(
      BuildContext context, bool isDark, String content, String? type) {
    final codeBg = isDark ? const Color(0xFF181825) : const Color(0xFFF3F3F5);
    final textColor = isDark ? const Color(0xFFCDD6F4) : const Color(0xFF1E1E2E);
    final gutterBg = isDark ? const Color(0xFF11111B) : const Color(0xFFE6E6E9);

    final lines = content.split('\n');

    return Column(
      children: [
        // Code Header Bar with language tag and copy
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.03)
                : Colors.black.withValues(alpha: 0.03),
            border: Border(
              bottom: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.08),
              ),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  (type ?? 'text').toUpperCase(),
                  style: GoogleFonts.firaCode(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${lines.length} lines',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: Dt.textSecondary,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: content));
                  Get.snackbar('Copied', 'Code copied to clipboard',
                      snackPosition: SnackPosition.BOTTOM,
                      duration: const Duration(seconds: 1));
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.copy,
                          size: 13, color: AppColors.primary),
                      const SizedBox(width: 4),
                      Text(
                        'Copy Code',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Monospace Source Code with Line Numbers
        Expanded(
          child: Container(
            color: codeBg,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Line numbers Gutter
                    Container(
                      color: gutterBg,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(
                          lines.length,
                          (i) => SizedBox(
                            height: 20,
                            child: Text(
                              '${i + 1}',
                              style: GoogleFonts.firaCode(
                                fontSize: 12,
                                color:
                                    isDark ? Colors.white38 : Colors.black38,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.08),
                    ),
                    // Code Text
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: lines
                            .map((line) => SizedBox(
                                  height: 20,
                                  child: SelectableText(
                                    line.isEmpty ? ' ' : line,
                                    style: GoogleFonts.firaCode(
                                      fontSize: 12.5,
                                      color: textColor,
                                      height: 1.4,
                                    ),
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  IconData _getIcon(String? type) {
    switch (type) {
      case 'html':
        return LucideIcons.layout;
      case 'code':
      case 'javascript':
      case 'js':
        return LucideIcons.code2;
      case 'mermaid':
        return LucideIcons.gitBranch;
      case 'csv':
      case 'table':
        return LucideIcons.table;
      default:
        return LucideIcons.fileText;
    }
  }

}
