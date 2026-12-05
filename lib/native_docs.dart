import 'dart:io';

import 'package:flutter/services.dart';

import 'downloads.dart';
import 'github_project.dart';
import 'offline/sources.dart';

typedef DocumentationOpener = Future<bool> Function(Uri uri);

const nativeSystem = MethodChannel('studio.dixon.kotpodrukoy/system');

Future<bool> openDocumentation(Uri uri) async {
  final trustedHost =
      documentationSources.any(
        (source) =>
            uri.host == source.official.host &&
            source.official.host != 'www.oracle.com',
      ) ||
      const {
        'docs.oracle.com',
        'pkg.go.dev',
        'go.dev',
        'doc.rust-lang.org',
        'tc39.es',
        'www.swift.org',
        'cppreference.com',
      }.contains(uri.host);
  final oracleArchive =
      uri.host == 'www.oracle.com' &&
      uri.path == '/java/technologies/javase-jdk21-doc-downloads.html';
  if (!isHttpsSource(uri) ||
      (!trustedHost && !oracleArchive && !allowsGithubReleasePage(uri))) {
    return false;
  }
  if (Platform.isAndroid) {
    return await nativeSystem.invokeMethod<bool>('openDocumentation', '$uri') ??
        false;
  }
  if (Platform.isWindows) {
    final result = await Process.run('rundll32.exe', [
      'url.dll,FileProtocolHandler',
      '$uri',
    ]);
    return result.exitCode == 0;
  }
  return false;
}
