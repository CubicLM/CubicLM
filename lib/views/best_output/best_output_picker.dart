import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/best_output_controller.dart';
import '../../controllers/cloud_model_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../utils/best_output_engine.dart';
import '../../widgets/app_ui.dart';

/// Bottom-sheet picker for council participants or the backup (helper) model.
///
/// Only configured cloud providers with known models are listed (Best Artificial Output
/// makes many peer-review calls, which cloud models handle best).
Future<void> showBestOutputPicker(
  BuildContext context, {
  required BestOutputController c,
  required bool forHelper,
}) {
  return showAppBottomSheet<void>(
    context,
    builder: (ctx) => _BestOutputPickerSheet(c: c, forHelper: forHelper),
  );
}

class _BestOutputPickerSheet extends StatefulWidget {
  final BestOutputController c;
  final bool forHelper;

  const _BestOutputPickerSheet({required this.c, required this.forHelper});

  @override
  State<_BestOutputPickerSheet> createState() =>
      _BestOutputPickerSheetState();
}

class _BestOutputPickerSheetState extends State<_BestOutputPickerSheet> {
  final _search = TextEditingController();
  bool _freeOnly = false;
  String _providerFilter = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _freeOf(String provider, String model) {
    try {
      return Get.find<CloudModelController>().isFreeModel(provider, model);
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final forHelper = widget.forHelper;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;
    final screenH = MediaQuery.sizeOf(context).height;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SizedBox(
        height: screenH * 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          forHelper
                              ? 'Pick a backup model'
                              : 'Pick council models',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          forHelper
                              ? 'If a council model errors, this helper takes over its work and continues.'
                              : 'Choose ${BestOutputController.minParticipants}–${BestOutputController.maxParticipants} models. Every model reads and rates every other.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            height: 1.35,
                            color: Theme.of(context).hintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (forHelper)
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(LucideIcons.x, size: 20),
                    )
                  else
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Done'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: GoogleFonts.plusJakartaSans(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Search models or providers…',
                  isDense: true,
                  prefixIcon: const Icon(LucideIcons.search, size: 17),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 10),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Obx(() {
                final groups = c.pickableModels();
                final q = _search.text.trim().toLowerCase();
                final activeProvider = groups.containsKey(_providerFilter)
                    ? _providerFilter
                    : '';

                bool matches(String pid, String m) {
                  final pName = c.providerName(pid).toLowerCase();
                  if (activeProvider.isNotEmpty && activeProvider != pid) {
                    return false;
                  }
                  if (q.isNotEmpty &&
                      !m.toLowerCase().contains(q) &&
                      !pid.toLowerCase().contains(q) &&
                      !pName.contains(q) &&
                      !councilBaseName(pid, m).toLowerCase().contains(q) &&
                      !prettifyModelName(m).toLowerCase().contains(q)) {
                    return false;
                  }
                  if (_freeOnly && !_freeOf(pid, m)) return false;
                  return true;
                }

                final entries = <({String provider, String? model})>[];
                groups.forEach((pid, list) {
                  var headerAdded = false;
                  for (final m in list) {
                    if (!matches(pid, m)) continue;
                    if (!headerAdded) {
                      entries.add((provider: pid, model: null));
                      headerAdded = true;
                    }
                    entries.add((provider: pid, model: m));
                  }
                });
                final count =
                    entries.where((e) => e.model != null).length;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (groups.isNotEmpty)
                      SizedBox(
                        height: 34,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  'All',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                selected: activeProvider.isEmpty,
                                selectedColor:
                                    Dt.accent.withValues(alpha: 0.2),
                                onSelected: (_) => setState(
                                    () => _providerFilter = ''),
                              ),
                            ),
                            for (final pid in groups.keys)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(
                                    c.providerName(pid),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  selected: activeProvider == pid,
                                  selectedColor:
                                      Dt.accent.withValues(alpha: 0.2),
                                  onSelected: (_) => setState(() =>
                                      _providerFilter =
                                          activeProvider == pid
                                              ? ''
                                              : pid),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: Text(
                              'FREE',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            selected: _freeOnly,
                            selectedColor:
                                AppColors.success.withValues(alpha: 0.2),
                            onSelected: (_) =>
                                setState(() => _freeOnly = !_freeOnly),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$count model${count == 1 ? '' : 's'}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: Theme.of(context).hintColor,
                            ),
                          ),
                          const Spacer(),
                          if (!forHelper)
                            Text(
                              '${c.picks.length}/${BestOutputController.maxParticipants} selected',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Dt.accent,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: groups.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(LucideIcons.cloudOff,
                                        size: 30,
                                        color: Theme.of(context).hintColor),
                                    const SizedBox(height: 10),
                                    Text(
                                      'No configured provider has models yet.\nAdd an API key in Explore → Online first.',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        height: 1.5,
                                        color: Theme.of(context).hintColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 4, 20, 24),
                              itemCount: entries.length,
                              itemBuilder: (context, index) {
                                final entry = entries[index];
                                final model = entry.model;
                                if (model == null) {
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                        top: 12, bottom: 2),
                                    child: Text(
                                      c.providerName(entry.provider),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  );
                                }
                                final tile = forHelper
                                    ? _helperTile(
                                        c, entry.provider, model)
                                    : _councilTile(
                                        c, entry.provider, model);
                                return KeyedSubtree(
                                  key: ValueKey(
                                      '${entry.provider}::$model'),
                                  child: tile,
                                );
                              },
                            ),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _freeBadge() {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        'FREE',
        style: GoogleFonts.plusJakartaSans(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          color: AppColors.success,
        ),
      ),
    );
  }

  Widget _helperTile(BestOutputController c, String pid, String m) {
    final picked = c.isPicked(pid, m);
    final selected = c.isHelper(pid, m);
    final speaksAs = councilBaseName(pid, m);
    return ListTile(
      dense: true,
      enabled: !picked,
      contentPadding: const EdgeInsets.symmetric(horizontal: 2),
      visualDensity: const VisualDensity(vertical: -2),
      title: Row(
        children: [
          Expanded(
            child: Text(
              m,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_freeOf(pid, m)) _freeBadge(),
        ],
      ),
      subtitle: Text(
        picked
            ? 'Already in the council'
            : 'Speaks as $speaksAs${selected ? ' · selected backup' : ''}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 11,
          color: picked
              ? AppColors.warning
              : (selected ? Dt.accent : Theme.of(context).hintColor),
        ),
      ),
      trailing: selected
          ? const Icon(LucideIcons.checkCircle2, size: 20, color: Dt.accent)
          : Icon(
              picked ? LucideIcons.lock : LucideIcons.shieldCheck,
              size: 18,
              color: picked
                  ? AppColors.warning
                  : Theme.of(context).hintColor,
            ),
      onTap: picked
          ? null
          : () {
              c.setHelper(BestOutputPick(provider: pid, model: m));
              Navigator.pop(context);
            },
    );
  }

  Widget _councilTile(BestOutputController c, String pid, String m) {
    final picked = c.isPicked(pid, m);
    final isBackup = c.isHelper(pid, m);
    final speaksAs = councilBaseName(pid, m);
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 2),
      visualDensity: const VisualDensity(vertical: -2),
      title: Row(
        children: [
          Expanded(
            child: Text(
              m,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_freeOf(pid, m)) _freeBadge(),
          if (isBackup)
            Container(
              margin: const EdgeInsets.only(left: 6),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                'BACKUP',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  color: Dt.accent,
                ),
              ),
            ),
        ],
      ),
      subtitle: Text(
        isBackup
            ? 'Set as backup helper — already in the council'
            : 'Speaks as $speaksAs',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 11,
          color: isBackup ? Dt.accent : Theme.of(context).hintColor,
        ),
      ),
      trailing: Checkbox(
        value: picked,
        activeColor: Dt.accent,
        onChanged: isBackup ? null : (_) => c.togglePick(pid, m),
      ),
      onTap: isBackup
          ? () {
              Get.snackbar(
                'This model is the backup',
                'Remove it as backup first, or choose another helper.',
                snackPosition: SnackPosition.BOTTOM,
                duration: const Duration(seconds: 2),
              );
            }
          : () => c.togglePick(pid, m),
    );
  }
}
