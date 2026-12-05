import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../downloads.dart';
import 'sources.dart';

const maximumDocumentationArchive = 160 * mib;
const _maximumInstalled = 640 * mib;
const _maximumEntry = 36 * mib;
const _maximumFiles = 60000;

class InstalledDocumentation {
  InstalledDocumentation({
    required this.source,
    required this.directory,
    required this.home,
    required this.format,
    required this.bytes,
  });

  final DocumentationSource source;
  final Directory directory;
  final String home;
  final DocumentationFormat format;
  final int bytes;

  File content(String relativePath) =>
      documentationFile(directory, relativePath);

  static Future<InstalledDocumentation?> read(
    Directory directory,
    DocumentationSource source,
  ) async {
    try {
      final raw = jsonDecode(
        await File(p.join(directory.path, 'manifest.json')).readAsString(),
      ) as Map<String, dynamic>;
      final document = InstalledDocumentation(
        source: source,
        directory: directory,
        home: raw['home'] as String,
        format: DocumentationFormat.values.byName(raw['format'] as String),
        bytes: raw['bytes'] as int,
      );
      if (safeDocumentationPath(document.home) == document.home &&
          await document.content(document.home).exists()) {
        return document;
      }
    } on Object {
      // A partially removed or older pack can be replaced from the library.
    }
    return null;
  }
}

String? safeDocumentationPath(String name) {
  while (name.startsWith('./')) {
    name = name.substring(2);
  }
  final parts = name.split('/');
  if (parts.any(
    (part) =>
        part.isEmpty ||
        part == '.' ||
        part == '..' ||
        part.contains(RegExp(r'[:\\\x00-\x1F]')),
  )) {
    return null;
  }
  return name;
}

File documentationFile(Directory root, String relativePath) {
  if (safeDocumentationPath(relativePath) != relativePath) {
    throw const FormatException('Invalid documentation path.');
  }
  // The same corpus can contain names differing only in case. Use stable
  // physical names so the logical paths also work on Windows.
  final key = sha256.convert(utf8.encode(relativePath)).toString();
  return File(
    p.join(root.path, 'content', key.substring(0, 2), key.substring(2)),
  );
}

Future<void> unpackInBackground(
  String archive,
  String destination,
  DocumentationFormat format,
  DocumentationSource source,
) => Isolate.run(
  () => unpackDocumentation(archive, destination, format, source),
);

void unpackDocumentation(
  String archivePath,
  String destination,
  DocumentationFormat format,
  DocumentationSource source,
) {
  final root = Directory(destination);
  final stored = <String>{};
  final outputDirs = <String>{};
  var bytes = 0;

  void save(ArchiveFile entry, String? name) {
    if (!entry.isFile || entry.isSymbolicLink || name == null) return;
    if (name.split('/').any((part) => part.startsWith('._')) ||
        name == 'db.json') {
      return;
    }
    if (entry.size < 0 ||
        entry.size > _maximumEntry ||
        bytes + entry.size > _maximumInstalled ||
        stored.length >= _maximumFiles ||
        !stored.add(name)) {
      throw const FormatException('The archive contains invalid files.');
    }
    final target = documentationFile(root, name);
    if (outputDirs.add(target.parent.path)) {
      target.parent.createSync(recursive: true);
    }
    final output = OutputFileStream(target.path);
    try {
      entry.writeContent(output);
      if (output.length != entry.size) {
        throw const FormatException('An archived file is damaged.');
      }
    } finally {
      output.closeSync();
    }
    bytes += entry.size;
  }

  String? under(String? name, String prefix) {
    if (name == null || !name.startsWith(prefix)) return null;
    return safeDocumentationPath(name.substring(prefix.length));
  }

  String home = source.defaultHome;
  final input = InputFileStream(archivePath);
  try {
    switch (format) {
      case DocumentationFormat.pythonZip:
      case DocumentationFormat.javaZip:
      case DocumentationFormat.markdownZip:
        final entries = ZipDecoder().decodeStream(input, verify: true);
        final String prefix;
        if (format == DocumentationFormat.pythonZip) {
          prefix = _prefixFor(entries, 'objects.inv');
        } else if (format == DocumentationFormat.javaZip) {
          prefix = _prefixFor(entries, 'member-search-index.js');
          if (prefix.endsWith('api/')) {
            home = 'api/index.html';
          }
        } else {
          final markdownRoot = source.markdownRoot!;
          prefix =
              '${_prefixFor(entries, '$markdownRoot/$home')}$markdownRoot/';
        }
        final base = home == 'api/index.html'
            ? prefix.substring(0, prefix.length - 'api/'.length)
            : prefix;
        for (final entry in entries) {
          final name = under(safeDocumentationPath(entry.name), base);
          if (format == DocumentationFormat.markdownZip &&
              !(name?.toLowerCase().endsWith('.md') ?? false)) {
            continue;
          }
          save(entry, name);
        }
        if (format == DocumentationFormat.markdownZip) {
          // The source repositories keep their notices outside the book.
          for (final entry in entries) {
            final name = safeDocumentationPath(entry.name);
            if (name != null &&
                name.split('/').length == 2 &&
                RegExp(
                  r'^(LICENSE|NOTICE|COPYRIGHT)(\.|$)',
                  caseSensitive: false,
                ).hasMatch(name.split('/').last)) {
              save(entry, '${name.split('/').last}.txt');
            }
          }
        }
      case DocumentationFormat.javaDeb:
        final compressed = _dataTar(input);
        final decoder = XZDecoder(maxDictionarySize: 32 * mib);
        const prefix = 'usr/share/doc/openjdk-21-jre-headless/api/';
        final stream = decoder.decodeLazy(compressed, verify: true);
        try {
          TarDecoder().decodeStream(
            stream,
            verify: true,
            keepEntries: false,
            callback: (entry) {
              final name = safeDocumentationPath(entry.name);
              save(entry, under(name, prefix));
              if (name == 'usr/share/doc/openjdk-21-doc/copyright') {
                save(entry, 'copyright.txt');
              }
            },
          );
        } finally {
          stream.closeSync();
        }
      case DocumentationFormat.devDocsTar:
        final stream = GZipDecoder().decodeLazy(input, verify: true);
        try {
          TarDecoder().decodeStream(
            stream,
            verify: true,
            keepEntries: false,
            callback: (entry) => save(entry, safeDocumentationPath(entry.name)),
          );
        } finally {
          stream.closeSync();
        }
    }
  } finally {
    input.closeSync();
  }

  _verifyContents(root, format, home, stored);
  if (format == DocumentationFormat.markdownZip) {
    File(p.join(root.path, 'pages.json'))
        .writeAsStringSync(jsonEncode(stored.toList()));
  }
  File(p.join(root.path, 'manifest.json')).writeAsStringSync(
    jsonEncode({'home': home, 'bytes': bytes, 'format': format.name}),
    flush: true,
  );
}

String _prefixFor(Archive entries, String marker) {
  for (final entry in entries) {
    final name = safeDocumentationPath(entry.name);
    if (entry.isFile &&
        name != null &&
        (name == marker || name.endsWith('/$marker'))) {
      return name.substring(0, name.length - marker.length);
    }
  }
  throw const FormatException(
    'The selected documentation index is missing from the archive.',
  );
}

void _verifyContents(
  Directory root,
  DocumentationFormat format,
  String home,
  Set<String> stored,
) {
  final valid = switch (format) {
    DocumentationFormat.pythonZip =>
      stored.contains('searchindex.js') &&
          stored.contains('objects.inv') &&
          latin1
              .decode(
                documentationFile(
                  root,
                  'objects.inv',
                ).readAsBytesSync().take(105).toList(),
              )
              .contains('# Version: 3.12\n'),
    DocumentationFormat.javaDeb || DocumentationFormat.javaZip =>
      stored.contains(
            home.replaceFirst('index.html', 'member-search-index.js'),
          ) &&
          stored.contains(
            home.replaceFirst('index.html', 'type-search-index.js'),
          ) &&
          RegExp(r'\b(?:SE|JDK) 21\b').hasMatch(
            documentationFile(
              root,
              home,
            ).readAsStringSync().split('</title>').first,
          ),
    DocumentationFormat.devDocsTar => stored.contains('index.json'),
    DocumentationFormat.markdownZip => stored.length > 5,
  };
  if (!stored.contains(home) || !valid) {
    throw const FormatException(
      'The archive does not contain the required documentation version.',
    );
  }
}

InputStream _dataTar(InputFileStream input) {
  if (input.readString(size: 8) != '!<arch>\n') {
    throw const FormatException('Could not read the OpenJDK package.');
  }
  while (input.length >= 60) {
    final header = input.readString(size: 60);
    final size = int.tryParse(header.substring(48, 58).trim());
    if (!header.endsWith('${String.fromCharCode(96)}\n') ||
        size == null ||
        size < 1 ||
        size > input.length) {
      break;
    }
    if (header.substring(0, 16).trim().replaceFirst(RegExp(r'/$'), '') ==
        'data.tar.xz') {
      return input.subset(position: input.position, length: size);
    }
    input.skip(size + size % 2);
  }
  throw const FormatException('The OpenJDK package has no HTML archive.');
}
