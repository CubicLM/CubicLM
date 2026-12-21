part of 'explore_dashboard.dart';

extension _ExploreFeatures on _ExploreDashboardState {
  Widget _featureGrid(BuildContext context, int chatCount, int modelCount) {
    final home = _home;
    Tile go(String label, IconData icon, VoidCallback onTap, [String? sub]) =>
        Tile(label: label, icon: icon, onTap: onTap, sub: sub);
    final tiles = <Tile>[
      go('New Chat', LucideIcons.messageSquarePlus, () {
        home?.changeTab(0);
        try {
          Get.find<ChatController>().createNewChat();
        } catch (_) {}
      }, '$chatCount chats'),
      go('Local Models', LucideIcons.download, () {
        try {
          Get.find<ModelController>().modelScope.value = 'local';
        } catch (_) {}
        home?.changeTab(1);
      }, '$modelCount on device'),
      go('Cloud Models', LucideIcons.cloud, () {
        try {
          Get.find<ModelController>().modelScope.value = 'online';
        } catch (_) {}
        home?.changeTab(1);
      }),
      go('Toolkit', LucideIcons.wrench, () => home?.changeTab(2)),
      go('Personalize', LucideIcons.palette,
          () => Get.toNamed(AppRoutes.personalization)),
      go('Settings', LucideIcons.settings, () => home?.changeTab(3)),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 96,
      ),
      itemCount: tiles.length,
      itemBuilder: (_, i) => tiles[i],
    );
  }
}
