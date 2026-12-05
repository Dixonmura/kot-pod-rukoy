import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/downloads.dart';
import 'package:kotpodrukoy/updates/update_service.dart';

Map<String, dynamic> release(
  String version, {
  UpdateTarget platform = UpdateTarget.androidTest,
  String suffix = '',
  bool draft = false,
  String? forcedUrl,
  String? digest,
}) {
  final tag = 'v$version$suffix';
  final name = 'kot-pod-rukoy-$version-${platform.assetSuffix}';
  return {
    'tag_name': tag,
    'draft': draft,
    'prerelease': suffix.isNotEmpty,
    'assets': [
      {
        'name': name,
        'browser_download_url':
            forcedUrl ??
            'https://github.com/Dixonmura/kot-pod-rukoy/releases/download/$tag/$name',
        'state': 'uploaded',
        'size': 4000,
        'digest': digest ?? 'sha256:${'a' * 64}',
      },
    ],
  };
}

void main() {
  test('403 falls back to published releases and reads the checksum', () async {
    final downloads = _RejectedApi();
    final service = UpdateService(downloads: downloads);
    final update = await service.check(
      const UpdateDevice(
        version: UpdateVersion(0, 1, 0),
        target: UpdateTarget.androidTest,
      ),
    );
    expect(update?.version.toString(), '0.1.1');
    expect(update?.prerelease, isTrue);
    expect(update?.filename, 'kot-pod-rukoy-0.1.1-android-test.apk');
    expect(update?.checksum, 'a' * 64);
    expect(downloads.publicRequests, 2);
  });

  final fixtures = Platform.environment['KOT_GITHUB_FIXTURES'];
  if (fixtures != null) {
    test('403 fallback parses the actual published project files', () async {
      final downloads = _RejectedApi(fixtures: fixtures);
      final update = await UpdateService(downloads: downloads).check(
        const UpdateDevice(
          version: UpdateVersion(0, 1, 0),
          target: UpdateTarget.androidTest,
        ),
      );
      final api = jsonDecode(await File('$fixtures/api').readAsString());
      final published = selectUpdate(
        api,
        const UpdateDevice(
          version: UpdateVersion(0, 1, 0),
          target: UpdateTarget.androidTest,
        ),
      );
      expect(update?.url, published?.url);
      expect(update?.checksum, published?.checksum);
      expect(update, isNotNull);
    });
  }

  const device = UpdateDevice(
    version: UpdateVersion(0, 1, 1),
    target: UpdateTarget.androidTest,
  );

  test('selects the highest installable version from public prereleases', () {
    final selection = selectUpdate([
      release('0.1.9', platform: UpdateTarget.android),
      release('1.0.0', draft: true),
      release('0.1.1', suffix: '-test'),
      release('0.1.3', suffix: '-test'),
      release('0.1.2'),
      release('0.1.10', suffix: '-test.2'),
    ], device);
    expect(selection?.version.toString(), '0.1.10');
    expect(selection?.prerelease, isTrue);
    expect(selection?.filename, 'kot-pod-rukoy-0.1.10-android-test.apk');
  });

  test('rejects files without an approved URL and SHA-256', () {
    expect(
      selectUpdate([
        release('0.2.0', forcedUrl: 'https://example.com/app.apk'),
        release('0.1.9', digest: 'sha256:bad'),
        release('0.1.1'),
        release('0.1.0'),
      ], device),
      isNull,
    );
  });

  test('verifies cached data and fetches into a separate directory', () async {
    final root = await Directory.systemTemp.createTemp('kot-update-test-');
    addTearDown(() => root.delete(recursive: true));
    final data = utf8.encode('test package');
    final source = File('${root.path}${Platform.pathSeparator}fixture.apk');
    await source.writeAsBytes(data);
    final digest = await fileSha256(source);
    final fixture = _FixtureDownloads(data, digest);
    final service = UpdateService(
      downloads: fixture,
      temporaryDirectory: () async => root,
    );
    final selected = selectUpdate([
      release('0.1.2', digest: 'sha256:$digest'),
    ], device)!;
    final update = AppUpdate(
      version: selected.version,
      prerelease: false,
      filename: selected.filename,
      url: selected.url,
      bytes: data.length,
      checksum: digest,
    );
    final path = await service.download(update);
    expect(await path.readAsBytes(), data);
    await service.download(update);
    expect(fixture.calls, 1);
    await path.writeAsBytes(List.filled(data.length, 0));
    await service.download(update);
    expect(fixture.calls, 2);
    expect(await path.readAsBytes(), data);
  });
}

class _RejectedApi extends Downloads {
  _RejectedApi({this.fixtures});

  final String? fixtures;
  int publicRequests = 0;

  @override
  Future<Object?> json(
    Uri uri, {
    required bool Function(Uri) allow,
    int limit = 4 * mib,
    String accept = 'application/json',
  }) async {
    throw HttpDownloadError(403, rateLimited: true);
  }

  @override
  Future<String> text(
    Uri uri, {
    required bool Function(Uri) allow,
    int limit = 4 * mib,
    String accept = 'text/plain',
  }) async {
    publicRequests++;
    expect(allow(uri), isTrue);
    expect(allow(Uri.https('unrelated.example', uri.path)), isFalse);
    const repo = '/Dixonmura/kot-pod-rukoy/releases';
    const tag = 'v0.1.1-test';
    final isFeed = uri.path.endsWith('.atom');
    if (fixtures case final String path) {
      return File('$path/${isFeed ? 'atom' : 'assets'}').readAsString();
    }
    if (isFeed) {
      return '''
        <feed xmlns="http://www.w3.org/2005/Atom">
          <entry><link rel="alternate" href="https://github.com$repo/tag/$tag"/></entry>
        </feed>
      ''';
    }
    expect(uri.path, '$repo/expanded_assets/$tag');
    final apk = '$repo/download/$tag/kot-pod-rukoy-0.1.1-android-test.apk';
    return '<ul><li><a href="$apk">APK</a><clipboard-copy value="sha256:${'a' * 64}"></clipboard-copy></li></ul>';
  }
}

class _FixtureDownloads extends Downloads {
  _FixtureDownloads(this.data, this.digest);
  final List<int> data;
  final String digest;
  int calls = 0;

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
    calls++;
    expect(allow(uri), isTrue);
    expect(allow(Uri.parse('https://example.com/alternate.apk')), isFalse);
    expect(checksum, digest);
    expect(exactSize, data.length);
    await target.writeAsBytes(data);
    return data.length;
  }
}
