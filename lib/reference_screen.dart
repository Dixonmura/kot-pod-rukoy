import 'languages/localization.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'catalog.dart';
import 'copy_text_button.dart';
import 'languages/packs.dart';
import 'method_details.dart';
import 'native_docs.dart';
import 'offline/library.dart';
import 'offline/library_panel.dart';
import 'offline/reader.dart';
import 'offline/search.dart';
import 'offline/search_screen.dart';
import 'offline/sources.dart';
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
  Language? _language = Language.python;
  String? _type = 'str';
  String? _selection;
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

  void _selectLanguage(Language? language) => setState(() {
    if (_language != language || language == null) {
      _language = language;
      _type = null;
      _selection = null;
    }
  });

  void _selectType(String? type) => setState(() {
    _type = type == '' ? null : type;
    _selection = null;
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
  });

  void _submitSearch({required bool wide}) {
    final query = _query.text.trim();
    if (query.isEmpty) return;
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
      setState(() => _selection = method.id);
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

  List<MethodCard> _resultsForCurrentFilters() {
    if (_section == _Section.offline) return const [];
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
  Widget build(BuildContext context) {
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
              Expanded(
                flex: 11,
                child: ColoredBox(
                  color: _palette.surface,
                  child: selection == null
                      ? Center(
                          child: Text(
                            context.tr('Select a method from the list'),
                          ),
                        )
                      : MethodDetails(
                          method: selection,
                          palette: _palette,
                          openDocs: () => _openLink(selection.documentation),
                          openOffline: _offlineMethod(selection),
                          trailing: _bookmark(selection),
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );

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
                  _languagePicker(),
                  const SizedBox(height: 7),
                  _classPicker(),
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
    'Кот под рукой',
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
                  side: BorderSide(color: _palette.codeBorder),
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
    onChanged: (_) => setState(() => _selection = null),
    onSubmitted: (_) => _submitSearch(wide: wide),
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      filled: true,
      fillColor: _palette.surface,
      hintText: context.tr('Method, class, or task'),
      hintStyle: TextStyle(color: _palette.muted, fontSize: 14),
      prefixIcon: const Icon(Icons.search, size: 20),
      suffixIcon: _query.text.isNotEmpty
          ? IconButton(
              tooltip: context.tr('Clear search'),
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
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: _palette.border),
        borderRadius: BorderRadius.circular(13),
      ),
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
        if (_section == _Section.reference) ...[
          const SizedBox(height: 16),
          _railLabel(context.tr('Language')),
          for (final language in [null, ...Language.values])
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: _choice(
                language?.label ?? context.tr('All languages'),
                selected: language == _language,
                onTap: () => _selectLanguage(language),
              ),
            ),
          const SizedBox(height: 11),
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
    borderRadius: BorderRadius.circular(9),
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
    borderRadius: BorderRadius.circular(8),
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

  Widget _languagePicker() => Container(
    decoration: BoxDecoration(
      color: _palette.tint,
      borderRadius: BorderRadius.circular(11),
    ),
    padding: const EdgeInsets.all(3),
    child: Row(
      children: [
        for (final language in [null, ...Language.values])
          Expanded(
            child: Semantics(
              selected: language == _language,
              child: TextButton(
                onPressed: () => _selectLanguage(language),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  minimumSize: const Size(0, 39),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  backgroundColor: language == _language
                      ? _palette.surface
                      : null,
                  foregroundColor: language == _language
                      ? _palette.accent
                      : _palette.muted,
                ),
                child: Text(
                  language?.label ?? context.tr('All languages'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _classPicker() => DecoratedBox(
    decoration: BoxDecoration(
      color: _palette.surface,
      border: Border.all(color: _palette.border),
      borderRadius: BorderRadius.circular(11),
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
    final favorites = _section == _Section.favorites;
    final palette = _palette;
    final title = favorites
        ? context.tr('Favorites')
        : _query.text.trim().isNotEmpty
        ? context.tr('Results')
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
                '${matches.length}',
                semanticsLabel: context.tr('{count} cards', {
                  'count': matches.length,
                }),
                style: _palette.mono(size: 13, color: _palette.muted),
              ),
            ],
          ),
        ),
        if (favorites) _transferActions() else _librarySearchAction(),
        Expanded(
          child: matches.isEmpty
              ? _emptyResults(favorites: favorites)
              : ListView.builder(
                  key: PageStorageKey((
                    _section,
                    _language,
                    _type,
                    _query.text,
                  )),
                  padding: const EdgeInsets.fromLTRB(16, 1, 16, 16),
                  itemCount: matches.length,
                  itemBuilder: (context, index) {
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
                : context.tr('No methods match these filters'),
            textAlign: TextAlign.center,
          ),
          if (!favorites &&
              _query.text.trim().isNotEmpty &&
              (_language != null || _type != null))
            TextButton(
              onPressed: () => _selectLanguage(null),
              child: Text(context.tr('Search all languages and classes')),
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

  Widget _transferActions() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
    child: Wrap(
      spacing: 4,
      children: [
        CopyTextButton(
          text: [
            for (final method in _resultsForCurrentFilters())
              formatMethodForSharing(method),
          ].join('\n\n—\n\n'),
          tooltip: context.tr('Copy favorites'),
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
            border: OutlineInputBorder(),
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

  Widget _offline({bool wide = false}) =>
      LibraryPanel(library: widget.library, openLink: _openLink, wide: wide);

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

  Widget _librarySearchAction() {
    final library = widget.library;
    if (library == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: library,
      builder: (context, child) {
        if (library.installed.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.manage_search_outlined, size: 20),
              label: Text(context.tr('Search offline libraries')),
              onPressed: () {
                final language = _language;
                final source = language == null || _query.text.trim().isEmpty
                    ? null
                    : DocumentationSource.forLanguage(language);
                _searchFocus.unfocus();
                openLibrarySearch(
                  context,
                  library,
                  _openLink,
                  query: _query.text,
                  selected: source != null && library[source] != null
                      ? source
                      : null,
                );
              },
            ),
          ),
        );
      },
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Material(
      color: selected ? palette.tint : palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.border),
      ),
      child: InkWell(
        key: ValueKey('open-${method.id}'),
        borderRadius: BorderRadius.circular(12),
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
