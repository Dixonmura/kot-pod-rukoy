import 'languages/localization.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'catalog.dart';
import 'copy_text_button.dart';
import 'home_tabs.dart';
import 'languages/packs.dart';
import 'method_details.dart';
import 'method_pdf_preview.dart';
import 'native_docs.dart';
import 'offline/library.dart';
import 'offline/library_panel.dart';
import 'offline/reader.dart';
import 'offline/search.dart';
import 'offline/search_screen.dart';
import 'offline/sources.dart';
import 'offline/storage.dart';
import 'offline/translations.dart';
import 'profile.dart';
import 'reading_theme.dart';
import 'search_layout.dart';
import 'settings_screen.dart';

enum _TransferAction { export, import }

enum _Section {
  reference('Reference', Icons.menu_book_outlined),
  favorites('Favorites', Icons.bookmark_outline),
  offline('Offline', Icons.download_done_outlined);

  const _Section(this.label, this.icon);

  final String label;
  final IconData icon;
}

class ReferenceScreen extends StatefulWidget {
  const ReferenceScreen({
    super.key,
    required this.catalog,
    required this.profile,
    required this.openDocs,
    this.library,
    this.languages,
  });

  final Catalog catalog;
  final ProfileController profile;
  final DocumentationOpener openDocs;
  final DocumentationLibrary? library;
  final LanguagePacks? languages;

  @override
  State<ReferenceScreen> createState() => _ReferenceScreenState();
}

class _ReferenceScreenState extends State<ReferenceScreen> {
  final _query = TextEditingController();
  final _searchFocus = FocusNode();
  bool _searchOpen = false;
  _Section _section = _Section.reference;
  DocumentationSource? _source = pythonDocs;
  String? _selectedType = 'str';
  String? _selection;
  ({
    InstalledDocumentation document,
    DocumentationLocation location,
    bool showOriginal,
  })?
  _openedPage;
  AppLanguage? _shownDocumentationLanguage;
  int _readerRevision = 0;
  final _librarySearch = LibrarySearch();
  List<InstalledDocumentation> _searchedDocuments = const [];
  String? _libraryQuery;
  LibraryKeywords _searchedKeywords = const {};
  Future<List<DocumentationMatch>>? _libraryResults;

  bool _showTab(DocumentationSource source) =>
      widget.profile.value.homeTabs.contains(source.id) &&
      (source.catalogLanguage != null || widget.library?[source] != null);

  DocumentationSource? get _activeSource {
    final source = _source;
    return source != null && _showTab(source) ? source : null;
  }

  Language? get _language => _activeSource?.catalogLanguage;
  String? get _type => _activeSource == _source ? _selectedType : null;

  InstalledDocumentation? get _selectedLibrary {
    final source = _activeSource;
    return source == null || source.catalogLanguage != null
        ? null
        : widget.library?[source];
  }

  bool get _hasLibraryContents =>
      _section == _Section.reference &&
      russianReference.containsKey(_activeSource);

  ({
    Catalog catalog,
    String query,
    Language? language,
    String? type,
    Set<String>? favorites,
  })?
  _previousSearch;
  List<MethodCard> _visibleMethods = const [];

  SearchLayout get _layout => widget.profile.value.searchLayout;
  bool get _inlineSearch =>
      _layout == SearchLayout.standard ||
      (_layout == SearchLayout.onDemand && _searchOpen);

  ReadingColors get _palette =>
      ReadingColors.of(widget.profile.value.theme, widget.profile.value.accent);

  ReadingStyle get _style => widget.profile.value.style;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = context.documentationLanguage;
    if (_shownDocumentationLanguage != language && _hasLibraryContents) {
      _openedPage = null;
    }
    _shownDocumentationLanguage = language;
  }

  @override
  void dispose() {
    _query.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _openSettings() {
    _searchFocus.unfocus();
    if (_searchOpen) setState(() => _searchOpen = false);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => SettingsScreen(
          profile: widget.profile,
          languages: widget.languages,
          libraryIdle: () => !(widget.library?.busy ?? false),
          openLibrary: () {
            Navigator.pop(routeContext);
            _selectSection(_Section.offline.index);
          },
        ),
      ),
    );
  }

  void _selectSection(int index) {
    _searchFocus.unfocus();
    setState(() {
      _searchOpen = false;
      _section = _Section.values[index];
    });
  }

  void _selectSource(DocumentationSource? source) => setState(() {
    final opensContents = russianReference.containsKey(source);
    if (opensContents) {
      _query.clear();
      _searchFocus.unfocus();
      _searchOpen = false;
    }
    if (_source != source || source == null || opensContents) {
      _source = source;
      _selectedType = null;
      _selection = null;
      _openedPage = null;
    }
  });

  void _selectType(String? type) => setState(() {
    _selectedType = type == '' ? null : type;
    _selection = null;
    _openedPage = null;
  });

  void _focusSearch() {
    if (_section != _Section.reference ||
        (_layout != SearchLayout.standard && !_searchOpen)) {
      setState(() {
        _section = _Section.reference;
        _searchOpen = _layout != SearchLayout.standard;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _selectQuery();
      });
    } else {
      _selectQuery();
    }
  }

  void _hideSearch() {
    _searchFocus.unfocus();
    setState(() => _searchOpen = false);
  }

  void _selectQuery() {
    _searchFocus.requestFocus();
    _query.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _query.text.length,
    );
  }

  void _clearSearch() => setState(() {
    _query.clear();
    _selection = null;
    _openedPage = null;
  });

  void _submitSearch({required bool wide}) {
    final query = _query.text.trim();
    if (query.isEmpty || _selectedLibrary != null) return;
    final matches = widget.catalog.search(
      query: query,
      language: _language,
      type: _type,
    );
    final name = query.toLowerCase().replaceFirst(RegExp(r'\(\)$'), '');
    final exact = matches
        .where(
          (method) =>
              method.qualifiedName.toLowerCase() == name ||
              method.name.toLowerCase() == name,
        )
        .toList();
    if (matches.length == 1) {
      _openMethod(matches.single, wide: wide);
    } else if (exact.length == 1) {
      _openMethod(exact.single, wide: wide);
    }
  }

  Future<void> _openLink(Uri uri) async {
    var opened = false;
    try {
      opened = await widget.openDocs(uri);
    } on Exception {
      opened = false;
    }
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.tr('Could not open the browser')),
        action: SnackBarAction(
          label: context.tr('Copy link'),
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: uri.toString())),
        ),
      ),
    );
  }

  void _openMethod(MethodCard method, {required bool wide}) {
    if (wide) {
      setState(() {
        _selection = method.id;
        _openedPage = null;
      });
      return;
    }
    _selection = method.id;
    if (_searchOpen) {
      _hideSearch();
    } else {
      _searchFocus.unfocus();
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(context.tr('Method details'))),
          body: SafeArea(
            top: false,
            child: MethodDetails(
              method: method,
              palette: _palette,
              openDocs: () => _openLink(method.documentation),
              openOffline: _offlineMethod(method),
              trailing: _bookmark(method),
            ),
          ),
        ),
      ),
    );
  }

  void _openLibraryPage(
    InstalledDocumentation document,
    DocumentationLocation location, {
    required bool wide,
    bool showOriginal = false,
  }) {
    if (wide) {
      _searchFocus.unfocus();
      setState(() {
        _openedPage = (
          document: document,
          location: location,
          showOriginal: showOriginal,
        );
        _readerRevision++;
      });
      return;
    }
    if (_searchOpen) {
      _hideSearch();
    } else {
      _searchFocus.unfocus();
    }
    openLocalPage(
      context,
      document,
      location,
      _openLink,
      showOriginal: showOriginal,
    );
  }

  List<MethodCard> _resultsForCurrentFilters() {
    if (_section == _Section.offline ||
        (_section == _Section.reference && _selectedLibrary != null)) {
      return const [];
    }
    final browsing = _section == _Section.reference;
    final search = (
      catalog: widget.catalog,
      query: browsing ? _query.text : '',
      language: browsing ? _language : null,
      type: browsing ? _type : null,
      favorites: browsing ? null : widget.profile.value.favorites,
    );
    if (search != _previousSearch) {
      _visibleMethods = search.catalog.search(
        query: search.query,
        language: search.language,
        type: search.type,
        favorites: search.favorites,
      );
      _previousSearch = search;
    }
    return _visibleMethods;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.library ?? const AlwaysStoppedAnimation(false),
    builder: (context, child) => _buildReference(context),
  );

  Widget _buildReference(BuildContext context) {
    final matches = _resultsForCurrentFilters();
    final selection = matches
        .where((method) => method.id == _selection)
        .firstOrNull;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _focusSearch,
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            if (_searchOpen && _layout != SearchLayout.standard) {
              _hideSearch();
              return KeyEventResult.handled;
            }
            if (_searchFocus.hasFocus && _query.text.isNotEmpty) {
              _clearSearch();
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: PopScope(
          canPop: !_searchOpen || _layout == SearchLayout.standard,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _searchOpen) _hideSearch();
          },
          child: Scaffold(
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => constraints.maxWidth >= 1050
                    ? _wide(matches, selection ?? matches.firstOrNull)
                    : _compact(
                        matches,
                        constraints.maxHeight,
                        useRail: constraints.maxWidth >= 600,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wide(List<MethodCard> matches, MethodCard? selection) => Column(
    children: [
      _header(wide: true),
      if (_section == _Section.reference)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: _homeTabs(),
        ),
      Divider(height: 1, color: _palette.border),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 218, child: _rail()),
            VerticalDivider(width: 1, color: _palette.border),
            if (_section == _Section.offline)
              Expanded(child: _offline(wide: true))
            else ...[
              Expanded(
                flex: 9,
                child: _results(matches, wide: true, selection: selection),
              ),
              VerticalDivider(width: 1, color: _palette.border),
              Expanded(flex: 11, child: _detailsPane(selection)),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _detailsPane(MethodCard? method) {
    final page = _openedPage;
    final library = _selectedLibrary;
    if (_section == _Section.reference &&
        _source == _activeSource &&
        page != null &&
        identical(widget.library?[page.document.source], page.document)) {
      return DocumentationPane(
        key: ValueKey(_readerRevision),
        document: page.document,
        location: page.location,
        openLink: _openLink,
        showOriginal: page.showOriginal,
      );
    }
    return ColoredBox(
      color: _palette.surface,
      child: method != null
          ? MethodDetails(
              method: method,
              palette: _palette,
              openDocs: () => _openLink(method.documentation),
              openOffline: _offlineMethod(method),
              trailing: _bookmark(method),
            )
          : Center(
              child: Text(
                _hasLibraryContents
                    ? context.docTr('Select a topic from the list')
                    : context.tr(
                        library == null
                            ? 'Select a method from the list'
                            : 'Select a topic from the list',
                      ),
              ),
            ),
    );
  }

  Widget _compact(
    List<MethodCard> matches,
    double height, {
    required bool useRail,
  }) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final content = Column(
      children: [
        if (height > 280 && (!keyboard || height > 505)) _header(wide: false),
        if (_section == _Section.reference)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 1),
            child: Column(
              children: [
                if (_inlineSearch) _activeSearch(wide: false),
                if (height > 325) ...[
                  if (_inlineSearch) const SizedBox(height: 8),
                  _homeTabs(),
                  if (_selectedLibrary == null) ...[
                    const SizedBox(height: 7),
                    _classPicker(),
                  ],
                ],
              ],
            ),
          ),
        Expanded(
          child: _section == _Section.offline
              ? _offline()
              : _results(matches, wide: false),
        ),
        if (_section == _Section.reference && _layout == SearchLayout.bottom)
          _bottomSearch(wide: false),
        if (!useRail && !keyboard && height > 230)
          NavigationBar(
            height: 67,
            selectedIndex: _section.index,
            onDestinationSelected: _selectSection,
            destinations: [
              for (final section in _Section.values)
                NavigationDestination(
                  icon: Icon(section.icon),
                  label: context.tr(section.label),
                ),
            ],
          ),
      ],
    );
    if (!useRail) return content;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NavigationRail(
          minWidth: 96,
          scrollable: true,
          backgroundColor: _palette.surface,
          labelType: NavigationRailLabelType.all,
          selectedIndex: _section.index,
          onDestinationSelected: _selectSection,
          destinations: [
            for (final section in _Section.values)
              NavigationRailDestination(
                icon: Icon(section.icon),
                label: Text(context.tr(section.label)),
              ),
          ],
        ),
        VerticalDivider(width: 1, color: _palette.border),
        Expanded(child: content),
      ],
    );
  }

  Widget _header({required bool wide}) => DecoratedBox(
    decoration: BoxDecoration(gradient: _palette.gradient),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: wide ? 22 : 16, vertical: 10),
      child: Row(
        children: [
          BrandMark(palette: _palette),
          const SizedBox(width: 10),
          if (wide)
            SizedBox(width: 192, child: _title())
          else
            Expanded(child: _title()),
          if (wide)
            Expanded(
              child: _section == _Section.reference && _inlineSearch
                  ? Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 535),
                        child: _activeSearch(wide: true),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          if (wide) const SizedBox(width: 14),
          if (_layout == SearchLayout.onDemand &&
              !_searchOpen &&
              _section == _Section.reference)
            IconButton(
              key: const ValueKey('activate-catalog-search'),
              tooltip: context.tr('Open search'),
              onPressed: _focusSearch,
              icon: Icon(Icons.search, color: _palette.accent),
            ),
          IconButton(
            tooltip: context.tr('Settings'),
            onPressed: _openSettings,
            icon: Icon(Icons.settings_outlined, color: _palette.accent),
          ),
        ],
      ),
    ),
  );

  Widget _title() => Text(
    context.displayName,
    style: TextStyle(
      fontSize: 20,
      letterSpacing: -0.55,
      fontWeight: FontWeight.w700,
      color: _palette.ink,
    ),
  );

  Widget _activeSearch({required bool wide}) => _layout == SearchLayout.standard
      ? _searchBox(wide: wide)
      : Row(
          children: [
            Expanded(child: _searchBox(wide: wide)),
            IconButton(
              tooltip: context.tr('Collapse search'),
              onPressed: _hideSearch,
              icon: const Icon(Icons.keyboard_arrow_down),
            ),
          ],
        );

  Widget _bottomSearch({required bool wide}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 5, 16, 8),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 490),
        child: _searchOpen
            ? _activeSearch(wide: wide)
            : OutlinedButton.icon(
                key: const ValueKey('activate-catalog-search'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: _palette.surface.withValues(alpha: .93),
                  side: BorderSide(
                    color: _palette.panelBorder,
                    width: _style.frameWidth,
                  ),
                ),
                icon: const Icon(Icons.search, size: 19),
                onPressed: _focusSearch,
                label: Text(
                  _query.text.isEmpty ? context.tr('Search') : _query.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
      ),
    ),
  );

  Widget _searchBox({required bool wide}) => TextField(
    key: const ValueKey('catalog-search'),
    controller: _query,
    focusNode: _searchFocus,
    onChanged: (_) => setState(() {
      _selection = null;
      _openedPage = null;
    }),
    onSubmitted: (_) => _submitSearch(wide: wide),
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      filled: true,
      fillColor: _palette.surface,
      hintText: _hasLibraryContents
          ? context.docTr('Command or topic')
          : context.tr(
              _selectedLibrary == null
                  ? 'Method, class, or task'
                  : 'Command or topic',
            ),
      hintStyle: TextStyle(color: _palette.muted, fontSize: 14),
      prefixIcon: const Icon(Icons.search, size: 20),
      suffixIcon: _query.text.isNotEmpty
          ? IconButton(
              tooltip: (_hasLibraryContents ? context.docTr : context.tr)(
                'Clear search',
              ),
              onPressed: _clearSearch,
              icon: const Icon(Icons.close, size: 18),
            )
          : wide
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 11),
              child: Text('Ctrl+K', style: _palette.mono(size: 11)),
            )
          : null,
      contentPadding: const EdgeInsets.symmetric(vertical: 10),
    ),
  );

  Widget _rail() => ColoredBox(
    color: _palette.surface,
    child: ListView(
      padding: const EdgeInsets.all(13),
      children: [
        for (final section in _Section.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: _navigationItem(section),
          ),
        if (_section == _Section.reference && _selectedLibrary == null) ...[
          const SizedBox(height: 16),
          _railLabel(context.tr('Classes')),
          for (final type in [null, ...widget.catalog.types(_language)])
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: _choice(
                type ?? context.tr('All classes'),
                selected: type == _type,
                code: type != null,
                onTap: () => _selectType(type),
              ),
            ),
        ],
      ],
    ),
  );

  Widget _navigationItem(_Section section) => Material(
    color: section == _section ? _palette.tint : _palette.surface,
    borderRadius: _style.controlCorners,
    child: ListTile(
      selected: section == _section,
      dense: true,
      visualDensity: VisualDensity.compact,
      leading: Icon(section.icon, size: 19),
      title: Text(context.tr(section.label)),
      onTap: () => _selectSection(section.index),
    ),
  );

  Widget _railLabel(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(9, 0, 4, 4),
    child: Text(
      label,
      style: TextStyle(
        color: _palette.muted,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _choice(
    String label, {
    required bool selected,
    required VoidCallback onTap,
    bool code = false,
  }) => Material(
    color: selected ? _palette.tint : _palette.surface,
    borderRadius: _style.controlCorners,
    child: ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -3),
      horizontalTitleGap: 6,
      selected: selected,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      title: Text(label, style: code ? _palette.mono(size: 13) : null),
      trailing: selected ? const Icon(Icons.chevron_right, size: 16) : null,
      onTap: onTap,
    ),
  );

  Widget _homeTabs() => HomeTabs(
    sources: [
      pythonDocs,
      javaDocs,
      ...documentationSources.where((source) => source.catalogLanguage == null),
    ].where(_showTab).toList(),
    selected: _activeSource,
    onSelected: _selectSource,
    palette: _palette,
  );

  Widget _classPicker() => DecoratedBox(
    decoration: BoxDecoration(
      color: _palette.surface,
      border: Border.all(color: _palette.panelBorder, width: _style.frameWidth),
      borderRadius: _style.controlCorners,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Icon(Icons.layers_outlined, size: 17, color: _palette.accent),
          const SizedBox(width: 7),
          Text(
            context.tr('Class'),
            style: TextStyle(color: _palette.muted, fontSize: 13),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const ValueKey('class-filter'),
                value: _type ?? '',
                isExpanded: true,
                onChanged: _selectType,
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(context.tr('All classes')),
                  ),
                  for (final type in widget.catalog.types(_language))
                    DropdownMenuItem(
                      value: type,
                      child: Text(type, style: _palette.mono(size: 13)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _results(
    List<MethodCard> matches, {
    required bool wide,
    MethodCard? selection,
  }) {
    final library = widget.library;
    final selected = _selectedLibrary;
    final query = _query.text.trim();
    if (selected != null && _hasLibraryContents) {
      final translation = context.translationFor(selected.source);
      final russian = context.documentationLanguage == AppLanguage.ru;
      if (query.isEmpty || (russian && translation == null)) {
        return _contents(selected, wide: wide, translation: translation);
      }
      if (russian && translation != null) {
        final topics = [
          for (final entry in translation.topics.entries)
            if (entry.key != (selected.home, ''))
              DocumentationEntry(
                entry.value.title,
                '',
                DocumentationLocation(entry.key.$1, entry.key.$2),
              ),
        ];
        final hits = searchDocumentation(
          {selected: topics},
          query,
          keywords: {selected.source.id: translation.keywords},
        );
        return _resultList(matches, wide: wide, libraryMatches: hits);
      }
    }
    if (_section != _Section.reference ||
        library == null ||
        _type != null ||
        (selected == null && query.isEmpty)) {
      return _resultList(matches, wide: wide, selection: selection);
    }
    final source = _activeSource;
    final documents = library.installed
        .where((document) => source == null || source == document.source)
        .toList();
    if (documents.isEmpty) {
      return _resultList(matches, wide: wide, selection: selection);
    }
    final keywords = context.documentationKeywords;
    if (_libraryResults == null ||
        _libraryQuery != query ||
        !listEquals(_searchedDocuments, documents) ||
        !mapEquals(_searchedKeywords, keywords)) {
      _libraryQuery = query;
      _searchedDocuments = documents;
      _searchedKeywords = keywords;
      _librarySearch.retain(library.installed);
      final request = Future<List<DocumentationMatch>>.delayed(
        Duration(milliseconds: query.isEmpty ? 0 : 160),
        () {
          if (!mounted ||
              _libraryQuery != query ||
              _searchedDocuments != documents) {
            return const <DocumentationMatch>[];
          }
          return _librarySearch.find(documents, query, keywords: keywords);
        },
      );
      _libraryResults = request;
    }
    return FutureBuilder<List<DocumentationMatch>>(
      future: _libraryResults,
      builder: (context, snapshot) => _resultList(
        matches,
        wide: wide,
        selection: selection,
        libraryMatches: snapshot.connectionState == ConnectionState.done
            ? snapshot.data ?? const []
            : const [],
        searchingLibraries: snapshot.connectionState != ConnectionState.done,
        libraryError:
            snapshot.connectionState == ConnectionState.done &&
            snapshot.hasError,
      ),
    );
  }

  Widget _contents(
    InstalledDocumentation document, {
    required bool wide,
    required LibraryTranslation? translation,
  }) {
    final language = context.documentationLanguage;
    final russian = language == AppLanguage.ru;
    final location = DocumentationLocation(document.home);
    final hasRussianContents =
        translation?.topics.containsKey((document.home, '')) ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(17, 10, 12, 3),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    context.docTr('Table of contents'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              if (russian)
                IconButton(
                  tooltip: context.docTr('English contents'),
                  icon: const Icon(Icons.translate),
                  onPressed: () => _openLibraryPage(
                    document,
                    location,
                    wide: wide,
                    showOriginal: true,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: russian && !hasRussianContents
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          context.docTr(
                            'Download the Russian reference to open this table of contents.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: () =>
                              _selectSection(_Section.offline.index),
                          child: Text(context.docTr('Offline libraries')),
                        ),
                      ],
                    ),
                  ),
                )
              : DocumentationReader(
                  key: PageStorageKey((document, language)),
                  document: document,
                  location: location,
                  openLink: _openLink,
                  onOpenPage: (document, location) =>
                      _openLibraryPage(document, location, wide: wide),
                ),
        ),
        if (wide && _layout == SearchLayout.bottom) _bottomSearch(wide: true),
      ],
    );
  }

  Widget _resultList(
    List<MethodCard> matches, {
    required bool wide,
    MethodCard? selection,
    List<DocumentationMatch> libraryMatches = const [],
    bool searchingLibraries = false,
    bool libraryError = false,
  }) {
    final favorites = _section == _Section.favorites;
    final palette = _palette;
    final selected = favorites ? null : _selectedLibrary;
    final count = matches.length + libraryMatches.length;
    final title = favorites
        ? context.tr('Favorites')
        : _query.text.trim().isNotEmpty
        ? _hasLibraryContents
              ? context.docTr('Results')
              : context.tr('Results')
        : selected != null
        ? selected.source.label
        : _type == null
        ? context.tr('Methods')
        : context.tr('{type} methods', {'type': _type!});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(17, 12, 17, 8),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: _palette.ink,
                      fontSize: 21,
                      letterSpacing: -0.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Text(
                '$count',
                semanticsLabel:
                    (_hasLibraryContents ? context.docTr : context.tr)(
                      selected != null || libraryMatches.isNotEmpty
                          ? '{count} results'
                          : '{count} cards',
                      {'count': count},
                    ),
                style: _palette.mono(size: 13, color: _palette.muted),
              ),
            ],
          ),
        ),
        if (favorites) _transferActions(),
        if (selected != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _hasLibraryContents
                    ? _clearSearch
                    : () => _openLibraryPage(
                        selected,
                        DocumentationLocation(selected.home),
                        wide: wide,
                      ),
                icon: const Icon(Icons.menu_book_outlined),
                label: Text(
                  _hasLibraryContents
                      ? context.docTr('Table of contents')
                      : context.tr('Table of contents'),
                ),
              ),
            ),
          ),
        if (searchingLibraries) const LinearProgressIndicator(minHeight: 2),
        if (libraryError)
          TextButton(
            onPressed: () => setState(() => _libraryResults = null),
            child: Text(
              (_hasLibraryContents ? context.docTr : context.tr)(
                'Could not read the index. Retry',
              ),
            ),
          ),
        Expanded(
          child: count == 0
              ? searchingLibraries || libraryError
                    ? const SizedBox.shrink()
                    : _emptyResults(favorites: favorites)
              : ListView.builder(
                  key: PageStorageKey((
                    _section,
                    _activeSource?.id,
                    _type,
                    _query.text,
                  )),
                  padding: const EdgeInsets.fromLTRB(16, 1, 16, 16),
                  itemCount: count,
                  itemBuilder: (context, index) {
                    if (index >= matches.length) {
                      return DocumentationMatchTile(
                        hit: libraryMatches[index - matches.length],
                        documentationLabels: _hasLibraryContents,
                        open: (document, location) =>
                            _openLibraryPage(document, location, wide: wide),
                      );
                    }
                    final method = matches[index];
                    return _ResultTile(
                      key: ValueKey(method.id),
                      method: method,
                      palette: palette,
                      selected: method.id == selection?.id,
                      onOpen: () => _openMethod(method, wide: wide),
                    );
                  },
                ),
        ),
        if (wide && !favorites && _layout == SearchLayout.bottom)
          _bottomSearch(wide: true),
      ],
    );
  }

  Widget _emptyResults({required bool favorites}) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            favorites
                ? context.tr('Bookmark a method from its details')
                : (_hasLibraryContents ? context.docTr : context.tr)(
                    _activeSource?.catalogLanguage == null
                        ? 'No results match these filters'
                        : 'No methods match these filters',
                  ),
            textAlign: TextAlign.center,
          ),
          if (!favorites &&
              _query.text.trim().isNotEmpty &&
              (_activeSource != null || _type != null))
            TextButton(
              onPressed: () => _selectSource(null),
              child: Text(
                (_hasLibraryContents ? context.docTr : context.tr)(
                  'Search all sources',
                ),
              ),
            ),
        ],
      ),
    ),
  );

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save(Future<void> Function() action, {String? message}) async {
    final failure = context.tr('Could not save the changes');
    try {
      await action();
      if (message != null) _notice(message);
    } on Exception {
      _notice(failure);
    } on StateError {
      _notice(failure);
    }
  }

  Widget _bookmark(MethodCard method) => ValueListenableBuilder(
    valueListenable: widget.profile,
    builder: (context, profile, child) {
      final selected = profile.favorites.contains(method.id);
      return IconButton(
        key: const ValueKey('bookmark-method'),
        tooltip: selected
            ? context.tr('Remove from favorites')
            : context.tr('Add to favorites'),
        isSelected: selected,
        onPressed: () => _save(() => widget.profile.toggleFavorite(method.id)),
        icon: const Icon(Icons.bookmark_outline),
        selectedIcon: const Icon(Icons.bookmark),
      );
    },
  );

  Widget _transferActions() {
    final methods = _resultsForCurrentFilters();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Wrap(
        spacing: 4,
        children: [
          CopyTextButton(
            text: [for (final method in methods) formatMethodForSharing(method)]
                .join('\n\n—\n\n'),
            tooltip: context.tr('Copy favorites'),
          ),
          if (methods.isNotEmpty)
            TextButton.icon(
              onPressed: () => _exportFavoritesPdf(methods),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('PDF'),
            ),
          PopupMenuButton<_TransferAction>(
            tooltip: context.tr('Transfer between devices'),
            icon: const Icon(Icons.swap_horiz),
            onSelected: (action) async {
              switch (action) {
                case _TransferAction.export:
                  final copied = context.tr('Transfer code copied');
                  if (await copyPlainText(
                    context,
                    widget.profile.value.exportFavorites(),
                  )) {
                    _notice(copied);
                  }
                case _TransferAction.import:
                  _importFavorites();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _TransferAction.export,
                child: Text(context.tr('Copy transfer code')),
              ),
              PopupMenuItem(
                value: _TransferAction.import,
                child: Text(context.tr('Import transfer code')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _exportFavoritesPdf(List<MethodCard> methods) async {
    if (methods.length == 1) {
      await previewMethodPdf(context, methods);
      return;
    }
    final selected = methods.map((method) => method.id).toSet();
    final picked = await showDialog<List<MethodCard>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSelection) => AlertDialog(
          title: Text(context.tr('Choose cards for the PDF')),
          content: SizedBox(
            width: 440,
            height: MediaQuery.sizeOf(context).height * .46,
            child: ListView.builder(
              itemCount: methods.length,
              itemBuilder: (context, index) {
                final method = methods[index];
                return CheckboxListTile(
                  value: selected.contains(method.id),
                  title: Text(
                    method.qualifiedName,
                    textDirection: TextDirection.ltr,
                  ),
                  subtitle: Text(method.language.label),
                  onChanged: (checked) => setSelection(() {
                    if (checked == true) {
                      selected.add(method.id);
                    } else {
                      selected.remove(method.id);
                    }
                  }),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(context, [
                      for (final method in methods)
                        if (selected.contains(method.id)) method,
                    ]),
              child: Text(context.tr('PDF preview')),
            ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) await previewMethodPdf(context, picked);
  }

  Future<void> _importFavorites() async {
    var code = '';
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Transfer favorites')),
        scrollable: true,
        content: TextField(
          minLines: 3,
          maxLines: 6,
          onChanged: (value) => code = value,
          decoration: InputDecoration(
            labelText: context.tr('Code from another device'),
            alignLabelWithHint: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, code),
            child: Text(context.tr('Add')),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    try {
      final ids = LibraryProfile.importFavorites(result, widget.catalog);
      await _save(
        () => widget.profile.mergeFavorites(ids),
        message: context.tr('Favorites updated'),
      );
    } on FormatException catch (error) {
      if (mounted) _notice(context.tr(error.message));
    }
  }

  Widget _offline({bool wide = false}) => LibraryPanel(
    library: widget.library,
    profile: widget.profile,
    openLink: _openLink,
    wide: wide,
  );

  VoidCallback? _offlineMethod(MethodCard method) {
    final source = DocumentationSource.forLanguage(method.language);
    final document = widget.library?[source];
    if (document == null) return null;
    final location = methodInLibrary(document, method.documentation);
    if (location == null) return null;
    return () => openLocalPage(
      context,
      document,
      location,
      _openLink,
      note: context.documentationLanguage == AppLanguage.en ? null : method,
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    super.key,
    required this.method,
    required this.palette,
    required this.selected,
    required this.onOpen,
  });

  final MethodCard method;
  final ReadingColors palette;
  final bool selected;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final appearance = ReadingAppearance.of(context).style;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? palette.tint : palette.surface,
        elevation: appearance.elevation,
        shape: RoundedRectangleBorder(
          borderRadius: appearance.panelCorners,
          side: BorderSide(
            color: palette.panelBorder,
            width: appearance.frameWidth,
          ),
        ),
        child: InkWell(
          key: ValueKey('open-${method.id}'),
          borderRadius: appearance.panelCorners,
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 10, 12, 11),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        method.qualifiedName,
                        textDirection: TextDirection.ltr,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: palette.mono(size: 15, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        method.summary,
                        textDirection: context.documentationDirection,
                        style: TextStyle(color: palette.muted, fontSize: 13),
                      ),
                      if (method.language == Language.java) ...[
                        const SizedBox(height: 4),
                        Text(
                          method.signature,
                          textDirection: TextDirection.ltr,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: palette.mono(size: 11, color: palette.muted),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, color: palette.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
