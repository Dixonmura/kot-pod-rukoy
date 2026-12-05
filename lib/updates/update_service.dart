import 'dart:io';

import 'package:html/parser.dart' as html;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:xml/xml.dart';

import '../downloads.dart';
import '../github_project.dart';

final _releaseFeed = Uri.https(
  'github.com',
  '$githubProjectPath/releases.atom',
);
final _releases = Uri.https(
  'api.github.com',
  '/repos$githubProjectPath/releases',
  {'per_page': '30'},
);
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
      throw const DownloadError('Could not determine the app version.');
    }
    final UpdateTarget target;
    if (Platform.isAndroid) {
      target = package.packageName.endsWith('.test')
          ? UpdateTarget.androidTest
          : UpdateTarget.android;
    } else if (Platform.isWindows) {
      target = UpdateTarget.windows;
    } else {
      throw const DownloadError(
        'Updates are available on Android and Windows.',
      );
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
  final int? bytes;
  final String checksum;
}

AppUpdate? selectUpdate(Object? payload, UpdateDevice device) {
  if (payload is! List) {
    throw const DownloadError('GitHub returned an unknown release format.');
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
      '$githubProjectPath/releases/download/$tag/$name',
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
    try {
      final payload = await downloads.json(
        _releases,
        accept: 'application/vnd.github+json',
        allow: (uri) => uri == _releases,
      );
      return selectUpdate(payload, device);
    } on HttpDownloadError catch (error) {
      if (error.statusCode != 403 && error.statusCode != 429) rethrow;
      try {
        return await _checkPublishedReleases(device);
      } on Exception {
        throw DownloadError(
          error.rateLimited
              ? 'GitHub temporarily limited requests. Try again later or open GitHub releases.'
              : 'GitHub rejected the request (HTTP 403). Open GitHub releases or try another network.',
        );
      }
    }
  }

  Future<AppUpdate?> _checkPublishedReleases(UpdateDevice device) async {
    final feed = await downloads.text(
      _releaseFeed,
      allow: (uri) => uri == _releaseFeed,
      limit: 512 * 1024,
      accept: 'application/atom+xml',
    );
    final document = XmlDocument.parse(feed);
    if (document.rootElement.name.local != 'feed') {
      throw const FormatException(
        'The GitHub reply did not contain the release feed.',
      );
    }
    final candidates = <String, UpdateVersion>{};
    final tagPrefix = '$githubProjectPath/releases/tag/';
    for (final entry in document.rootElement.findElements('entry')) {
      for (final link in entry.findElements('link')) {
        if (link.getAttribute('rel') != 'alternate') continue;
        final address = link.getAttribute('href');
        if (address == null) continue;
        final uri = Uri.tryParse(address);
        if (uri == null ||
            !isHttpsSource(uri) ||
            uri.host != 'github.com' ||
            !uri.path.startsWith(tagPrefix)) {
          continue;
        }
        final tag = uri.path.substring(tagPrefix.length);
        final version = UpdateVersion.fromTag(tag);
        if (version != null && version.compareTo(device.version) > 0) {
          candidates[tag] = version;
        }
      }
    }
    final ranked = candidates.entries.toList()
      ..sort((a, b) {
        final version = b.value.compareTo(a.value);
        return version != 0 ? version : a.key.compareTo(b.key);
      });
    for (final candidate in ranked.take(10)) {
      final tag = candidate.key;
      final version = candidate.value;
      final name = 'kot-pod-rukoy-$version-${device.target.assetSuffix}';
      final address = githubReleases.replace(
        path: '${githubReleases.path}/expanded_assets/$tag',
      );
      final url = githubReleases.replace(
        path: '${githubReleases.path}/download/$tag/$name',
      );
      final assets = await downloads.text(
        address,
        allow: (uri) => uri == address,
        limit: 512 * 1024,
        accept: 'text/html',
      );
      for (final row in html.parseFragment(assets).querySelectorAll('li')) {
        final matching = row
            .querySelectorAll('a[href]')
            .any((link) => address.resolve(link.attributes['href']!) == url);
        if (!matching) continue;
        final value = row.querySelector('clipboard-copy')?.attributes['value'];
        final digest = value == null ? null : _digestPattern.firstMatch(value);
        if (digest != null) {
          return AppUpdate(
            version: version,
            prerelease: tag.contains('-'),
            filename: name,
            url: url,
            bytes: null,
            checksum: digest[1]!.toLowerCase(),
          );
        }
      }
    }
    return null;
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
      (update.bytes == null || await file.length() == update.bytes) &&
      await fileSha256(file) == update.checksum;
}
