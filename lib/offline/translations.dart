import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../downloads.dart';
import '../github_project.dart';
import 'sources.dart';
import 'storage.dart';

const russianReference = {
  gitDocs: (topics: 17, kib: 13),
  bashDocs: (topics: 13, kib: 10),
  powerShellDocs: (topics: 15, kib: 10),
};

class TranslatedTopic {
  const TranslatedTopic(this.title, this.markdown, this.keywords);

  final String title;
  final String markdown;
  final String keywords;
}

class LibraryTranslation {
  LibraryTranslation._(this.topics, this.bytes)
    : keywords = Map.unmodifiable({
        for (final entry in topics.entries)
          entry.key: '${entry.value.title} ${entry.value.keywords}'
              .toLowerCase(),
      });

  final Map<(String, String), TranslatedTopic> topics;
  final int bytes;
  final Map<(String, String), String> keywords;

  static LibraryTranslation decode(DocumentationSource source, String text) {
    final content = jsonDecode(text);
    if (content
        case {
          'version': 1,
          'language': 'ru',
          'library': final String id,
          'pages': final Map<String, dynamic> pages,
        }
        when id == source.id && pages.isNotEmpty) {
      final topics = <(String, String), TranslatedTopic>{};
      for (final entry in pages.entries) {
        final address = entry.key;
        final hash = address.indexOf('#');
        final path = hash < 0 ? address : address.substring(0, hash);
        final fragment = hash < 0 ? '' : address.substring(hash + 1);
        if (safeDocumentationPath(path) != path || !path.endsWith('.html')) {
          throw const FormatException('The reference translation is invalid.');
        }
        if (entry.value
            case {
              'title': final String title,
              'markdown': final String article,
              'keywords': final String words,
            }
            when title.trim().isNotEmpty && article.trim().isNotEmpty) {
          topics[(path, fragment)] = TranslatedTopic(title, article, words);
        } else {
          throw const FormatException('The reference translation is invalid.');
        }
      }
      return LibraryTranslation._(
        Map.unmodifiable(topics),
        utf8.encode(text).length,
      );
    }
    throw const FormatException('The reference translation is invalid.');
  }
}

class LibraryTranslations extends ChangeNotifier {
  LibraryTranslations({
    required this.supportDirectory,
    this.downloads = const Downloads(),
  });

  static const _limit = 2 * mib;
  final Future<Directory> Function() supportDirectory;
  final Downloads downloads;
  Map<String, LibraryTranslation> _installed = const {};
  Future<void>? _initializing;
  bool _closed = false;
  DocumentationSource? _active;

  Map<String, LibraryTranslation> get installed => _installed;
  bool get busy => _active != null;

  static Uri uriFor(DocumentationSource source) => Uri.https(
    'raw.githubusercontent.com',
    '$githubProjectPath/main/localization/libraries/v1/ru/${source.id}.json',
  );

  Future<Directory> _directory() async => Directory(
    p.join((await supportDirectory()).path, 'library-translations-v1', 'ru'),
  );

  File _file(Directory directory, DocumentationSource source) =>
      File(p.join(directory.path, '${source.id}.json'));

  Future<void> initialize() => _initializing ??= _load();

  Future<void> _load() async {
    final loaded = <String, LibraryTranslation>{};
    try {
      final root = await _directory();
      for (final source in russianReference.keys) {
        try {
          final file = _file(root, source);
          if (await file.exists() && await file.length() <= _limit) {
            loaded[source.id] = LibraryTranslation.decode(
              source,
              await file.readAsString(),
            );
          }
        } on FormatException {
          // A damaged pack can be downloaded again.
        } on FileSystemException {
          // Other installed packs remain readable.
        }
      }
    } on Exception {
      // The original documentation stays available if pack storage is inaccessible.
    }
    _installed = Map.unmodifiable(loaded);
    _notify();
  }

  Future<void> download(DocumentationSource source) =>
      _change(source, () async {
        final uri = uriFor(source);
        final text = await downloads.text(
          uri,
          allow: (target) => target == uri,
          limit: _limit,
          accept: 'application/json, text/plain',
        );
        final pack = LibraryTranslation.decode(source, text);
        final root = await _directory();
        await root.create(recursive: true);
        final staging = await root.createTemp('.download-');
        try {
          final payload = File(p.join(staging.path, 'translation.json'));
          await payload.writeAsString(text, flush: true);
          await payload.rename(_file(root, source).path);
          _installed = Map.unmodifiable({..._installed, source.id: pack});
        } finally {
          await staging.delete(recursive: true);
        }
      });

  Future<void> remove(DocumentationSource source) => _change(source, () async {
    final file = _file(await _directory(), source);
    if (await file.exists()) await file.delete();
    _installed = Map.unmodifiable({..._installed}..remove(source.id));
  });

  Future<void> _change(
    DocumentationSource source,
    Future<void> Function() action,
  ) async {
    if (_active != null || !russianReference.containsKey(source)) return;
    _active = source;
    _notify();
    try {
      await initialize();
      await action();
    } finally {
      _active = null;
      _notify();
    }
  }

  void _notify() {
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
