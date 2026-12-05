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
        'Подпись APK отличается от установленной версии.',
      ),
      'differentPackage' => throw const DownloadError(
        'Этот APK предназначен для другой версии приложения.',
      ),
      'olderVersion' => throw const DownloadError(
        'Номер сборки в APK должен быть выше установленного.',
      ),
      _ => throw const DownloadError('Android не смог открыть установщик APK.'),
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
  throw const DownloadError('Установка для этой системы недоступна.');
}

Future<void> openInstallPermission() =>
    nativeSystem.invokeMethod<void>('openInstallPermission');
