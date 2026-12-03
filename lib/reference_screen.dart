import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'catalog.dart';
import 'method_details.dart';
import 'native_docs.dart';
import 'reading_theme.dart';

enum _Section {
  reference('Справочник', Icons.menu_book_outlined),
  offline('Офлайн', Icons.download_done_outlined);

  const _Section(this.label, this.icon);

  final String label;
  final IconData icon;
}

class ReferenceScreen extends StatefulWidget {
  const ReferenceScreen({
    super.key,
    required this.catalog,
    required this.readingTheme,
    required this.onThemeChanged,
    required this.openDocs,
  });

  final Catalog catalog;
  final ReadingTheme readingTheme;
  final ValueChanged<ReadingTheme> onThemeChanged;
  final DocumentationOpener openDocs;

  @override
  State<ReferenceScreen> createState() => _ReferenceScreenState();
}

class _ReferenceScreenState extends State<ReferenceScreen> {
  final _query = TextEditingController();
  final _searchFocus = FocusNode();
  _Section _section = _Section.reference;
  Language? _language = Language.python;
  String? _type = 'str';
  String? _selection;

  ReadingColors get _palette => ReadingColors.of(widget.readingTheme);

  @override
  void dispose() {
    _query.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _selectSection(int index) {
    _searchFocus.unfocus();
    setState(() => _section = _Section.values[index]);
  }

  void _selectLanguage(Language? language) => setState(() {
    _language = language;
    _type = null;
    _selection = null;
  });

  void _selectType(String? type) => setState(() {
    _type = type == '' ? null : type;
    _selection = null;
  });

  void _focusSearch() {
    if (_section == _Section.offline) {
      setState(() => _section = _Section.reference);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    } else {
      _searchFocus.requestFocus();
    }
  }

  Future<void> _showOfficial(MethodCard method) async {
    var opened = false;
    try {
      opened = await widget.openDocs(method.documentation);
    } on Exception {
      opened = false;
    }
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Не удалось открыть браузер'),
        action: SnackBarAction(
          label: 'Копировать ссылку',
          onPressed: () => Clipboard.setData(
            ClipboardData(text: method.documentation.toString()),
          ),
        ),
      ),
    );
  }

  void _openMethod(MethodCard method, {required bool wide}) {
    setState(() => _selection = method.id);
    if (wide) return;
    _searchFocus.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Карточка метода')),
          body: SafeArea(
            top: false,
            child: MethodDetails(
              method: method,
              palette: _palette,
              openDocs: () => _showOfficial(method),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matches = widget.catalog.search(
      query: _query.text,
      language: _language,
      type: _type,
    );
    final selection = matches
        .where((method) => method.id == _selection)
        .firstOrNull;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _focusSearch,
      },
      child: Focus(
        child: Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => constraints.maxWidth >= 1050
                  ? _wide(matches, selection ?? matches.firstOrNull)
                  : _compact(matches, constraints.maxHeight),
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
              Expanded(child: _offline())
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
                      ? const Center(child: Text('Выбери метод в списке'))
                      : MethodDetails(
                          method: selection,
                          palette: _palette,
                          openDocs: () => _showOfficial(selection),
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _compact(List<MethodCard> matches, double height) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Column(
      children: [
        if (!keyboard || height > 505) _header(wide: false),
        if (_section == _Section.reference)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 1),
            child: Column(
              children: [
                _searchBox(wide: false),
                if (height > 325) ...[
                  const SizedBox(height: 8),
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
        if (!keyboard)
          NavigationBar(
            height: 67,
            selectedIndex: _section.index,
            onDestinationSelected: _selectSection,
            destinations: [
              for (final section in _Section.values)
                NavigationDestination(
                  icon: Icon(section.icon),
                  label: section.label,
                ),
            ],
          ),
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
              child: _section == _Section.reference
                  ? Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 535),
                        child: _searchBox(wide: true),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          if (wide) const SizedBox(width: 14),
          PopupMenuButton<ReadingTheme>(
            tooltip: 'Тема оформления',
            initialValue: widget.readingTheme,
            icon: Icon(widget.readingTheme.icon, color: _palette.accent),
            onSelected: widget.onThemeChanged,
            itemBuilder: (context) => [
              for (final theme in ReadingTheme.values)
                PopupMenuItem(
                  value: theme,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(theme.icon),
                    title: Text(theme.label),
                  ),
                ),
            ],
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

  Widget _searchBox({required bool wide}) => TextField(
    key: const ValueKey('catalog-search'),
    controller: _query,
    focusNode: _searchFocus,
    onChanged: (_) => setState(() => _selection = null),
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      filled: true,
      fillColor: _palette.surface,
      hintText: 'Метод, класс или задача',
      hintStyle: TextStyle(color: _palette.muted, fontSize: 14),
      prefixIcon: const Icon(Icons.search, size: 20),
      suffixIcon: _query.text.isNotEmpty
          ? IconButton(
              tooltip: 'Очистить поиск',
              onPressed: () => setState(() {
                _query.clear();
                _selection = null;
              }),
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
          _railLabel('Язык'),
          for (final language in [null, ...Language.values])
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: _choice(
                language?.label ?? 'Все языки',
                selected: language == _language,
                onTap: () => _selectLanguage(language),
              ),
            ),
          const SizedBox(height: 11),
          _railLabel('Классы'),
          for (final type in [null, ...widget.catalog.types(_language)])
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: _choice(
                type ?? 'Все классы',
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
      title: Text(section.label),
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
                  language?.label ?? 'Все языки',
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
          Text('Класс', style: TextStyle(color: _palette.muted, fontSize: 13)),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const ValueKey('class-filter'),
                value: _type ?? '',
                isExpanded: true,
                onChanged: _selectType,
                items: [
                  const DropdownMenuItem(value: '', child: Text('Все классы')),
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
    final title = _query.text.trim().isNotEmpty
        ? 'Результаты'
        : _type == null
        ? 'Методы'
        : 'Методы $_type';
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
                semanticsLabel: 'Карточек: ${matches.length}',
                style: _palette.mono(size: 13, color: _palette.muted),
              ),
            ],
          ),
        ),
        Expanded(
          child: matches.isEmpty
              ? const Center(child: Text('Методы по этим условиям не найдены'))
              : ListView.separated(
                  key: ValueKey((_language, _type, _query.text)),
                  padding: const EdgeInsets.fromLTRB(16, 1, 16, 16),
                  itemCount: matches.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final method = matches[index];
                    return _ResultTile(
                      key: ValueKey(method.id),
                      method: method,
                      palette: _palette,
                      selected: method.id == selection?.id,
                      showClass:
                          _type == null || method.language == Language.java,
                      onOpen: () => _openMethod(method, wide: wide),
                      onDocs: () => _showOfficial(method),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _offline() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        'Офлайн-справочник',
        style: TextStyle(
          color: _palette.ink,
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Карточки, поиск и примеры доступны на этом устройстве. '
        'Для перехода к первоисточнику откроется браузер.',
        style: TextStyle(color: _palette.muted, height: 1.45),
      ),
      const SizedBox(height: 16),
      for (final language in Language.values)
        Card(
          color: _palette.surface,
          child: ListTile(
            leading: Icon(Icons.offline_pin_outlined, color: _palette.accent),
            title: Text(language.label),
            subtitle: Text(
              'Карточек: ${widget.catalog.forLanguage(language).length}',
            ),
            trailing: const Icon(Icons.check, semanticLabel: 'Доступно'),
          ),
        ),
    ],
  );
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    super.key,
    required this.method,
    required this.palette,
    required this.selected,
    required this.showClass,
    required this.onOpen,
    required this.onDocs,
  });

  final MethodCard method;
  final ReadingColors palette;
  final bool selected;
  final bool showClass;
  final VoidCallback onOpen;
  final VoidCallback onDocs;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? palette.tint : palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: palette.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 3, 7, 9),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton(
                    onPressed: onDocs,
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(10, 39),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            method.qualifiedName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: palette
                                .mono(size: 15, color: palette.accent)
                                .copyWith(decoration: TextDecoration.underline),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(Icons.open_in_new, size: 13),
                      ],
                    ),
                  ),
                  Text(
                    method.summary,
                    style: TextStyle(color: palette.muted, fontSize: 13),
                  ),
                  if (showClass && method.language == Language.java) ...[
                    const SizedBox(height: 4),
                    Text(
                      method.signature,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: palette.mono(size: 11, color: palette.muted),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              key: ValueKey('open-${method.id}'),
              tooltip: 'Открыть карточку ${method.qualifiedName}',
              onPressed: onOpen,
              icon: Icon(Icons.chevron_right, color: palette.accent),
            ),
          ],
        ),
      ),
    ),
  );
}
