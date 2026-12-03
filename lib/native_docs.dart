import 'dart:io';

import 'package:flutter/services.dart';

typedef DocumentationOpener = Future<bool> Function(Uri uri);

const _platform = MethodChannel('studio.dixon.kotpodrukoy/system');

Future<bool> openDocumentation(Uri uri) async {
  if (uri.scheme != 'https' ||
      !{'docs.python.org', 'docs.oracle.com'}.contains(uri.host)) {
    return false;
  }
  if (Platform.isAndroid) {
    return await _platform.invokeMethod<bool>('openDocumentation', '$uri') ??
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
