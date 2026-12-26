part of '../text_processing_toolkit_view.dart';

// ── Scientific calculator ────────────────────────────────────────────────

class TptSciCalcScreen extends StatefulWidget {
  const TptSciCalcScreen({super.key});

  @override
  State<TptSciCalcScreen> createState() => _TptSciCalcScreenState();
}

class _TptSciCalcScreenState extends State<TptSciCalcScreen> {
  String _expr = '';
  String _result = '';
  bool _deg = false;
  final List<String> _history = [];

  void _press(String token) {
    setState(() {
      _result = '';
      if (token == '⌫') {
        if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
      } else if (token == 'C') {
        _expr = '';
        _result = '';
      } else if (token == '±') {
        if (_expr.startsWith('-')) {
          _expr = _expr.substring(1);
        } else if (_expr.isNotEmpty) {
          _expr = '-$_expr';
        }
      } else {
        _expr += token;
      }
    });
  }

  Future<void> _equals() async {
    if (_expr.trim().isEmpty) return;
    final result = await TextProcessingToolkitService.run('sci-calc', {
      'input': _expr,
      'angleMode': _deg ? 'deg' : 'rad',
    });
    if (!mounted) return;
    final value = result.meta['value'];
    setState(() {
      _result = result.error ?? (value != null ? value.toString() : result.output);
      if (result.ok) {
        _history.insert(0, '$_expr = $_result');
        if (_history.length > 20) _history.removeLast();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const buttons = [
      'sin(', 'cos(', 'tan(', 'π', '⌫',
      'asin(', 'acos(', 'atan(', 'e', 'C',
      'ln(', 'log10(', 'sqrt(', '^', '%',
      '7', '8', '9', '/', '(',
      '4', '5', '6', '*', ')',
      '1', '2', '3', '-', '!',
      '0', '.', 'exp(', '+', '=',
    ];
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: tptHeader(context, 'Scientific Calculator', 'Expression evaluator'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Dt.cardDark : Dt.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Dt.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _expr.isEmpty ? '0' : _expr,
                  style: appFont(fontSize: 24, fontWeight: FontWeight.w700),
                  textAlign: TextAlign.end,
                ),
                const SizedBox(height: 4),
                Text(
                  _result.isEmpty ? (_deg ? 'DEG mode' : 'RAD mode') : '= $_result',
                  style: appFont(fontSize: 16, color: Dt.accent, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.end,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ChoiceChip(
                label: Text('RAD', style: appFont(fontSize: 12)),
                selected: !_deg,
                showCheckmark: false,
                onSelected: (_) => setState(() => _deg = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('DEG', style: appFont(fontSize: 12)),
                selected: _deg,
                showCheckmark: false,
                onSelected: (_) => setState(() => _deg = true),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed:
                    _expr.isEmpty ? null : () => tptCopy(context, _expr, 'Expression'),
                icon: const Icon(LucideIcons.copy, size: 15),
                label: const Text('Copy'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.25,
            ),
            itemCount: buttons.length,
            itemBuilder: (context, i) {
              final token = buttons[i];
              final isEquals = token == '=';
              final isUtility = ['C', '⌫', 'sin(', 'cos(', 'tan(', 'asin(', 'acos(', 'atan(', 'ln(', 'log10(', 'sqrt(', 'exp('].contains(token);
              return ElevatedButton(
                onPressed: isEquals ? _equals : () => _press(token),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isEquals
                      ? Dt.accent
                      : (isUtility
                          ? Dt.accentMuted
                          : (isDark ? Dt.cardDark : Dt.card)),
                  foregroundColor: isEquals
                      ? Colors.white
                      : (isUtility ? Dt.accent : Dt.textPrimary),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: Dt.hairline),
                  ),
                  textStyle: appFont(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                child: Text(token, style: appFont(fontWeight: FontWeight.w700, fontSize: 14)),
              );
            },
          ),
          if (_history.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('HISTORY',
                style: appFont(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: Dt.textSecondary)),
            const SizedBox(height: 8),
            for (final h in _history.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(h, style: appFont(fontSize: 13, color: Dt.textSecondary)),
              ),
          ],
        ],
      ),
    );
  }
}
