part of 'battle_arena_view.dart';

extension _BattleBanner on _BattleArenaViewState {
  Widget _bestOutputBannerCard(BuildContext context, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  Dt.accent.withValues(alpha: 0.16),
                  const Color(0xFF8B5CF6).withValues(alpha: 0.10),
                ]
              : [
                  Dt.accent.withValues(alpha: 0.10),
                  const Color(0xFF8B5CF6).withValues(alpha: 0.05),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Dt.accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Dt.accent.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.sparkles, size: 18, color: Dt.accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Best Artificial Output Council',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Cross-model debate, peer review, voting & 100% consensus',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _bannerBadge(context, LucideIcons.messagesSquare, 'Peer Debate & Defense'),
              _bannerBadge(context, LucideIcons.vote, 'Score & Vote %'),
              _bannerBadge(context, LucideIcons.shieldCheck, 'Backup Failover'),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => Get.to(() => const BestOutputView()),
              icon: const Icon(LucideIcons.sparkles, size: 16),
              label: Text(
                'Launch Council Debate & Consensus',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: ElevatedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Dt.accent,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bannerBadge(BuildContext context, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10.5, color: Dt.accent),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ── Contenders ──

  Widget _contendersCard(BuildContext context, bool isDark) {
    return _card(isDark, [
      Row(children: [
        const Icon(LucideIcons.swords, size: 18, color: Dt.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Text('Contenders (${c.picks.length}/${BattleArenaController.maxContenders})',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 15, fontWeight: FontWeight.w800)),
        ),
        TextButton.icon(
          onPressed:
              c.running.value ? null : () => _showPicker(context, isDark),
          icon: const Icon(LucideIcons.plus, size: 16),
          label: const Text('Add models'),
        ),
      ]),
      if (c.picks.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Pick up to ${BattleArenaController.maxContenders} cloud models — same or different providers. Only providers with a saved API key are listed.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5, color: Theme.of(context).hintColor, height: 1.4),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in c.picks)
                Chip(
                  label: Text(
                      c.arenaTpsFor(p.provider, p.model) == null
                          ? p.label
                          : '${p.label} · ${c.arenaTpsFor(p.provider, p.model)!.toStringAsFixed(1)}t/s',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12, fontWeight: FontWeight.w700)),
                  deleteIcon: const Icon(Icons.close, size: 14),
                  onDeleted: c.running.value
                      ? null
                      : () => c.togglePick(p.provider, p.model),
                ),
            ],
          ),
        ),
    ]);
  }

  void _showPicker(BuildContext context, bool isDark) {
    final groups = c.pickableModels();
    final query = ValueNotifier('');
    final freeOnly = ValueNotifier(false);
    final providerFilter = ValueNotifier<String>('');
    CloudModelController cmc() => Get.find<CloudModelController>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, scrollCtrl) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(children: [
                Expanded(
                  child: Text('Pick fighters',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(sheetCtx),
                  child: const Text('Done'),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search models…',
                  isDense: true,
                  prefixIcon: Icon(LucideIcons.search, size: 18),
                ),
                onChanged: (v) => query.value = v.trim().toLowerCase(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: SizedBox(
                height: 34,
                child: ValueListenableBuilder<String>(
                  valueListenable: providerFilter,
                  builder: (_, active, __) => ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('All',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800)),
                          selected: active.isEmpty,
                          selectedColor:
                              Dt.accent.withValues(alpha: 0.2),
                          onSelected: (_) =>
                              providerFilter.value = '',
                        ),
                      ),
                      for (final pid in groups.keys)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(c.providerName(pid),
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800)),
                            selected: active == pid,
                            selectedColor:
                                Dt.accent.withValues(alpha: 0.2),
                            onSelected: (_) => providerFilter.value =
                                active == pid ? '' : pid,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: Row(children: [
                ValueListenableBuilder<bool>(
                  valueListenable: freeOnly,
                  builder: (_, on, __) => ChoiceChip(
                    label: Text('FREE',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11, fontWeight: FontWeight.w800)),
                    selected: on,
                    selectedColor:
                        AppColors.success.withValues(alpha: 0.2),
                    onSelected: (_) => freeOnly.value = !on,
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<String>(
                  valueListenable: query,
                  builder: (_, q, __) => ValueListenableBuilder<bool>(
                    valueListenable: freeOnly,
                    builder: (_, fo, __) =>
                        ValueListenableBuilder<String>(
                      valueListenable: providerFilter,
                      builder: (_, pf, __) {
                        var n = 0;
                        groups.forEach((pid, list) {
                          if (pf.isNotEmpty && pf != pid) return;
                          for (final m in list) {
                            if (q.isNotEmpty &&
                                !m.toLowerCase().contains(q) &&
                                !c
                                    .providerName(pid)
                                    .toLowerCase()
                                    .contains(q)) {
                              continue;
                            }
                            if (fo) {
                              try {
                                if (!cmc().isFreeModel(pid, m)) {
                                  continue;
                                }
                              } catch (_) {}
                            }
                            n++;
                          }
                        });
                        return Text('$n models',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: Theme.of(context).hintColor));
                      },
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: groups.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No configured provider has models yet.\nAdd an API key in Explore → Online first.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: Theme.of(context).hintColor,
                              height: 1.5),
                        ),
                      ),
                    )
                  : ValueListenableBuilder<String>(
                      valueListenable: query,
                      builder: (_, q, __) => ValueListenableBuilder<bool>(
                        valueListenable: freeOnly,
                        builder: (_, fo, __) =>
                            ValueListenableBuilder<String>(
                          valueListenable: providerFilter,
                          builder: (_, pf, __) => ListView(
                            controller: scrollCtrl,
                            padding:
                                const EdgeInsets.fromLTRB(20, 0, 20, 24),
                            children: [
                              if (c.loadedLocalName.isNotEmpty &&
                                  !fo &&
                                  pf.isEmpty &&
                                  (q.isEmpty ||
                                      'on-device'
                                          .contains(q) ||
                                      c.loadedLocalName
                                          .toLowerCase()
                                          .contains(q))) ...[
                              Padding(
                                padding: const EdgeInsets.only(
                                    top: 12, bottom: 4),
                                child: Text('ON-DEVICE (SEQUENTIAL ONLY)',
                                    style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6)),
                              ),
                              Obx(() => CheckboxListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(c.loadedLocalName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            GoogleFonts.plusJakartaSans(
                                                fontSize: 13)),
                                    value: c.isPicked(
                                        'local', c.loadedLocalName),
                                    activeColor: Dt.accent,
                                    onChanged: c.running.value
                                        ? null
                                        : (_) => c.togglePick(
                                            'local', c.loadedLocalName),
                                  )),
                            ],
                            for (final pid in groups.keys)
                              if (pf.isEmpty || pf == pid)
                                ..._pickerGroup(
                                    sheetCtx, pid, groups[pid]!, q, fo),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        );
  }

  List<Widget> _pickerGroup(BuildContext sheetCtx, String providerId,
      List<String> models, String q, bool freeOnly) {
    final name = c.providerName(providerId);
    bool freeOf(String m) {
      try {
        return Get.find<CloudModelController>().isFreeModel(providerId, m);
      } catch (_) {
        return false;
      }
    }

    final filtered = models.where((m) {
      if (q.isNotEmpty &&
          !m.toLowerCase().contains(q) &&
          !name.toLowerCase().contains(q)) {
        return false;
      }
      if (freeOnly && !freeOf(m)) return false;
      return true;
    }).toList();
    if (filtered.isEmpty) return [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Text(name,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6)),
      ),
      for (final m in filtered.take(60))
        Obx(() => CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Row(children: [
                Expanded(
                  child: Text(m,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(fontSize: 13)),
                ),
                if (freeOf(m))
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color:
                          AppColors.success.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('FREE',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: AppColors.success)),
                  ),
              ]),
              value: c.isPicked(providerId, m),
              activeColor: Dt.accent,
              onChanged: c.running.value
                  ? null
                  : (_) => c.togglePick(providerId, m),
            )),
    ];
  }

  // ── Prompt + fight ──

}
