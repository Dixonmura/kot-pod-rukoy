import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../downloads.dart';
import 'sources.dart';
import 'storage.dart';

enum LibraryOperation { download, unpack, remove }

class LibraryActivity {
  const LibraryActivity(this.source, this.operation, [this.progress]);

  final DocumentationSource source;
  final LibraryOperation operation;
  final double? progress;
}

class DocumentationLibrary extends ChangeNotifier {
  DocumentationLibrary({
    this.directory = getApplicationSupportDirectory,
    this.downloads = const Downloads(),
  });

  final Future<Directory> Function() directory;
  final Downloads downloads;
  final _documents = <String, InstalledDocumentation>{};
  Future<void>? _initializing;
  bool _closed = false;
  LibraryActivity? _activity;
  bool _ready = false;
  String? _loadError;

  bool get ready => _ready;
  String? get loadError => _loadError;
  LibraryActivity? get activity => _activity;
  Iterable<InstalledDocumentation> get installed => _documents.values;
  InstalledDocumentation? operator [](DocumentationSource source) =>
      _documents[source.id];

  Future<Directory> _root() async {
    final support = await directory();
    return Directory(p.join(support.path, 'offline-docs'))
      ..createSync(recursive: true);
  }

  Future<void> initialize() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    _loadError = null;
    try {
      final root = await _root();
      for (final source in documentationSources) {
        final doc = await InstalledDocumentation.read(
          Directory(p.join(root.path, directoryKey(source.id))),
          source,
        );
        if (doc != null) _documents[source.id] = doc;
      }
      _ready = true;
    } on Exception {
      _loadError = 'Не удалось открыть хранилище библиотек.';
      _initializing = null;
    }
    _notify();
  }

  Future<void> download(DocumentationSource source) => _install(
    source,
    source.format,
    (target) => downloads.save(
      source.uri,
      target,
      allow: source.allows,
      limit: maximumDocumentationArchive,
      exactSize: source.exactSize,
      checksum: source.checksum,
      progress: (received, total) => _setActivity(
        LibraryActivity(
          source,
          LibraryOperation.download,
          total == null ? null : received / total,
        ),
      ),
    ),
  );

  Future<void> importZip(DocumentationSource source, Stream<List<int>> bytes) =>
      _install(
        source,
        source.id == javaDocs.id
            ? DocumentationFormat.javaZip
            : DocumentationFormat.pythonZip,
        (target) async {
          final output = await target.open(mode: FileMode.write);
          var total = 0;
          try {
            await for (final chunk in bytes) {
              total += chunk.length;
              if (total > maximumDocumentationArchive) {
                throw const DownloadError('Архив слишком большой.');
              }
              await output.writeFrom(chunk);
            }
          } finally {
            await output.close();
          }
        },
      );

  Future<void> _install(
    DocumentationSource source,
    DocumentationFormat format,
    Future<void> Function(File target) populate,
  ) => _run(source, LibraryOperation.download, (root) async {
    final stage = await root.createTemp('.staging-');
    try {
      final archive = File(p.join(stage.path, 'source'));
      await populate(archive);
      _setActivity(LibraryActivity(source, LibraryOperation.unpack));
      final prepared = Directory(p.join(stage.path, 'pack'));
      await prepared.create();
      final archivePath = archive.path;
      final preparedPath = prepared.path;
      await unpackInBackground(archivePath, preparedPath, format, source);
      final installed = await InstalledDocumentation.read(prepared, source);
      if (installed == null) {
        throw const DownloadError('Не удалось прочитать оглавление архива.');
      }
      final target = Directory(p.join(root.path, directoryKey(source.id)));
      final backup = Directory('${target.path}.previous');
      if (await target.exists()) await target.rename(backup.path);
      try {
        await prepared.rename(target.path);
      } on Object {
        if (await backup.exists()) await backup.rename(target.path);
        rethrow;
      }
      _documents[source.id] = InstalledDocumentation(
        source: source,
        directory: target,
        home: installed.home,
        format: installed.format,
        bytes: installed.bytes,
      );
      await _cleanup(backup);
    } finally {
      await _cleanup(stage);
    }
  });

  Future<void> remove(DocumentationSource source) =>
      _run(source, LibraryOperation.remove, (root) async {
        final target = Directory(p.join(root.path, directoryKey(source.id)));
        if (await target.exists()) {
          final trash = await root.createTemp('.staging-');
          await target.rename(p.join(trash.path, 'pack'));
          await _cleanup(trash);
        }
        _documents.remove(source.id);
      });

  Future<void> _run(
    DocumentationSource source,
    LibraryOperation operation,
    Future<void> Function(Directory) run,
  ) async {
    if (_activity != null) {
      throw const DownloadError('Дождись завершения операции с библиотекой.');
    }
    _setActivity(LibraryActivity(source, operation));
    RandomAccessFile? lock;
    try {
      await initialize();
      final root = await _root();
      lock = await File(p.join(root.path, '.library.lock'))
          .open(mode: FileMode.append);
      await lock.lock();
      await _recover(root);
      await run(root);
    } finally {
      try {
        await lock?.close();
      } finally {
        _activity = null;
        _notify();
      }
    }
  }

  Future<void> _recover(Directory root) async {
    await for (final entry in root.list(followLinks: false)) {
      if (entry is Directory &&
          p.basename(entry.path).startsWith('.staging-')) {
        await _cleanup(entry);
      }
    }
    for (final source in documentationSources) {
      final target = Directory(p.join(root.path, directoryKey(source.id)));
      final backup = Directory('${target.path}.previous');
      if (!await backup.exists()) continue;
      if (await target.exists()) {
        await _cleanup(backup);
      } else {
        await backup.rename(target.path);
        final doc = await InstalledDocumentation.read(target, source);
        if (doc != null) _documents[source.id] = doc;
      }
    }
  }

  static Future<void> _cleanup(Directory directory) async {
    try {
      if (await directory.exists()) await directory.delete(recursive: true);
    } on FileSystemException {
      // A temporary in-use file can be cleaned up during the next operation.
    }
  }

  void _setActivity(LibraryActivity activity) {
    _activity = activity;
    _notify();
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
