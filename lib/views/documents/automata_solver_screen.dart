import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/documents/automata_engine.dart';
import '../../services/documents/automata_types.dart';
import '../../services/documents/doc_models.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/export_file.dart';
import 'doc_catalog.dart';
import 'documents_home_view.dart';

enum _Mode { regex, nfaToDfa, minimize, test }

class AutomataSolverScreen extends StatefulWidget {
  const AutomataSolverScreen({super.key});

  @override
  State<AutomataSolverScreen> createState() => _AutomataSolverScreenState();
}

class _AutomataSolverScreenState extends State<AutomataSolverScreen> {
  _Mode _mode = _Mode.regex;
  final _regex = TextEditingController(text: '(a|b)*abb');
  final _alphabet = TextEditingController(text: 'a,b');
  final _table = TextEditingController();
  final _input = TextEditingController(text: 'aabb');
  Automaton? _result;
  String _error = '';
  ({bool accepted, List<String> trace})? _run;
  final _graphKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _table.text = Automaton.sampleNfa().toText();
  }

  @override
  void dispose() {
    _regex.dispose();
    _alphabet.dispose();
    _table.dispose();
    _input.dispose();
    super.dispose();
  }

  void _runTool() {
    setState(() {
      _error = '';
      _run = null;
    });
    try {
      switch (_mode) {
        case _Mode.regex:
          final alpha = _alphabet.text
              .split(RegExp(r'[, ]+'))
              .where((s) => s.isNotEmpty)
              .toSet();
          if (alpha.isEmpty) throw const FormatException('Set an alphabet.');
          final nfa = AutomataEngine.fromRegex(_regex.text, alpha);
          // Keep the editable table in sync so the next mode converts the
          // automaton the user just built, not a stale sample.
          setState(() {
            _result = nfa;
            _table.text = nfa.toText();
          });
        case _Mode.nfaToDfa:
          final nfa = Automaton.fromText(_table.text);
          final dfa = AutomataEngine.toDfa(nfa);
          setState(() {
            _result = dfa;
            _table.text = dfa.toText();
          });
        case _Mode.minimize:
          final dfa = Automaton.fromText(_table.text, forceDfa: true);
          if (!dfa.isDfa) {
            throw const FormatException(
                'Minimize needs a DFA (one target per symbol).');
          }
          final min = AutomataEngine.minimize(dfa);
          setState(() {
            _result = min;
            _table.text = min.toText();
          });
        case _Mode.test:
          // Test exactly what is in the editable table, including manual
          // edits that have not been rebuilt into the graph yet.
          final a = Automaton.fromText(_table.text);
          setState(() => _run = AutomataEngine.run(a, _input.text));
      }
    } catch (e) {
      setState(() => _error = e is DocException
          ? e.message
          : e.toString().replaceFirst('FormatException: ', ''));
    }
  }

  void _loadSample() {
    setState(() {
      _table.text = _mode == _Mode.minimize
          ? Automaton.sampleDfa().toText()
          : Automaton.sampleNfa().toText();
      _result = null;
      _run = null;
      _error = '';
    });
  }

  Future<void> _exportPng() async {
    final ctx = _graphKey.currentContext;
    if (ctx == null) return;
    final boundary = ctx.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    await ExportFile.saveBytes(
      bytes: data.buffer.asUint8List(),
      fileName: 'automaton.png',
      mimeType: 'image/png',
    );
  }

  @override
  Widget build(BuildContext context) => DocShell(
        title: 'Automata Theory Solver',
        actions: [
          if (_result != null)
            IconButton(
              tooltip: 'Export graph PNG',
              icon: const Icon(LucideIcons.download, size: 18),
              onPressed: _exportPng,
            ),
        ],
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
          children: [
            const DocHint(
                'DFA · NFA · Regex→NFA · subset construction · minimization · step trace'),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final e in <(_Mode, String)>[
                    (_Mode.regex, 'Regex → NFA'),
                    (_Mode.nfaToDfa, 'NFA → DFA'),
                    (_Mode.minimize, 'DFA Minimize'),
                    (_Mode.test, 'Test String'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(e.$2),
                        selected: _mode == e.$1,
                        selectedColor: DocInk.of(context).green.withValues(alpha: 0.2),
                        backgroundColor: DocInk.of(context).panel,
                        side: BorderSide(color: DocInk.of(context).border),
                        labelStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: _mode == e.$1 ? DocInk.of(context).green : DocInk.of(context).text),
                        onSelected: (_) => setState(() => _mode = e.$1),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _inputCard(),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: DocInk.of(context).green,
                        foregroundColor: DocInk.of(context).bg),
                    onPressed: _runTool,
                    icon: const Icon(LucideIcons.play, size: 15),
                    label: Text(
                      switch (_mode) {
                        _Mode.regex => 'Build NFA',
                        _Mode.nfaToDfa => 'Convert to DFA',
                        _Mode.minimize => 'Minimize',
                        _Mode.test => 'Run',
                      },
                      style: GoogleFonts.plusJakartaSans(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _loadSample,
                  icon: const Icon(LucideIcons.fileText, size: 14),
                  label: const Text('Sample'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: DocInk.of(context).text,
                      side: BorderSide(color: DocInk.of(context).border),
                      textStyle: GoogleFonts.plusJakartaSans(fontSize: 11)),
                ),
              ],
            ),
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 10),
              DocHint(_error, color: DocInk.of(context).red),
            ],
            if (_result != null) ...[
              const SizedBox(height: 16),
              _label('STATE GRAPH'),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0F14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: DocInk.of(context).border),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: RepaintBoundary(
                    key: _graphKey,
                    child: SizedBox(
                      width: _graphWidth(_result!),
                      height: _graphHeight(_result!),
                      child: CustomPaint(
                        painter: _GraphPainter(_result!, DocInk.of(context)),
                        size:
                            Size(_graphWidth(_result!), _graphHeight(_result!)),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _label('TRANSITION TABLE  (editable)'),
              const SizedBox(height: 6),
              TextField(
                controller: _table,
                minLines: 6,
                maxLines: 12,
                style: GoogleFonts.plusJakartaSans(fontSize: 10.5, color: DocInk.of(context).text),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: DocInk.of(context).panel,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: DocInk.of(context).border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: DocInk.of(context).green),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _result!.toText()));
                      AppSnackbar.showTop('Copied', 'Transition table copied',
                          logHistory: false);
                    },
                    icon: const Icon(LucideIcons.copy, size: 13),
                    label: const Text('Copy table'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: DocInk.of(context).text,
                        side: BorderSide(color: DocInk.of(context).border),
                        textStyle: GoogleFonts.plusJakartaSans(fontSize: 10.5)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _result!.toDot()));
                      AppSnackbar.showTop('Copied', 'Graphviz DOT copied',
                          logHistory: false);
                    },
                    icon: const Icon(LucideIcons.code, size: 13),
                    label: const Text('Copy DOT'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: DocInk.of(context).text,
                        side: BorderSide(color: DocInk.of(context).border),
                        textStyle: GoogleFonts.plusJakartaSans(fontSize: 10.5)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _result!.toTikz()));
                      AppSnackbar.showTop('Copied', 'LaTeX TikZ copied',
                          logHistory: false);
                    },
                    icon: const Icon(LucideIcons.fileCode, size: 13),
                    label: const Text('Copy TikZ'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: DocInk.of(context).text,
                        side: BorderSide(color: DocInk.of(context).border),
                        textStyle: GoogleFonts.plusJakartaSans(fontSize: 10.5)),
                  ),
                ],
              ),
            ],
            if (_run != null) ...[
              const SizedBox(height: 14),
              _label('SIMULATION'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DocInk.of(context).panel,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _run!.accepted ? DocInk.of(context).green : DocInk.of(context).red,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _run!.accepted ? 'ACCEPTED' : 'REJECTED',
                      style: GoogleFonts.firaCode(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _run!.accepted ? DocInk.of(context).green : DocInk.of(context).red,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < _run!.trace.length; i++)
                      DocHint(
                        '${i == 0 ? "start" : "read ${_input.text[i - 1]}"} → {${_run!.trace[i]}}',
                        color: i == _run!.trace.length - 1
                            ? DocInk.of(context).text
                            : DocInk.of(context).muted,
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );

  Widget _label(String s) => Text(
        s,
        style: GoogleFonts.plusJakartaSans(
            fontSize: 10.5,
            letterSpacing: 1.2,
            color: DocInk.of(context).cyan,
            fontWeight: FontWeight.w700),
      );

  Widget _inputCard() {
    switch (_mode) {
      case _Mode.regex:
        return Column(
          children: [
            _field('Regular expression', _regex),
            const SizedBox(height: 8),
            _field('Alphabet (comma separated)', _alphabet),
          ],
        );
      case _Mode.test:
        return _field('Input string', _input);
      default:
        return DocHint(
            'Edit the transition table below, then press ${_mode == _Mode.nfaToDfa ? "Convert to DFA" : "Minimize"}. Format: q0,0 -> q1');
    }
  }

  Widget _field(String label, TextEditingController c) => TextField(
        controller: c,
        style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: DocInk.of(context).green),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.plusJakartaSans(fontSize: 10.5, color: DocInk.of(context).muted),
          filled: true,
          fillColor: DocInk.of(context).panel,
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: DocInk.of(context).border)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: DocInk.of(context).green)),
        ),
      );

  double _graphWidth(Automaton a) {
    final l = AutomataEngine.layout(a);
    return l.values.map((p) => p.x).reduce((x, y) => x > y ? x : y) + 130;
  }

  double _graphHeight(Automaton a) {
    final l = AutomataEngine.layout(a);
    final ys = l.values.map((p) => p.y).toList();
    final min = ys.reduce((x, y) => x < y ? x : y);
    final max = ys.reduce((x, y) => x > y ? x : y);
    return max - min + 170;
  }
}

class _GraphPainter extends CustomPainter {
  final Automaton a;
  final DocInk ink;
  _GraphPainter(this.a, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final layout = AutomataEngine.layout(a);
    final minY = layout.values.map((p) => p.y).reduce((x, y) => x < y ? x : y);
    final off = 90.0 - minY;
    Offset pos(String s) {
      final p = layout[s]!;
      return ui.Offset(p.x, p.y + off);
    }

    const r = 24.0;
    // Transitions first, behind the circles.
    for (final from in a.states) {
      final labels = <String, List<String>>{};
      for (final e in a.transitions[from]?.entries ??
          <MapEntry<String, Set<String>>>[]) {
        for (final t in e.value) {
          final key = t == from ? 'self:$t' : '$from->$t';
          (labels[key] ??= <String>[]).add(e.key == '\u0000' ? 'ε' : e.key);
        }
      }
      for (final entry in labels.entries) {
        final target =
            entry.key.startsWith('self:') ? from : entry.key.split('->').last;
        final p0 = pos(from);
        final p1 = pos(target);
        final paint = ui.Paint()
          ..color = ink.cyan
          ..strokeWidth = 1.6
          ..style = ui.PaintingStyle.stroke;
        if (target == from) {
          canvas.drawArc(
              Rect.fromCircle(center: p0 + const ui.Offset(0, -34), radius: 22),
              -0.4,
              5.2,
              false,
              paint);
          _label(canvas, entry.value.join('/'), p0 + const ui.Offset(34, -48));
        } else {
          final d = p1 - p0;
          final len = d.distance;
          if (len == 0) continue;
          final unit = d / len;
          final start = p0 + unit * r;
          final end = p1 - unit * (r + 7);
          canvas.drawLine(start, end, paint);
          final arrow = ui.Paint()
            ..color = ink.cyan
            ..style = ui.PaintingStyle.fill;
          final path = ui.Path()
            ..moveTo(end.dx, end.dy)
            ..lineTo(end.dx - unit.dx * 9 - unit.dy * 5,
                end.dy - unit.dy * 9 + unit.dx * 5)
            ..lineTo(end.dx - unit.dx * 9 + unit.dy * 5,
                end.dy - unit.dy * 9 - unit.dx * 5)
            ..close();
          canvas.drawPath(path, arrow);
          _label(canvas, entry.value.join('/'),
              ui.Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2 - 10));
        }
      }
    }
    // Start arrow.
    final start = pos(a.start);
    canvas.drawLine(
        ui.Offset(start.dx - 62, start.dy),
        ui.Offset(start.dx - r - 3, start.dy),
        ui.Paint()
          ..color = ink.green
          ..strokeWidth = 2);
    _label(canvas, 'start', ui.Offset(start.dx - 62, start.dy - 14),
        color: ink.green);
    // States.
    for (final s in a.states) {
      final p = pos(s);
      final accept = a.accepting.contains(s);
      canvas.drawCircle(
          p,
          r,
          ui.Paint()
            ..color = ink.raised
            ..style = ui.PaintingStyle.fill);
      canvas.drawCircle(
          p,
          r,
          ui.Paint()
            ..color = accept ? ink.green : ink.text
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 2);
      if (accept) {
        canvas.drawCircle(
            p,
            r - 4,
            ui.Paint()
              ..color = ink.green
              ..style = ui.PaintingStyle.stroke
              ..strokeWidth = 1.4);
      }
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
              color: ink.text, fontSize: 12, fontFamily: 'monospace'),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 2 * r);
      tp.paint(canvas, ui.Offset(p.dx - tp.width / 2, p.dy - tp.height / 2));
    }
  }

  void _label(Canvas canvas, String text, ui.Offset p,
      {Color? color}) {
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style:
              TextStyle(
                  color: color ?? ink.yellow,
                  fontSize: 11,
                  fontFamily: 'monospace')),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, p);
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) =>
      old.a != a || old.ink != ink;
}
