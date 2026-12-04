import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'automata_solver_screen.dart';
import 'doc_catalog.dart';
import 'doc_tool_screen.dart';
import 'pdf_editor_screen.dart';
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
      backgroundColor: DocInk.bg,
      appBar: AppBar(
        backgroundColor: DocInk.panel,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: DocInk.text),
        title: Text(
          '~/cubic-documents',
          style: GoogleFonts.firaCode(
              fontSize: 15, fontWeight: FontWeight.w600, color: DocInk.text),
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
            _hero(tools.length),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                style: GoogleFonts.firaCode(fontSize: 13, color: DocInk.text),
                cursorColor: DocInk.green,
                decoration: InputDecoration(
                  hintText: 'grep tools...',
                  hintStyle:
                      GoogleFonts.firaCode(fontSize: 13, color: DocInk.muted),
                  prefixIcon: const Icon(LucideIcons.search,
                      size: 16, color: DocInk.muted),
                  filled: true,
                  fillColor: DocInk.panel,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: DocInk.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: DocInk.green),
                  ),
                ),
              ),
            ),
            Expanded(
              child: tools.isEmpty
                  ? Center(
                      child: Text(
                        '# no tools match "$_query"',
                        style: GoogleFonts.firaCode(
                            fontSize: 13, color: DocInk.muted),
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
                                    style: GoogleFonts.firaCode(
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
                                      style: GoogleFonts.firaCode(
                                          fontSize: 11, color: DocInk.muted),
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
                                                  inCat[r * (two ? 2 : 1)]),
                                            ),
                                            if (two &&
                                                r * 2 + 1 < inCat.length) ...[
                                              const SizedBox(width: 10),
                                              SizedBox(
                                                width: width,
                                                child: _card(inCat[r * 2 + 1]),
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

  Widget _hero(int count) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DocInk.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DocInk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            text: TextSpan(
              style: GoogleFonts.firaCode(fontSize: 12.5),
              children: const [
                TextSpan(text: 'cubic', style: TextStyle(color: DocInk.green)),
                TextSpan(
                    text: '@documents', style: TextStyle(color: DocInk.cyan)),
                TextSpan(text: r':~$ ', style: TextStyle(color: DocInk.muted)),
                TextSpan(
                    text: 'convert --help',
                    style: TextStyle(color: DocInk.text)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$count tools · file processing on-device · PDF, Office, images & automata',
            style: GoogleFonts.firaCode(fontSize: 11, color: DocInk.muted),
          ),
        ],
      ),
    );
  }

  Widget _card(DocToolSpec tool) {
    final meta = categoryNames[tool.category]!;
    return Material(
      color: DocInk.panel,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(tool),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DocInk.border),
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
                      style: GoogleFonts.firaCode(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: DocInk.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tool.description,
                      style: GoogleFonts.firaCode(
                        fontSize: 10.5,
                        height: 1.35,
                        color: DocInk.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(LucideIcons.chevronRight,
                  size: 15, color: DocInk.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared dark Scaffold for converter sub-screens.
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
        backgroundColor: DocInk.bg,
        appBar: AppBar(
          backgroundColor: DocInk.panel,
          surfaceTintColor: Colors.transparent,
          iconTheme: const IconThemeData(color: DocInk.text),
          title: Text(
            title,
            style: GoogleFonts.firaCode(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: DocInk.text,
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
  final Color color;
  const DocHint(this.text, {super.key, this.color = DocInk.muted});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: GoogleFonts.firaCode(fontSize: 10.5, height: 1.5, color: color),
      );
}
