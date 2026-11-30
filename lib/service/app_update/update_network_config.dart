import 'dart:async';
import 'dart:io';

import 'package:oasx/api/github_release_model.dart';
import 'package:oasx/config/constants.dart';

/// Identifies how a configured update endpoint should be applied.
enum UpdateProxyKind { httpProxy, mirrorPrefix }

/// Describes a parsed HTTP proxy or GitHub mirror prefix target.
class UpdateProxyTarget {
  /// Creates an HTTP proxy target.
  const UpdateProxyTarget.httpProxy({
    required this.proxyHost,
    required this.proxyPort,
    this.proxyUser,
    this.proxyPassword,
  }) : kind = UpdateProxyKind.httpProxy,
       mirrorPrefix = null;

  /// Creates a GitHub mirror prefix target.
  const UpdateProxyTarget.mirrorPrefix({required String this.mirrorPrefix})
    : kind = UpdateProxyKind.mirrorPrefix,
      proxyHost = null,
      proxyPort = null,
      proxyUser = null,
      proxyPassword = null;

  /// Target classification.
  final UpdateProxyKind kind;

  /// Host name or IP for [UpdateProxyKind.httpProxy].
  final String? proxyHost;

  /// Port number for [UpdateProxyKind.httpProxy].
  final int? proxyPort;

  /// Optional proxy authentication user name.
  final String? proxyUser;

  /// Optional proxy authentication password.
  final String? proxyPassword;

  /// Normalized trailing-slash prefix for [UpdateProxyKind.mirrorPrefix].
  final String? mirrorPrefix;

  /// Returns the `HttpClient.findProxy` directive when configured as HTTP proxy.
  String? get proxyDirective {
    if (kind != UpdateProxyKind.httpProxy ||
        proxyHost == null ||
        proxyPort == null) {
      return null;
    }
    final formattedHost = proxyHost!.contains(':') && !proxyHost!.startsWith('[')
        ? '[$proxyHost]'
        : proxyHost!;
    return 'PROXY $formattedHost:$proxyPort; DIRECT';
  }
}

/// Resolves user proxy settings, system proxies, and GitHub fallback routes.
class UpdateNetworkConfig {
  static final RegExp _hostPortPattern = RegExp(
    r'^([^/\s@]+(?::[^/\s@]*)?@)?([^/\s]+):(\d+)$',
  );
  static final RegExp _ipv4Pattern = RegExp(
    r'^(?:\d{1,3}\.){3}\d{1,3}$',
  );
  static final RegExp _winProxyEnablePattern = RegExp(
    r'ProxyEnable\s+REG_DWORD\s+(0x[0-9a-fA-F]+|\d+)',
    caseSensitive: false,
  );
  static final RegExp _winProxyServerPattern = RegExp(
    r'ProxyServer\s+REG_SZ\s+(.+)',
    caseSensitive: false,
  );

  /// Parses the user-configured proxy/mirror field into a structured target.
  static UpdateProxyTarget? parseUserProxyInput(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    if (trimmed.contains('://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null || uri.host.isEmpty) {
        return null;
      }
      final scheme = uri.scheme.toLowerCase();
      if (scheme == 'socks' || scheme == 'socks4' || scheme == 'socks5') {
        return null;
      }
      if (scheme != 'http' && scheme != 'https') {
        return null;
      }
      if (uri.hasPort || _isLocalOrIpHost(uri.host)) {
        return _httpProxyFromUri(uri);
      }
      return UpdateProxyTarget.mirrorPrefix(
        mirrorPrefix: normalizeMirrorPrefix(trimmed),
      );
    }

    if (_hostPortPattern.hasMatch(trimmed)) {
      final uri = Uri.tryParse('http://$trimmed');
      if (uri == null || uri.host.isEmpty) {
        return null;
      }
      return _httpProxyFromUri(uri);
    }

    final candidate = 'https://$trimmed';
    final uri = Uri.tryParse(candidate);
    if (uri == null || uri.host.isEmpty) {
      return null;
    }
    if (_isLocalOrIpHost(uri.host)) {
      return _httpProxyFromUri(uri);
    }
    if (!uri.host.contains('.')) {
      return null;
    }
    return UpdateProxyTarget.mirrorPrefix(
      mirrorPrefix: normalizeMirrorPrefix(candidate),
    );
  }

  /// Parses Windows `ProxyServer` value; never returns a mirror prefix.
  static UpdateProxyTarget? parseWindowsProxyServer(
    String? raw, {
    bool enabled = true,
  }) {
    if (!enabled) {
      return null;
    }
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    if (!trimmed.contains('=')) {
      return _parseHttpProxyEndpoint(trimmed);
    }

    String? httpCandidate;
    String? httpsCandidate;
    for (final segment in trimmed.split(';')) {
      final part = segment.trim();
      if (part.isEmpty) {
        continue;
      }
      final eqIndex = part.indexOf('=');
      if (eqIndex <= 0) {
        continue;
      }
      final proto = part.substring(0, eqIndex).trim().toLowerCase();
      final endpoint = part.substring(eqIndex + 1).trim();
      if (endpoint.isEmpty || proto == 'socks' || proto == 'ftp') {
        continue;
      }
      if (proto == 'https') {
        httpsCandidate ??= endpoint;
      } else if (proto == 'http') {
        httpCandidate ??= endpoint;
      }
    }
    final selected = httpsCandidate ?? httpCandidate;
    if (selected == null) {
      return null;
    }
    return _parseHttpProxyEndpoint(selected);
  }

  /// Parses `reg query` output for Windows Internet Settings proxy state.
  static UpdateProxyTarget? parseWindowsRegQueryOutput(String output) {
    final enableMatch = _winProxyEnablePattern.firstMatch(output);
    if (enableMatch == null) {
      return null;
    }
    final enableRaw = enableMatch.group(1)!.trim();
    final enableValue = enableRaw.toLowerCase().startsWith('0x')
        ? int.tryParse(enableRaw.substring(2), radix: 16)
        : int.tryParse(enableRaw);
    if (enableValue == null || enableValue == 0) {
      return null;
    }
    final serverMatch = _winProxyServerPattern.firstMatch(output);
    if (serverMatch == null) {
      return null;
    }
    return parseWindowsProxyServer(serverMatch.group(1), enabled: true);
  }

  /// Detects an HTTP proxy from environment variables or Windows settings.
  static Future<UpdateProxyTarget?> detectSystemProxy({
    Map<String, String>? environment,
    Future<String?> Function()? windowsRegReader,
    bool? isWindowsOverride,
  }) async {
    final env = environment ?? Platform.environment;
    const keys = <String>[
      'HTTPS_PROXY',
      'https_proxy',
      'HTTP_PROXY',
      'http_proxy',
      'ALL_PROXY',
      'all_proxy',
    ];
    for (final key in keys) {
      final value = env[key];
      if (value == null || value.trim().isEmpty) {
        continue;
      }
      final parsed = _parseHttpProxyEndpoint(value);
      if (parsed != null) {
        return parsed;
      }
    }

    final isWindows = isWindowsOverride ?? Platform.isWindows;
    if (!isWindows) {
      return null;
    }
    try {
      final output = windowsRegReader != null
          ? await windowsRegReader()
          : await _readWindowsProxyRegistry();
      if (output == null || output.trim().isEmpty) {
        return null;
      }
      return parseWindowsRegQueryOutput(output);
    } catch (_) {
      return null;
    }
  }

  /// Ensures [mirrorPrefix] ends with a trailing `/` without altering query paths.
  static String normalizeMirrorPrefix(String mirrorPrefix) {
    final trimmed = mirrorPrefix.trim();
    return trimmed.endsWith('/') ? trimmed : '$trimmed/';
  }

  /// Prepends [mirrorPrefix] to [targetUrl] without duplicating an existing prefix.
  static String applyMirrorPrefix(String mirrorPrefix, String targetUrl) {
    final normalized = normalizeMirrorPrefix(mirrorPrefix);
    if (targetUrl.startsWith(normalized)) {
      return targetUrl;
    }
    return '$normalized$targetUrl';
  }

  /// Builds ordered GitHub release API URLs for mirror/direct fallback.
  static List<String> buildReleaseApiCandidates(
    String apiUrl, {
    UpdateProxyTarget? userProxy,
    List<String> fallbackMirrors = defaultGithubMirrorPrefixes,
  }) {
    return _buildCandidates(
      apiUrl,
      userProxy: userProxy,
      fallbackMirrors: fallbackMirrors,
    );
  }

  /// Builds ordered release asset download URLs for mirror/direct fallback.
  static List<String> buildDownloadCandidates(
    String downloadUrl, {
    UpdateProxyTarget? userProxy,
    List<String> fallbackMirrors = defaultGithubMirrorPrefixes,
  }) {
    return _buildCandidates(
      downloadUrl,
      userProxy: userProxy,
      fallbackMirrors: fallbackMirrors,
    );
  }

  /// Builds a fallback release model from `github.com/.../releases/latest` JSON.
  static GithubReleaseModel? buildFallbackReleaseFromWebJson(
    Map<String, dynamic> webJson,
  ) {
    final tag = (webJson['tag_name'] as String?)?.trim() ?? '';
    if (tag.isEmpty) {
      return null;
    }
    return GithubReleaseModel(
      version: tag,
      body: '',
      releasePageUrl: '$oasxRelease/tag/$tag',
      assets: <GithubReleaseAssetModel>[
        GithubReleaseAssetModel(
          name: 'oasx_${tag}_windows.zip',
          downloadUrl: '$oasxRelease/download/$tag/oasx_${tag}_windows.zip',
        ),
        GithubReleaseAssetModel(
          name: 'oasx_${tag}_android_universal.apk',
          downloadUrl:
              '$oasxRelease/download/$tag/oasx_${tag}_android_universal.apk',
        ),
      ],
    );
  }

  static List<String> _buildCandidates(
    String originUrl, {
    UpdateProxyTarget? userProxy,
    List<String> fallbackMirrors = defaultGithubMirrorPrefixes,
  }) {
    final result = <String>[];
    final seen = <String>{};

    void addUrl(String url) {
      if (seen.add(url)) {
        result.add(url);
      }
    }

    if (userProxy?.kind == UpdateProxyKind.mirrorPrefix &&
        userProxy?.mirrorPrefix != null) {
      addUrl(applyMirrorPrefix(userProxy!.mirrorPrefix!, originUrl));
    }
    addUrl(originUrl);
    for (final mirror in fallbackMirrors) {
      final trimmed = mirror.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      addUrl(applyMirrorPrefix(trimmed, originUrl));
    }
    return result;
  }

  static Future<String?> _readWindowsProxyRegistry() async {
    final result = await Process.run(
      'reg',
      const <String>[
        'query',
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings',
      ],
    ).timeout(const Duration(seconds: 2));
    if (result.exitCode != 0) {
      return null;
    }
    return result.stdout?.toString();
  }

  static UpdateProxyTarget? _parseHttpProxyEndpoint(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final normalized = trimmed.contains('://') ? trimmed : 'http://$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) {
      return null;
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return null;
    }
    return _httpProxyFromUri(uri);
  }

  static UpdateProxyTarget _httpProxyFromUri(Uri uri) {
    final port = uri.hasPort
        ? uri.port
        : (uri.scheme.toLowerCase() == 'https' ? 443 : 80);
    String? user;
    String? password;
    if (uri.userInfo.isNotEmpty) {
      final sep = uri.userInfo.indexOf(':');
      if (sep < 0) {
        user = Uri.decodeComponent(uri.userInfo);
      } else {
        user = Uri.decodeComponent(uri.userInfo.substring(0, sep));
        password = Uri.decodeComponent(uri.userInfo.substring(sep + 1));
      }
    }
    return UpdateProxyTarget.httpProxy(
      proxyHost: uri.host,
      proxyPort: port,
      proxyUser: user,
      proxyPassword: password,
    );
  }

  static bool _isLocalOrIpHost(String host) {
    final lower = host.toLowerCase();
    if (lower == 'localhost' ||
        lower.endsWith('.local') ||
        lower.endsWith('.lan') ||
        lower.contains(':')) {
      return true;
    }
    return _ipv4Pattern.hasMatch(lower);
  }
}
