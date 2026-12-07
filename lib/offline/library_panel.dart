import '../languages/localization.dart';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../downloads.dart';
import '../profile.dart';
import '../reading_theme.dart';
import 'library.dart';
import 'reader.dart';
import 'search.dart';
import 'search_screen.dart';
import 'sources.dart';
import 'storage.dart';
import 'translations.dart';

class LibraryPanel extends StatefulWidget {
  const LibraryPanel({
    super.key,
    required this.library,
    required this.profile,
    required this.openLink,
    this.wide = false,
  });

  final DocumentationLibrary? library;
  final ProfileController profile;
  final void Function(Uri) openLink;
  final bool wide;

  @override
  State<LibraryPanel> createState() => _LibraryPanelState();
}

class _LibraryPanelState extends State<LibraryPanel> {
  ({InstalledDocumentation document, DocumentationLocation location})? _page;
  int _readerRevision = 0;

  void _openPage(
    InstalledDocumentation document,
    DocumentationLocation location,
  ) {
    if (!mounted) return;
    if (!widget.wide) {
      openLocalPage(context, document, location, widget.openLink);
      return;
    }
    setState(() {
      _page = (document: document, location: location);
      _readerRevision++;
    });
  }

  void _openContents(InstalledDocumentation document) =>
      _openPage(document, DocumentationLocation(document.home));

  void _search([DocumentationSource? selection]) => openLibrarySearch(
    context,
    widget.library!,
    widget.openLink,
    selected: selection,
    onOpenPage: widget.wide ? _openPage : null,
  );

  @override
  Widget build(BuildContext context) {
    final storage = widget.library;
    return ListenableBuilder(
      listenable: Listenable.merge([
        storage,
        storage?.translations,
        widget.profile,
      ]),
      builder: (context, child) {
        final page = _page;
        final active =
            page != null &&
                identical(storage?[page.document.source], page.document)
            ? page
            : null;
        final catalog = _catalog(
          context,
          storage,
          selected: widget.wide ? active?.document.source : null,
        );
        if (!widget.wide) return catalog;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 340, child: catalog),
            const VerticalDivider(width: 1),
            Expanded(
              child: active == null
                  ? Center(
                      child: Text(context.tr('Select a library from the list')),
                    )
                  : DocumentationPane(
                      key: ValueKey(_readerRevision),
                      document: active.document,
                      location: active.location,
                      openLink: widget.openLink,
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _catalog(
    BuildContext context,
    DocumentationLibrary? storage, {
    required DocumentationSource? selected,
  }) {
    final others = documentationSources.where(
      (source) => source.bundledAsset == null,
    );
    final installed = others.where((source) => storage?[source] != null);
    final available = others.where((source) => storage?[source] == null);
    final rows = <Object>[
      'Git and terminal',
      ...bundledDocumentationSources,
      if (installed.isNotEmpty) ...['Installed libraries', ...installed],
      if (available.isNotEmpty) ...['Available to download', ...available],
    ];
    return ListView.builder(
      key: const PageStorageKey('offline-library-list'),
      primary: false,
      padding: const EdgeInsets.all(16),
      itemCount: rows.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) return _catalogHeader(context, storage);
        return switch (rows[index - 1]) {
          final DocumentationSource source => _LibraryCard(
            key: ValueKey(source.id),
            source: source,
            library: storage,
            profile: widget.profile,
            selected: source == selected,
            openContents: _openContents,
            searchDocument: _search,
            openLink: widget.openLink,
          ),
          final String heading => Padding(
            padding: const EdgeInsets.fromLTRB(5, 16, 5, 5),
            child: Semantics(
              header: true,
              child: Text(
                context.tr(heading),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          _ => const SizedBox.shrink(),
        };
      },
    );
  }

  Widget _catalogHeader(BuildContext context, DocumentationLibrary? storage) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('Offline libraries'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 7),
          Text(
            context.tr(
              'Download a library to read and search it on this device without internet access.',
            ),
          ),
          if (storage?.preparing ?? false) ...[
            const SizedBox(height: 10),
            Text(context.tr('Preparing documents…')),
            const SizedBox(height: 5),
            const LinearProgressIndicator(),
          ],
          if (storage?.loadError case final String error)
            ListTile(
              title: Text(context.tr(error)),
              trailing: TextButton(
                onPressed: storage!.initialize,
                child: Text(context.tr('Retry')),
              ),
            ),
          if (storage?.installed.isNotEmpty ?? false)
            TextButton.icon(
              icon: const Icon(Icons.search),
              label: Text(context.tr('Search libraries')),
              onPressed: _search,
            ),
        ],
      );
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({
    super.key,
    required this.source,
    required this.library,
    required this.profile,
    required this.selected,
    required this.openContents,
    required this.searchDocument,
    required this.openLink,
  });

  final DocumentationSource source;
  final DocumentationLibrary? library;
  final ProfileController profile;
  final bool selected;
  final ValueChanged<InstalledDocumentation> openContents;
  final ValueChanged<DocumentationSource> searchDocument;
  final void Function(Uri) openLink;

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String description,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(description),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on Object catch (error) {
      if (!context.mounted) return;
      final detail = switch (error) {
        HttpDownloadError(:final statusCode, :final message) => context.tr(
          message,
          {'status': statusCode},
        ),
        DownloadError(:final message) => message,
        FormatException(:final message) => message,
        _ => context.tr('Check the connection and available device space.'),
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${source.label}. ${context.tr(detail)}')),
      );
    }
  }

  Future<void> _changeTranslation(
    BuildContext context,
    LibraryTranslations translations, {
    required bool installed,
  }) async {
    final summary = russianReference[source]!;
    final yes = await _confirm(
      context,
      title: context.tr(
        installed ? 'Remove Russian reference?' : 'Download Russian reference?',
      ),
      description: installed
          ? context.tr('The translation will be removed from this device.')
          : context.tr(
              'Includes {count} topics. Select Russian as the documentation language to read them.',
              {'count': summary.topics},
            ),
      action: context.tr(installed ? 'Remove' : 'Download'),
    );
    if (!yes || !context.mounted) return;
    await _run(
      context,
      () => installed
          ? translations.remove(source)
          : translations.download(source),
    );
  }

  Future<void> _download(BuildContext context) async {
    final yes = await _confirm(
      context,
      title: context.tr('Download {language} documentation?', {
        'language': source.label,
      }),
      description:
          '${context.tr(source.edition)}. ${context.tr('The download is about {archive} MiB. Installation needs about {space} MiB free.', {'archive': source.archiveMiB, 'space': source.freeMiB})}',
      action: context.tr('Download'),
    );
    if (yes && context.mounted) {
      await _run(context, () => library!.download(source));
    }
  }

  Future<void> _import(BuildContext context) async {
    await _run(context, () async {
      final zip = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'HTML ZIP archive',
            extensions: ['zip'],
            mimeTypes: ['application/zip', 'application/x-zip-compressed'],
          ),
        ],
      );
      if (zip == null || !context.mounted) return;
      final yes = await _confirm(
        context,
        title: context.tr('Install the {language} archive?', {
          'language': source.label,
        }),
        description: zip.name,
        action: context.tr('Install'),
      );
      if (yes && context.mounted) {
        await library!.importZip(source, zip.openRead());
      }
    });
  }

  Future<void> _remove(BuildContext context) async {
    final yes = await _confirm(
      context,
      title: context.tr('Remove the {language} library?', {
        'language': source.label,
      }),
      description: context.tr(
        source.bundledAsset == null
            ? 'The downloaded documentation will be removed from this device.'
            : 'The installed copy will be removed from this device.',
      ),
      action: context.tr('Remove'),
    );
    if (yes && context.mounted) {
      await _run(context, () => library!.remove(source));
    }
  }

  @override
  Widget build(BuildContext context) {
    final activity = library?.activity;
    final current = activity?.source.id == source.id ? activity : null;
    final ready = (library?.ready ?? false) && activity == null;
    final installed = library?[source];
    final translations = library?.translations;
    final russian = translations?.installed[source.id];
    final summary = russianReference[source];
    final scheme = Theme.of(context).colorScheme;
    final state = switch (current?.operation) {
      LibraryOperation.download => context.tr('Downloading…'),
      LibraryOperation.unpack => context.tr('Preparing documents…'),
      LibraryOperation.remove => context.tr('Removing…'),
      null =>
        installed == null
            ? context.tr(source.edition)
            : context.tr('Installed · {size}', {
                'size': megabytes(installed.bytes),
              }),
    };
    return Card(
      color: selected ? scheme.surfaceContainer : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 8, 8, 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    key: ValueKey('open-library-${source.id}'),
                    onTap: installed == null
                        ? null
                        : () => openContents(installed),
                    borderRadius: ReadingAppearance.of(context)
                        .style
                        .controlCorners,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            source.label,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            state,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (current == null)
                  if (installed == null)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton.filledTonal(
                          key: ValueKey('download-${source.id}'),
                          onPressed: ready ? () => _download(context) : null,
                          tooltip: context.tr('Download {language}', {
                            'language': source.label,
                          }),
                          icon: const Icon(Icons.download_outlined),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Text(
                            context.tr('Needs ≈ {size} MiB', {
                              'size': source.freeMiB,
                            }),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                      ],
                    )
                  else
                    IconButton(
                      onPressed: ready ? () => _remove(context) : null,
                      tooltip: context.tr('Remove {language}', {
                        'language': source.label,
                      }),
                      icon: const Icon(Icons.delete_outline),
                    ),
              ],
            ),
            if (current != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(value: current.progress),
              ),
            Wrap(
              spacing: 4,
              children: [
                if (installed != null) ...[
                  TextButton.icon(
                    onPressed: () => openContents(installed),
                    icon: const Icon(Icons.menu_book_outlined, size: 17),
                    label: Text(context.tr('Table of contents')),
                  ),
                  TextButton.icon(
                    onPressed: () => searchDocument(source),
                    icon: const Icon(Icons.search, size: 17),
                    label: Text(context.tr('Search')),
                  ),
                ],
                TextButton.icon(
                  key: ValueKey('archive-${source.id}'),
                  onPressed: () => openLink(source.official),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: Text(
                    source == javaDocs || source == pythonDocs
                        ? context.tr('Archive on the website')
                        : context.tr('Documentation on the website'),
                  ),
                ),
                if (installed != null || source.catalogLanguage != null)
                  FilterChip(
                    key: ValueKey('home-tab-${source.id}'),
                    label: Text(context.tr('Show on home')),
                    selected: profile.value.homeTabs.contains(source.id),
                    onSelected: (visible) => _run(
                      context,
                      () => profile.setHomeTab(source.id, visible),
                    ),
                  ),
                if (translations != null &&
                    summary != null &&
                    (installed != null || russian != null))
                  TextButton.icon(
                    key: ValueKey('russian-reference-${source.id}'),
                    onPressed: translations.busy
                        ? null
                        : () => _changeTranslation(
                            context,
                            translations,
                            installed: russian != null,
                          ),
                    icon: Icon(
                      russian == null
                          ? Icons.download_outlined
                          : Icons.delete_outline,
                      size: 17,
                    ),
                    label: Text(
                      russian == null
                          ? context.tr(
                              'Download Russian · {count} topics · ≈ {size} KiB',
                              {'count': summary.topics, 'size': summary.kib},
                            )
                          : context.tr('Remove Russian · {size} KiB', {
                              'size': (russian.bytes / 1024).ceil(),
                            }),
                    ),
                  ),
                if (source.catalogLanguage != null)
                  TextButton(
                    onPressed: ready ? () => _import(context) : null,
                    child: Text(context.tr('Import ZIP')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
