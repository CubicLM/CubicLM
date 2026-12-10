/// CubicFiles — internal PDF viewer.
///
/// Pages are rasterised on demand (one `Printing.raster` call per page,
/// cached) so even large documents don't load fully into memory. Page
/// count, bookmark outline and find-in-PDF text search come from the
/// already-bundled SyncFusion PDF parser. Platforms without raster
/// support fall back to an external app.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:open_file/open_file.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../../services/file_manager/fs_entry.dart';
import '../../utils/app_snackbar.dart';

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
  final PageController _pageController = PageController();
  final Map<int, Future<Uint8List>> _pageCache = {};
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
    _pageController.dispose();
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

  void _jumpToPage(int index) {
    if (_pageCount == 0) return;
    final clamped = index.clamp(0, _pageCount - 1);
    _pageController.animateToPage(clamped,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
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

  Future<Uint8List> _loadPage(int index) {
    return _pageCache.putIfAbsent(index, () async {
      final bytes = _bytes!;
      final rasters =
          await Printing.raster(bytes, pages: [index], dpi: 150).toList();
      if (rasters.isEmpty) {
        throw Exception('Page ${index + 1} could not be rendered');
      }
      return rasters.first.toPng();
    });
  }

  void _retryPage(int index) {
    setState(() => _pageCache.remove(index));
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
    _pageController.animateToPage(index,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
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

  Widget _pageWidget(int index) {
    return FutureBuilder<Uint8List>(
      future: _loadPage(index),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.picture_as_pdf_rounded,
                    size: 48, color: Colors.grey),
                const SizedBox(height: 12),
                const Text('This page could not be rendered here.'),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _retryPage(index),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry'),
                    ),
                    FilledButton.icon(
                      onPressed: _openExternal,
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: const Text('Open in external app'),
                    ),
                  ],
                ),
              ],
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return InteractiveViewer(
          minScale: 0.5,
          maxScale: 4,
          child: Center(
            child: Image.memory(snap.data!, fit: BoxFit.contain),
          ),
        );
      },
    );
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
      bottomNavigationBar: _pageCount <= 1
          ? null
          : SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded),
                      onPressed: _currentPage > 0
                          ? () => _pageController.previousPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut)
                          : null,
                    ),
                    Expanded(
                      child: Slider(
                        value: _currentPage.toDouble(),
                        max: (_pageCount - 1).toDouble(),
                        divisions: _pageCount > 1 ? _pageCount - 1 : null,
                        label: '${_currentPage + 1}',
                        onChanged: (v) {
                          final index = v.round();
                          _pageController.jumpToPage(index);
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      onPressed: _currentPage < _pageCount - 1
                          ? () => _pageController.nextPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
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
                  style: GoogleFonts.plusJakartaSans(height: 1.5)),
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
    return PageView.builder(
      controller: _pageController,
      itemCount: _pageCount,
      onPageChanged: (i) => setState(() {
        _currentPage = i;
        final matchIndex = _matches.indexOf(i);
        if (matchIndex >= 0) _matchPos = matchIndex;
      }),
      itemBuilder: (_, i) => _pageWidget(i),
    );
  }
}
