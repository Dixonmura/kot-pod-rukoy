import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'reading_theme.dart';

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
                  style: palette.mono(size: 26, weight: FontWeight.w700),
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        const SizedBox(height: 13),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: palette.codeSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.codeBorder),
          ),
          child: SelectableText(
            method.signature,
            style: palette.mono(color: palette.accent, size: 13),
          ),
        ),
        const SizedBox(height: 17),
        Text(
          method.summary,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          method.detail,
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
                label: const Text('Читать офлайн'),
              ),
            TextButton.icon(
              onPressed: openDocs,
              icon: const Icon(Icons.open_in_new, size: 17),
              label: const Text('Официальная документация'),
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

  Future<void> _copy(BuildContext context) async {
    final notifications = ScaffoldMessenger.of(context);
    try {
      await Clipboard.setData(ClipboardData(text: method.example));
      notifications.showSnackBar(
        const SnackBar(content: Text('Пример скопирован')),
      );
    } on PlatformException {
      notifications.showSnackBar(
        const SnackBar(content: Text('Не удалось скопировать пример')),
      );
    }
  }

  Widget _code(String text, Color color) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(13, 0, 13, 12),
    child: SelectableText(text, style: palette.mono(size: 13, color: color)),
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: palette.codeSurface,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: palette.codeBorder, width: 1.25),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 13, right: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Пример',
                  style: TextStyle(
                    color: palette.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _copy(context),
                tooltip: 'Копировать пример',
                icon: const Icon(Icons.content_copy_outlined, size: 17),
              ),
            ],
          ),
        ),
        _code(method.example, palette.ink),
        Divider(height: 1, color: palette.codeBorder),
        Padding(
          padding: const EdgeInsets.fromLTRB(13, 10, 13, 7),
          child: Text(
            'Результат',
            style: TextStyle(color: palette.muted, fontSize: 12),
          ),
        ),
        _code(method.output, palette.codeInk),
      ],
    ),
  );
}
