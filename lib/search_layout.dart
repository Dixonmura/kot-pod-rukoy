import 'package:material_ui/material_ui.dart';

enum SearchLayout {
  standard('Сверху', Icons.vertical_align_top),
  bottom('Снизу', Icons.vertical_align_bottom),
  onDemand('По кнопке', Icons.search);

  const SearchLayout(this.label, this.icon);
  final String label;
  final IconData icon;
}
