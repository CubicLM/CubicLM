part of 'browser_view.dart';

extension _BrowserReader on _BrowserViewState {
  void _showReaderView(
      BuildContext context, bool isDark, WebTab tab, String html) {
    Get.to(() => _ReaderPage(
          pageUrl: tab.url.value,
          title: tab.title.value,
          bodyHtml: html,
          isDark: isDark,
          initialFontSize: _readerFontSize,
          onFontSize: (v) => _readerFontSize = v,
        ));
  }

}

/// Reader-mode page with adjustable font size. Images resolve against the
/// source page via `<base>` (see [readerDocument]).
class _ReaderPage extends StatefulWidget {
  final String pageUrl;
  final String title;
  final String bodyHtml;
  final bool isDark;
  final double initialFontSize;
  final ValueChanged<double> onFontSize;

  const _ReaderPage({
    required this.pageUrl,
    required this.title,
    required this.bodyHtml,
    required this.isDark,
    required this.initialFontSize,
    required this.onFontSize,
  });

  @override
  State<_ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<_ReaderPage> {
  late double _fontSize;

  @override
  void initState() {
    super.initState();
    _fontSize = widget.initialFontSize.clamp(14, 26);
  }

  void _bump(double delta) {
    setState(() {
      _fontSize = (_fontSize + delta).clamp(14, 26);
    });
    widget.onFontSize(_fontSize);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          widget.isDark ? const Color(0xFF262624) : const Color(0xFFF8F4ED),
      appBar: AppBar(
        title: const Text('Reader Mode'),
        actions: [
          IconButton(
            icon: const Text('A-',
                style:
                    TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            tooltip: 'Smaller text',
            onPressed: () => _bump(-2),
          ),
          IconButton(
            icon: const Text('A+',
                style:
                    TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            tooltip: 'Larger text',
            onPressed: () => _bump(2),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.title.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Text(widget.title.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 18, fontWeight: FontWeight.w800)),
            ),
          Expanded(
            child: InAppWebView(
              initialData: InAppWebViewInitialData(
                data: readerDocument(
                  pageUrl: widget.pageUrl,
                  bodyHtml: widget.bodyHtml,
                  fontSize: _fontSize,
                  isDark: widget.isDark,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
