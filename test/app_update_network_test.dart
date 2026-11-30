import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:oasx/api/github_release_model.dart';
import 'package:oasx/config/constants.dart';
import 'package:oasx/modules/common/models/storage_key.dart';
import 'package:oasx/service/app_update/models/app_update_plan.dart';
import 'package:oasx/service/app_update/update_network_config.dart';
import 'package:oasx/service/app_update/update_package_io.dart';
import 'package:oasx/service/app_update_service.dart';

class _NativeHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('oasx-update-net-test-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tempDir.path,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider_windows'),
          (_) async => tempDir.path,
        );
    await GetStorage.init();
  });

  tearDown(() async {
    await GetStorage().remove(StorageKey.updateProxyUrl.name);
    await GetStorage().remove(StorageKey.lastUpdateCheckAt.name);
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider_windows'),
          null,
        );
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  group('UpdateNetworkConfig', () {
    test('parses HTTP proxy and mirror prefix inputs properly', () {
      final fullProxy = UpdateNetworkConfig.parseUserProxyInput(
        'http://127.0.0.1:7897',
      );
      expect(fullProxy?.kind, UpdateProxyKind.httpProxy);
      expect(fullProxy?.proxyDirective, 'PROXY 127.0.0.1:7897; DIRECT');

      final bareProxy = UpdateNetworkConfig.parseUserProxyInput('127.0.0.1:7897');
      expect(bareProxy?.kind, UpdateProxyKind.httpProxy);
      expect(bareProxy?.proxyDirective, 'PROXY 127.0.0.1:7897; DIRECT');

      final authProxy = UpdateNetworkConfig.parseUserProxyInput(
        'http://alice:s%3Aecret@127.0.0.1:7897',
      );
      expect(authProxy?.kind, UpdateProxyKind.httpProxy);
      expect(authProxy?.proxyUser, 'alice');
      expect(authProxy?.proxyPassword, 's:ecret');

      final mirrorNoSlash = UpdateNetworkConfig.parseUserProxyInput(
        'https://gh-proxy.com',
      );
      expect(mirrorNoSlash?.kind, UpdateProxyKind.mirrorPrefix);
      expect(mirrorNoSlash?.mirrorPrefix, 'https://gh-proxy.com/');

      final bareMirror = UpdateNetworkConfig.parseUserProxyInput('gh-proxy.org');
      expect(bareMirror?.kind, UpdateProxyKind.mirrorPrefix);
      expect(bareMirror?.mirrorPrefix, 'https://gh-proxy.org/');

      expect(
        UpdateNetworkConfig.parseUserProxyInput('socks5://127.0.0.1:7897'),
        isNull,
      );
    });

    test('parses Windows registry query output and multi-protocol proxy strings', () {
      const enabledSingle = '''
HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings
    ProxyEnable    REG_DWORD    0x1
    ProxyServer    REG_SZ    127.0.0.1:7897
''';
      final singleTarget = UpdateNetworkConfig.parseWindowsRegQueryOutput(
        enabledSingle,
      );
      expect(singleTarget?.kind, UpdateProxyKind.httpProxy);
      expect(singleTarget?.proxyDirective, 'PROXY 127.0.0.1:7897; DIRECT');

      const enabledMulti = '''
HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings
    ProxyEnable    REG_DWORD    0x1
    ProxyServer    REG_SZ    http=127.0.0.1:7890;https=127.0.0.1:7897;socks=127.0.0.1:7898
''';
      final multiTarget = UpdateNetworkConfig.parseWindowsRegQueryOutput(
        enabledMulti,
      );
      expect(multiTarget?.kind, UpdateProxyKind.httpProxy);
      expect(multiTarget?.proxyPort, 7897);

      const disabledOutput = '''
HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings
    ProxyEnable    REG_DWORD    0x0
    ProxyServer    REG_SZ    127.0.0.1:7897
''';
      expect(
        UpdateNetworkConfig.parseWindowsRegQueryOutput(disabledOutput),
        isNull,
      );
      expect(
        UpdateNetworkConfig.parseWindowsProxyServer(
          'proxy.corp.local',
          enabled: true,
        )?.kind,
        UpdateProxyKind.httpProxy,
      );
    });

    test('detectSystemProxy checks environment before Windows registry fallback', () async {
      var registryCalled = false;
      final envTarget = await UpdateNetworkConfig.detectSystemProxy(
        environment: const {'HTTPS_PROXY': 'http://127.0.0.1:8888'},
        isWindowsOverride: true,
        windowsRegReader: () async {
          registryCalled = true;
          return null;
        },
      );
      expect(envTarget?.proxyPort, 8888);
      expect(registryCalled, isFalse);

      final regTarget = await UpdateNetworkConfig.detectSystemProxy(
        environment: const {},
        isWindowsOverride: true,
        windowsRegReader: () async => '''
    ProxyEnable    REG_DWORD    0x1
    ProxyServer    REG_SZ    127.0.0.1:7897
''',
      );
      expect(regTarget?.proxyPort, 7897);
    });
  });

  group('AppUpdateService parallel release discovery race', () {
    Map<String, dynamic> validReleaseJson([String tag = 'v2026.12.1']) =>
        <String, dynamic>{
          'tag_name': tag,
          'html_url': '$oasxRelease/tag/$tag',
          'body': 'notes',
          'assets': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'oasx_${tag}_windows.zip',
              'browser_download_url':
                  '$oasxRelease/download/$tag/oasx_${tag}_windows.zip',
              'digest': 'sha256:abcd',
            },
          ],
        };

    test('picks the fastest valid endpoint and cancels slow connections', () async {
      final sessionsByUrl = <String, UpdateDownloadSession?>{};
      final sw = Stopwatch()..start();

      final service = AppUpdateService(
        fallbackMirrors: const ['https://mirror-bad/', 'https://mirror-fast/'],
        retryDelay: Duration.zero,
        resolveSystemProxy: () async => null,
        fetchJson: (url, {proxyTarget, session, headers}) async {
          sessionsByUrl[url] = session;
          if (url == updateUrlGithub) {
            await Future<void>.delayed(const Duration(seconds: 2));
            return validReleaseJson();
          }
          if (url.startsWith('https://mirror-bad/')) {
            throw const SocketException('unreachable');
          }
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return validReleaseJson();
        },
      );

      final result = await service.fetchLatestReleaseResult();
      sw.stop();

      expect(result.isSuccess, isTrue);
      expect(result.data?.version, 'v2026.12.1');
      expect(sw.elapsedMilliseconds, lessThan(800));
      expect(sessionsByUrl[updateUrlGithub]?.isCancelled, isTrue);
      expect(
        sessionsByUrl['https://mirror-fast/$updateUrlGithub']?.isCancelled,
        isFalse,
      );
    });

    test('falls back to official web JSON when all raced API endpoints return 403', () async {
      final calls = <String>[];
      final service = AppUpdateService(
        fallbackMirrors: const ['https://mirror-a/'],
        retryDelay: Duration.zero,
        resolveSystemProxy: () async => const UpdateProxyTarget.httpProxy(
          proxyHost: '127.0.0.1',
          proxyPort: 7897,
        ),
        fetchJson: (url, {proxyTarget, session, headers}) async {
          calls.add(url);
          if (url == updateWebLatestUrlGithub) {
            expect(proxyTarget?.proxyPort, 7897);
            return <String, dynamic>{'tag_name': 'v2026.12.1'};
          }
          throw const UpdateHttpStatusException(403, 'API rate limit exceeded');
        },
      );

      final result = await service.fetchLatestReleaseResult();
      expect(result.isSuccess, isTrue);
      expect(result.data?.version, 'v2026.12.1');
      expect(result.data?.assets?.length, 2);
      expect(calls, contains(updateUrlGithub));
      expect(calls, contains('https://mirror-a/$updateUrlGithub'));
      expect(calls.last, updateWebLatestUrlGithub);
    });

    test('includes user-configured mirror prefix in race and accepts win', () async {
      await GetStorage().write(
        StorageKey.updateProxyUrl.name,
        'https://custom-mirror.example',
      );
      final calls = <String>[];
      final service = AppUpdateService(
        fallbackMirrors: const ['https://mirror-slow/'],
        retryDelay: Duration.zero,
        resolveSystemProxy: () async => null,
        fetchJson: (url, {proxyTarget, session, headers}) async {
          calls.add(url);
          if (url.startsWith('https://custom-mirror.example/')) {
            expect(proxyTarget, isNull);
            return validReleaseJson();
          }
          await Future<void>.delayed(const Duration(seconds: 1));
          return validReleaseJson();
        },
      );

      final result = await service.fetchLatestReleaseResult();
      expect(result.isSuccess, isTrue);
      expect(calls.first, 'https://custom-mirror.example/$updateUrlGithub');
    });
  });

  group('AppUpdateService speed-tested package download and verification', () {
    test('probes all mirror prefixes concurrently, picks fastest, and falls back on bad SHA-256', () async {
      final goodBytes = utf8.encode('valid-zip-bytes');
      final goodSha = sha256.convert(goodBytes).toString();
      const assetUrl =
          '$oasxRelease/download/v2026.12.1/oasx_v2026.12.1_windows.zip';
      final plan = AppUpdatePlan(
        currentVersion: 'v2026.11.30',
        release: GithubReleaseModel(
          version: 'v2026.12.1',
          releasePageUrl: '$oasxRelease/tag/v2026.12.1',
        ),
        asset: GithubReleaseAssetModel(
          name: 'oasx_v2026.12.1_windows.zip',
          downloadUrl: assetUrl,
          digest: 'sha256:$goodSha',
        ),
        canInstallInApp: true,
        installActionKey: 'download_and_update',
      );

      final downloadOrder = <String>[];
      final probeWatch = Stopwatch()..start();
      final service = AppUpdateService(
        fallbackMirrors: const [
          'https://mirror-a/',
          'https://mirror-b/',
          'https://mirror-c/',
        ],
        retryDelay: Duration.zero,
        speedTestGraceWindow: const Duration(milliseconds: 120),
        resolveSystemProxy: () async => null,
        probeUrl: (url, {proxyTarget, session}) async {
          if (url == assetUrl) {
            // Simulates stalled GitHub origin that exceeds the grace window.
            await Future<void>.delayed(const Duration(seconds: 2));
            return null;
          }
          if (url.startsWith('https://mirror-a/')) {
            await Future<void>.delayed(const Duration(milliseconds: 55));
            return 55;
          }
          if (url.startsWith('https://mirror-b/')) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            return 10;
          }
          return null;
        },
        downloadFile: (
          url,
          filePath, {
          proxyTarget,
          session,
          onProgress,
        }) async {
          downloadOrder.add(url);
          final file = File(filePath);
          await file.parent.create(recursive: true);
          if (url.startsWith('https://mirror-b/')) {
            await file.writeAsBytes(utf8.encode('corrupted-fast-mirror'));
          } else {
            await file.writeAsBytes(goodBytes);
          }
        },
      );

      final downloaded = await service.downloadPackageForTest(plan);
      probeWatch.stop();

      expect(probeWatch.elapsedMilliseconds, lessThan(800));
      expect(File(downloaded.filePath).readAsBytesSync(), goodBytes);
      expect(downloadOrder, [
        'https://mirror-b/$assetUrl',
        'https://mirror-a/$assetUrl',
      ]);
    });

    test('stops immediately on download cancellation without hitting remaining mirrors', () async {
      const assetUrl =
          '$oasxRelease/download/v2026.12.1/oasx_v2026.12.1_windows.zip';
      final plan = AppUpdatePlan(
        currentVersion: 'v2026.11.30',
        release: GithubReleaseModel(
          version: 'v2026.12.1',
          releasePageUrl: '$oasxRelease/tag/v2026.12.1',
        ),
        asset: GithubReleaseAssetModel(
          name: 'oasx_v2026.12.1_windows.zip',
          downloadUrl: assetUrl,
        ),
        canInstallInApp: true,
        installActionKey: 'download_and_update',
      );

      final attemptedUrls = <String>[];
      final service = AppUpdateService(
        fallbackMirrors: const ['https://mirror-a/'],
        retryDelay: Duration.zero,
        speedTestGraceWindow: const Duration(milliseconds: 50),
        resolveSystemProxy: () async => null,
        probeUrl: (url, {proxyTarget, session}) async => 5,
        downloadFile: (
          url,
          filePath, {
          proxyTarget,
          session,
          onProgress,
        }) async {
          attemptedUrls.add(url);
          session?.cancel();
          throw const UpdateDownloadCancelledException();
        },
      );

      await expectLater(
        service.downloadPackageForTest(plan),
        throwsA(isA<UpdateDownloadCancelledException>()),
      );
      expect(attemptedUrls, [assetUrl]);
    });
  });

  group('UpdatePackageIo HTTP probes and guards', () {
    test('probeUrlLatency handles 206 binary, HTML guard, 502 error, and 405->HEAD fallback', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((request) {
          switch (request.uri.path) {
            case '/ok-range':
              request.response
                ..statusCode = HttpStatus.partialContent
                ..headers.contentType = ContentType('application', 'octet-stream')
                ..add(const [1]);
              break;
            case '/html-trap':
              request.response
                ..statusCode = HttpStatus.ok
                ..headers.contentType = ContentType.html
                ..write('<html>verify</html>');
              break;
            case '/err-502':
              request.response.statusCode = HttpStatus.badGateway;
              break;
            case '/head-only':
              if (request.method == 'GET') {
                request.response.statusCode = HttpStatus.methodNotAllowed;
              } else {
                request.response
                  ..statusCode = HttpStatus.ok
                  ..headers.contentType = ContentType('application', 'octet-stream');
              }
              break;
          }
          request.response.close();
        });

        final base = 'http://127.0.0.1:${server.port}';
        expect(await UpdatePackageIo.probeUrlLatency('$base/ok-range'), greaterThan(0));
        expect(await UpdatePackageIo.probeUrlLatency('$base/html-trap'), isNull);
        expect(await UpdatePackageIo.probeUrlLatency('$base/err-502'), isNull);
        expect(await UpdatePackageIo.probeUrlLatency('$base/head-only'), greaterThan(0));
      }, _NativeHttpOverrides());
    });

    test('downloadToFile rejects HTML error responses', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((request) {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.html
            ..write('<!DOCTYPE html><html><body>blocked</body></html>');
          request.response.close();
        });

        final targetFile = File(
          '${tempDir.path}${Platform.pathSeparator}rejected.zip',
        );
        await expectLater(
          UpdatePackageIo.downloadToFile(
            'http://127.0.0.1:${server.port}/release.zip',
            targetFile.path,
          ),
          throwsA(
            isA<HttpException>().having(
              (e) => e.message,
              'message',
              'unexpected_html_response',
            ),
          ),
        );
        expect(targetFile.existsSync(), isFalse);
        expect(File('${targetFile.path}.part').existsSync(), isFalse);
      }, _NativeHttpOverrides());
    });
  });

  group('AppUpdateService.hasCheckedToday', () {
    test('checks once per local calendar day', () {
      final now = DateTime(2026, 11, 30, 22, 30);
      int utcMs(DateTime local) => local.toUtc().millisecondsSinceEpoch;

      expect(
        AppUpdateService.hasCheckedToday(lastCheckAtUtcMs: null, now: now),
        isFalse,
      );
      expect(
        AppUpdateService.hasCheckedToday(
          lastCheckAtUtcMs: utcMs(DateTime(2026, 11, 30, 0, 5)),
          now: now,
        ),
        isTrue,
      );
      expect(
        AppUpdateService.hasCheckedToday(
          lastCheckAtUtcMs: utcMs(DateTime(2026, 11, 29, 23, 59)),
          now: now,
        ),
        isFalse,
      );
      expect(
        AppUpdateService.hasCheckedToday(
          lastCheckAtUtcMs: utcMs(DateTime(2026, 12, 1, 8)),
          now: now,
        ),
        isFalse,
      );
    });
  });
}
