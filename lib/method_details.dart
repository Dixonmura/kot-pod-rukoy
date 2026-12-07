import 'languages/localization.dart';

import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'copy_text_button.dart';
import 'method_pdf_preview.dart';
import 'reading_theme.dart';

String formatMethodForSharing(MethodCard method) => [
  method.signature,
  method.summary,
  method.detail,
  method.example,
  method.output,
  method.documentation.toString(),
].join('\n\n');

class MethodDetails extends StatelessWidget {
  const MethodDetails({
    super.key,
    required this.method,
    required this.palette,
    required this.openDocs,
    this.openOffline,
    this.trailing,
  });

  final MethodCard method;
  final ReadingColors palette;
  final VoidCallback openDocs;
  final VoidCallback? openOffline;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: ValueKey(method.id),
    padding: const EdgeInsets.fromLTRB(24, 23, 24, 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${method.language.label}  ›  ${method.type}',
          style: TextStyle(color: palette.muted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  method.qualifiedName,
                  textDirection: TextDirection.ltr,
                  style: palette.mono(size: 26, weight: FontWeight.w700),
                ),
              ),
            ),
            CopyTextButton(
              text: formatMethodForSharing(method),
              tooltip: context.tr('Copy method card'),
            ),
            IconButton(
              tooltip: context.tr('Export PDF'),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => previewMethodPdf(context, [method]),
            ),
            ?trailing,
          ],
        ),
        const SizedBox(height: 13),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: ReadingAppearance.of(context)
              .codeBlock(palette.codeSurface),
          child: SelectableText(
            method.signature,
            textDirection: TextDirection.ltr,
            style: palette.mono(color: palette.accent, size: 13),
          ),
        ),
        const SizedBox(height: 17),
        Text(
          method.summary,
          textDirection: context.documentationDirection,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          method.detail,
          textDirection: context.documentationDirection,
          style: TextStyle(color: palette.muted, height: 1.55, fontSize: 14),
        ),
        const SizedBox(height: 22),
        _Example(method: method, palette: palette),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: [
            if (openOffline != null)
              FilledButton.tonalIcon(
                onPressed: openOffline,
                icon: const Icon(Icons.menu_book_outlined, size: 17),
                label: Text(context.tr('Read offline')),
              ),
            TextButton.icon(
              onPressed: openDocs,
              icon: const Icon(Icons.open_in_new, size: 17),
              label: Text(context.tr('Official documentation')),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Example extends StatelessWidget {
  const _Example({required this.method, required this.palette});

  final MethodCard method;
  final ReadingColors palette;

  Widget _code(String text, Color color) => Directionality(
    textDirection: TextDirection.ltr,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(13, 0, 13, 12),
      child: SelectableText(text, style: palette.mono(size: 13, color: color)),
    ),
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ReadingAppearance.of(context).codeBlock(palette.codeSurface),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 13, right: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Example'),
                  style: TextStyle(
                    color: palette.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              CopyTextButton(
                text: method.example,
                tooltip: context.tr('Copy example'),
              ),
            ],
          ),
        ),
        _code(method.example, palette.ink),
        Divider(height: 1, color: palette.codeBorder),
        Padding(
          padding: const EdgeInsets.only(left: 13, right: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Output'),
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ),
              CopyTextButton(
                text: method.output,
                tooltip: context.tr('Copy output'),
              ),
            ],
          ),
        ),
        _code(method.output, palette.codeInk),
      ],
    ),
  );
}
