import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:oasx/api/api_client.dart';
import 'package:oasx/api/github_release_model.dart';
import 'package:oasx/config/constants.dart';
import 'package:oasx/modules/common/models/storage_key.dart';
import 'package:oasx/modules/common/widgets/app_update_dialog.dart';
import 'package:oasx/service/app_update/app_update_progress_formatter.dart';
import 'package:oasx/service/app_update/app_version_utils.dart';
import 'package:oasx/service/app_update/installers/android_update_installer.dart';
import 'package:oasx/service/app_update/installers/app_update_installer.dart';
import 'package:oasx/service/app_update/installers/fallback_update_installer.dart';
import 'package:oasx/service/app_update/installers/windows_update_installer.dart';
import 'package:oasx/service/app_update/models/app_update_plan.dart';
import 'package:oasx/service/app_update/update_network_config.dart';
import 'package:oasx/service/app_update/update_package_io.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/utils/platform_utils.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Fetches a JSON payload from [url] for release discovery.
typedef UpdateJsonFetcher = Future<Map<String, dynamic>> Function(
  String url, {
  UpdateProxyTarget? proxyTarget,
  UpdateDownloadSession? session,
  Map<String, String>? headers,
});

/// Downloads an update package from [url] to [filePath].
typedef UpdateFileDownloader = Future<void> Function(
  String url,
  String filePath, {
  UpdateProxyTarget? proxyTarget,
  UpdateDownloadSession? session,
  void Function(int receivedBytes, int totalBytes)? onProgress,
});

/// Probes a candidate endpoint latency in ms, returning `null` if unavailable.
typedef UpdateUrlProber = Future<int?> Function(
  String url, {
  UpdateProxyTarget? proxyTarget,
  UpdateDownloadSession? session,
});

/// Signals that downloaded update packages failed checksum validation.
class UpdateInvalidPackageException implements Exception {
  const UpdateInvalidPackageException();
}

/// Owns app-release discovery, download, and install handoff.
class AppUpdateService extends GetxService {
  /// Creates an update service with optional injectable network handlers.
  AppUpdateService({
    UpdateJsonFetcher? fetchJson,
    UpdateFileDownloader? downloadFile,
    UpdateUrlProber? probeUrl,
    Future<UpdateProxyTarget?> Function()? resolveSystemProxy,
    List<String> fallbackMirrors = defaultGithubMirrorPrefixes,
    Duration retryDelay = const Duration(milliseconds: 600),
    Duration speedTestGraceWindow = const Duration(milliseconds: 500),
    GetStorage? storage,
  }) : _fetchJson = fetchJson ?? _defaultFetchJson,
       _downloadFile = downloadFile ?? _defaultDownloadFile,
       _probeUrl = probeUrl ?? _defaultProbeUrl,
       _resolveSystemProxy =
           resolveSystemProxy ?? UpdateNetworkConfig.detectSystemProxy,
       _fallbackMirrors = List<String>.unmodifiable(fallbackMirrors),
       _retryDelay = retryDelay,
       _speedTestGraceWindow = speedTestGraceWindow,
       _storageOverride = storage;

  final UpdateJsonFetcher _fetchJson;
  final UpdateFileDownloader _downloadFile;
  final UpdateUrlProber _probeUrl;
  final Future<UpdateProxyTarget?> Function() _resolveSystemProxy;
  final List<String> _fallbackMirrors;
  final Duration _retryDelay;
  final Duration _speedTestGraceWindow;
  final GetStorage? _storageOverride;

  /// Stores the last successful release check timestamp.
  GetStorage get _storage => _storageOverride ?? GetStorage();

  /// Tracks whether an in-app install flow is running.
  final RxBool isInstalling = false.obs;

  /// Tracks whether a release check is currently running.
  final RxBool isCheckingForUpdates = false.obs;

  /// Tracks the current download progress ratio.
  final RxDouble downloadProgress = (-1.0).obs;

  /// Tracks the current download progress label.
  final RxString downloadProgressLabel = ''.obs;

  UpdateDownloadSession? _activeDownloadSession;
  final List<UpdateDownloadSession> _activeProbeSessions =
      <UpdateDownloadSession>[];

  /// Returns true when an automatic check already succeeded earlier on the same local calendar day.
  @visibleForTesting
  static bool hasCheckedToday({
    required int? lastCheckAtUtcMs,
    required DateTime now,
  }) {
    if (lastCheckAtUtcMs == null) {
      return false;
    }
    if (lastCheckAtUtcMs > now.toUtc().millisecondsSinceEpoch) {
      return false;
    }
    final last = DateTime.fromMillisecondsSinceEpoch(
      lastCheckAtUtcMs,
      isUtc: true,
    ).toLocal();
    final today = now.toLocal();
    return last.year == today.year &&
        last.month == today.month &&
        last.day == today.day;
  }

  static Future<Map<String, dynamic>> _defaultFetchJson(
    String url, {
    UpdateProxyTarget? proxyTarget,
    UpdateDownloadSession? session,
    Map<String, String>? headers,
  }) {
    return UpdatePackageIo.fetchJsonMap(
      url,
      proxyTarget: proxyTarget,
      session: session,
      headers: headers,
    );
  }

  static Future<void> _defaultDownloadFile(
    String url,
    String filePath, {
    UpdateProxyTarget? proxyTarget,
    UpdateDownloadSession? session,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) {
    return UpdatePackageIo.downloadToFile(
      url,
      filePath,
      proxyTarget: proxyTarget,
      session: session,
      onProgress: onProgress,
    );
  }

  static Future<int?> _defaultProbeUrl(
    String url, {
    UpdateProxyTarget? proxyTarget,
    UpdateDownloadSession? session,
  }) {
    return UpdatePackageIo.probeUrlLatency(
      url,
      proxyTarget: proxyTarget,
      session: session,
    );
  }

  /// Checks for a new OASX release and opens the update dialog when found.
  Future<void> checkForUpdates({
    bool showTip = false,
    bool forceCheck = false,
  }) async {
    if (isCheckingForUpdates.value) {
      return;
    }
    isCheckingForUpdates.value = true;
    try {
      if (!kReleaseMode || _shouldSkipRemoteCheck(forceCheck)) {
        return;
      }
      final releaseResult = await fetchLatestReleaseResult();
      final release = releaseResult.data;
      if (!releaseResult.isSuccess || release == null || !release.isValid) {
        if (showTip) {
          Get.snackbar(
            I18n.tip.tr,
            _buildUpdateCheckFailureMessage(releaseResult),
          );
        }
        return;
      }
      await _writeLastUpdateCheckAt();
      final currentVersion = await AppVersionUtils.getCurrentVersion();
      final latestVersion = release.version ?? 'v0.0.0';
      if (!AppVersionUtils.compareVersion(currentVersion, latestVersion)) {
        if (showTip) {
          Get.snackbar(I18n.tip.tr, I18n.noNewVersion.tr);
        }
        return;
      }
      final plan = await _createPlan(release, currentVersion);
      Get.dialog(
        AppUpdateDialog(plan: plan, service: this),
      ).whenComplete(handleUpdateDialogClosed);
    } finally {
      isCheckingForUpdates.value = false;
    }
  }

  /// Opens the release page for the provided [release].
  Future<void> openReleasePage(GithubReleaseModel release) async {
    final releaseUrl = release.releasePageUrl ?? oasxRelease;
    await launchUrl(Uri.parse(releaseUrl));
  }

  /// Downloads the selected asset and starts the platform install handoff.
  Future<void> installUpdate(AppUpdatePlan plan) async {
    if (isInstalling.value || plan.asset == null || !plan.canInstallInApp) {
      return;
    }
    isInstalling.value = true;
    _resetDownloadProgress();
    Get.snackbar(I18n.tip.tr, I18n.updateDownloading.tr);
    try {
      final package = await _downloadPackage(plan);
      final isValid = await _validatePackage(package);
      if (!isValid) {
        Get.snackbar(I18n.tip.tr, I18n.updateInvalidPackage.tr);
        return;
      }
      Get.snackbar(I18n.tip.tr, I18n.updatePreparing.tr);
      await _createInstaller().install(package);
      if (!PlatformUtils.isWindows) {
        Get.snackbar(I18n.tip.tr, I18n.updateInstallStarted.tr);
      }
    } on UpdateInvalidPackageException {
      Get.snackbar(I18n.tip.tr, I18n.updateInvalidPackage.tr);
    } catch (error) {
      if (_isDownloadCancelled(error)) {
        return;
      }
      final message = error.toString().contains('permission_required')
          ? I18n.updateAllowUnknownApps.tr
          : I18n.updateDownloadFailed.tr;
      Get.snackbar(I18n.tip.tr, message);
    } finally {
      _activeDownloadSession = null;
      isInstalling.value = false;
    }
  }

  /// Cancels any active probes/downloads and clears dialog state when the dialog closes.
  void handleUpdateDialogClosed() {
    _activeDownloadSession?.cancel();
    _activeDownloadSession = null;
    for (final probe in _activeProbeSessions) {
      probe.cancel();
    }
    _activeProbeSessions.clear();
    isInstalling.value = false;
    _resetDownloadProgress();
  }

  /// Fetches the latest release by racing direct/proxy and all mirror API prefixes concurrently.
  Future<ApiResult<GithubReleaseModel>> fetchLatestReleaseResult() async {
    if (PlatformUtils.isWeb) {
      return ApiClient().getGithubReleaseResult();
    }
    final userProxy = UpdateNetworkConfig.parseUserProxyInput(_readProxyUrl());
    final httpProxy = userProxy?.kind == UpdateProxyKind.httpProxy
        ? userProxy
        : await _resolveSystemProxy();

    final candidates = _buildApiRaceCandidates(
      userProxy: userProxy,
      httpProxy: httpProxy,
    );
    final raceResult = await _raceReleaseApiCandidates(candidates);
    if (raceResult.release != null) {
      return ApiResult<GithubReleaseModel>.success(raceResult.release!);
    }

    var lastStatusCode = raceResult.statusCode;
    var lastError = raceResult.error;

    // Fallback 1: Official GitHub Web JSON endpoint (bypasses REST API unauthenticated rate limit).
    try {
      final webJson = await _fetchJson(
        updateWebLatestUrlGithub,
        proxyTarget: httpProxy,
        headers: const <String, String>{'Accept': 'application/json'},
      );
      final webRelease = UpdateNetworkConfig.buildFallbackReleaseFromWebJson(
        webJson,
      );
      if (webRelease != null && webRelease.isValid) {
        return ApiResult<GithubReleaseModel>.success(webRelease);
      }
    } catch (error) {
      if (error is UpdateHttpStatusException) {
        lastStatusCode = error.statusCode;
        lastError = error.message;
      } else {
        lastError = error is HttpException ? error.message : error.toString();
      }
    }

    // Fallback 2: One delayed retry against the official REST API for cold-start network hiccups.
    if (!raceResult.sawRateLimit && lastStatusCode != 403 && lastStatusCode != 429) {
      if (_retryDelay > Duration.zero) {
        await Future<void>.delayed(_retryDelay);
      }
      try {
        final json = await _fetchJson(updateUrlGithub, proxyTarget: httpProxy);
        final release = GithubReleaseModel.fromJson(json);
        if (release.isValid) {
          return ApiResult<GithubReleaseModel>.success(release);
        }
      } catch (error) {
        if (error is UpdateHttpStatusException) {
          lastStatusCode = error.statusCode;
          lastError = error.message;
        } else {
          lastError = error is HttpException ? error.message : error.toString();
        }
      }
    }

    printError(
      info:
          'AppUpdateService.fetchLatestReleaseResult failed: code=$lastStatusCode, error=$lastError',
    );
    return ApiResult<GithubReleaseModel>.failure(
      lastError ?? 'update_check_failed',
      lastStatusCode,
    );
  }

  List<({String url, UpdateProxyTarget? proxyTarget})> _buildApiRaceCandidates({
    required UpdateProxyTarget? userProxy,
    required UpdateProxyTarget? httpProxy,
  }) {
    final result = <({String url, UpdateProxyTarget? proxyTarget})>[];
    final seen = <String>{};

    void addCandidate(String url, UpdateProxyTarget? proxy) {
      final key = '$url|${proxy?.proxyDirective ?? ''}';
      if (seen.add(key)) {
        result.add((url: url, proxyTarget: proxy));
      }
    }

    final userMirror = userProxy?.kind == UpdateProxyKind.mirrorPrefix
        ? userProxy?.mirrorPrefix
        : null;
    if (userMirror != null) {
      addCandidate(
        UpdateNetworkConfig.applyMirrorPrefix(userMirror, updateUrlGithub),
        null,
      );
    }
    addCandidate(updateUrlGithub, httpProxy);
    for (final rawMirror in _fallbackMirrors) {
      final trimmed = rawMirror.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      addCandidate(
        UpdateNetworkConfig.applyMirrorPrefix(trimmed, updateUrlGithub),
        null,
      );
    }
    return result;
  }

  Future<
    ({
      GithubReleaseModel? release,
      int? statusCode,
      String? error,
      bool sawRateLimit,
    })
  > _raceReleaseApiCandidates(
    List<({String url, UpdateProxyTarget? proxyTarget})> candidates,
  ) async {
    if (candidates.isEmpty) {
      return (
        release: null,
        statusCode: null,
        error: 'no_candidates',
        sawRateLimit: false,
      );
    }

    final sessions = List<UpdateDownloadSession>.generate(
      candidates.length,
      (_) => UpdateDownloadSession(),
    );
    final completer = Completer<GithubReleaseModel?>();
    var remaining = candidates.length;
    int? lastStatusCode;
    String? lastError;
    var sawRateLimit = false;

    void cancelOthers(UpdateDownloadSession winner) {
      for (final session in sessions) {
        if (!identical(session, winner)) {
          session.cancel();
        }
      }
    }

    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      final session = sessions[i];
      unawaited(() async {
        try {
          final json = await _fetchJson(
            candidate.url,
            proxyTarget: candidate.proxyTarget,
            session: session,
          );
          final release = GithubReleaseModel.fromJson(json);
          if (release.isValid) {
            if (!completer.isCompleted) {
              completer.complete(release);
              cancelOthers(session);
            }
            return;
          }
          lastError ??= 'invalid_release_payload';
        } catch (error) {
          if (error is UpdateHttpStatusException) {
            lastStatusCode = error.statusCode;
            lastError = error.message;
            if (error.statusCode == 403 || error.statusCode == 429) {
              sawRateLimit = true;
            }
          } else if (error is! UpdateDownloadCancelledException) {
            lastError =
                error is HttpException ? error.message : error.toString();
          }
        } finally {
          remaining--;
          if (remaining == 0 && !completer.isCompleted) {
            completer.complete(null);
          }
        }
      }());
    }

    final winner = await completer.future;
    return (
      release: winner,
      statusCode: lastStatusCode,
      error: lastError,
      sawRateLimit: sawRateLimit,
    );
  }

  /// Builds the update plan shown in the shared update dialog.
  Future<AppUpdatePlan> _createPlan(
    GithubReleaseModel release,
    String currentVersion,
  ) async {
    final installer = _createInstaller();
    final canInstallInApp = await installer.canInstallInApp();
    final asset = canInstallInApp ? await installer.selectAsset(release) : null;
    return AppUpdatePlan(
      currentVersion: currentVersion,
      release: release,
      asset: asset,
      canInstallInApp: canInstallInApp && asset != null,
      installActionKey: installer.installActionKey,
    );
  }

  /// Picks the installer implementation for the current platform.
  AppUpdateInstaller _createInstaller() {
    if (PlatformUtils.isWindows) {
      return const WindowsUpdateInstaller();
    }
    if (PlatformUtils.isAndroid) {
      return const AndroidUpdateInstaller();
    }
    return const FallbackUpdateInstaller();
  }

  /// Exposes multi-source package download and checksum verification for tests.
  @visibleForTesting
  Future<DownloadedUpdatePackage> downloadPackageForTest(AppUpdatePlan plan) {
    return _downloadPackage(plan);
  }

  /// Downloads the selected update package using parallel mirror speed probing and fallback.
  Future<DownloadedUpdatePackage> _downloadPackage(AppUpdatePlan plan) async {
    final asset = plan.asset!;
    final session = UpdateDownloadSession();
    _activeDownloadSession = session;
    final tempDirectory = await getTemporaryDirectory();
    final updateDirectory = Directory(
      '${tempDirectory.path}${Platform.pathSeparator}oasx_updates${Platform.pathSeparator}${plan.release.version ?? 'latest'}',
    );
    await updateDirectory.create(recursive: true);
    final assetName = asset.name ?? 'oasx_update_package';
    final filePath =
        '${updateDirectory.path}${Platform.pathSeparator}$assetName';

    final userProxy = UpdateNetworkConfig.parseUserProxyInput(_readProxyUrl());
    final httpProxy = userProxy?.kind == UpdateProxyKind.httpProxy
        ? userProxy
        : await _resolveSystemProxy();
    final originUrl = asset.downloadUrl!;
    final candidateUrls = UpdateNetworkConfig.buildDownloadCandidates(
      originUrl,
      userProxy: userProxy,
      fallbackMirrors: _fallbackMirrors,
    );
    final routes = [
      for (final url in candidateUrls)
        (
          url: url,
          proxyTarget: url == originUrl ? httpProxy : null,
          isOrigin: url == originUrl,
        ),
    ];

    final rankedRoutes = await _rankDownloadRoutes(routes, session);

    Object? lastError;
    var sawChecksumMismatch = false;

    for (final route in rankedRoutes) {
      if (session.isCancelled) {
        throw const UpdateDownloadCancelledException();
      }
      final maxAttempts = route.isOrigin ? 2 : 1;

      for (var attempt = 1; attempt <= maxAttempts; attempt++) {
        if (session.isCancelled) {
          throw const UpdateDownloadCancelledException();
        }
        _resetDownloadProgress();
        try {
          await _downloadFile(
            route.url,
            filePath,
            proxyTarget: route.proxyTarget,
            session: session,
            onProgress: _updateDownloadProgress,
          );
          final downloaded = DownloadedUpdatePackage(
            release: plan.release,
            asset: asset,
            filePath: filePath,
          );
          final valid = await _validatePackage(downloaded);
          if (!valid) {
            sawChecksumMismatch = true;
            lastError = const UpdateInvalidPackageException();
            final file = File(filePath);
            if (await file.exists()) {
              await file.delete();
            }
            break;
          }
          return downloaded;
        } catch (error) {
          if (_isDownloadCancelled(error) || session.isCancelled) {
            throw const UpdateDownloadCancelledException();
          }
          lastError = error;
          final canRetry =
              attempt < maxAttempts && _shouldRetryFetchError(error);
          if (!canRetry) {
            break;
          }
          if (_retryDelay > Duration.zero) {
            await Future<void>.delayed(_retryDelay);
          }
        }
      }
    }

    if (sawChecksumMismatch && lastError is UpdateInvalidPackageException) {
      throw const UpdateInvalidPackageException();
    }
    throw lastError ?? const HttpException('update_download_failed');
  }

  Future<List<({String url, UpdateProxyTarget? proxyTarget, bool isOrigin})>>
  _rankDownloadRoutes(
    List<({String url, UpdateProxyTarget? proxyTarget, bool isOrigin})> routes,
    UpdateDownloadSession downloadSession,
  ) async {
    if (downloadSession.isCancelled) {
      throw const UpdateDownloadCancelledException();
    }
    if (routes.length <= 1) {
      return routes;
    }

    final probeSessions = List<UpdateDownloadSession>.generate(
      routes.length,
      (_) => UpdateDownloadSession(),
    );
    _activeProbeSessions
      ..clear()
      ..addAll(probeSessions);

    final done = Completer<void>();
    final latencies = List<int?>.filled(routes.length, null);
    var remaining = routes.length;
    Timer? graceTimer;

    void finishProbing() {
      graceTimer?.cancel();
      graceTimer = null;
      for (final probe in probeSessions) {
        probe.cancel();
      }
      if (!done.isCompleted) {
        done.complete();
      }
    }

    try {
      for (var i = 0; i < routes.length; i++) {
        final index = i;
        final route = routes[index];
        final probeSession = probeSessions[index];
        unawaited(() async {
          try {
            final latency = await _probeUrl(
              route.url,
              proxyTarget: route.proxyTarget,
              session: probeSession,
            );
            if (downloadSession.isCancelled) {
              finishProbing();
              return;
            }
            latencies[index] = latency;
            if (latency != null && graceTimer == null && !done.isCompleted) {
              graceTimer = Timer(_speedTestGraceWindow, finishProbing);
            }
          } catch (_) {
            // Unreachable probes simply retain a null latency.
          } finally {
            remaining--;
            if (remaining == 0) {
              graceTimer?.cancel();
              graceTimer = null;
              if (!done.isCompleted) {
                done.complete();
              }
            }
          }
        }());
      }

      await done.future;
      if (downloadSession.isCancelled) {
        throw const UpdateDownloadCancelledException();
      }

      final fastIndices = <int>[];
      final fallbackIndices = <int>[];
      for (var i = 0; i < routes.length; i++) {
        if (latencies[i] != null) {
          fastIndices.add(i);
        } else {
          fallbackIndices.add(i);
        }
      }
      fastIndices.sort((a, b) {
        final cmp = latencies[a]!.compareTo(latencies[b]!);
        return cmp != 0 ? cmp : a.compareTo(b);
      });

      return [
        for (final i in fastIndices) routes[i],
        for (final i in fallbackIndices) routes[i],
      ];
    } finally {
      graceTimer?.cancel();
      for (final probe in probeSessions) {
        probe.cancel();
      }
      _activeProbeSessions.clear();
    }
  }

  bool _shouldRetryFetchError(Object error) {
    if (error is UpdateHttpStatusException) {
      return error.statusCode != 403 && error.statusCode != 429;
    }
    return true;
  }

  /// Validates the downloaded package checksum when GitHub exposes one.
  Future<bool> _validatePackage(DownloadedUpdatePackage package) async {
    final expectedDigest = UpdatePackageIo.normalizeDigest(
      package.asset.digest,
    );
    if (expectedDigest == null) {
      return true;
    }
    final actualDigest = await UpdatePackageIo.computeSha256(package.filePath);
    return expectedDigest == actualDigest;
  }

  /// Updates the shared progress state for the download dialog.
  void _updateDownloadProgress(int receivedBytes, int totalBytes) {
    downloadProgress.value = totalBytes > 0
        ? (receivedBytes / totalBytes).clamp(0.0, 1.0)
        : -1;
    downloadProgressLabel.value = AppUpdateProgressFormatter.formatProgress(
      receivedBytes: receivedBytes,
      totalBytes: totalBytes,
    );
  }

  /// Clears the shared progress state before a new install flow.
  void _resetDownloadProgress() {
    downloadProgress.value = -1;
    downloadProgressLabel.value = '';
  }

  /// Returns true when the thrown [error] indicates a user-cancelled download.
  bool _isDownloadCancelled(Object error) {
    return error is UpdateDownloadCancelledException;
  }

  /// Builds the snackbar message shown when a manual update check fails.
  String _buildUpdateCheckFailureMessage(
    ApiResult<GithubReleaseModel> releaseResult,
  ) {
    final error = releaseResult.error?.trim() ?? '';
    final code = releaseResult.code;
    if (code != null && error.isNotEmpty) {
      return '${I18n.updateCheckFailed.tr} ($code): $error';
    }
    if (code != null) {
      return '${I18n.updateCheckFailed.tr} ($code)';
    }
    if (error.isNotEmpty) {
      return '${I18n.updateCheckFailed.tr}: $error';
    }
    return I18n.updateCheckFailed.tr;
  }

  /// Returns true when the remote check should stay suppressed.
  bool _shouldSkipRemoteCheck(bool forceCheck) {
    if (forceCheck) {
      return false;
    }
    return hasCheckedToday(
      lastCheckAtUtcMs: _readLastUpdateCheckAt(),
      now: DateTime.now(),
    );
  }

  /// Reads the last successful update check time from storage.
  int? _readLastUpdateCheckAt() {
    final raw = _storage.read(StorageKey.lastUpdateCheckAt.name);
    if (raw is int) {
      return raw;
    }
    if (raw is String) {
      return int.tryParse(raw);
    }
    return null;
  }

  /// Persists the current time as the last successful update check.
  Future<void> _writeLastUpdateCheckAt() async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _storage.write(StorageKey.lastUpdateCheckAt.name, now);
  }

  /// Reads the optional update proxy URL from settings storage.
  String _readProxyUrl() {
    final raw = _storage.read(StorageKey.updateProxyUrl.name);
    return raw is String ? raw.trim() : '';
  }
}
