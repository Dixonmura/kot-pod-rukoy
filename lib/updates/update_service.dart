import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../downloads.dart';

const _repository = '/Dixonmura/kot-pod-rukoy';
final _releases = Uri.https('api.github.com', '/repos$_repository/releases', {
  'per_page': '30',
});
final _tagPattern = RegExp(
  r'^v(0|[1-9]\d{0,5})\.(0|[1-9]\d{0,5})\.(0|[1-9]\d{0,5})(?:-[a-zA-Z0-9]+(?:[.-][a-zA-Z0-9]+)*)?$',
);
final _digestPattern = RegExp(r'^sha256:([0-9a-fA-F]{64})$');
const _allowedAssets = {
  'github.com',
  'release-assets.githubusercontent.com',
  'objects.githubusercontent.com',
};
const _maximumUpdate = 450 * mib;

enum UpdateTarget {
  androidTest('android-test.apk'),
  android('android.apk'),
  windows('windows-x64.msi');

  const UpdateTarget(this.assetSuffix);
  final String assetSuffix;
}

class UpdateVersion implements Comparable<UpdateVersion> {
  const UpdateVersion(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  static UpdateVersion? fromTag(String tag) {
    final match = _tagPattern.firstMatch(tag);
    return match == null
        ? null
        : UpdateVersion(
            int.parse(match[1]!),
            int.parse(match[2]!),
            int.parse(match[3]!),
          );
  }

  @override
  int compareTo(UpdateVersion other) {
    final byMajor = major.compareTo(other.major);
    if (byMajor != 0) return byMajor;
    final byMinor = minor.compareTo(other.minor);
    return byMinor == 0 ? patch.compareTo(other.patch) : byMinor;
  }

  @override
  String toString() => '$major.$minor.$patch';
}

class UpdateDevice {
  const UpdateDevice({required this.version, required this.target});

  final UpdateVersion version;
  final UpdateTarget target;

  static Future<UpdateDevice> current() async {
    final package = await PackageInfo.fromPlatform();
    final version = UpdateVersion.fromTag(
      'v${package.version.split('+').first}',
    );
    if (version == null) {
      throw const DownloadError('Не удалось определить версию приложения.');
    }
    final UpdateTarget target;
    if (Platform.isAndroid) {
      target = package.packageName.endsWith('.test')
          ? UpdateTarget.androidTest
          : UpdateTarget.android;
    } else if (Platform.isWindows) {
      target = UpdateTarget.windows;
    } else {
      throw const DownloadError('Обновления доступны на Android и Windows.');
    }
    return UpdateDevice(version: version, target: target);
  }
}

class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.prerelease,
    required this.filename,
    required this.url,
    required this.bytes,
    required this.checksum,
  });

  final UpdateVersion version;
  final bool prerelease;
  final String filename;
  final Uri url;
  final int bytes;
  final String checksum;
}

AppUpdate? selectUpdate(Object? payload, UpdateDevice device) {
  if (payload is! List) {
    throw const DownloadError(
      'GitHub вернул неизвестный формат списка релизов.',
    );
  }
  AppUpdate? best;
  for (final release in payload.whereType<Map<String, dynamic>>()) {
    if (release['draft'] != false || release['tag_name'] is! String) continue;
    final tag = release['tag_name'] as String;
    final version = UpdateVersion.fromTag(tag);
    if (version == null || version.compareTo(device.version) <= 0) continue;
    final prerelease = release['prerelease'] == true || tag.contains('-');
    if (best != null) {
      final order = version.compareTo(best.version);
      if (order < 0 || (order == 0 && (!best.prerelease || prerelease))) {
        continue;
      }
    }
    final name = 'kot-pod-rukoy-$version-${device.target.assetSuffix}';
    final expected = Uri.https(
      'github.com',
      '$_repository/releases/download/$tag/$name',
    );
    final assets = release['assets'];
    if (assets is! List) continue;
    for (final asset in assets.whereType<Map<String, dynamic>>()) {
      if (asset['name'] != name ||
          asset['browser_download_url'] != expected.toString() ||
          asset['state'] != 'uploaded') {
        continue;
      }
      final size = asset['size'];
      final rawDigest = asset['digest'];
      final digest = rawDigest is String
          ? _digestPattern.firstMatch(rawDigest)
          : null;
      if (size is! int ||
          size <= 0 ||
          size > _maximumUpdate ||
          digest == null) {
        continue;
      }
      best = AppUpdate(
        version: version,
        prerelease: prerelease,
        filename: name,
        url: expected,
        bytes: size,
        checksum: digest[1]!.toLowerCase(),
      );
      break;
    }
  }
  return best;
}

class UpdateService {
  const UpdateService({
    this.downloads = const Downloads(),
    this.temporaryDirectory = getTemporaryDirectory,
  });

  final Downloads downloads;
  final Future<Directory> Function() temporaryDirectory;

  Future<AppUpdate?> check(UpdateDevice device) async {
    final payload = await downloads.json(
      _releases,
      accept: 'application/vnd.github+json',
      allow: (uri) => uri == _releases,
    );
    return selectUpdate(payload, device);
  }

  Future<File> download(AppUpdate update, {DownloadProgress? progress}) async {
    final cache = await temporaryDirectory();
    final directory = Directory(p.join(cache.path, 'kot-updates'));
    await directory.create(recursive: true);
    final target = File(p.join(directory.path, update.filename));
    if (await _matches(target, update)) return target;

    final temporary = await directory.createTemp('.loading-');
    try {
      final part = File(p.join(temporary.path, 'update.part'));
      await downloads.save(
        update.url,
        part,
        allow: (uri) =>
            _allowedAssets.contains(uri.host) &&
            (uri.host != 'github.com' || uri == update.url),
        limit: _maximumUpdate,
        exactSize: update.bytes,
        checksum: update.checksum,
        progress: progress,
      );
      return await part.rename(target.path);
    } finally {
      await temporary.delete(recursive: true);
    }
  }

  Future<bool> _matches(File file, AppUpdate update) async =>
      await file.exists() &&
      await file.length() == update.bytes &&
      await fileSha256(file) == update.checksum;
}
