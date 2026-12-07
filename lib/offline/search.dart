import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

import 'storage.dart';
import 'sources.dart';

typedef LibraryKeywords = Map<String, Map<(String, String), String>>;

class DocumentationLocation {
  const DocumentationLocation(this.path, [this.fragment = '']);

  final String path;
  final String fragment;

  static DocumentationLocation? resolve(String current, String link) {
    try {
      const host = 'library.invalid';
      final base = Uri(
        scheme: 'https',
        host: host,
        pathSegments: current.split('/'),
      );
      final target = base.resolve(link);
      if (target.host != host || target.scheme != base.scheme) return null;
      final path = target.pathSegments.join('/');
      return safeDocumentationPath(path) == path
          ? DocumentationLocation(path, Uri.decodeComponent(target.fragment))
          : null;
    } on FormatException {
      return null;
    }
  }
}

class DocumentationEntry {
  DocumentationEntry(
    this.title,
    this.context,
    this.location, {
    String? shortName,
  }) : _fullName = _key(title),
       _shortName = _key(shortName ?? title.split('.').last),
       _terms = '${title.toLowerCase()} ${context.toLowerCase()}';

  final String title;
  final String context;
  final DocumentationLocation location;
  final String _fullName;
  final String _shortName;
  final String _terms;

  static String _key(String value) =>
      value.trim().toLowerCase().replaceAll(' ', '');

  int? rank(
    String exact,
    String identifier,
    List<String> words, {
    String? localized,
  }) {
    if (_fullName == exact) return 0;
    if (_shortName == exact) return 1;
    if (_identifier(_fullName) == identifier ||
        _identifier(_shortName) == identifier) {
      return 2;
    }
    if (_fullName.startsWith(identifier) || _shortName.startsWith(identifier)) {
      return 3;
    }
    if (_fullName.contains(identifier)) return 4;
    if (words.every(
      (word) => _terms.contains(word) || (localized?.contains(word) ?? false),
    )) {
      return 5;
    }
    return null;
  }
}

String _identifier(String input) {
  final parameters = input.indexOf('(');
  return parameters < 1 ? input : input.substring(0, parameters);
}

class DocumentationMatch {
  const DocumentationMatch(this.document, this.entry);

  final InstalledDocumentation document;
  final DocumentationEntry entry;
}

List<DocumentationMatch> searchDocumentation(
  Map<InstalledDocumentation, List<DocumentationEntry>> indexes,
  String query, {
  int limit = 100,
  LibraryKeywords keywords = const {},
}) {
  final exact = DocumentationEntry._key(query);
  if (exact.isEmpty) return const [];
  final identifier = _identifier(exact);
  final words = query.toLowerCase().trim().split(RegExp(r'\s+'));
  final ranked = List.generate(6, (_) => <DocumentationMatch>[]);
  for (final index in indexes.entries) {
    final localized = keywords[index.key.source.id];
    for (final entry in index.value) {
      final rank = entry.rank(
        exact,
        identifier,
        words,
        localized: localized?[(entry.location.path, entry.location.fragment)],
      );
      if (rank != null && ranked[rank].length < limit) {
        ranked[rank].add(DocumentationMatch(index.key, entry));
      }
    }
  }
  return ranked.expand((bucket) => bucket).take(limit).toList();
}

class LibrarySearch {
  final _indexes = <InstalledDocumentation, Future<List<DocumentationEntry>>>{};

  void retain(Iterable<InstalledDocumentation> installed) =>
      _indexes.removeWhere((document, _) => !installed.contains(document));

  Future<List<DocumentationMatch>> find(
    Iterable<InstalledDocumentation> documents,
    String query, {
    LibraryKeywords keywords = const {},
  }) async {
    final indexes = <InstalledDocumentation, List<DocumentationEntry>>{};
    Exception? failure;
    for (final document in documents) {
      try {
        indexes[document] = await _indexes.putIfAbsent(
          document,
          () => readDocumentationIndex(document),
        );
      } on Exception catch (error) {
        _indexes.remove(document);
        failure = error;
      }
    }
    if (indexes.isEmpty && failure != null) throw failure;
    if (query.trim().isEmpty) {
      return [
        for (final index in indexes.entries)
          for (final entry in index.value) DocumentationMatch(index.key, entry),
      ];
    }
    return searchDocumentation(indexes, query, keywords: keywords);
  }
}

Future<List<DocumentationEntry>> readDocumentationIndex(
  InstalledDocumentation document,
) => Isolate.run(() => _loadIndex(document));

List<DocumentationEntry> _loadIndex(InstalledDocumentation document) {
  final entries = <DocumentationEntry>[];
  final seen = <(String, String, String)>{};
  void add(String name, String type, String href, {String? shortName}) {
    final target = DocumentationLocation.resolve(document.home, href);
    if (target == null || !seen.add((name, target.path, target.fragment))) {
      return;
    }
    entries.add(DocumentationEntry(name, type, target, shortName: shortName));
  }

  switch (document.format) {
    case DocumentationFormat.pythonZip:
      final inventory = document.content('objects.inv').readAsBytesSync();
      var start = 0;
      for (var i = 0; i < 4; i++) {
        final end = inventory.indexOf(10, start);
        if (end < 0) {
          throw const FormatException('The Python index is damaged.');
        }
        start = end + 1;
      }
      final line = RegExp(
        r'^(.+?)\s+([\w-]+:[\w-]+)\s+(-?\d+)\s+(\S+)\s+(.+)$',
      );
      final inventoryText = utf8.decode(zlib.decode(inventory.sublist(start)));
      for (final item in const LineSplitter().convert(inventoryText)) {
        final match = line.firstMatch(item);
        if (match == null) continue;
        final name = match[1]!;
        final type = match[2]!;
        final loc = match[4]!;
        final address = loc.endsWith(r'$')
            ? '${loc.substring(0, loc.length - 1)}$name'
            : loc;
        final display = match[5]!;
        add(
          display == '-' ? name : display,
          _sphinxKind(type, name),
          address,
          shortName: name.split('.').last,
        );
      }
      final search = document.content('searchindex.js').readAsStringSync();
      final data = jsonDecode(
        search.substring(search.indexOf('{'), search.lastIndexOf('}') + 1),
      ) as Map<String, dynamic>;
      final docnames = data['docnames'] as List<dynamic>;
      final titles = data['alltitles'] as Map<String, dynamic>;
      for (final title in titles.entries) {
        for (final location in title.value as List<dynamic>) {
          final row = location as List<dynamic>;
          add(
            title.key,
            'Section',
            '${docnames[row[0] as int]}.html${_anchor(row[1] as String?)}',
          );
        }
      }

    case DocumentationFormat.javaDeb:
    case DocumentationFormat.javaZip:
      final base = document.home.startsWith('api/') ? 'api/' : '';
      List<dynamic> javaRows(String index) {
        final js = document
            .content('$base$index-search-index.js')
            .readAsStringSync();
        return jsonDecode(
          js.substring(js.indexOf('['), js.lastIndexOf(']') + 1),
        ) as List<dynamic>;
      }

      final packages = <String, String>{};
      for (final row in javaRows('package').cast<Map<String, dynamic>>()) {
        final label = row['l'] as String;
        final module = row['m'] as String?;
        if (module != null) {
          packages[label] = module;
          add(
            label,
            'Package',
            '$module/${label.replaceAll('.', '/')}/package-summary.html',
          );
        } else if (row['u'] case final String href) {
          add(label, 'Package', href);
        }
      }
      for (final row in javaRows('module').cast<Map<String, dynamic>>()) {
        final module = row['l'] as String;
        add(module, 'Module', '$module/module-summary.html');
      }
      String classPath(String pkg, String type, String? module) {
        final resolved = module ?? packages[pkg];
        return '${resolved == null ? '' : '$resolved/'}${pkg.replaceAll('.', '/')}/$type.html';
      }

      for (final row in javaRows('type').cast<Map<String, dynamic>>()) {
        final label = row['l'] as String;
        final pkg = row['p'] as String?;
        final url = row['u'] as String?;
        if (pkg != null) {
          add(
            '$pkg.$label',
            'Type · $pkg',
            url ?? classPath(pkg, label, row['m'] as String?),
          );
        } else if (url != null) {
          add(label, 'Types', url);
        }
      }
      for (final row in javaRows('member').cast<Map<String, dynamic>>()) {
        final label = row['l'] as String;
        final type = row['c'] as String;
        final pkg = row['p'] as String;
        final rawAnchor = (row['u'] as String?) ?? label.replaceAll(' ', '');
        final anchor = Uri.decodeComponent(rawAnchor);
        add(
          '$type.$label',
          '$pkg.$type',
          '${classPath(pkg, type, row['m'] as String?)}${_anchor(anchor)}',
          shortName: label,
        );
      }
      for (final row in javaRows('tag').cast<Map<String, dynamic>>()) {
        add(
          row['l'] as String,
          (row['h'] as String?) ?? 'Section',
          row['u'] as String,
        );
      }

    case DocumentationFormat.devDocsTar:
      final index = jsonDecode(
        document.content('index.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final row
          in (index['entries'] as List<dynamic>).cast<Map<String, dynamic>>()) {
        final entryPath = row['path'] as String;
        final hash = entryPath.indexOf('#');
        var page = hash < 0 ? entryPath : entryPath.substring(0, hash);
        if (page.isEmpty) page = document.home;
        if (!page.endsWith('.html')) page = '$page.html';
        add(
          row['name'] as String,
          row['type'] as String? ?? 'Section',
          '/$page${hash < 0 ? '' : entryPath.substring(hash)}',
        );
      }

    case DocumentationFormat.markdownZip:
      final pages = markdownPages(document);
      for (final page in pages) {
        final source = document.content(page).readAsStringSync();
        final titles = markdownHeadings(source);
        if (titles.isEmpty) {
          add(p.basenameWithoutExtension(page), 'Section', page);
        }
        for (final (index, title) in titles.indexed) {
          add(
            title.text,
            'Section',
            '$page${index == 0 ? '' : _anchor(title.id)}',
          );
        }
      }
  }
  return entries;
}

String _anchor(String? id) => id == null ? '' : '#${Uri.encodeComponent(id)}';

String _sphinxKind(String type, String name) => switch (type) {
  'py:method' ||
  'py:attribute' => name.split('.').take(name.split('.').length - 1).join('.'),
  'py:class' => 'Class',
  'py:function' => 'Function',
  'py:module' => 'Module',
  _ => 'Section',
};

List<String> markdownPages(InstalledDocumentation document) => [
  for (final item in jsonDecode(
    File(p.join(document.directory.path, 'pages.json')).readAsStringSync(),
  ) as List<dynamic>)
    if (item is String && item.endsWith('.md')) item,
];

List<({String text, String id})> markdownHeadings(String source) {
  final headings = <({String text, String id})>[];
  final counts = <String, int>{};
  String? fence;
  for (final line in const LineSplitter().convert(source)) {
    final opening = RegExp(r'^\s{0,3}(\x60{3,}|~{3,})').firstMatch(line);
    if (opening != null) {
      final marker = opening[1]!;
      if (fence == null) {
        fence = marker;
      } else if (marker.startsWith(fence)) {
        fence = null;
      }
      continue;
    }
    if (fence != null) continue;
    final match = RegExp(r'^#{1,6}\s+(.+?)\s*#*\s*$').firstMatch(line);
    if (match == null) continue;
    final text = match[1]!.replaceAll('\x60', '').trim();
    final slug = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}_ -]', unicode: true), '')
        .replaceAll(' ', '-');
    final count = counts.update(slug, (count) => count + 1, ifAbsent: () => 0);
    headings.add((text: text, id: count == 0 ? slug : '$slug-$count'));
  }
  return headings;
}

DocumentationLocation? methodInLibrary(
  InstalledDocumentation document,
  Uri official,
) {
  final prefix = document.source.id == pythonDocs.id
      ? '/3.12/'
      : '/en/java/javase/21/docs/';
  if (!official.path.startsWith(prefix)) return null;
  var path = official.path.substring(prefix.length);
  if (document.format == DocumentationFormat.javaDeb) {
    path = path.replaceFirst('api/', '');
  }
  return safeDocumentationPath(path) == path
      ? DocumentationLocation(path, Uri.decodeComponent(official.fragment))
      : null;
}
