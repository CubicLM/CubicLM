part of '../text_processing_toolkit_view.dart';

// Shared small widgets for the Toolkit screens.

extension TptScreenX on BuildContext {
  void tptSnack(String message) {
    ScaffoldMessenger.of(this)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

AppBar tptHeader(BuildContext context, String title, String? subtitle) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return AppBar(
    backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
    elevation: 0,
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: appFont(fontWeight: FontWeight.w800, fontSize: 17)),
        if (subtitle != null)
          Text(subtitle,
              style: appFont(fontSize: 11, color: Dt.textSecondary)),
      ],
    ),
  );
}

Widget tptPrimaryButton({
  required IconData icon,
  required String label,
  required VoidCallback? onPressed,
}) {
  return ElevatedButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: 16),
    label: Text(label,
        style: appFont(fontWeight: FontWeight.w700, color: Colors.white)),
    style: ElevatedButton.styleFrom(
      backgroundColor: Dt.accent,
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

Widget tptCard({required Widget child, EdgeInsets? padding}) {
  return Container(
    width: double.infinity,
    padding: padding ?? const EdgeInsets.all(14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Dt.hairline),
    ),
    child: child,
  );
}

Future<void> tptCopy(BuildContext context, String text, String label) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    context.tptSnack('$label copied.');
  }
}
