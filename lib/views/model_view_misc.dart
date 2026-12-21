part of 'model_view.dart';

extension ModelViewMisc on ModelView {
  Widget _buildSkillsTab(BuildContext context) {
    return const ExploreSkillsTab();
  }

  Widget _buildMcpTab(BuildContext context) {
    return const ExploreMcpTab();
  }

  Widget _buildGalleryTab(BuildContext context) {
    return const GalleryView();
  }
}
