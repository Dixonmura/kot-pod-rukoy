import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../downloads.dart';
import 'library.dart';
import 'reader.dart';
import 'search.dart';
import 'search_screen.dart';
import 'sources.dart';

class LibraryPanel extends StatelessWidget {
  const LibraryPanel({
    super.key,
    required this.library,
    required this.openLink,
  });

  final DocumentationLibrary? library;
  final void Function(Uri) openLink;

  @override
  Widget build(BuildContext context) {
    final storage = library;
    return ListenableBuilder(
      listenable: storage ?? const AlwaysStoppedAnimation(false),
      builder: (context, child) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Офлайн-библиотеки',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 7),
          const Text(
            'Документация хранится на этом устройстве. Скачай нужную библиотеку, чтобы читать и искать без интернета.',
          ),
          if (storage?.loadError case final String error)
            ListTile(
              title: Text(error),
              trailing: TextButton(
                onPressed: storage!.initialize,
                child: const Text('Повторить'),
              ),
            ),
          if (storage?.installed.isNotEmpty ?? false)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.search),
                label: const Text('Искать по библиотекам'),
                onPressed: () => openLibrarySearch(context, storage!, openLink),
              ),
            ),
          const SizedBox(height: 10),
          for (final source in documentationSources)
            _LibraryCard(source: source, library: storage, openLink: openLink),
        ],
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({
    required this.source,
    required this.library,
    required this.openLink,
  });

  final DocumentationSource source;
  final DocumentationLibrary? library;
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
              child: const Text('Отмена'),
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
        DownloadError(:final message) => message,
        FormatException(:final message) => message,
        _ => 'Проверь подключение и свободное место на устройстве.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${source.label}. $detail')));
    }
  }

  Future<void> _download(BuildContext context) async {
    final yes = await _confirm(
      context,
      title: 'Скачать документацию ${source.label}?',
      description:
          '${source.edition}. Загрузка около ${source.archiveMiB} МиБ. '
          'Для установки нужно примерно ${source.freeMiB} МиБ свободного места.',
      action: 'Скачать',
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
            label: 'Архив HTML ZIP',
            extensions: ['zip'],
            mimeTypes: ['application/zip', 'application/x-zip-compressed'],
          ),
        ],
      );
      if (zip == null || !context.mounted) return;
      final yes = await _confirm(
        context,
        title: 'Установить архив ${source.label}?',
        description: zip.name,
        action: 'Установить',
      );
      if (yes && context.mounted) {
        await library!.importZip(source, zip.openRead());
      }
    });
  }

  Future<void> _remove(BuildContext context) async {
    final yes = await _confirm(
      context,
      title: 'Удалить библиотеку ${source.label}?',
      description: 'Скачанная документация будет удалена с этого устройства.',
      action: 'Удалить',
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
    final scheme = Theme.of(context).colorScheme;
    final state = switch (current?.operation) {
      LibraryOperation.download => 'Скачивание…',
      LibraryOperation.unpack => 'Подготовка документов…',
      LibraryOperation.remove => 'Удаление…',
      null =>
        installed == null
            ? source.edition
            : 'Установлено · ${megabytes(installed.bytes)}',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 8, 8, 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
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
                if (current == null)
                  if (installed == null)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton.filledTonal(
                          key: ValueKey('download-${source.id}'),
                          onPressed: ready ? () => _download(context) : null,
                          tooltip: 'Скачать ${source.label}',
                          icon: const Icon(Icons.download_outlined),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Text(
                            '≈ ${source.freeMiB} МиБ свободно',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                      ],
                    )
                  else
                    IconButton(
                      onPressed: ready ? () => _remove(context) : null,
                      tooltip: 'Удалить ${source.label}',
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
                    onPressed: () => openLocalPage(
                      context,
                      installed,
                      DocumentationLocation(installed.home),
                      openLink,
                    ),
                    icon: const Icon(Icons.menu_book_outlined, size: 17),
                    label: const Text('Оглавление'),
                  ),
                  TextButton.icon(
                    onPressed: () => openLibrarySearch(
                      context,
                      library!,
                      openLink,
                      selected: source,
                    ),
                    icon: const Icon(Icons.search, size: 17),
                    label: const Text('Поиск'),
                  ),
                ],
                TextButton.icon(
                  key: ValueKey('archive-${source.id}'),
                  onPressed: () => openLink(source.official),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: Text(
                    source == javaDocs || source == pythonDocs
                        ? 'Архив на сайте'
                        : 'Документация на сайте',
                  ),
                ),
                if (source == javaDocs || source == pythonDocs)
                  TextButton(
                    onPressed: ready ? () => _import(context) : null,
                    child: const Text('Импорт ZIP'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
