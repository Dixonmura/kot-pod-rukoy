import 'package:material_ui/material_ui.dart';

import 'languages/localization.dart';
import 'offline/sources.dart';
import 'reading_theme.dart';

class HomeTabs extends StatelessWidget {
  const HomeTabs({
    super.key,
    required this.sources,
    required this.selected,
    required this.onSelected,
    required this.palette,
  });

  final List<DocumentationSource> sources;
  final DocumentationSource? selected;
  final ValueChanged<DocumentationSource?> onSelected;
  final ReadingColors palette;

  @override
  Widget build(BuildContext context) {
    final appearance = ReadingAppearance.of(context).style;
    const style = TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
    double widthOf(String label, double padding) {
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = painter.width.ceilToDouble() + padding;
      painter.dispose();
      return width < 44 ? 44 : width;
    }

    final tabs = [
      for (final source in [null, ...sources])
        (source: source, label: source?.label ?? context.tr('All')),
    ];
    final widths = tabs.map((tab) => widthOf(tab.label, 21)).toList();
    final more = context.tr('More');
    final moreWidth = widthOf(more, 32);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.tint,
        borderRadius: appearance.controlCorners,
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final total = widths.fold(0.0, (sum, width) => sum + width);
            var shown = tabs.length;
            if (total > constraints.maxWidth) {
              final available = constraints.maxWidth - moreWidth;
              var used = widths.first;
              shown = 1;
              while (shown < tabs.length && used + widths[shown] <= available) {
                used += widths[shown];
                shown++;
              }
            }
            final overflow = tabs.skip(shown);
            final selectedInMenu = overflow.any(
              (tab) => tab.source == selected,
            );
            return Row(
              children: [
                for (var index = 0; index < shown; index++)
                  SizedBox(
                    width: widths[index],
                    child: Semantics(
                      selected: tabs[index].source == selected,
                      child: TextButton(
                        key: ValueKey(
                          'reference-tab-${tabs[index].source?.id ?? 'all'}',
                        ),
                        onPressed: () => onSelected(tabs[index].source),
                        style: TextButton.styleFrom(
                          minimumSize: Size(0, appearance.buttonHeight),
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: appearance.controlShape,
                          backgroundColor: tabs[index].source == selected
                              ? palette.surface
                              : null,
                          foregroundColor: tabs[index].source == selected
                              ? palette.accent
                              : palette.ink,
                        ),
                        child: Text(
                          tabs[index].label,
                          style: style,
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ),
                if (overflow.isNotEmpty)
                  PopupMenuButton<DocumentationSource>(
                    key: const ValueKey('reference-tabs-more'),
                    tooltip: more,
                    onSelected: onSelected,
                    itemBuilder: (context) => [
                      for (final tab in overflow)
                        CheckedPopupMenuItem(
                          value: tab.source!,
                          checked: tab.source == selected,
                          child: Text(tab.label),
                        ),
                    ],
                    child: Container(
                      width: moreWidth,
                      height: appearance.buttonHeight,
                      decoration: BoxDecoration(
                        color: selectedInMenu ? palette.surface : null,
                        borderRadius: appearance.controlCorners,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(more, style: style),
                          const Icon(Icons.arrow_drop_down, size: 18),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
