part of 'chat_sidebar.dart';

/// Sidebar footer avatar: the user's picked emoji, or initial fallback.
class _IdentityAvatar extends StatelessWidget {
  const _IdentityAvatar();

  @override
  Widget build(BuildContext context) {
    ProfileController? p;
    try {
      p = Get.find<ProfileController>();
    } catch (_) {}
    return Obx(() {
      final hasProfile = p != null && p.hasName;
      final bg = hasProfile
          ? Color(ProfileController.avatarColors[p.safeAvatarColor])
          : Dt.accent;
      final label = hasProfile ? p.avatar.value : p?.initials ?? 'C';
      return Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: hasProfile ? 16 : 14,
                fontWeight: FontWeight.w800,
                color: Colors.white)),
      );
    });
  }
}

/// Sidebar footer name: user name, or "CubicLM" before setup.
class _IdentityName extends StatelessWidget {
  final bool isDark;
  const _IdentityName({required this.isDark});

  @override
  Widget build(BuildContext context) {
    ProfileController? p;
    try {
      p = Get.find<ProfileController>();
    } catch (_) {}
    return Obx(() {
      final display =
          (p != null && p.hasName) ? p.name.value : 'CubicLM';
      return Text(display,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.textPrimary : Dt.textPrimary));
    });
  }
}
