import '../languages/localization.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'library.dart';
import 'reader.dart';
import 'search.dart';
import 'sources.dart';
import 'storage.dart';

void openLibrarySearch(
  BuildContext context,
  DocumentationLibrary library,
  void Function(Uri) openLink, {
  String query = '',
  DocumentationSource? selected,
  DocumentationPageOpener? onOpenPage,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => LibrarySearchScreen(
        library: library,
        openLink: openLink,
        query: query,
        selected: selected,
        onOpenPage: onOpenPage,
      ),
    ),
  );
}

class LibrarySearchScreen extends StatefulWidget {
  const LibrarySearchScreen({
    super.key,
    required this.library,
    required this.openLink,
    this.query = '',
    this.selected,
    this.onOpenPage,
  });

  final DocumentationLibrary library;
  final void Function(Uri) openLink;
  final String query;
  final DocumentationSource? selected;
  final DocumentationPageOpener? onOpenPage;

  @override
  State<LibrarySearchScreen> createState() => _LibrarySearchScreenState();
}

class _LibrarySearchScreenState extends State<LibrarySearchScreen> {
  final _indexes = <InstalledDocumentation, Future<List<DocumentationEntry>>>{};
  late final _query = TextEditingController(text: widget.query);
  late DocumentationSource? _selection = widget.selected;
  Timer? _debounce;
  Future<List<DocumentationMatch>>? _results;

  @override
  void initState() {
    super.initState();
    _results = _search();
  }

  Future<List<DocumentationMatch>>? _search() {
    final query = _query.text.trim();
    if (query.isEmpty) return null;
    final documents = widget.library.installed
        .where((doc) => _selection == null || doc.source == _selection)
        .toList();
    return _find(query, documents);
  }

  Future<List<DocumentationMatch>> _find(
    String query,
    List<InstalledDocumentation> documents,
  ) async {
    final indexes = <InstalledDocumentation, List<DocumentationEntry>>{};
    for (final document in documents) {
      indexes[document] = await _indexes.putIfAbsent(
        document,
        () => readDocumentationIndex(document),
      );
    }
    return searchDocumentation(indexes, query);
  }

  void _submit() {
    _debounce?.cancel();
    setState(() => _results = _search());
  }

  void _openPage(
    InstalledDocumentation document,
    DocumentationLocation location,
  ) {
    if (widget.onOpenPage case final DocumentationPageOpener open) {
      Navigator.of(context).pop();
      open(document, location);
    } else {
      openLocalPage(context, document, location, widget.openLink);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('Library search'))),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                child: Column(
                  children: [
                    TextField(
                      controller: _query,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        labelText: context.tr('Method, class, or section'),
                      ),
                      onChanged: (_) {
                        _debounce?.cancel();
                        _debounce = Timer(
                          const Duration(milliseconds: 160),
                          _submit,
                        );
                      },
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 8),
                    DropdownButton<String>(
                      isExpanded: true,
                      value: _selection?.id ?? '',
                      items: [
                        DropdownMenuItem(
                          value: '',
                          child: Text(context.tr('All installed libraries')),
                        ),
                        for (final doc in widget.library.installed)
                          DropdownMenuItem(
                            value: doc.source.id,
                            child: Text(doc.source.label),
                          ),
                      ],
                      onChanged: (id) {
                        _selection = widget.library.installed
                            .where((doc) => doc.source.id == id)
                            .firstOrNull
                            ?.source;
                        _submit();
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _results == null
                    ? ListView(
                        children: [
                          for (final doc in widget.library.installed)
                            if (_selection == null || _selection == doc.source)
                              ListTile(
                                title: Text(doc.source.label),
                                subtitle: Text(context.tr('Table of contents')),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => _openPage(
                                  doc,
                                  DocumentationLocation(doc.home),
                                ),
                              ),
                        ],
                      )
                    : FutureBuilder(
                        future: _results,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return Center(child: CircularProgressIndicator());
                          }
                          if (snapshot.hasError) {
                            return Center(
                              child: TextButton(
                                onPressed: () {
                                  _indexes.clear();
                                  _submit();
                                },
                                child: Text(
                                  context.tr('Could not read the index. Retry'),
                                ),
                              ),
                            );
                          }
                          final matches = snapshot.data ?? [];
                          if (matches.isEmpty) {
                            return Center(
                              child: Text(
                                context.tr(
                                  'No matches in the downloaded libraries',
                                ),
                              ),
                            );
                          }
                          return ListView.builder(
                            itemCount: matches.length,
                            itemBuilder: (context, index) {
                              final hit = matches[index];
                              return ListTile(
                                title: Text(
                                  hit.entry.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${hit.document.source.label} · ${context.tr(hit.entry.context)}',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () =>
                                    _openPage(hit.document, hit.entry.location),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
