import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

typedef DownloadProgress = void Function(int received, int? total);

const mib = 1024 * 1024;
const _networkTimeout = Duration(seconds: 25);

class DownloadError implements Exception {
  const DownloadError(this.message);
  final String message;

  @override
  String toString() => message;
}

class HttpDownloadError extends DownloadError {
  HttpDownloadError(this.statusCode, {this.rateLimited = false})
    : super('The server returned HTTP {status}.');

  final int statusCode;
  final bool rateLimited;
}

class Downloads {
  const Downloads({this.client = HttpClient.new});
  final HttpClient Function() client;

  Future<Object?> json(
    Uri uri, {
    required bool Function(Uri) allow,
    int limit = 4 * mib,
    String accept = 'application/json',
  }) async =>
      jsonDecode(await text(uri, allow: allow, limit: limit, accept: accept));

  Future<String> text(
    Uri uri, {
    required bool Function(Uri) allow,
    int limit = 4 * mib,
    String accept = 'text/plain',
  }) async {
    final http = client()..connectionTimeout = _networkTimeout;
    try {
      final response = await _response(http, uri, allow, accept);
      if (response.contentLength > limit) {
        throw const DownloadError('The server response is too large.');
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(_networkTimeout)) {
        if (bytes.length + chunk.length > limit) {
          throw const DownloadError('The server response is too large.');
        }
        bytes.addAll(chunk);
      }
      return utf8.decode(bytes);
    } finally {
      http.close(force: true);
    }
  }

  Future<int> save(
    Uri uri,
    File target, {
    required bool Function(Uri) allow,
    required int limit,
    String? checksum,
    int? exactSize,
    DownloadProgress? progress,
  }) async {
    final http = client()..connectionTimeout = _networkTimeout;
    var received = 0;
    try {
      final response = await _response(
        http,
        uri,
        allow,
        'application/octet-stream, */*',
        identityEncoding: true,
      );
      final length = response.contentLength;
      if (length > limit ||
          (exactSize != null && length >= 0 && length != exactSize)) {
        throw const DownloadError(
          'The file size differs from the expected size.',
        );
      }
      final total = exactSize ?? (length >= 0 ? length : null);
      final output = await target.open(mode: FileMode.write);
      final timer = Stopwatch()..start();
      progress?.call(0, total);
      try {
        await for (final chunk in response.timeout(_networkTimeout)) {
          received += chunk.length;
          if (received > limit || (total != null && received > total)) {
            throw const DownloadError(
              'The file size differs from the expected size.',
            );
          }
          await output.writeFrom(chunk);
          if (timer.elapsedMilliseconds >= 160) {
            progress?.call(received, total);
            timer.reset();
          }
        }
      } finally {
        await output.close();
      }
      if (received == 0 || (total != null && received != total)) {
        throw const DownloadError('The file download is incomplete.');
      }
      if (checksum != null &&
          await fileSha256(target) != checksum.toLowerCase()) {
        throw const DownloadError('The file checksum did not match.');
      }
      progress?.call(received, total);
      return received;
    } on Object {
      if (await target.exists()) await target.delete();
      rethrow;
    } finally {
      http.close(force: true);
    }
  }

  Future<HttpClientResponse> _response(
    HttpClient http,
    Uri uri,
    bool Function(Uri) allow,
    String accept, {
    bool identityEncoding = false,
  }) async {
    for (var hop = 0; hop < 6; hop++) {
      if (!isHttpsSource(uri) || !allow(uri)) {
        throw const DownloadError('The download link is unsupported.');
      }
      final request = await http.getUrl(uri).timeout(_networkTimeout);
      request
        ..followRedirects = false
        ..headers.set(HttpHeaders.acceptHeader, accept)
        ..headers.set(HttpHeaders.userAgentHeader, 'KotPodRukoy');
      if (identityEncoding) {
        request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      }
      final response = await request.close().timeout(_networkTimeout);
      if (response.statusCode == HttpStatus.ok) return response;
      final redirect = response.headers.value(HttpHeaders.locationHeader);
      if (response.isRedirect && redirect != null) {
        await response.drain<void>().timeout(_networkTimeout);
        uri = uri.resolve(redirect);
        continue;
      }
      throw HttpDownloadError(
        response.statusCode,
        rateLimited:
            response.statusCode == 429 ||
            response.headers.value('x-ratelimit-remaining') == '0' ||
            response.headers.value('retry-after') != null,
      );
    }
    throw const DownloadError('The download had too many redirects.');
  }
}

bool isHttpsSource(Uri uri) =>
    uri.scheme == 'https' && uri.userInfo.isEmpty && uri.port == 443;

Future<String> fileSha256(File file) async =>
    (await sha256.bind(file.openRead()).first).toString();

String megabytes(int bytes) {
  final value = bytes / mib;
  final number = value < 10 && value % 1 != 0
      ? value.toStringAsFixed(1)
      : value.ceil().toString();
  return '$number MiB';
}
