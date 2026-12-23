import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'automata_solver_screen.dart';
import 'doc_catalog.dart';
import 'doc_tool_screen.dart';
import 'pdf_editor_screen.dart';
import 'pdf_page_grid_screen.dart';
import 'pdf_signer_screen.dart';

/// Tool entry point shown from the Toolkit page.
class CubicDocumentsView extends StatefulWidget {
  const CubicDocumentsView({super.key});

  @override
  State<CubicDocumentsView> createState() => _CubicDocumentsViewState();
}

class _CubicDocumentsViewState extends State<CubicDocumentsView> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(DocToolSpec tool) {
    switch (tool.kind) {
      case DocToolKind.automata:
        Get.to(() => const AutomataSolverScreen());
      case DocToolKind.editor:
        Get.to(() => PdfEditorScreen(tool: tool));
      case DocToolKind.signer:
        Get.to(() => PdfSignerScreen(tool: tool));
      case DocToolKind.grid:
        Get.to(() => PdfPageGridScreen(tool: tool));
      case DocToolKind.flow:
        Get.to(() => DocToolScreen(tool: tool));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final tools = docTools.where((t) {
      if (q.isEmpty) return true;
      final cat = categoryNames[t.category]!.label.toLowerCase();
      return t.title.toLowerCase().contains(q) ||
          t.description.toLowerCase().contains(q) ||
          cat.contains(q);
    }).toList();
    return Scaffold(
      backgroundColor: DocInk.of(context).bg,
      appBar: AppBar(
        backgroundColor: DocInk.of(context).panel,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: DocInk.of(context).text),
        title: Text(
          'CubicDocuments Converter',
          style: GoogleFonts.plusJakartaSans(
              fontSize: 17, fontWeight: FontWeight.w800, color: DocInk.of(context).text),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Tools',
              icon: const Icon(LucideIcons.layoutGrid, size: 18),
              onPressed: () => _search.clear(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _hero(context, tools.length),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                style: GoogleFonts.plusJakartaSans(fontSize: 13, color: DocInk.of(context).text),
                cursorColor: DocInk.of(context).green,
                decoration: InputDecoration(
                  hintText: 'Search tools...',
                  hintStyle:
                      GoogleFonts.plusJakartaSans(fontSize: 13, color: DocInk.of(context).muted),
                  prefixIcon: Icon(LucideIcons.search,
                      size: 16, color: DocInk.of(context).muted),
                  filled: true,
                  fillColor: DocInk.of(context).panel,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: DocInk.of(context).border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: DocInk.of(context).green),
                  ),
                ),
              ),
            ),
            Expanded(
              child: tools.isEmpty
                  ? Center(
                      child: Text(
                        'No tools match "$_query"',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13, color: DocInk.of(context).muted),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                      itemCount: DocCategory.values.length,
                      itemBuilder: (context, index) {
                        final cat = DocCategory.values[index];
                        final meta = categoryNames[cat]!;
                        final inCat =
                            tools.where((t) => t.category == cat).toList();
                        if (inCat.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 3,
                                    height: 18,
                                    color: meta.color,
                                  ),
                                  const SizedBox(width: 9),
                                  Text(
                                    meta.label.toUpperCase(),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1,
                                      color: meta.color,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      meta.sub,
                                      style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11, color: DocInk.of(context).muted),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              LayoutBuilder(builder: (context, constraints) {
                                final two = constraints.maxWidth >= 720;
                                final width = two
                                    ? (constraints.maxWidth - 10) / 2
                                    : constraints.maxWidth;
                                final rows =
                                    (inCat.length / (two ? 2 : 1)).ceil();
                                return Column(
                                  children: [
                                    for (var r = 0; r < rows; r++)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            SizedBox(
                                              width: width,
                                              child: _card(
                                                  context, inCat[r * (two ? 2 : 1)]),
                                            ),
                                            if (two &&
                                                r * 2 + 1 < inCat.length) ...[
                                              const SizedBox(width: 10),
                                              SizedBox(
                                                width: width,
                                                child: _card(context, inCat[r * 2 + 1]),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                  ],
                                );
                              }),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, int count) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DocInk.of(context).panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DocInk.of(context).border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CubicDocuments Converter Hub',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: DocInk.of(context).text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$count tools · file processing on-device · PDF, Office, images & automata',
            style: GoogleFonts.plusJakartaSans(fontSize: 12, color: DocInk.of(context).muted),
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, DocToolSpec tool) {
    final meta = categoryNames[tool.category]!;
    return Material(
      color: DocInk.of(context).panel,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(tool),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DocInk.of(context).border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: meta.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(tool.icon, size: 19, color: meta.color),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tool.title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: DocInk.of(context).text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tool.description,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        height: 1.35,
                        color: DocInk.of(context).muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(LucideIcons.chevronRight,
                  size: 15, color: DocInk.of(context).muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared Scaffold for converter sub-screens.
class DocShell extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;
  const DocShell({
    super.key,
    required this.title,
    required this.body,
    this.actions,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DocInk.of(context).bg,
        appBar: AppBar(
          backgroundColor: DocInk.of(context).panel,
          surfaceTintColor: Colors.transparent,
          iconTheme: IconThemeData(color: DocInk.of(context).text),
          title: Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: DocInk.of(context).text,
            ),
          ),
          actions: actions,
        ),
        body: SafeArea(child: body),
      );
}

/// Monospace note line used by the tool screens.
class DocHint extends StatelessWidget {
  final String text;
  final Color? color;
  const DocHint(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: GoogleFonts.plusJakartaSans(fontSize: 11.5, height: 1.45, color: color ?? DocInk.of(context).muted),
      );
}
