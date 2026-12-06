import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../catalog.dart';
import '../downloads.dart';
import '../github_project.dart';

enum AppLanguage {
  en('English', 0),
  ru('Русский', 64),
  es('Español', 42),
  zh('简体中文', 36),
  hi('हिन्दी', 66),
  ar('العربية', 48),
  fr('Français', 43),
  bn('বাংলা', 65),
  pt('Português (Brasil)', 40),
  id('Bahasa Indonesia', 39),
  ur('اردو', 51),
  de('Deutsch', 41),
  ja('日本語', 45);

  const AppLanguage(this.nativeName, this.estimatedKiB);
  final String nativeName;
  final int estimatedKiB;

  static AppLanguage parse(Object? value) =>
      values.where((language) => language.name == value).firstOrNull ?? en;

  Uri get packageUri => Uri.https(
    'raw.githubusercontent.com',
    '$githubProjectPath/main/localization/v1/$name.json',
  );
}

class LanguagePack {
  const LanguagePack._(this.language, this.bytes, this.interface, this.methods);

  static LanguagePack decode(AppLanguage language, String content) {
    final root = jsonDecode(content);
    if (root
        case {
          'schema': 1,
          'language': final String id,
          'interface': final Map<String, dynamic> rawInterface,
          'methods': final Map<String, dynamic> rawMethods,
        }
        when id == language.name && language != AppLanguage.en) {
      final strings = <String, String>{};
      for (final row in rawInterface.entries) {
        if (row.value is! String || (row.value as String).trim().isEmpty) {
          throw const FormatException(
            'The language pack contains an invalid label.',
          );
        }
        strings[row.key] = row.value as String;
      }
      final methods = <String, MethodText>{};
      for (final row in rawMethods.entries) {
        if (row.value
            case [
              final String summary,
              final String detail,
              final String keywords,
            ]
            when summary.trim().isNotEmpty && detail.trim().isNotEmpty) {
          methods[row.key] = MethodText(summary, detail, keywords);
        } else {
          throw const FormatException(
            'The language pack contains an invalid method.',
          );
        }
      }
      if (strings.isNotEmpty && methods.isNotEmpty) {
        return LanguagePack._(
          language,
          utf8.encode(content).length,
          Map.unmodifiable(strings),
          Map.unmodifiable(methods),
        );
      }
    }
    throw const FormatException('The language pack could not be read.');
  }

  final AppLanguage language;
  final int bytes;
  final Map<String, String> interface;
  final Map<String, MethodText> methods;
}

class LanguagePacks extends ChangeNotifier {
  LanguagePacks({
    this.supportDirectory = getApplicationSupportDirectory,
    this.downloads = const Downloads(),
  });

  static const _limit = 512 * 1024;
  final Future<Directory> Function() supportDirectory;
  final Downloads downloads;
  final _installed = <AppLanguage, LanguagePack>{};
  Future<void>? _initializing;
  bool _disposed = false;
  AppLanguage? _busy;

  AppLanguage? get busy => _busy;
  LanguagePack? operator [](AppLanguage language) => _installed[language];
  Iterable<AppLanguage> get available => [
    AppLanguage.en,
    ...AppLanguage.values.where(_installed.containsKey),
  ];
  AppLanguage effective(AppLanguage language) =>
      _installed.containsKey(language) ? language : AppLanguage.en;

  Future<Directory> _directory() async =>
      Directory(p.join((await supportDirectory()).path, 'language-packs-v1'));

  Future<void> initialize() => _initializing ??= _load();

  Future<void> _load() async {
    try {
      final root = await _directory();
      for (final language in AppLanguage.values.skip(1)) {
        final file = File(p.join(root.path, '${language.name}.json'));
        if (!await file.exists() || await file.length() > _limit) continue;
        try {
          _installed[language] = LanguagePack.decode(
            language,
            await file.readAsString(),
          );
        } on FormatException {
          // A damaged package can be downloaded again.
        } on FileSystemException {
          // Other installed packages remain available.
        }
      }
    } on Exception {
      // Built-in English stays available if the data directory is inaccessible.
    }
    _notify();
  }

  Future<void> download(AppLanguage language) => _perform(language, () async {
    final uri = language.packageUri;
    final text = await downloads.text(
      uri,
      allow: (target) => target == uri,
      limit: _limit,
      accept: 'application/json, text/plain',
    );
    final package = LanguagePack.decode(language, text);
    final root = await _directory();
    await root.create(recursive: true);
    final stage = await root.createTemp('.download-');
    try {
      final source = File(p.join(stage.path, 'language.json'));
      await source.writeAsString(text, flush: true);
      await source.rename(p.join(root.path, '${language.name}.json'));
      _installed[language] = package;
    } finally {
      await stage.delete(recursive: true);
    }
  });

  Future<void> remove(AppLanguage language) => _perform(language, () async {
    final directory = await _directory();
    final file = File(p.join(directory.path, '${language.name}.json'));
    if (await file.exists()) await file.delete();
    _installed.remove(language);
  });

  Future<void> _perform(
    AppLanguage language,
    Future<void> Function() action,
  ) async {
    if (_busy != null || language == AppLanguage.en) return;
    _busy = language;
    _notify();
    try {
      await initialize();
      await action();
    } finally {
      _busy = null;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
