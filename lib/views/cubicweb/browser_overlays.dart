part of 'browser_view.dart';

extension _BrowserOverlays on _BrowserViewState {
  Widget _buildPipOverlay(bool isDark) {
    return Positioned(
      left: _pipPos.dx,
      top: _pipPos.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          applyState(() {
            _pipPos += details.delta;
          });
        },
        child: Container(
          width: 240,
          height: 160,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 10,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                InAppWebView(
                  initialUrlRequest: URLRequest(url: WebUri(_pipUrl!)),
                  initialSettings: InAppWebViewSettings(
                    mediaPlaybackRequiresUserGesture: false,
                    allowsInlineMediaPlayback: true,
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton(
                    icon: const Icon(LucideIcons.x, color: Colors.white, size: 16),
                    onPressed: () => applyState(() => _pipUrl = null),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }



  void _showTextSelectionSheet(
      BuildContext context, bool isDark, WebTab tab, String text) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: _sheetDecor(isDark),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sheetHandle(),
            Row(
              children: [
                const Icon(LucideIcons.sparkles, color: Dt.accent, size: 16),
                const SizedBox(width: 8),
                Text('AI Contextual Tools',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _aiToolBtn('Explain', LucideIcons.helpCircle, () {
                  Get.back();
                  _triggerAssistantAction(text, 'Explain');
                }),
                _aiToolBtn('Summarize', LucideIcons.list, () {
                  Get.back();
                  _triggerAssistantAction(text, 'Summarize');
                }),
                _aiToolBtn('Rewrite', LucideIcons.pencil, () {
                  Get.back();
                  _triggerAssistantAction(text, 'Rewrite');
                }),
                _aiToolBtn('Translate', LucideIcons.languages, () {
                  Get.back();
                  _triggerAssistantAction(text, 'Translate');
                }),
              ],
            ),
            const Divider(height: 32),
            ListTile(
              leading: const Icon(LucideIcons.sparkles, color: Dt.accent),
              title: const Text('Ask CubicAi Helper'),
              subtitle: const Text('Discuss this text with the page in context'),
              onTap: () {
                Get.back();
                _openCubicAiHelper(
                  prompt: 'Explain this text from the page.',
                  extraContext: text,
                );
              },
            ),
            ListTile(
              leading: const Icon(LucideIcons.copy),
              title: const Text('Copy to Clipboard'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: text));
                Get.back();
                _toast('Copied', 'Text copied.');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _aiToolBtn(String label, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 70,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Icon(icon, size: 20, color: Dt.accent),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
  }

}
