part of 'explore_dashboard.dart';

/// Downloaded-models framed box with search, shown under Active
/// Intelligence on the Dashboard. Fixed height with its own scroll so the
/// page keeps moving.
class _DownloadedFrame extends StatefulWidget {
  const _DownloadedFrame();

  @override
  State<_DownloadedFrame> createState() => _DownloadedFrameState();
}

class _DownloadedFrameState extends State<_DownloadedFrame> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).primaryColor.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(LucideIcons.download,
                size: 15, color: Theme.of(context).primaryColor),
            const SizedBox(width: 8),
            Expanded(
              child: Obx(() {
                var n = 0;
                try {
                  n = Get.find<ModelController>().downloadedCount;
                } catch (_) {}
                return Text('Downloaded models ($n)',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13, fontWeight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis);
              }),
            ),
          ]),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search downloaded models…',
                    prefixIcon:
                        const Icon(LucideIcons.search, size: 17),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon:
                                const Icon(LucideIcons.x, size: 16),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          ),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Empty-state Import/URL actions live here once the list
              // is non-empty (empty state owns them when it shows).
              Obx(() {
                bool busy = false;
                try {
                  busy =
                      Get.find<ModelController>().isImporting.value;
                } catch (_) {}
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: Theme.of(context)
                                .dividerColor
                                .withValues(alpha: 0.8)),
                      ),
                      child: IconButton(
                        tooltip: 'Import from storage',
                        onPressed: busy
                            ? null
                            : () {
                                try {
                                  Get.find<ModelController>()
                                      .importModelFromStorage();
                                } catch (_) {}
                              },
                        icon: const Icon(
                          Icons.file_upload_outlined,
                          size: 20,
                          color: Dt.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: Theme.of(context)
                                .dividerColor
                                .withValues(alpha: 0.8)),
                      ),
                      child: IconButton(
                        tooltip: 'model_add_url_title'.tr,
                        onPressed: () {
                          try {
                            showAddModelUrlDialog(context,
                                Get.find<ModelController>());
                          } catch (_) {}
                        },
                        icon: const Icon(
                          LucideIcons.link,
                          size: 20,
                          color: Dt.accent,
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 300,
            child: Obx(() {
              List<AiModel> items = const [];
              try {
                final mc = Get.find<ModelController>();
                items = mc.displayedModels
                    .where((m) => mc.isDownloaded(m.filename))
                    .where((m) =>
                        _query.isEmpty ||
                        m.name.toLowerCase().contains(_query) ||
                        m.filename.toLowerCase().contains(_query))
                    .toList();
              } catch (_) {}
              if (items.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.download,
                          size: 36,
                          color: Theme.of(context)
                              .hintColor
                              .withValues(alpha: 0.6)),
                      const SizedBox(height: 10),
                      Text(
                        _query.isEmpty
                            ? 'No models downloaded yet.'
                            : 'No match for “$_query”.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).hintColor),
                      ),
                      if (_query.isEmpty) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () {
                            try {
                              Get.find<ModelController>()
                                  .modelScope
                                  .value = 'local';
                            } catch (_) {}
                          },
                          icon: const Icon(LucideIcons.download, size: 17),
                          label: Text('Download models',
                              style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w700)),
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () {
                                try {
                                  Get.find<ModelController>()
                                      .importModelFromStorage();
                                } catch (_) {}
                              },
                              icon: const Icon(
                                  Icons.file_upload_outlined,
                                  size: 16),
                              label: Text('Import from storage',
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Theme.of(context)
                                    .colorScheme
                                    .onSurface,
                                side: BorderSide(
                                    color: Theme.of(context)
                                        .dividerColor
                                        .withValues(alpha: 0.8)),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(12)),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                try {
                                  showAddModelUrlDialog(
                                      context,
                                      Get.find<ModelController>());
                                } catch (_) {}
                              },
                              icon: const Icon(LucideIcons.link,
                                  size: 16),
                              label: Text('Add model URL',
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Theme.of(context)
                                    .colorScheme
                                    .onSurface,
                                side: BorderSide(
                                    color: Theme.of(context)
                                        .dividerColor
                                        .withValues(alpha: 0.8)),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(12)),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              }
              return ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) =>
                    buildModelCard(context, items[i], index: i),
              );
            }),
          ),
        ],
      ),
    );
  }
}

