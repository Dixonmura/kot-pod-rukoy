import '../languages/localization.dart';

import 'dart:io';
import 'dart:isolate';

import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as html_parser;
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../catalog.dart';
import '../copy_text_button.dart';
import '../languages/packs.dart';
import 'search.dart';
import 'sources.dart';
import 'storage.dart';
import 'translations.dart';

typedef DocumentationPageOpener = void Function(
  InstalledDocumentation document,
  DocumentationLocation location,
);

void openLocalPage(
  BuildContext context,
  InstalledDocumentation document,
  DocumentationLocation location,
  void Function(Uri) openLink, {
  MethodCard? note,
  bool showOriginal = false,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => DocumentationReader(
        document: document,
        location: location,
        openLink: openLink,
        note: note,
        showOriginal: showOriginal,
      ),
    ),
  );
}

class DocumentationPane extends StatelessWidget {
  const DocumentationPane({
    super.key,
    required this.document,
    required this.location,
    required this.openLink,
    this.showOriginal = false,
  });

  final InstalledDocumentation document;
  final DocumentationLocation location;
  final void Function(Uri) openLink;
  final bool showOriginal;

  @override
  Widget build(BuildContext context) => Navigator(
    onGenerateRoute: (settings) => MaterialPageRoute<void>(
      settings: settings,
      builder: (context) => DocumentationReader(
        document: document,
        location: location,
        openLink: openLink,
        showOriginal: showOriginal,
      ),
    ),
  );
}

class DocumentationReader extends StatefulWidget {
  const DocumentationReader({
    super.key,
    required this.document,
    required this.location,
    required this.openLink,
    this.note,
    this.showOriginal = false,
    this.onOpenPage,
  });

  final InstalledDocumentation document;
  final DocumentationLocation location;
  final void Function(Uri) openLink;
  final MethodCard? note;
  final bool showOriginal;
  final DocumentationPageOpener? onOpenPage;

  @override
  State<DocumentationReader> createState() => _DocumentationReaderState();
}

class _DocumentationReaderState extends State<DocumentationReader> {
  late final _page = _read(widget.document, widget.location, _embedded);
  late bool _showOriginal = widget.showOriginal;
  bool get _embedded => widget.onOpenPage != null;

  String _label(String key) =>
      russianReference.containsKey(widget.document.source)
      ? context.docTr(key)
      : context.tr(key);

  static Future<({String body, bool focused})> _read(
    InstalledDocumentation document,
    DocumentationLocation location,
    bool contents,
  ) =>
      Isolate.run(() => prepareArticle(document, location, contents: contents));

  DocumentationLocation? _resolve(String raw) {
    var target = DocumentationLocation.resolve(widget.location.path, raw);
    if (target == null) return null;
    if (widget.document.format == DocumentationFormat.devDocsTar &&
        !target.path.endsWith('.html')) {
      final url = Uri.tryParse(raw);
      if (url != null &&
          url.path.isNotEmpty &&
          !widget.document.content(target.path).existsSync()) {
        target = DocumentationLocation('${target.path}.html', target.fragment);
      }
    }
    if (widget.document.content(target.path).existsSync()) return target;
    if (widget.document.format == DocumentationFormat.devDocsTar &&
        !raw.startsWith('#')) {
      final atRoot = DocumentationLocation.resolve('index.html', raw);
      if (atRoot != null) {
        final path = atRoot.path.endsWith('.html')
            ? atRoot.path
            : '${atRoot.path}.html';
        if (widget.document.content(path).existsSync()) {
          return DocumentationLocation(path, atRoot.fragment);
        }
      }
    }
    return null;
  }

  bool _tap(String raw) {
    final local = _resolve(raw);
    if (local != null) {
      if (local.path != widget.location.path ||
          local.fragment != widget.location.fragment) {
        if (widget.onOpenPage case final DocumentationPageOpener open) {
          open(widget.document, local);
        } else {
          openLocalPage(
            context,
            widget.document,
            local,
            widget.openLink,
            showOriginal: _showOriginal,
          );
        }
      }
      return true;
    }
    final web = Uri.tryParse(raw);
    if (web != null && web.scheme == 'https') {
      widget.openLink(web);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_label('This page is missing from the package')),
        ),
      );
    }
    return true;
  }

  Widget? _articleWidget(html.Element element) {
    if (element.localName == 'pre') {
      return _ArticleCode(
        code: element.text.trimRight(),
        copyLabel: _label('Copy example'),
      );
    }
    if (element.localName != 'img') return null;
    final source = element.attributes['src'] ?? '';
    final location = DocumentationLocation.resolve(
      widget.location.path,
      source,
    );
    final alt = element.attributes['alt'];
    if (location != null &&
        const {
          '.jpg',
          '.jpeg',
          '.png',
          '.gif',
          '.webp',
        }.contains(p.extension(location.path).toLowerCase())) {
      final file = widget.document.content(location.path);
      if (file.existsSync()) {
        return Image.file(
          file,
          cacheWidth: 1200,
          semanticLabel: alt,
          errorBuilder: (context, error, stack) => Text(alt ?? ''),
        );
      }
    }
    return alt == null || alt.isEmpty ? const SizedBox.shrink() : Text(alt);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final source = widget.document.source;
    final showLanguage =
        !_embedded &&
        context.documentationLanguage == AppLanguage.ru &&
        russianReference.containsKey(source);
    final topic = context
        .translationFor(source)
        ?.topics[(widget.location.path, widget.location.fragment)];
    final translated = topic != null && !_showOriginal;
    return FutureBuilder<({String body, bool focused})>(
      future: translated ? null : _page,
      builder: (context, snapshot) {
        final article = translated
            ? AsyncSnapshot.withData(ConnectionState.done, (
                body: _articleBody(
                  md.markdownToHtml(
                    _embedded
                        ? topic.markdown
                        : '# ${topic.title}\n\n${topic.markdown}',
                    extensionSet: md.ExtensionSet.gitHubFlavored,
                  ),
                ).innerHtml,
                focused: false,
              ))
            : snapshot;
        final content = switch (article) {
          AsyncSnapshot(:final data?) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 950),
              child: SelectionArea(
                child: CustomScrollView(
                  slivers: [
                    if (showLanguage)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 10,
                            children: [
                              Text(
                                _label(
                                  translated
                                      ? 'Russian reference'
                                      : 'English original',
                                ),
                                style: theme.textTheme.labelLarge,
                              ),
                              if (topic != null)
                                TextButton(
                                  key: const ValueKey(
                                    'toggle-reference-language',
                                  ),
                                  onPressed: () => setState(
                                    () => _showOriginal = !_showOriginal,
                                  ),
                                  child: Text(
                                    _label(
                                      translated
                                          ? 'English original'
                                          : 'Russian reference',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (widget.note case final MethodCard note)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr(
                                      'Short explanation · {language}',
                                      {
                                        'language': context
                                            .documentationLanguage
                                            .nativeName,
                                      },
                                    ),
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(note.summary),
                                  Text(note.detail),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 34),
                      sliver: HtmlWidget(
                        data.body,
                        renderMode: RenderMode.sliverList,
                        factoryBuilder: _OfflineWidgetFactory.new,
                        textStyle: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.48,
                        ),
                        onTapUrl: _tap,
                        customWidgetBuilder: _articleWidget,
                        customStylesBuilder: (element) => switch (element
                            .localName) {
                          'pre' => {
                            'padding': '12px',
                            'white-space': 'pre',
                            'border':
                                '1px solid ${_cssColor(_articleCodeBorder(theme.colorScheme))}',
                            'border-radius': '8px',
                            'background-color': _cssColor(
                              theme.colorScheme.surfaceContainerHighest,
                            ),
                          },
                          'a' => {
                            'color': _cssColor(theme.colorScheme.primary),
                          },
                          _ => null,
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AsyncSnapshot(:final error?) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                error is FileSystemException
                    ? _label('This page is missing from the downloaded library')
                    : _label('Could not read the page'),
              ),
            ),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        };
        if (_embedded) return content;
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.document.source.label),
            actions: [
              if (article.data?.focused ?? false)
                IconButton(
                  tooltip: _label('Full page'),
                  onPressed: () => openLocalPage(
                    context,
                    widget.document,
                    DocumentationLocation(widget.location.path),
                    widget.openLink,
                    showOriginal: true,
                  ),
                  icon: const Icon(Icons.article_outlined),
                ),
            ],
          ),
          body: SafeArea(top: false, child: content),
        );
      },
    );
  }
}

class _OfflineWidgetFactory extends WidgetFactory {
  @override
  String? urlFull(String url) {
    final uri = Uri.tryParse(url);
    if (url.isNotEmpty && uri != null && !uri.hasScheme && !uri.hasAuthority) {
      return url;
    }
    return super.urlFull(url);
  }
}

class _ArticleCode extends StatelessWidget {
  const _ArticleCode({required this.code, required this.copyLabel});

  final String code;
  final String copyLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          border: Border.all(color: _articleCodeBorder(colors), width: 1.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: CopyTextButton(text: code, tooltip: copyLabel),
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 13),
                scrollDirection: Axis.horizontal,
                child: Text(
                  code,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _articleCodeBorder(ColorScheme colors) =>
    Color.lerp(colors.primary, colors.onSurface, .24)!;

String _cssColor(Color color) =>
    '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';

({String body, bool focused}) prepareArticle(
  InstalledDocumentation document,
  DocumentationLocation location, {
  bool contents = false,
}) {
  final article = document.content(location.path).readAsStringSync();
  final isMarkdown = location.path.endsWith('.md');
  final rendered = isMarkdown ? _markdown(document, article) : article;
  final body = _articleBody(rendered);
  if (contents) {
    for (final heading in body.querySelectorAll('h1, h2')) {
      if (heading.text.trim().toLowerCase() == 'table of contents') {
        heading.remove();
      }
    }
  }
  if (isMarkdown) {
    final headings = markdownHeadings(article);
    for (final (index, element)
        in body.querySelectorAll('h1,h2,h3,h4,h5,h6').indexed) {
      if (index >= headings.length) break;
      element.id = headings[index].id;
    }
  }
  if (location.fragment.isNotEmpty) {
    final anchor = body
        .querySelectorAll('[id]')
        .where((element) => element.id == location.fragment)
        .firstOrNull;
    if (anchor != null) {
      final preview = _section(anchor);
      if (preview != null) return (body: preview, focused: true);
    }
  }
  return (body: body.innerHtml, focused: false);
}

html.Element _articleBody(String rendered) {
  final parsed = html_parser.parse(rendered);
  final body = parsed.querySelector('main, [role=main]') ?? parsed.body!;
  for (final element in body.querySelectorAll(
    'script, style, meta, link, iframe, object, embed, form, input, video, audio, nav, .headerlink',
  )) {
    element.remove();
  }
  for (final element in body.querySelectorAll('[style]')) {
    element.attributes.remove('style');
  }
  return body;
}

String? _section(html.Element anchor) {
  final name = anchor.localName;
  if (name == 'dt') {
    final next = anchor.nextElementSibling;
    if (next?.localName == 'dd') {
      return '<dl>${anchor.outerHtml}${next!.outerHtml}</dl>';
    }
  }
  if (name == 'section' || (name == 'div' && anchor.text.trim().isNotEmpty)) {
    return anchor.outerHtml;
  }
  final heading = _headingLevel(name);
  if (heading != null) {
    final content = StringBuffer(anchor.outerHtml);
    var next = anchor.nextElementSibling;
    while (next != null && (_headingLevel(next.localName) ?? 7) > heading) {
      content.write(next.outerHtml);
      next = next.nextElementSibling;
    }
    return content.toString();
  }
  return null;
}

int? _headingLevel(String? tag) =>
    tag != null && RegExp(r'^h[1-6]$').hasMatch(tag) ? int.parse(tag[1]) : null;

String _markdown(InstalledDocumentation document, String source) {
  source = source.replaceFirst(RegExp(r'^---\r?\n[\s\S]*?\r?\n---\r?\n'), '');
  if (document.source.id == 'swift') {
    final pages = {
      for (final name in markdownPages(document))
        p.basenameWithoutExtension(name).toLowerCase(): name,
    };
    source = source.replaceAllMapped(RegExp(r'<doc:([A-Za-z0-9_-]+)>'), (
      match,
    ) {
      final label = match[1]!;
      final page = pages[label.toLowerCase()];
      return page == null ? label : '[$label](/$page)';
    });
    source = source.replaceAll(
      RegExp(
        r'^@(Metadata|Options)(?:\([^\n]*\))?\s*\{[\s\S]*?^}\s*$',
        multiLine: true,
      ),
      '',
    );
  }
  return md.markdownToHtml(
    source,
    extensionSet: md.ExtensionSet.gitHubFlavored,
  );
}
