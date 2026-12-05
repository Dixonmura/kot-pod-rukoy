import 'dart:io';

import 'package:path/path.dart' as p;

import '../downloads.dart';
import '../native_docs.dart';

enum InstallRequest { opened, permissionRequired }

Future<InstallRequest> requestInstallation(File file) async {
  if (Platform.isAndroid) {
    final response = await nativeSystem.invokeMethod<String>(
      'installUpdate',
      file.path,
    );
    return switch (response) {
      'opened' => InstallRequest.opened,
      'permissionRequired' => InstallRequest.permissionRequired,
      'differentSignature' => throw const DownloadError(
        'The APK signature differs from the installed version.',
      ),
      'differentPackage' => throw const DownloadError(
        'This APK is for a different app package.',
      ),
      'olderVersion' => throw const DownloadError(
        'The APK build number must exceed the installed one.',
      ),
      _ => throw const DownloadError(
        'Android could not open the APK installer.',
      ),
    };
  }
  if (Platform.isWindows) {
    final systemRoot = Platform.environment['SystemRoot'] ?? r'C:\Windows';
    await Process.start(p.join(systemRoot, 'System32', 'msiexec.exe'), [
      '/i',
      file.path,
    ], mode: ProcessStartMode.detached);
    exit(0);
  }
  throw const DownloadError('Installation is unavailable on this platform.');
}

Future<void> openInstallPermission() =>
    nativeSystem.invokeMethod<void>('openInstallPermission');
