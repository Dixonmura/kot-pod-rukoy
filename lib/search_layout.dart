import 'package:material_ui/material_ui.dart';

enum SearchLayout {
  standard('Top', Icons.vertical_align_top),
  bottom('Bottom', Icons.vertical_align_bottom),
  onDemand('On demand', Icons.search);

  const SearchLayout(this.label, this.icon);
  final String label;
  final IconData icon;
}
