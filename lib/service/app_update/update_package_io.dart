import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:oasx/service/app_update/update_network_config.dart';

/// Holds the active download resources so the caller can cancel them.
class UpdateDownloadSession {
  HttpClient? _httpClient;
  bool _isCancelled = false;

  /// Attaches the currently active HTTP client.
  void attach(HttpClient httpClient) {
    if (_isCancelled) {
      httpClient.close(force: true);
      return;
    }
    _httpClient = httpClient;
  }

  /// Cancels the active download session.
  void cancel() {
    _isCancelled = true;
    _httpClient?.close(force: true);
  }

  /// Returns true when the download was cancelled by the user.
  bool get isCancelled => _isCancelled;
}

/// Signals that the update download was cancelled by the user.
class UpdateDownloadCancelledException implements Exception {
  const UpdateDownloadCancelledException();
}

/// Represents a non-2xx HTTP status failure during update metadata/file fetch.
class UpdateHttpStatusException implements HttpException {
  const UpdateHttpStatusException(this.statusCode, this.message, {this.uri});

  /// HTTP status code returned by the remote endpoint.
  final int statusCode;

  @override
  final String message;

  @override
  final Uri? uri;

  @override
  String toString() => 'UpdateHttpStatusException($statusCode): $message';
}

/// Handles download and checksum work for app update packages.
class UpdatePackageIo {
  /// Default TCP/TLS handshake timeout for release metadata requests.
  static const Duration defaultConnectTimeout = Duration(seconds: 12);

  /// Default overall timeout for release metadata requests.
  static const Duration defaultRequestTimeout = Duration(seconds: 18);

  /// Default TCP/TLS handshake timeout for package downloads.
  static const Duration defaultDownloadConnectTimeout = Duration(seconds: 15);

  /// Default idle stream timeout between downloaded chunks.
  static const Duration defaultDownloadIdleTimeout = Duration(seconds: 30);

  /// Default timeout for lightweight mirror/endpoint speed probes.
  static const Duration defaultProbeTimeout = Duration(seconds: 4);

  /// User-Agent header sent to GitHub and mirror endpoints.
  static const String userAgent = 'OASX-Updater';

  /// Fetches a JSON object from [url] with timeout and optional proxy support.
  static Future<Map<String, dynamic>> fetchJsonMap(
    String url, {
    String? proxyUrl,
    UpdateProxyTarget? proxyTarget,
    UpdateDownloadSession? session,
    Map<String, String>? headers,
    Duration connectTimeout = defaultConnectTimeout,
    Duration requestTimeout = defaultRequestTimeout,
  }) async {
    if (session?.isCancelled ?? false) {
      throw const UpdateDownloadCancelledException();
    }
    final targetUri = Uri.parse(url);
    final resolvedProxy =
        proxyTarget ?? UpdateNetworkConfig.parseUserProxyInput(proxyUrl);
    final httpClient = HttpClient()
      ..connectionTimeout = connectTimeout
      ..idleTimeout = requestTimeout
      ..userAgent = userAgent;
    session?.attach(httpClient);
    _applyProxyTarget(httpClient, resolvedProxy);
    try {
      return await () async {
        final request = await httpClient.getUrl(targetUri);
        request.headers.set(HttpHeaders.userAgentHeader, userAgent);
        request.headers.set(
          HttpHeaders.acceptHeader,
          'application/vnd.github+json',
        );
        request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
        headers?.forEach(request.headers.set);
        final response = await request.close();
        final body = await utf8.decoder.bind(response).join();
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw UpdateHttpStatusException(
            response.statusCode,
            _extractErrorDetail(body, response.statusCode),
            uri: targetUri,
          );
        }
        final decoded = jsonDecode(body);
        if (decoded is! Map<String, dynamic>) {
          throw const FormatException('invalid_json_payload');
        }
        return decoded;
      }().timeout(requestTimeout);
    } catch (error) {
      if (session?.isCancelled ?? false) {
        throw const UpdateDownloadCancelledException();
      }
      rethrow;
    } finally {
      httpClient.close(force: true);
    }
  }

  /// Measures response latency in ms for [url] without downloading the payload.
  static Future<int?> probeUrlLatency(
    String url, {
    String? proxyUrl,
    UpdateProxyTarget? proxyTarget,
    UpdateDownloadSession? session,
    Duration timeout = defaultProbeTimeout,
  }) async {
    if (session?.isCancelled ?? false) {
      return null;
    }
    final targetUri = Uri.parse(url);
    final resolvedProxy =
        proxyTarget ?? UpdateNetworkConfig.parseUserProxyInput(proxyUrl);
    final stopwatch = Stopwatch()..start();

    Future<({int statusCode, String? mimeType})?> runProbe({
      required bool headOnly,
      required Duration stepTimeout,
    }) async {
      if (session?.isCancelled ?? false) {
        return null;
      }
      final httpClient = HttpClient()
        ..connectionTimeout = stepTimeout
        ..idleTimeout = stepTimeout
        ..userAgent = userAgent;
      session?.attach(httpClient);
      _applyProxyTarget(httpClient, resolvedProxy);
      try {
        return await () async {
          final request = headOnly
              ? await httpClient.headUrl(targetUri)
              : await httpClient.getUrl(targetUri);
          request.headers.set(HttpHeaders.userAgentHeader, userAgent);
          request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
          if (!headOnly) {
            request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
          }
          final response = await request.close();
          return (
            statusCode: response.statusCode,
            mimeType: response.headers.contentType?.mimeType.toLowerCase(),
          );
        }().timeout(stepTimeout);
      } catch (_) {
        return null;
      } finally {
        httpClient.close(force: true);
      }
    }

    try {
      var probeResult = await runProbe(headOnly: false, stepTimeout: timeout);
      if (probeResult != null &&
          (probeResult.statusCode == 405 || probeResult.statusCode == 416)) {
        final remaining = timeout - stopwatch.elapsed;
        if (remaining > const Duration(milliseconds: 200)) {
          probeResult = await runProbe(headOnly: true, stepTimeout: remaining);
        }
      }
      if (probeResult == null || (session?.isCancelled ?? false)) {
        return null;
      }
      if (probeResult.statusCode < 200 || probeResult.statusCode >= 300) {
        return null;
      }
      final mime = probeResult.mimeType;
      if (mime == 'text/html' ||
          mime == 'application/xhtml+xml' ||
          mime == 'text/plain') {
        return null;
      }
      final elapsedMs = stopwatch.elapsedMilliseconds;
      return elapsedMs > 0 ? elapsedMs : 1;
    } catch (_) {
      return null;
    } finally {
      stopwatch.stop();
    }
  }

  /// Downloads a remote asset to [filePath] and emits byte progress updates.
  static Future<void> downloadToFile(
    String url,
    String filePath, {
    String? proxyUrl,
    UpdateProxyTarget? proxyTarget,
    UpdateDownloadSession? session,
    void Function(int receivedBytes, int totalBytes)? onProgress,
    Duration connectTimeout = defaultDownloadConnectTimeout,
    Duration idleTimeout = defaultDownloadIdleTimeout,
  }) async {
    if (session?.isCancelled ?? false) {
      throw const UpdateDownloadCancelledException();
    }
    final targetUri = Uri.parse(url);
    final resolvedProxy =
        proxyTarget ?? UpdateNetworkConfig.parseUserProxyInput(proxyUrl);
    final httpClient = HttpClient()
      ..connectionTimeout = connectTimeout
      ..idleTimeout = idleTimeout
      ..userAgent = userAgent;
    session?.attach(httpClient);
    _applyProxyTarget(httpClient, resolvedProxy);

    final partFile = File('$filePath.part');
    IOSink? output;
    var receivedBytes = 0;
    try {
      final request = await httpClient
          .getUrl(targetUri)
          .timeout(connectTimeout + const Duration(seconds: 10));
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      final response = await request
          .close()
          .timeout(connectTimeout + const Duration(seconds: 10));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw UpdateHttpStatusException(
          response.statusCode,
          'download_failed_${response.statusCode}',
          uri: targetUri,
        );
      }
      final mimeType = response.headers.contentType?.mimeType.toLowerCase();
      if (mimeType == 'text/html' || mimeType == 'application/xhtml+xml') {
        throw const HttpException('unexpected_html_response');
      }
      final totalBytes = response.contentLength;
      if (await partFile.exists()) {
        await partFile.delete();
      }
      output = partFile.openWrite();
      await for (final chunk in response.timeout(idleTimeout)) {
        if (session?.isCancelled ?? false) {
          throw const UpdateDownloadCancelledException();
        }
        receivedBytes += chunk.length;
        output.add(chunk);
        onProgress?.call(receivedBytes, totalBytes);
      }
      await output.flush();
      await output.close();
      output = null;

      final targetFile = File(filePath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partFile.rename(filePath);
    } catch (error) {
      if (session?.isCancelled ?? false) {
        throw const UpdateDownloadCancelledException();
      }
      rethrow;
    } finally {
      await output?.close();
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      httpClient.close(force: true);
    }
  }

  /// Computes a SHA-256 digest for the file at [filePath].
  static Future<String> computeSha256(String filePath) async {
    final fileBytes = await File(filePath).readAsBytes();
    final digest = sha256.convert(fileBytes);
    return digest.toString();
  }

  /// Normalizes GitHub digest strings such as `sha256:<hash>`.
  static String? normalizeDigest(String? digest) {
    if (digest == null || digest.trim().isEmpty) {
      return null;
    }
    return digest.split(':').last.trim().toLowerCase();
  }

  static String _extractErrorDetail(String body, int statusCode) {
    final snippet = body.length > 512 ? body.substring(0, 512) : body;
    try {
      final parsed = jsonDecode(snippet);
      if (parsed is Map && parsed['message'] is String) {
        final msg = (parsed['message'] as String).trim();
        if (msg.isNotEmpty) {
          return msg;
        }
      }
    } catch (_) {}
    return 'request_failed_$statusCode';
  }

  static void _applyProxyTarget(
    HttpClient httpClient,
    UpdateProxyTarget? target,
  ) {
    if (target == null || target.kind != UpdateProxyKind.httpProxy) {
      return;
    }
    final directive = target.proxyDirective;
    final host = target.proxyHost;
    final port = target.proxyPort;
    if (directive == null || host == null || port == null) {
      return;
    }
    httpClient.findProxy = (_) => directive;
    if (target.proxyUser != null) {
      httpClient.addProxyCredentials(
        host,
        port,
        '',
        HttpClientBasicCredentials(
          target.proxyUser!,
          target.proxyPassword ?? '',
        ),
      );
    }
  }
}
