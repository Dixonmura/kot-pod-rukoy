import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/downloads.dart';
import 'package:kotpodrukoy/offline/library.dart';
import 'package:kotpodrukoy/offline/reader.dart';
import 'package:kotpodrukoy/offline/search.dart';
import 'package:kotpodrukoy/offline/sources.dart';
import 'package:kotpodrukoy/offline/storage.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'built-in packs survive upgrade and honor removal and reinstall',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'kot-bundled-library-',
      );
      addTearDown(() => root.delete(recursive: true));
      final git = await rootBundle.load(gitDocs.bundledAsset!);
      final downloads = _GitArchiveDownload(
        git.buffer.asUint8List(git.offsetInBytes, git.lengthInBytes),
      );
      DocumentationLibrary open() {
        final library = DocumentationLibrary(
          directory: () async => root,
          bundledAssets: rootBundle,
          downloads: downloads,
        );
        addTearDown(library.dispose);
        return library;
      }

      final first = open();
      await first.initialize();
      expect(first.ready, isTrue);
      expect(first.loadError, isNull);
      expect(
        first.installed.map((doc) => doc.source),
        bundledDocumentationSources,
      );
      expect(downloads.count, 0);

      for (final (source, query) in [
        (gitDocs, 'merge'),
        (bashDocs, 'Shell Expansions'),
        (powerShellDocs, 'Get-ChildItem'),
      ]) {
        final document = first[source]!;
        final index = await readDocumentationIndex(document);
        final hits = searchDocumentation({document: index}, query);
        expect(hits, isNotEmpty);
        expect(
          document.content(hits.first.entry.location.path).existsSync(),
          isTrue,
        );
      }

      final removed = first[gitDocs]!;
      await first.remove(gitDocs);
      expect(first[gitDocs], isNull);
      expect(await removed.directory.exists(), isFalse);

      final upgraded = open();
      await upgraded.initialize();
      expect(upgraded[gitDocs], isNull);
      expect(upgraded[bashDocs], isNotNull);
      expect(upgraded[powerShellDocs], isNotNull);
      expect(downloads.count, 0);
      await upgraded.download(gitDocs);
      expect(upgraded[gitDocs], isNotNull);
      expect(downloads.count, 1);

      final reopened = open();
      await reopened.initialize();
      expect(reopened[gitDocs], isNotNull);
      expect(downloads.count, 1);
    },
  );
  test('pack install, failed replacement, restart and removal', () async {
    final root = await Directory.systemTemp.createTemp('kot-library-test-');
    addTearDown(() => root.delete(recursive: true));
    final library = DocumentationLibrary(directory: () async => root);
    addTearDown(library.dispose);

    final archive = Archive();
    void add(String name, List<int> bytes) =>
        archive.addFile(ArchiveFile.bytes(name, bytes));
    add('python/index.html', utf8.encode('<title>Python docs</title>'));
    add(
      'python/library/stdtypes.html',
      utf8.encode(
        '<main><p>Page title</p><dl><dt id="str.split">Split</dt><dd>Split a string.</dd></dl></main>',
      ),
    );
    add('python/objects.inv', [
      ...utf8.encode(
        '# Sphinx inventory version 2\n# Project: Python\n# Version: 3.12\n'
        '# The remainder of this file is compressed using zlib.\n',
      ),
      ...zlib.encode(
        utf8.encode('str.split py:method 1 library/stdtypes.html#\$ -\n'),
      ),
    ]);
    add(
      'python/searchindex.js',
      utf8.encode(
        'Search.setIndex({"docnames":["index"],"alltitles":{"Python":[[0,null]]}})',
      ),
    );
    add('python/../unsafe.html', utf8.encode('outside'));
    final zip = ZipEncoder().encode(archive);

    await library.importZip(pythonDocs, Stream.value(zip));
    final installed = library[pythonDocs]!;
    expect(await installed.content('index.html').exists(), isTrue);
    expect(() => installed.content('../unsafe.html'), throwsFormatException);
    final entries = await readDocumentationIndex(installed);
    final result = searchDocumentation({installed: entries}, 'split()').single;
    expect(result.entry.title, 'str.split');
    expect(result.entry.location.fragment, 'str.split');
    final focused = prepareArticle(installed, result.entry.location);
    expect(focused.focused, isTrue);
    expect(focused.body, contains('Split a string.'));

    await expectLater(
      library.importZip(pythonDocs, Stream.value([1, 2, 3])),
      throwsA(isA<Exception>()),
    );
    final reopened = DocumentationLibrary(directory: () async => root);
    addTearDown(reopened.dispose);
    await reopened.initialize();
    expect(reopened[pythonDocs]!.bytes, installed.bytes);
    await reopened.remove(pythonDocs);
    expect(reopened[pythonDocs], isNull);
    expect(await installed.directory.exists(), isFalse);
  });

  test('links keep decoded fragments and never use paths outside the pack', () {
    final location = DocumentationLocation.resolve(
      'java.base/java/lang/String.html',
      '../util/ArrayList.html#%3Cinit%3E(int)',
    );
    expect(location?.path, 'java.base/java/util/ArrayList.html');
    expect(location?.fragment, '<init>(int)');
    expect(
      DocumentationLocation.resolve('index.html', 'file:///C:/test'),
      isNull,
    );
    expect(
      DocumentationLocation.resolve(
        'index.html',
        'https://example.com/index.html',
      ),
      isNull,
    );
  });

  final fixtures = Platform.environment['KOT_DOC_FIXTURES'];
  if (fixtures != null) {
    for (final source in documentationSources) {
      test(
        'extracts and indexes actual ${source.label} documentation',
        () async {
          final out = await Directory.systemTemp.createTemp('kot-real-pack-');
          addTearDown(() => out.delete(recursive: true));
          final format = source.format;
          final name = switch (source.id) {
            'python' => 'python.zip',
            'java' => 'java.deb',
            'csharp' => 'csharp-standard.zip',
            'swift' => 'swift.zip',
            _ => '${source.id}.tgz',
          };
          final archive = File(source.bundledAsset ?? p.join(fixtures, name));
          if (source.checksum case final String sum) {
            expect(await fileSha256(archive), sum);
          }
          unpackDocumentation(archive.path, out.path, format, source);
          final installed = (await InstalledDocumentation.read(out, source))!;
          final entries = await readDocumentationIndex(installed);
          expect(entries.length, greaterThan(25));
          final query = switch (source.id) {
            'python' => 'pathlib.Path.read_bytes',
            'java' => 'String.strip()',
            'javascript' => 'Array.map',
            'typescript' => 'Generics',
            'swift' => 'Functions',
            'csharp' => 'Arrays',
            'git' => 'merge',
            'sql' => 'SELECT',
            _ => entries.first.title,
          };
          final hits = searchDocumentation({installed: entries}, query);
          expect(hits, isNotEmpty);
          final checks = [hits.first, ...hits.take(40)];
          expect(
            checks.any(
              (m) => installed.content(m.entry.location.path).existsSync(),
            ),
            isTrue,
          );
          if (source.id == 'python' || source.id == 'java') {
            expect(
              installed
                  .content(hits.first.entry.location.path)
                  .readAsStringSync(),
              contains('id="${hits.first.entry.location.fragment}"'),
            );
          }
          if (source.id == 'java') {
            final link = Uri.parse(
              'https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/lang/String.html#strip()',
            );
            final location = methodInLibrary(installed, link)!;
            final focused = prepareArticle(installed, location);
            expect(focused.focused, isTrue);
            expect(focused.body, contains('id="strip()"'));
          }
          final required = await archive.length() + installed.bytes;
          expect(required, lessThan(source.freeMiB * mib));
        },
        timeout: const Timeout(Duration(minutes: 3)),
      );
    }
  }
}

class _GitArchiveDownload extends Downloads {
  _GitArchiveDownload(this.archive);
  final List<int> archive;
  int count = 0;

  @override
  Future<int> save(
    Uri uri,
    File target, {
    required bool Function(Uri) allow,
    required int limit,
    String? checksum,
    int? exactSize,
    DownloadProgress? progress,
  }) async {
    expect(uri, gitDocs.uri);
    expect(allow(uri), isTrue);
    count++;
    await target.writeAsBytes(archive, flush: true);
    return archive.length;
  }
}
