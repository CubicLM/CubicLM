part of 'app_settings_view.dart';

extension AppSettingsTiles on AppSettingsView {
  Widget _appleGroupedCard(BuildContext context, bool isDark,
      {required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.02)
            : Dt.pillMuted.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Future<void> _pickLockTimeout(
      BuildContext context, SettingsController controller) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (dlgCtx) => SimpleDialog(
        title: const Text('Re-lock after'),
        children: [
          for (final m in SettingsController.lockTimeoutOptions)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dlgCtx, m),
              child: Text(m <= 0
                  ? 'Immediately'
                  : m == 1
                      ? 'After 1 minute'
                      : 'After $m minutes'),
            ),
        ],
      ),
    );
    if (picked != null) await controller.setLockTimeoutMinutes(picked);
  }

  Widget _appleListTile(
    BuildContext context,
    bool isDark, {
    Widget? leading,
    required String title,
    String? subtitle,
    Widget? trailing,
    bool showDivider = true,
    VoidCallback? onTap,
  }) {
    return Column(children: [
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Row(children: [
            if (leading != null) ...[leading, const SizedBox(width: 16)],
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  Text(title,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color:
                              isDark ? AppColors.textPrimary : Dt.textPrimary)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Theme.of(context).hintColor))
                  ],
                ])),
            if (trailing != null) trailing,
          ]),
        ),
      ),
      if (showDivider)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Divider(
              height: 1,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.black.withValues(alpha: 0.03)),
        ),
    ]);
  }

  Widget _appleSwitchTile(
    BuildContext context,
    bool isDark, {
    Widget? leading,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(children: [
        if (leading != null) ...[leading, const SizedBox(width: 16)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.textPrimary : Dt.textPrimary)),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Theme.of(context).hintColor)),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Switch.adaptive(
          value: value,
          activeThumbColor: Theme.of(context).primaryColor,
          onChanged: onChanged,
        ),
      ]),
    );
  }

  /// Context-window indicator placement: header bar, composer bar,
  /// or compact ring badge in the chat header.
  void _showContextWindowSheet(BuildContext context, bool isDark) {
    Widget option(String id, String title, String subtitle, IconData icon) {
      return Obx(() {
        final selected = controller.contextWindowStyle.value == id;
        return ListTile(
          dense: true,
          leading: Icon(icon,
              size: 20,
              color: selected
                  ? Theme.of(context).primaryColor
                  : Theme.of(context).hintColor),
          title: Text(title,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14, fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle,
              style: GoogleFonts.plusJakartaSans(fontSize: 12)),
          trailing: selected
              ? Icon(LucideIcons.check,
                  size: 20, color: Theme.of(context).primaryColor)
              : null,
          onTap: () {
            controller.setContextWindowStyle(id);
            Get.back();
          },
        );
      });
    }

    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: BoxDecoration(
          color: isDark ? Dt.cardDark : Dt.card,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text('Context window display',
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            option('header', 'Chat header',
                'Full bar below the header (default)', LucideIcons.panelTop),
            option('composer', 'Text box',
                'Slim bar above the send button', LucideIcons.textCursorInput),
            option('ring', 'Ring badge',
                'Tiny % circle in the header — tap for details',
                LucideIcons.circleDot),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, bottom: 8),
      child: Text(title,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: Theme.of(context).hintColor)),
    );
  }
}
