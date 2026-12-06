import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/slide_deck_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../utils/lucide_catalog.dart';
import '../../utils/slide_deck.dart';
import '../../utils/slide_design.dart';
import 'slide_painters.dart';
import 'slide_present_view.dart';

/// Slide edit + AI refine dialogs.
/// Extracted from views/slide_deck_view.dart.

SlideDeckController get _c => Get.find<SlideDeckController>();

// ── Manual edit dialog ──

void showEditDialog(BuildContext context, bool isDark, int index, Slide s) {
  final titleCtrl = TextEditingController(text: s.title);
  final subtitleCtrl = TextEditingController(text: s.subtitle);
  final authorCtrl = TextEditingController(text: s.quoteAuthor);
  // Layouts render from structured fields (stats/steps/tableData), so the
  // editor must start from THOSE — editing plain points used to be a no-op
  // on stats/timeline/table slides.
  final initialPoints = switch (s.layout) {
    'stats' || 'bignumber' when s.stats.isNotEmpty =>
      s.stats.map((e) => '${e['value']}: ${e['label']}').join('\n'),
    'timeline' || 'process' when s.steps.isNotEmpty =>
      s.steps.map((e) => '${e['label']}: ${e['sub']}').join('\n'),
    'table' when s.tableData.isNotEmpty =>
      s.tableData.map((r) => r.join(', ')).join('\n'),
    'comparison' when s.columns.isNotEmpty =>
      s.columns.expand((c) => c).map((p) => '- $p').join('\n'),
    'faq' when s.steps.isNotEmpty =>
      s.steps.map((e) => '${e['label']} ${e['sub']}').join('\n'),
    'pricing' when s.tableData.isNotEmpty =>
      s.tableData.map((r) => r.join(', ')).join('\n'),
    'team' when s.steps.isNotEmpty =>
      s.steps.map((e) => '${e['label']}: ${e['sub']}').join('\n'),
    _ => s.points.map((p) => '- $p').join('\n'),
  };
  final pointsCtrl = TextEditingController(text: initialPoints);
  final imgCtrl = TextEditingController(text: s.imagePrompt);
  final notesCtrl = TextEditingController(text: s.notes);
  final speakerCtrl = TextEditingController(text: s.speakerNotes);
  var layout = s.layout;
  var chartType = s.chartData['type']?.toString() ?? 'bar';
  final chartItemsCtrl = TextEditingController(
      text: s.chartData['items'] is List
          ? (s.chartData['items'] as List)
              .map((e) => '${e['label']}: ${e['value']}')
              .join('\n')
          : '');
  showDialog(
    context: context,
    builder: (dlgCtx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        backgroundColor: isDark ? AppColors.surface : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Edit slide ${index + 1}',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: titleCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  const InputDecoration(labelText: 'Title', isDense: true),
            ),
            const SizedBox(height: 10),
            if (layout == 'cover') ...[
              TextField(
                controller: subtitleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration:
                    const InputDecoration(labelText: 'Subtitle', isDense: true),
              ),
              const SizedBox(height: 10),
            ],
            if (layout == 'section') ...[
              TextField(
                controller: subtitleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'Section description', isDense: true),
              ),
              const SizedBox(height: 10),
            ],
            if (layout == 'quote') ...[
              TextField(
                controller: authorCtrl,
                decoration: const InputDecoration(
                    labelText: 'Quote Author / Source', isDense: true),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: pointsCtrl,
              maxLines: 6,
              decoration: InputDecoration(
                  labelText: switch (layout) {
                    'comparison' => 'Points (first half vs second half)',
                    'timeline' || 'process' =>
                      'Steps (one per line: Label: detail)',
                    'stats' || 'bignumber' =>
                      'Statistics (one per line: Value: Label)',
                    'table' =>
                      'Table rows (comma-separated; first row = header)',
                    'pricing' =>
                      'Plans (comma-separated: names row, prices row, features)',
                    'faq' => 'Q&A pairs (Question? Answer, one per line)',
                    'team' => 'Members (one per line: Name: Role — bio)',
                    _ => 'Points (one per line, - optional)',
                  },
                  alignLabelWithHint: true,
                  isDense: true),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: Slide.validLayouts.contains(layout)
                  ? layout
                  : 'bullets',
              items: const [
                DropdownMenuItem(
                    value: 'cover', child: Text('Cover (Title & Subtitle)')),
                DropdownMenuItem(value: 'section', child: Text('Section Divider')),
                DropdownMenuItem(
                    value: 'bullets', child: Text('Bullet Points')),
                DropdownMenuItem(value: 'icongrid', child: Text('Icon Grid')),
                DropdownMenuItem(value: 'bignumber', child: Text('Big Number')),
                DropdownMenuItem(value: 'split', child: Text('Split (Text + Image)')),
                DropdownMenuItem(value: 'fullimage', child: Text('Full-Bleed Image')),
                DropdownMenuItem(
                    value: 'quote', child: Text('Quote / Key Insight')),
                DropdownMenuItem(value: 'stats', child: Text('Key Statistics')),
                DropdownMenuItem(
                    value: 'timeline', child: Text('Timeline')),
                DropdownMenuItem(value: 'process', child: Text('Process Steps')),
                DropdownMenuItem(
                    value: 'comparison', child: Text('Comparison (2 Columns)')),
                DropdownMenuItem(
                    value: 'summary', child: Text('Summary / Takeaways')),
                DropdownMenuItem(
                    value: 'chart', child: Text('Chart (Bar / Donut / Line)')),
                DropdownMenuItem(value: 'table', child: Text('Data Table')),
                DropdownMenuItem(
                    value: 'team', child: Text('Team / Profile Grid')),
                DropdownMenuItem(
                    value: 'pricing', child: Text('Pricing Plans')),
                DropdownMenuItem(value: 'faq', child: Text('FAQ / Q&A')),
                DropdownMenuItem(
                    value: 'showcase', child: Text('Product Showcase')),
              ],
              onChanged: (v) {
                if (v != null) setDlg(() => layout = v);
              },
              decoration:
                  const InputDecoration(labelText: 'Layout', isDense: true),
            ),
            if (layout == 'chart') ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: ['bar', 'donut', 'line'].contains(chartType)
                    ? chartType
                    : 'bar',
                items: const [
                  DropdownMenuItem(value: 'bar', child: Text('Bar Chart')),
                  DropdownMenuItem(value: 'donut', child: Text('Donut Chart')),
                  DropdownMenuItem(value: 'line', child: Text('Line Chart')),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => chartType = v);
                },
                decoration: const InputDecoration(
                    labelText: 'Chart type', isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: chartItemsCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                    labelText: 'Data (one per line: Label: Value)',
                    hintText: 'Revenue: 12\nProfit: 5\nCost: 3',
                    alignLabelWithHint: true,
                    isDense: true),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: imgCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                  labelText: 'Image prompt (reserves the box)',
                  alignLabelWithHint: true,
                  isDense: true),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                  labelText: 'Speaker notes',
                  alignLabelWithHint: true,
                  isDense: true),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: speakerCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: 'Full Presenter Script',
                  alignLabelWithHint: true,
                  isDense: true),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Map<String, dynamic>? cd;
              if (layout == 'chart' && chartItemsCtrl.text.isNotEmpty) {
                cd = {
                  'type': chartType,
                  'items': chartItemsCtrl.text
                      .split('\n')
                      .where((l) => l.contains(':'))
                      .map((l) {
                    final parts = l.split(':');
                    return {
                      'label': parts[0].trim(),
                      'value': parts.sublist(1).join(':').trim(),
                    };
                  }).toList(),
                };
              }
              s.speakerNotes = speakerCtrl.text.trim();
              _c.applyEdit(index,
                  title: titleCtrl.text,
                  subtitle: subtitleCtrl.text,
                  quoteAuthor: authorCtrl.text,
                  pointsText: pointsCtrl.text,
                  imagePrompt: imgCtrl.text,
                  notes: notesCtrl.text,
                  layout: layout,
                  chartData: cd);
              if (layout == 'pricing') {
                // Pricing renders from columns; transpose the edited
                // CSV rows (row 0 = plan names, row 1 = prices) into them.
                final rows = pointsCtrl.text
                    .split('\n')
                    .map((l) => l.split(',').map((c) => c.trim()).toList())
                    .where((r) => r.isNotEmpty)
                    .toList();
                if (rows.isNotEmpty) {
                  s.tableData = rows;
                  s.columnsHeading = rows.first;
                  s.columns = [
                    for (var c = 0; c < rows.first.length; c++)
                      [
                        for (var r = 1; r < rows.length; r++)
                          c < rows[r].length ? rows[r][c] : '',
                      ],
                  ];
                  _c.slides.refresh();
                }
              }
              Navigator.pop(dlgCtx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

/// AI refine dialog: user types a natural-language instruction, AI
/// rewrites that single slide to match while keeping deck context.
void showRefineDialog(BuildContext context, bool isDark, int index) {
  final ctrl = TextEditingController();
  final isLoading = ValueNotifier<bool>(false);
  showDialog(
    context: context,
    builder: (dlgCtx) => ValueListenableBuilder<bool>(
      valueListenable: isLoading,
      builder: (ctx, loading, _) => AlertDialog(
        backgroundColor: isDark ? AppColors.surface : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Refine slide ${index + 1}',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
        content: loading
            ? const SizedBox(
                height: 48, child: Center(child: CircularProgressIndicator()))
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // One-tap copilot actions (Gamma inline AI editing).
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (label, instruction) in const [
                        ('Shorten', 'Shorten the text significantly. Keep key facts and numbers.'),
                        ('Elaborate', 'Elaborate with concrete details, examples and numbers.'),
                        ('Make punchier', 'Make the wording punchier and more persuasive.'),
                        ('Fix grammar', 'Fix grammar and spelling only. Change nothing else.'),
                        ('To Bangla', 'Translate into Bangla. Keep JSON structure and layout.'),
                        ('To English', 'Translate into English. Keep JSON structure and layout.'),
                      ])
                        ActionChip(
                          label: Text(label),
                          onPressed: () {
                            isLoading.value = true;
                            final nav = Navigator.of(dlgCtx);
                            _c.refineSlide(index, instruction).whenComplete(() {
                              if (nav.mounted) nav.pop();
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                controller: ctrl,
                maxLines: 3,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText:
                      'e.g. "make it more data-driven" or "add a comparison chart"',
                  hintStyle: GoogleFonts.plusJakartaSans(
                      fontSize: 13, color: Dt.textPlaceholder),
                  isDense: true,
                ),
                  ),
                ],
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(LucideIcons.sparkles, size: 16),
            label: const Text('Refine'),
            style: FilledButton.styleFrom(backgroundColor: Dt.accent),
            onPressed: loading
                ? null
                : () {
                    final instruction = ctrl.text.trim();
                    if (instruction.isEmpty) return;
                    isLoading.value = true;
                    final nav = Navigator.of(dlgCtx);
                    _c.refineSlide(index, instruction).whenComplete(() {
                      if (nav.mounted) nav.pop();
                    });
                  },
          ),
        ],
      ),
    ),
  );
}

// ── Icon & shape picker (live search over the full Lucide catalog) ──

void showIconShapePicker(
    BuildContext context, bool isDark, int index, Slide s) {
  var tab = 'icons';
  var pointIdx = 0;
  var query = '';
  var shapeColor = '#d97757';
  final searchCtrl = TextEditingController();
  List<Map<String, dynamic>> shapeWidgets() =>
      s.widgets.where((w) => w['type'] == 'shape').toList();

  Color parseHex(String hex) =>
      Color(0xFF000000 | (int.tryParse(hex.replaceAll('#', ''), radix: 16) ?? 0xd97757));

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final filtered = query.isEmpty
            ? kLucideIconNames.take(240).toList()
            : kLucideIconNames
                .where((n) => n.contains(query.toLowerCase()))
                .take(240)
                .toList();
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(children: [
                  Text('Icons & Shapes',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(LucideIcons.x, size: 18)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                        value: 'icons',
                        icon: Icon(LucideIcons.search, size: 15),
                        label: Text('Icons')),
                    ButtonSegment(
                        value: 'shapes',
                        icon: Icon(LucideIcons.shapes, size: 15),
                        label: Text('Shapes')),
                  ],
                  selected: {tab},
                  onSelectionChanged: (v) => setSheet(() => tab = v.first),
                ),
              ),
              const SizedBox(height: 10),
              if (tab == 'icons') ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: searchCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Search ${1191} icons…',
                      prefixIcon: Icon(LucideIcons.search, size: 16),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setSheet(() => query = v.trim()),
                  ),
                ),
                const SizedBox(height: 8),
                if (s.points.isNotEmpty)
                  SizedBox(
                    height: 32,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (var i = 0; i < s.points.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text('Point ${i + 1}'),
                              selected: pointIdx == i,
                              onSelected: (_) =>
                                  setSheet(() => pointIdx = i),
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Text('No icons match “$query”',
                              style: GoogleFonts.plusJakartaSans(
                                  color: Dt.textSecondary)))
                      : GridView.builder(
                          padding: const EdgeInsets.all(12),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 6,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 0.78,
                          ),
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final name = filtered[i];
                            final icon =
                                lucideIconByName(name) ?? LucideIcons.circle;
                            final active = s.icons != null &&
                                pointIdx < s.icons!.length &&
                                s.icons![pointIdx] == name;
                            return InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                final icons = List<String>.from(s.icons ?? []);
                                while (icons.length <= pointIdx) {
                                  icons.add('');
                                }
                                icons[pointIdx] = name;
                                s.icons = icons;
                                _c.slides.refresh();
                                setSheet(() {});
                              },
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(icon,
                                      size: 22,
                                      color: active
                                          ? Dt.accent
                                          : Dt.textPrimary),
                                  const SizedBox(height: 3),
                                  Text(name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.firaCode(
                                          fontSize: 8,
                                          color: active
                                              ? Dt.accent
                                              : Dt.textSecondary)),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(children: [
                    Expanded(
                      child: TextButton.icon(
                        icon: const Icon(LucideIcons.sparkles, size: 15),
                        label: const Text('Smart-match all points'),
                        onPressed: s.points.isEmpty
                            ? null
                            : () {
                                s.icons = [
                                  for (var i = 0; i < s.points.length; i++)
                                    SlideDesignPass.iconForPoint(
                                        s.points[i], i),
                                ];
                                _c.slides.refresh();
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('Icons matched to content')));
                              },
                      ),
                    ),
                    Text('${filtered.length} shown',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11, color: Dt.textSecondary)),
                  ]),
                ),
              ] else ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final hex in const [
                          '#d97757', '#4ade80', '#60a5fa', '#a78bfa',
                          '#eab308', '#f472b6', '#f2f0ea', '#1c1917',
                        ])
                          InkWell(
                            onTap: () => setSheet(() => shapeColor = hex),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: parseHex(hex),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: shapeColor == hex
                                      ? Dt.accent
                                      : Dt.hairline,
                                  width: shapeColor == hex ? 2.5 : 1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final kind in kSlideShapeKinds)
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          s.widgets.add({
                            'type': 'shape',
                            'kind': kind,
                            'color': shapeColor,
                          });
                          _c.slides.refresh();
                          setSheet(() {});
                        },
                        child: Column(
                          children: [
                            ShapeBadge(
                                kind: kind,
                                color: parseHex(shapeColor),
                                size: 34),
                            const SizedBox(height: 4),
                            Text(kind,
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10.5,
                                    color: Dt.textSecondary)),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: shapeWidgets().isEmpty
                      ? Center(
                          child: Text('No shapes on this slide yet',
                              style: GoogleFonts.plusJakartaSans(
                                  color: Dt.textSecondary)))
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: shapeWidgets().length,
                          itemBuilder: (_, i) {
                            final w = shapeWidgets()[i];
                            return ListTile(
                              dense: true,
                              leading: ShapeBadge(
                                kind: (w['kind'] ?? 'rect').toString(),
                                color: parseHex(
                                    (w['color'] ?? '#d97757').toString()),
                              ),
                              title: Text((w['kind'] ?? 'rect').toString()),
                              trailing: IconButton(
                                icon: const Icon(LucideIcons.trash2, size: 16),
                                onPressed: () {
                                  s.widgets.remove(w);
                                  _c.slides.refresh();
                                  setSheet(() {});
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

// ── Timeline animation panel ──────────────────────────────────────────

void showAnimationPanel(
    BuildContext context, bool isDark, int index, Slide s) {
  var titleAnim = s.titleAnim;
  var bodyAnim = s.bodyAnim;
  var imageAnim = s.imageAnim;
  var stagger = s.animStaggerMs.toDouble();

  Widget segRow(String label, String value, ValueChanged<String> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'none', label: Text('None')),
              ButtonSegment(value: 'fade', label: Text('Fade')),
              ButtonSegment(value: 'slideUp', label: Text('Slide Up')),
              ButtonSegment(value: 'zoom', label: Text('Zoom')),
            ],
            selected: {value},
            onSelectionChanged: (v) => onChanged(v.first),
            style: const ButtonStyle(
                visualDensity: VisualDensity.compact),
          ),
        ],
      ),
    );
  }

  showDialog(
    context: context,
    builder: (dlgCtx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: const Text('Slide Animation'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              segRow('Title', titleAnim,
                  (v) => setDlg(() => titleAnim = v)),
              segRow('Body', bodyAnim, (v) => setDlg(() => bodyAnim = v)),
              segRow('Image', imageAnim,
                  (v) => setDlg(() => imageAnim = v)),
              Text('Stagger: ${stagger.round()}ms between elements',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, fontWeight: FontWeight.w700)),
              Slider(
                value: stagger,
                min: 0,
                max: 600,
                divisions: 12,
                label: '${stagger.round()}ms',
                onChanged: (v) => setDlg(() => stagger = v),
              ),
              Text(
                'Animations play in Present mode. Free-layout slides animate per element; other layouts animate as one block (Body setting).',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5, color: Dt.textSecondary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              s.titleAnim = titleAnim;
              s.bodyAnim = bodyAnim;
              s.imageAnim = imageAnim;
              s.animStaggerMs = stagger.round();
              _c.slides.refresh();
              Navigator.pop(dlgCtx);
            },
            child: const Text('Save'),
          ),
          FilledButton.icon(
            icon: const Icon(LucideIcons.play, size: 15),
            label: const Text('Preview'),
            onPressed: () {
              s.titleAnim = titleAnim;
              s.bodyAnim = bodyAnim;
              s.imageAnim = imageAnim;
              s.animStaggerMs = stagger.round();
              _c.slides.refresh();
              Navigator.pop(dlgCtx);
              Get.to(() => SlidePresentView(
                    slides: _c.slides.toList(),
                    theme: _c.theme.value,
                    initialIndex: index,
                  ));
            },
          ),
        ],
      ),
    ),
  );
}
