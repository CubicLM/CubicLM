/// CubicFiles - internal PDF viewer.
///
/// Own in-app reader: pages are presented as paper-style cards with
/// the page text layer extracted by the bundled SyncFusion parser
/// (bookmark outline + find-in-PDF included). Android PDFium
/// bitmap rendering proved unreliable for multipage files on
/// device across pdfx/Printing paths (blank pages), while text
/// extraction is exact — so reading stays fully in-app with no
/// external app needed. The external-open button remains as an
/// optional fallback for pixel-perfect original rendering.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Uint8List;
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../../services/file_manager/fs_entry.dart';
import '../../utils/app_snackbar.dart';
import '../../theme/design_tokens.dart';

class PdfFileViewer extends StatefulWidget {
  final FsEntry entry;

  const PdfFileViewer({super.key, required this.entry});

  @override
  State<PdfFileViewer> createState() => _PdfFileViewerState();
}

class _PdfBookmarkEntry {
  final String title;
  final int pageIndex;
  final int level;
  const _PdfBookmarkEntry(this.title, this.pageIndex, this.level);
}

class _PdfFileViewerState extends State<PdfFileViewer> {
  Uint8List? _bytes;
  PdfDocument? _doc;
  PdfTextExtractor? _extractor;
  List<_PdfBookmarkEntry> _bookmarks = const [];
  int _pageCount = 0;
  int _currentPage = 0;
  String? _error;
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _pageKeys = {};
  final Map<int, Future<String>> _pageTextCache = {};
  final TextEditingController _findCtrl = TextEditingController();
  bool _findOpen = false;
  bool _searching = false;
  List<int> _matches = const [];
  int _matchTotal = 0;
  int _matchPos = 0;

  @override
  void initState() {
    super.initState();
    _loadDocument();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _findCtrl.dispose();
    _doc?.dispose();
    super.dispose();
  }

  List<_PdfBookmarkEntry> _readBookmarks(PdfDocument doc) {
    final out = <_PdfBookmarkEntry>[];
    void walk(PdfBookmarkBase base, int level) {
      if (level > 10 || out.length >= 500) return;
      for (var i = 0; i < base.count; i++) {
        if (out.length >= 500) return;
        try {
          final item = base[i];
          final dest = item.destination;
          if (dest != null) {
            final pageIndex = doc.pages.indexOf(dest.page);
            if (pageIndex >= 0) {
              out.add(_PdfBookmarkEntry(item.title, pageIndex, level));
            }
          }
          walk(item, level + 1);
        } catch (_) {
          // A broken bookmark must not hide the rest of the outline.
        }
      }
    }

    try {
      walk(doc.bookmarks, 0);
    } catch (_) {}
    return out;
  }

  Future<void> _loadDocument() async {
    try {
      final bytes = await File(widget.entry.path).readAsBytes();
      final doc = PdfDocument(inputBytes: bytes);
      final count = doc.pages.count;
      final bookmarks = _readBookmarks(doc);
      PdfTextExtractor? extractor;
      try {
        extractor = PdfTextExtractor(doc);
      } catch (_) {}
      if (!mounted) {
        doc.dispose();
        return;
      }
      setState(() {
        _bytes = bytes;
        _doc = doc;
        _extractor = extractor;
        _bookmarks = bookmarks;
        _pageCount = count;
      });
      if (count == 0) {
        setState(() => _error = 'This PDF has no pages.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not open this PDF.\n$e');
      }
    }
  }

  GlobalKey _keyForPage(int i) =>
      _pageKeys.putIfAbsent(i, () => GlobalKey());

  /// Extract one page's text layer (Syncfusion parser).
  Future<String> _pageText(int index) {
    return _pageTextCache.putIfAbsent(index, () async {
      final extractor = _extractor;
      if (extractor == null) return '';
      return extractor.extractText(
          startPageIndex: index, endPageIndex: index);
    });
  }

  void _jumpToPage(int index) {
    if (_pageCount == 0) return;
    final clamped = index.clamp(0, _pageCount - 1);
    final ctx = _keyForPage(clamped).currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      return;
    }
    // Page not laid out yet (far jump): approximate, then refine.
    _scrollController.jumpTo(clamped * 800.0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c2 = _keyForPage(clamped).currentContext;
      if (c2 != null) {
        Scrollable.ensureVisible(
          c2,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _syncCurrentPageFromScroll() {
    if (!mounted) return;
    final viewportTop = MediaQuery.of(context).padding.top + kToolbarHeight;
    for (var i = 0; i < _pageCount; i++) {
      final ctx = _pageKeys[i]?.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      if (top + box.size.height > viewportTop + 24) {
        if (_currentPage != i) setState(() => _currentPage = i);
        return;
      }
    }
  }

  /// One paper-style page card with the page's text layer.
  Widget _pageTextWidget(int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: _keyForPage(index),
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1B1D24) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: FutureBuilder<String>(
        future: _pageText(index),
        builder: (context, snap) {
          final text = (snap.data ?? '').trim();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!snap.hasData)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (text.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'No readable text on this page (scanned image?).\n'
                    'Use the external-open button above for the original rendering.',
                  ),
                )
              else
                SelectableText(
                  text,
                  style: appFont(
                    fontSize: 13.5,
                    height: 1.55,
                    color: isDark
                        ? const Color(0xFFE6E8EE)
                        : const Color(0xFF1A1D23),
                  ),
                ),
              const SizedBox(height: 14),
              Text(
                'Page ${index + 1} / $_pageCount',
                textAlign: TextAlign.center,
                style: GoogleFonts.firaCode(
                  fontSize: 10.5,
                  color: Theme.of(context).hintColor,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _runFind() async {
    final q = _findCtrl.text.trim().toLowerCase();
    final extractor = _extractor;
    if (q.isEmpty || extractor == null || _searching) {
      setState(() {
        _matches = const [];
        _matchTotal = 0;
        _matchPos = 0;
      });
      return;
    }
    setState(() => _searching = true);
    final pages = <int>[];
    var total = 0;
    final cap = _pageCount < 300 ? _pageCount : 300;
    try {
      for (var i = 0; i < cap; i++) {
        if (!mounted) return;
        final text = await Future<String>(
            () => extractor.extractText(startPageIndex: i, endPageIndex: i));
        final lower = text.toLowerCase();
        var from = 0;
        var hits = 0;
        while (true) {
          final at = lower.indexOf(q, from);
          if (at < 0) break;
          hits++;
          from = at + q.length;
        }
        if (hits > 0) {
          pages.add(i);
          total += hits;
        }
        if (i % 25 == 24) {
          await Future<void>.delayed(Duration.zero);
        }
      }
    } catch (_) {
      // Partial results are still useful; fall through with what we have.
    }
    if (!mounted) return;
    setState(() {
      _searching = false;
      _matches = pages;
      _matchTotal = total;
      _matchPos = 0;
    });
    if (pages.isNotEmpty) _jumpToPage(pages.first);
  }

  void _stepMatch(int direction) {
    if (_matches.isEmpty) return;
    setState(() {
      _matchPos = (_matchPos + direction + _matches.length) % _matches.length;
    });
    _jumpToPage(_matches[_matchPos]);
  }

  void _showContents() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              dense: true,
              title: Text('Contents',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _bookmarks.length,
                itemBuilder: (_, i) {
                  final b = _bookmarks[i];
                  return ListTile(
                    dense: true,
                    contentPadding:
                        EdgeInsets.only(left: 16 + b.level * 18, right: 16),
                    leading:
                        const Icon(Icons.bookmark_outline_rounded, size: 18),
                    title: Text(b.title,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text('${b.pageIndex + 1}',
                        style: GoogleFonts.firaCode(fontSize: 11)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _jumpToPage(b.pageIndex);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _goToPage() async {
    final ctrl = TextEditingController(text: '${_currentPage + 1}');
    final page = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Go to page'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(hintText: '1–$_pageCount'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(ctrl.text.trim());
              Navigator.pop(ctx, value);
            },
            child: const Text('Go'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (page == null || _pageCount == 0) return;
    final index = page.clamp(1, _pageCount) - 1;
    _jumpToPage(index);
  }

  Future<void> _openExternal() async {
    try {
      await OpenFile.open(widget.entry.path);
    } catch (_) {
      if (mounted) {
        AppSnackbar.showTop('No app can open this file', widget.entry.name,
            logHistory: false);
      }
    }
  }

  Future<void> _share() async {
    try {
      await Share.shareXFiles([XFile(widget.entry.path)]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entry.name,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_pageCount > 0)
            TextButton(
              onPressed: _goToPage,
              child: Text('${_currentPage + 1} / $_pageCount'),
            ),
          if (_bookmarks.isNotEmpty)
            IconButton(
              tooltip: 'Contents',
              icon: const Icon(Icons.list_rounded, size: 20),
              onPressed: _showContents,
            ),
          IconButton(
            tooltip: 'Find text',
            icon: Icon(
                _findOpen ? Icons.search_off_rounded : Icons.search_rounded,
                size: 20),
            onPressed: () => setState(() {
              _findOpen = !_findOpen;
              if (!_findOpen) {
                _matches = const [];
                _matchTotal = 0;
                _matchPos = 0;
              }
            }),
          ),
          IconButton(
            tooltip: 'Share',
            icon: const Icon(LucideIcons.share2, size: 20),
            onPressed: _share,
          ),
          IconButton(
            tooltip: 'Open in external app',
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
            onPressed: _openExternal,
          ),
        ],
        bottom: !_findOpen || _pageCount == 0
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 6, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _findCtrl,
                          autofocus: true,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText:
                                'Find text in PDF${_pageCount > 300 ? ' (first 300 pages)' : ''}…',
                            prefixIcon:
                                const Icon(LucideIcons.search, size: 16),
                          ),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _runFind(),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (_searching)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else if (_findCtrl.text.trim().isNotEmpty)
                        Text(
                          _matches.isEmpty
                              ? '0'
                              : '$_matchTotal in ${_matches.length}p',
                          style: GoogleFonts.firaCode(fontSize: 11),
                        ),
                      IconButton(
                        tooltip: 'Previous match',
                        icon: const Icon(Icons.keyboard_arrow_up_rounded),
                        onPressed:
                            _matches.isEmpty ? null : () => _stepMatch(-1),
                      ),
                      IconButton(
                        tooltip: 'Next match',
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                        onPressed:
                            _matches.isEmpty ? null : () => _stepMatch(1),
                      ),
                    ],
                  ),
                ),
              ),
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.picture_as_pdf_rounded,
                  size: 52, color: Colors.grey),
              const SizedBox(height: 14),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: appFont(height: 1.5)),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _openExternal,
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open in external app'),
              ),
            ],
          ),
        ),
      );
    }
    if (_bytes == null) {
      return const Center(child: CircularProgressIndicator());
    }
    // Slider as a body overlay (not Scaffold.bottomNavigationBar):
    // on this device the Scaffold bottom-bar/inset reservation
    // collapsed the body viewport for multipage documents.
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is ScrollUpdateNotification ||
                  n is ScrollEndNotification) {
                _syncCurrentPageFromScroll();
              }
              return false;
            },
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.only(bottom: 72),
              itemCount: _pageCount,
              itemBuilder: (_, i) => _pageTextWidget(i),
            ),
          ),
        ),
        if (_pageCount > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border(
                  top: BorderSide(
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: 0.35)),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: _currentPage > 0
                        ? () => _jumpToPage(_currentPage - 1)
                        : null,
                  ),
                  Expanded(
                    child: Slider(
                      value: _currentPage.toDouble(),
                      max: (_pageCount - 1).toDouble(),
                      divisions: _pageCount > 1 ? _pageCount - 1 : null,
                      label: '${_currentPage + 1}',
                      onChanged: (v) => _jumpToPage(v.round()),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: _currentPage < _pageCount - 1
                        ? () => _jumpToPage(_currentPage + 1)
                        : null,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
