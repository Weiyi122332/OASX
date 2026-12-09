import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_nb_net/flutter_net.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:oasx/api/api_client.dart';
import 'package:oasx/api/api_interceptor.dart';
import 'package:oasx/config/theme.dart';
import 'package:oasx/modules/args/index.dart';
import 'package:oasx/modules/common/models/storage_key.dart';
import 'package:oasx/modules/common/widgets/compact_navigation.dart';
import 'package:oasx/modules/common/widgets/illustration_backdrop.dart';
import 'package:oasx/modules/common/widgets/primary_navigation_shell.dart';
import 'package:oasx/modules/common/widgets/title.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/controllers/statistics_controller.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/models/home_workbench_layout.dart';
import 'package:oasx/modules/home/models/resource_inventory_models.dart';
import 'package:oasx/modules/home/models/script_statistics_models.dart';
import 'package:oasx/modules/home/models/taskitem_model.dart';
import 'package:oasx/modules/home/widgets/active_config_panel.dart';
import 'package:oasx/modules/home/widgets/config_side_menu_panel.dart';
import 'package:oasx/modules/home/widgets/log_center_panel.dart';
import 'package:oasx/modules/home/widgets/overview_insight_strip.dart';
import 'package:oasx/modules/home/widgets/statistics_panel.dart';
import 'package:oasx/modules/home/widgets/task_catalog_panel.dart';
import 'package:oasx/modules/home/widgets/task_status_panel.dart';
import 'package:oasx/modules/home/widgets/workbench_sidebar_panel.dart';
import 'package:oasx/modules/log/log_browser_models.dart';
import 'package:oasx/modules/log/models/error_report.dart';
import 'package:oasx/modules/log/script_log_browser_controller.dart';
import 'package:oasx/modules/settings/index.dart';
import 'package:oasx/modules/settings/system_card.dart';
import 'package:oasx/routes.dart';
import 'package:oasx/service/app_exit_service.dart';
import 'package:oasx/service/app_update_service.dart';
import 'package:oasx/service/autostart_service.dart';
import 'package:oasx/service/illustration_service.dart';
import 'package:oasx/service/locale_service.dart';
import 'package:oasx/service/script_service.dart';
import 'package:oasx/service/theme_service.dart';
import 'package:oasx/service/websocket_service.dart';
import 'package:oasx/service/window_service.dart';
import 'package:oasx/translation/i18n.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

class _MemoryDashboardStorage implements HomeDashboardStorage {
  final Map<String, dynamic> _data = <String, dynamic>{};

  @override
  dynamic read(String key) => _data[key];

  @override
  void write(String key, dynamic value) => _data[key] = value;
}

class _FakeWebSocketService extends WebSocketService {}

class _FakeScriptService extends ScriptService {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}

  @override
  Future<void> reloadFromServer() async {}
}

class _FakeWindowService extends WindowService {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

class _FakeAutoStartService extends AutoStartService {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

class _FakeSettingsController extends SettingsController {
  @override
  // ignore: must_call_super
  void onInit() {
    temporaryDirectory = '';
  }
}

class _FakeLocaleService extends LocaleService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _TestStatisticsController extends HomeStatisticsController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _MockHttpAdapter implements HttpClientAdapter {
  _MockHttpAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object body, [int status = 200]) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _SilentInterceptor extends ApiInterceptor {
  @override
  void showNetErrCodeSnackBar(String msg, int code) {}

  @override
  void showErrSnackBar(String title, int code, String msg) {}
}

ResponseBody _defaultMockApiResponse(RequestOptions options) {
  if (options.path.contains('/script_menu')) {
    return _jsonResponse({
      'TaskGroupA': ['Orochi', 'Sougenbi'],
      'TaskGroupB': ['RealmRaid'],
    });
  }
  if (options.path.contains('/logs/errors/')) {
    return _jsonResponse({
      'id': 'err-1',
      'directory': 'err-1',
      'script_name': 'oas1',
      'timestamp_ms': 1732845600000,
      'time': '2026-11-29 10:00:00',
      'legacy': false,
      'log': {
        'file_name': 'log.txt',
        'content': '11-29 10:00:00.000 | ERROR | RuntimeError: boom',
        'size': 48,
        'limit_bytes': 1048576,
        'truncated': false,
      },
      'images': <Object>[],
    });
  }
  if (options.path.contains('/logs/')) {
    return _jsonResponse({'items': <Object>[], 'has_more': false});
  }
  return _jsonResponse({});
}

void _installMockApiAdapter([
  ResponseBody Function(RequestOptions options)? handler,
]) {
  final api = ApiClient();
  final dio = NetOptions.instance.dio;
  final previousAdapter = dio.httpClientAdapter;
  final previousAddress = api.address;
  final previousInterceptors = dio.interceptors.toList(growable: false);
  dio.httpClientAdapter = _MockHttpAdapter(handler ?? _defaultMockApiResponse);
  dio.interceptors.removeWhere(
    (entry) =>
        entry is ApiInterceptor ||
        entry.runtimeType.toString().contains('Cache'),
  );
  dio.interceptors.add(_SilentInterceptor());
  api.setAddress('http://oasx-ui-test.invalid');
  addTearDown(() {
    dio.httpClientAdapter = previousAdapter;
    dio.interceptors
      ..clear()
      ..addAll(previousInterceptors);
    api.setAddress(previousAddress);
  });
}

Future<void> _pumpAsync(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 20));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  await tester.pump();
}

void _registerSettingsTestServices() {
  Get.put<SettingsController>(_FakeSettingsController());
  Get.put<LocaleService>(_FakeLocaleService());
  Get.put<WindowService>(_FakeWindowService());
  Get.put<AppExitService>(AppExitService());
  Get.put<AutoStartService>(_FakeAutoStartService());
  Get.put<AppUpdateService>(AppUpdateService());
  Get.put<IllustrationService>(IllustrationService());
}

void _seedSampleScripts(
  ScriptService scriptService, {
  List<String> names = const ['主号', '小号A'],
}) {
  final map = <String, ScriptModel>{};
  for (final (index, name) in names.indexed) {
    final model = ScriptModel(name);
    if (index == 0) {
      model.state.value = ScriptState.running;
      model.runningTask.value = TaskItemModel(name, 'WantedQuests', '');
      model.pendingTaskList.value = [
        TaskItemModel(name, 'RealmRaid', '2026-11-29 06:00:00'),
      ];
      model.waitingTaskList.value = [
        TaskItemModel(name, 'Orochi', '2026-11-29 10:30:00'),
      ];
    } else {
      model.state.value = ScriptState.inactive;
    }
    map[name] = model;
  }

  scriptService.scriptModelMap.assignAll(map);
  scriptService.scriptOrderList.assignAll(names);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('oasx-ui-redesign-test-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tempDir.path,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => 'wifi',
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('window_manager'),
          (call) async => call.method == 'isMaximized' ? false : null,
        );
    await GetStorage.init();
    await GetStorage().write(StorageKey.temporaryDirectory.name, tempDir.path);
  });

  tearDown(() => Get.reset());

  test('all palettes and densities inject OasDesignTokens and backdrop alpha', () {
    expect(WorkbenchPalette.fromId(null), WorkbenchPalette.lavenderMist);
    for (final palette in WorkbenchPalette.values) {
      for (final brightness in Brightness.values) {
        for (final density in WorkbenchDensity.values) {
          final theme = buildWorkbenchTheme(
            brightness: brightness,
            palette: palette,
            density: density,
          );
          final tokens = theme.extension<OasDesignTokens>();
          expect(tokens, isNotNull);
          expect(tokens!.cardRadius, 14.0);
          expect(tokens.cardBlurSigma, 0.0);

          final backdropTheme = illustrationSurfaceTheme(theme);
          final backdropTokens = backdropTheme.extension<OasDesignTokens>()!;
          expect(backdropTheme.scaffoldBackgroundColor, Colors.transparent);
          expect(backdropTokens.canvasBackground, Colors.transparent);
          expect(backdropTokens.cardBackground.a, lessThan(0.9));
          expect(backdropTokens.cardBlurSigma, 16.0);
        }
      }
    }
  });

  testWidgets('shared OAS UI components render cleanly in light and dark mode', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      final theme = buildWorkbenchTheme(
        brightness: brightness,
        palette: WorkbenchPalette.indigo,
      );
      await tester.pumpWidget(
        GetMaterialApp(
          theme: theme,
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OasCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OasSectionHeader(
                          title: '调度器',
                          subtitle: '正在运行悬赏封印',
                          icon: Icons.play_arrow_rounded,
                          trailing: OasStatusBadge(
                            label: '运行中',
                            tone: OasBadgeTone.running,
                            showDot: true,
                          ),
                        ),
                        SizedBox(height: 12),
                        Row(
                          children: [
                            OasConfigAvatar(
                              name: '主号',
                              state: HomeScriptStateFilter.running,
                              selected: true,
                              showLinkBadge: true,
                              linked: true,
                            ),
                            SizedBox(width: 8),
                            OasConfigAvatar(
                              name: '小号',
                              state: HomeScriptStateFilter.stopped,
                              isDragHighlighted: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('调度器'), findsOneWidget);
      expect(find.text('运行中'), findsOneWidget);
      expect(find.text('主号'), findsOneWidget);
      expect(OasConfigAvatar.initialForName('小号1'), '小1');
      expect(OasConfigAvatar.initialForName('oas1'), 'O1');
      expect(OasConfigAvatar.initialForName('main'), 'MA');
      expect(OasConfigAvatar.initialForName('A'), 'A');
      expect(tester.takeException(), isNull);
    }
  });

  test('isStatsVisibleInCurrentLayout stays true when stats tab is active in threePane', () {
    Get.put<WebSocketService>(_FakeWebSocketService());
    Get.put<ScriptService>(_FakeScriptService());
    final controller = Get.put(
      HomeDashboardController(storage: _MemoryDashboardStorage()),
    );
    controller.setWorkbenchLayoutMode(HomeWorkbenchLayoutMode.threePane);
    controller.setActiveWorkbenchSidebarTabValue(HomeWorkbenchTab.logs);
    controller.setActiveWorkbenchTabValue(HomeWorkbenchTab.stats);

    expect(controller.isStatsVisibleInCurrentLayout, isTrue);
  });

  test('isStatsVisibleInCurrentLayout is true on threePane overview without visiting workspace page', () {
    Get.put<WebSocketService>(_FakeWebSocketService());
    Get.put<ScriptService>(_FakeScriptService());
    final controller = Get.put(
      HomeDashboardController(storage: _MemoryDashboardStorage()),
    );
    controller.setWorkbenchLayoutMode(HomeWorkbenchLayoutMode.threePane);
    controller.setActiveWorkbenchSidebarTabValue(HomeWorkbenchTab.logs);
    controller.setActiveWorkbenchTabValue(HomeWorkbenchTab.status);
    expect(controller.workbenchPage.value, HomeWorkbenchPage.scripts);
    expect(controller.isStatsVisibleInCurrentLayout, isTrue);

    controller.setWorkbenchLayoutMode(HomeWorkbenchLayoutMode.singlePane);
    expect(controller.isStatsVisibleInCurrentLayout, isFalse);
  });

  testWidgets('overview panel, side menu and navigation shell adapt across desktop and mobile widths', (
    tester,
  ) async {
    _installMockApiAdapter();
    Get.put<WebSocketService>(_FakeWebSocketService());
    final scriptService = Get.put<ScriptService>(_FakeScriptService());
    _seedSampleScripts(scriptService);
    Get.lazyPut<ArgsController>(() => ArgsController(), fenix: true);
    final dashboard = Get.put(
      HomeDashboardController(storage: _MemoryDashboardStorage()),
    );
    Get.put(HomeStatisticsController());
    Get.put(ThemeService());
    dashboard.syncWorkspaceState();
    // 防止 HomeView.initState 触发真实的启动网络检查
    dashboard.isStartupChecking.value = true;
    await dashboard.checkStartupConnection();
    dashboard.isStartupChecking.value = false;

    // 1. 桌面宽屏（1440x900）：四区总览指挥舱与概览收起/展开交互
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      GetMaterialApp(
        theme: buildWorkbenchTheme(brightness: Brightness.light),
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        home: const PrimaryNavigationShell(initialRoutePath: '/home'),
      ),
    );
    await tester.pump();
    expect(find.byType(OasConfigAvatar), findsNWidgets(2));
    expect(find.byType(ConfigSideMenuPanel), findsOneWidget);
    expect(find.byType(ActiveConfigPanel), findsOneWidget);
    expect(find.byType(TaskStatusPanel), findsOneWidget);
    expect(find.byType(WorkbenchSidebarPanel), findsOneWidget);
    expect(find.byType(OverviewInsightStrip), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('收起概览'));
    await tester.pump();
    expect(find.byType(OverviewInsightStrip), findsNothing);
    expect(find.text('展开概览'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('展开概览'));
    await tester.pump();
    expect(find.byType(OverviewInsightStrip), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 2. 窄屏：切换为标题栏配置切换 + 底部悬浮导航 + 手机端交互习惯
    await tester.binding.setSurfaceSize(const Size(420, 800));
    await tester.pump();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(CompactBottomNavigation), findsOneWidget);
    expect(find.byType(OasConfigAvatar), findsNothing);
    expect(find.byType(ConfigSideMenuPanel), findsNothing);
    expect(find.byType(ActiveConfigPanel), findsOneWidget);
    expect(find.byType(TaskStatusPanel), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('compact-config-switcher')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    expect(
      find.byKey(const ValueKey<String>('compact-task-run-RealmRaid')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('compact-task-wait-RealmRaid')),
      findsOneWidget,
    );
    expect(find.byWidgetPredicate((w) => w is OasActionSheet), findsNothing);
    await tester.tap(find.text('RealmRaid'.tr).first);
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(dashboard.activeTaskName.value, 'RealmRaid');
    expect(dashboard.activeWorkbenchTab.value, HomeWorkbenchTab.tasks);
    await tester.binding.handlePopRoute();
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(dashboard.activeTaskName.value, isEmpty);
    expect(dashboard.activeWorkbenchTab.value, HomeWorkbenchTab.status);

    await tester.tap(find.byKey(const ValueKey<String>('compact-nav-logs')));
    await tester.pump();
    expect(find.byType(LogCenterPanel), findsOneWidget);
    expect(dashboard.activeWorkbenchTab.value, HomeWorkbenchTab.logs);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(dashboard.activeWorkbenchTab.value, HomeWorkbenchTab.status);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text(I18n.compactPressBackAgainToExit.tr), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.byKey(const ValueKey<String>('compact-nav-tasks')));
    await _pumpAsync(tester);
    expect(find.byType(TaskCatalogPanel), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('compact-config-switcher')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CompactConfigSwitcherSheet), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('compact-config-row-小号A')),
    );
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(dashboard.activeScriptName.value, '小号A');
    expect(find.byType(CompactConfigSwitcherSheet), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  test('isCompactLayoutWidth and forceSinglePane resolve compact layout correctly', () {
    final twoPaneLayout = resolveHomeWorkbenchLayout(
      maxWidth: 700,
      collectionWidth: 212,
      splitRatio: 0.34,
    );
    expect(twoPaneLayout.mode, HomeWorkbenchLayoutMode.twoPane);

    final forcedSingle = resolveHomeWorkbenchLayout(
      maxWidth: 700,
      collectionWidth: 212,
      splitRatio: 0.34,
      forceSinglePane: true,
    );
    expect(forcedSingle.mode, HomeWorkbenchLayoutMode.singlePane);
    expect(isCompactLayoutWidth(719), isTrue);
    expect(isCompactLayoutWidth(720), isFalse);
  });

  testWidgets('Args renders floating section TOC on wide screens when enabled', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final argsController = Get.put(ArgsController());
    argsController.loadModelfromStr('''
{
  "scheduler": [
    {
      "name": "enable",
      "type": "boolean",
      "value": true
    }
  ],
  "orochi_config": [
    {
      "name": "layer",
      "type": "integer",
      "value": 10
    }
  ]
}
''');
    argsController.groupsName.value = argsController.groups.value
        .map((group) => group.groupName)
        .toList();
    argsController.groupsData.value = {
      for (final group in argsController.groups.value) group.groupName: group,
    };

    await tester.pumpWidget(
      GetMaterialApp(
        theme: buildWorkbenchTheme(brightness: Brightness.light),
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        home: const Scaffold(
          body: Args(
            scriptName: 'oas1',
            taskName: 'Orochi',
            groupDraggable: false,
            showSectionToc: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('参数分组目录'), findsOneWidget);
    await tester.tap(find.text('orochi_config'.tr).last);
    await tester.pump(const Duration(milliseconds: 300));

    argsController.stageArgumentChange(
      'orochi_config',
      'layer',
      20,
      'integer',
    );
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('LogCenterErrorView renders split list and detail pane on wide screens', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final listScrollController = ScrollController();
    final detailScrollController = ScrollController();
    final detailHorizontalScrollController = ScrollController();
    addTearDown(() {
      listScrollController.dispose();
      detailScrollController.dispose();
      detailHorizontalScrollController.dispose();
    });

    final logController = Get.put(
      ScriptLogBrowserController(scriptName: 'oas1'),
    );
    logController.errorItems.assignAll([
      const ScriptErrorLogItem(
        id: 'err-1',
        directory: 'err-1',
        scriptName: 'oas1',
        timestampMs: 1732845600000,
        time: '2026-11-29 10:00:00',
        legacy: false,
        logSize: 512,
        imageCount: 0,
      ),
    ]);
    logController.errorSummaries['err-1:512'] = Future.value(
      const ErrorLogSummary('Orochi', 'RuntimeError'),
    );

    await tester.pumpWidget(
      GetMaterialApp(
        theme: buildWorkbenchTheme(brightness: Brightness.light),
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        home: Scaffold(
          body: LogCenterErrorView(
            controller: logController,
            listScrollController: listScrollController,
            detailScrollController: detailScrollController,
            detailHorizontalScrollController: detailHorizontalScrollController,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('配置：oas1'), findsOneWidget);
    expect(find.text('选择左侧错误记录查看现场截图与堆栈'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets(
    'Routes /home mounts PrimaryNavigationShell with multiple config avatars, switch, link mode and settings without back button',
    (tester) async {
      _installMockApiAdapter();
      Get.put<WebSocketService>(_FakeWebSocketService());
      final scriptService = Get.put<ScriptService>(_FakeScriptService());
      _seedSampleScripts(scriptService, names: const ['大号', '小号1', '小号2']);
      Get.lazyPut<ArgsController>(() => ArgsController(), fenix: true);
      final dashboard = Get.put(
        HomeDashboardController(storage: _MemoryDashboardStorage()),
      );
      Get.put(HomeStatisticsController());
      Get.put(ThemeService());
      _registerSettingsTestServices();
      dashboard.syncWorkspaceState();
      dashboard.isStartupChecking.value = true;
      await dashboard.checkStartupConnection();
      dashboard.isStartupChecking.value = false;

      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final homeRoute = Routes.routes.firstWhere((r) => r.name == '/home');
      await tester.pumpWidget(
        GetMaterialApp(
          theme: buildWorkbenchTheme(brightness: Brightness.light),
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          home: homeRoute.page(),
        ),
      );
      await tester.pump();

      expect(find.byType(PrimaryNavigationShell), findsOneWidget);
      expect(find.byType(OasConfigAvatar), findsNWidgets(3));
      expect(find.text('大号'), findsWidgets);
      expect(find.text('小1'), findsOneWidget);
      expect(find.text('小2'), findsOneWidget);

      await tester.tap(find.text('小1'));
      await tester.pump();
      expect(dashboard.activeScriptName.value, '小号1');

      await tester.tap(find.byIcon(Icons.link_rounded));
      await tester.pump();
      expect(dashboard.isLinkModeEnabled.value, isTrue);

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pump();
      expect(find.byType(SettingsView), findsOneWidget);
      expect(find.byType(SettingTitle), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SettingTitle),
          matching: find.byType(BackButton),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    },
  );

  testWidgets(
    'ConfigSideMenuPanel groups collapse and expand freely even when activeTask is selected',
    (tester) async {
      _installMockApiAdapter((options) {
        if (options.path.contains('/script_menu')) {
          return _jsonResponse({
            'TaskGroupA': ['Orochi', 'Sougenbi'],
            'TaskGroupB': ['RealmRaid'],
          });
        }
        return _jsonResponse({});
      });

      Get.put<WebSocketService>(_FakeWebSocketService());
      final scriptService = Get.put<ScriptService>(_FakeScriptService());
      _seedSampleScripts(scriptService);
      Get.lazyPut<ArgsController>(() => ArgsController(), fenix: true);
      final dashboard = Get.put(
        HomeDashboardController(storage: _MemoryDashboardStorage()),
      );
      Get.put(ThemeService());
      dashboard.syncWorkspaceState();

      await tester.binding.setSurfaceSize(const Size(320, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        GetMaterialApp(
          theme: buildWorkbenchTheme(brightness: Brightness.light),
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          home: Scaffold(
            body: ConfigSideMenuPanel(
              controller: dashboard,
              layoutMode: HomeWorkbenchLayoutMode.threePane,
              onChangeTab: (_) async {},
              onOpenTask: (_, __) async {},
              onTogglePower: (_, __) async {},
              onRenameScript: (_) async {},
              onExportScript: (_) async {},
              onDeleteScript: (_) async {},
            ),
          ),
        ),
      );
      await _pumpAsync(tester);

      expect(find.text('TaskGroupA'.tr), findsOneWidget);
      expect(find.text('TaskGroupB'.tr), findsOneWidget);
      expect(find.text('Orochi'.tr), findsNothing);
      expect(find.text('Sougenbi'.tr), findsNothing);
      expect(find.text('RealmRaid'.tr), findsNothing);

      dashboard.activeTaskName.value = 'Orochi';
      await tester.pump();

      expect(find.text('Orochi'.tr), findsOneWidget);
      expect(find.text('Sougenbi'.tr), findsOneWidget);
      expect(find.text('RealmRaid'.tr), findsNothing);

      await tester.tap(find.text('TaskGroupA'.tr));
      await tester.pump();
      expect(find.text('Orochi'.tr), findsNothing);
      expect(find.text('Sougenbi'.tr), findsNothing);

      await tester.tap(find.text('TaskGroupA'.tr));
      await tester.pump();
      expect(find.text('Orochi'.tr), findsOneWidget);
      expect(find.text('Sougenbi'.tr), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'RealmRaid');
      await tester.pump();
      expect(find.text('RealmRaid'.tr), findsOneWidget);

      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    },
  );

  testWidgets(
    'LogCenterErrorView opens detail on narrow tap, supports back navigation, and updates detail on wide split',
    (tester) async {
      _installMockApiAdapter((options) {
        if (options.path.contains('/logs/errors/err-1')) {
          return _jsonResponse({
            'id': 'err-1',
            'directory': 'err-1',
            'script_name': 'oas1',
            'timestamp_ms': 1732845600000,
            'time': '2026-11-29 10:00:00',
            'legacy': false,
            'log': {
              'file_name': 'log.txt',
              'content': '11-29 10:00:00.000 | ERROR | RuntimeError: boom',
              'size': 48,
              'limit_bytes': 1048576,
              'truncated': false,
            },
            'images': <Object>[],
          });
        }
        return _jsonResponse({});
      });

      final listScrollController = ScrollController();
      final detailScrollController = ScrollController();
      final detailHorizontalScrollController = ScrollController();
      addTearDown(() {
        listScrollController.dispose();
        detailScrollController.dispose();
        detailHorizontalScrollController.dispose();
      });

      final logController = Get.put(
        ScriptLogBrowserController(scriptName: 'oas1'),
      );
      logController.errorItems.assignAll([
        const ScriptErrorLogItem(
          id: 'err-1',
          directory: 'err-1',
          scriptName: 'oas1',
          timestampMs: 1732845600000,
          time: '2026-11-29 10:00:00',
          legacy: false,
          logSize: 512,
          imageCount: 0,
        ),
      ]);
      logController.errorSummaries['err-1:512'] = Future.value(
        const ErrorLogSummary('Orochi', 'RuntimeError'),
      );

      // 1. 窄栏单栏模式：点击错误卡片直接跳转详情并可返回
      await tester.binding.setSurfaceSize(const Size(520, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        GetMaterialApp(
          theme: buildWorkbenchTheme(brightness: Brightness.light),
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          home: Scaffold(
            body: LogCenterErrorView(
              controller: logController,
              listScrollController: listScrollController,
              detailScrollController: detailScrollController,
              detailHorizontalScrollController:
                  detailHorizontalScrollController,
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.textContaining('配置：oas1'));
      await _pumpAsync(tester);
      expect(find.byType(LogCenterErrorDetailView), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      expect(find.text('错误摘要'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pump();
      expect(find.textContaining('配置：oas1'), findsOneWidget);

      // 2. 宽栏双栏模式：点击卡片实时刷新右侧详情
      logController.selectedErrorId.value = '';
      logController.selectedErrorDetail.value = null;
      await tester.binding.setSurfaceSize(const Size(1100, 700));
      await tester.pump();
      expect(find.text('选择左侧错误记录查看现场截图与堆栈'), findsOneWidget);

      await tester.tap(find.textContaining('配置：oas1'));
      await _pumpAsync(tester);
      expect(logController.selectedErrorId.value, 'err-1');
      expect(find.text('错误摘要'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    },
  );

  testWidgets(
    'ThemeService fontScale adjusts MediaQuery textScaler, FontScaleControl, LogCenterLogText scaling, timestamp and banner highlight',
    (tester) async {
      await GetStorage().remove(StorageKey.uiFontScale.name);
      final themeService = Get.put(ThemeService());
      expect(themeService.fontScale, 1.0);

      themeService.setFontScale(0.5);
      expect(themeService.fontScale, ThemeService.minFontScale);
      themeService.setFontScale(1.8);
      expect(themeService.fontScale, ThemeService.maxFontScale);
      themeService.setFontScale(1.12);
      expect(themeService.fontScale, 1.10);
      themeService.resetFontScale();
      expect(themeService.fontScale, 1.0);

      await tester.binding.setSurfaceSize(const Size(900, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        GetMaterialApp(
          theme: buildWorkbenchTheme(brightness: Brightness.light),
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          builder: (context, child) {
            return Obx(() {
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(themeService.fontScale)),
                child: child ?? const SizedBox.shrink(),
              );
            });
          },
          home: const Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FontScaleControl(),
                SizedBox(height: 12),
                LogCenterLogText(
                  line:
                      '11-29 12:19:07.442 | INFO | <<< UI GOTO PAGE_GUILD_REALM >>>',
                  maxLines: null,
                  softWrap: true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('100%'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.text_increase_rounded));
      await tester.pump();
      expect(find.text('105%'), findsOneWidget);
      expect(themeService.fontScale, 1.05);

      final richText = tester.widget<RichText>(find.byType(RichText).last);
      expect(richText.textScaler, const TextScaler.linear(1.05));
      final rootSpan = richText.text as TextSpan;
      expect(rootSpan.children!.first.toPlainText(), '11-29 12:19:07.442');
      expect(
        find.ancestor(
          of: find.byType(RichText).last,
          matching: find.byType(Container),
        ),
        findsWidgets,
      );

      await tester.tap(find.text('重置'));
      await tester.pump();
      expect(find.text('100%'), findsOneWidget);

      // 1.25x 下全工作台零溢出
      _installMockApiAdapter();
      themeService.setFontScale(1.25);
      Get.put<WebSocketService>(_FakeWebSocketService());
      final scriptService = Get.put<ScriptService>(_FakeScriptService());
      _seedSampleScripts(scriptService);
      Get.lazyPut<ArgsController>(() => ArgsController(), fenix: true);
      final dashboard = Get.put(
        HomeDashboardController(storage: _MemoryDashboardStorage()),
      );
      Get.put(HomeStatisticsController());
      dashboard.syncWorkspaceState();
      dashboard.isStartupChecking.value = true;
      await dashboard.checkStartupConnection();
      dashboard.isStartupChecking.value = false;

      await tester.binding.setSurfaceSize(const Size(1440, 900));
      await tester.pumpWidget(
        GetMaterialApp(
          theme: buildWorkbenchTheme(brightness: Brightness.light),
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          builder: (context, child) {
            return Obx(() {
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(themeService.fontScale)),
                child: child ?? const SizedBox.shrink(),
              );
            });
          },
          home: const PrimaryNavigationShell(initialRoutePath: '/home'),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    },
  );

  testWidgets(
    'OverviewInsightStrip and ScriptStatisticsPanel separate task duration from online runtime',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Get.put<WebSocketService>(_FakeWebSocketService());
      final scriptService = Get.put<ScriptService>(_FakeScriptService());
      _seedSampleScripts(scriptService);
      Get.put(HomeDashboardController(storage: _MemoryDashboardStorage()));
      final statsController = Get.put<HomeStatisticsController>(
        _TestStatisticsController(),
      );
      statsController.connectionState.value =
          ScriptStatisticsConnectionState.connected;
      statsController.availableDateKeys.assignAll(['2026-11-29']);
      statsController.selectedDateKey.value = '2026-11-29';
      statsController.statistics.value = ScriptStatisticsDay(
        scriptName: '主号',
        dateKey: '2026-11-29',
        totalRuntimeSeconds: 10 * 3600 + 42 * 60 + 30,
        totalTaskRunCount: 13,
        totalBattleCount: 12,
        tasks: {
          'AreaBoss': ScriptTaskStatistics(
            runCount: 4,
            totalDurationSeconds: 270,
            battle: ScriptStatisticsBattleSummary(
              count: 4,
              avgDurationSeconds: 38.0,
            ),
            runs: const [],
            latestRunStartTime: null,
          ),
          'KekkaiUtilize': ScriptTaskStatistics(
            runCount: 9,
            totalDurationSeconds: 695,
            battle: ScriptStatisticsBattleSummary(
              count: 8,
              avgDurationSeconds: 40.1,
            ),
            runs: const [],
            latestRunStartTime: null,
          ),
        },
      );

      await tester.pumpWidget(
        GetMaterialApp(
          theme: buildWorkbenchTheme(brightness: Brightness.light),
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          home: Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 460,
                  child: OverviewInsightStrip(
                    scriptName: '主号',
                    resourceLoader: (_) async => ResourceInventoryResponse.fromJson({
                      'snapshot': {
                        'captured_at': '2026-11-29T07:00:00Z',
                        'status': 'complete',
                        'resources': {
                          'stamina': {'quantity': 93827, 'exact': true},
                          'jade': {'quantity': 13708, 'exact': true},
                          'coins': {
                            'quantity': 103000000,
                            'display': '1.03亿',
                            'exact': false,
                          },
                          'mystery_amulets': {'quantity': 123, 'exact': true},
                        },
                      },
                    }),
                  ),
                ),
                const SizedBox(height: 12),
                const Expanded(
                  child: SizedBox(width: 900, child: ScriptStatisticsPanel()),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('16m 5s'), findsNWidgets(2));
      expect(find.text('任务总耗时'), findsNWidgets(2));
      expect(find.text('10h 42m 30s'), findsNothing);
      expect(find.byTooltip('挂机总时长: 10h 42m 30s'), findsNWidgets(2));
      expect(find.text('挂机总时长 10h 42m 30s'), findsOneWidget);
      expect(find.text('统计流已连接'), findsNothing);
      expect(find.byTooltip('统计流已连接'), findsOneWidget);
      expect(find.text('1m 14s'), findsOneWidget);
      expect(find.text('49m 25s'), findsNothing);
      expect(find.text('93,827'), findsOneWidget);
      expect(find.text('13,708'), findsOneWidget);
      expect(find.text('1.03亿'), findsOneWidget);
      expect(find.text('123'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    },
  );

  testWidgets('renders visual verification screenshots', (tester) async {
    final outDir = (Platform.environment['OASX_UI_PREVIEW_DIR'] ?? '').trim();
    String? previewFontFamily;
    if (outDir.isNotEmpty) {
      final fontFile = [
        File(r'C:\Windows\Fonts\Deng.ttf'),
        File(r'C:\Windows\Fonts\simhei.ttf'),
      ].firstWhere((f) => f.existsSync(), orElse: () => File(''));
      if (fontFile.path.isNotEmpty) {
        await tester.runAsync(() async {
          final fontBytes = await fontFile.readAsBytes();
          for (final family in const [
            'OasPreviewFont',
            'LatoLato',
            'Roboto',
            'Microsoft YaHei',
            'JetBrains Mono',
          ]) {
            final loader = FontLoader(family)
              ..addFont(Future.value(ByteData.sublistView(fontBytes)));
            await loader.load();
          }
          final icons = FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
          await icons.load();
        });
        previewFontFamily = 'OasPreviewFont';
      }
    }

    _installMockApiAdapter((options) {
      if (options.path.contains('/script_menu')) {
        return _jsonResponse({
          'Script': ['Restart'],
          'TaskGroup': ['DailyTrivial', 'Orochi', 'Sougenbi', 'WantedQuests'],
          'DailyTask': ['RealmRaid', 'GuildBanquet', 'Hunt'],
        });
      }
      if (options.path.contains('/logs/errors/err-1')) {
        return _jsonResponse({
          'id': 'err-1',
          'directory': 'err-1',
          'script_name': '大号',
          'timestamp_ms': 1732864000000,
          'time': '2026-11-29 12:15:00',
          'legacy': false,
          'log': {
            'file_name': 'log.txt',
            'content':
                '11-29 12:14:58.120 | INFO | [Task] Orochi (Enable)\n'
                '11-29 12:14:59.400 | INFO | <<< UI GOTO PAGE_SOUL_ZONES >>>\n'
                '11-29 12:15:00.012 | ERROR | GameStuckError: Wait too long @ PAGE_SOUL_ZONES',
            'size': 180,
            'limit_bytes': 1048576,
            'truncated': false,
          },
          'images': <Object>[],
        });
      }
      if (options.path.contains('/logs/errors')) {
        return _jsonResponse({
          'items': [
            {
              'id': 'err-1',
              'directory': 'err-1',
              'script_name': '大号',
              'timestamp_ms': 1732864000000,
              'time': '2026-11-29 12:15:00',
              'legacy': false,
              'log_size': 180,
              'image_count': 0,
            },
          ],
          'has_more': false,
          'next_cursor': null,
        });
      }
      if (options.path.contains('/logs/')) {
        return _jsonResponse({
          'script_name': '大号',
          'window': {
            'from': {'file_name': '2026-11-29.txt', 'offset': 0, 'line_no': 1},
            'to': {'file_name': '2026-11-29.txt', 'offset': 400, 'line_no': 6},
          },
          'older_cursor': null,
          'live_cursor': '',
          'has_older': false,
          'reached_start': true,
          'limits': {'limit_lines': 100, 'limit_bytes': 262144, 'max_line_bytes': 4096},
          'lines': [
            {
              'file_name': '2026-11-29.txt',
              'line_no': 1,
              'offset': 0,
              'byte_length': 72,
              'text': '11-29 12:19:05.032 | INFO | Current page: page_guild_realm',
              'line_truncated': false,
            },
            {
              'file_name': '2026-11-29.txt',
              'line_no': 2,
              'offset': 72,
              'byte_length': 72,
              'text': '11-29 12:19:06.341 | INFO | OCR [R_FRIEND_REALM] detected in None',
              'line_truncated': false,
            },
            {
              'file_name': '2026-11-29.txt',
              'line_no': 3,
              'offset': 144,
              'byte_length': 72,
              'text': '11-29 12:19:07.442 | INFO | <<< UI GOTO PAGE_GUILD_REALM >>>',
              'line_truncated': false,
            },
            {
              'file_name': '2026-11-29.txt',
              'line_no': 4,
              'offset': 216,
              'byte_length': 64,
              'text': '11-29 12:19:12.253 | INFO | 采[1]次收取寮奖励: False',
              'line_truncated': false,
            },
            {
              'file_name': '2026-11-29.txt',
              'line_no': 5,
              'offset': 280,
              'byte_length': 68,
              'text': '11-29 12:19:14.975 | INFO | Scheduler: End task KekkaiUtilize',
              'line_truncated': false,
            },
            {
              'file_name': '2026-11-29.txt',
              'line_no': 6,
              'offset': 348,
              'byte_length': 52,
              'text': '11-29 12:19:16.771 | INFO | [1.5s] Page arrived page_main',
              'line_truncated': false,
            },
          ],
        });
      }
      if (options.path.contains('/resources/')) {
        return _jsonResponse({
          'snapshot': {
            'captured_at': '2026-11-29T07:50:00Z',
            'status': 'complete',
            'resources': {
              'stamina': {'quantity': 93827, 'exact': true},
              'jade': {'quantity': 13708, 'exact': true},
              'coins': {'quantity': 103000000, 'display': '1.03亿', 'exact': false},
              'mystery_amulets': {'quantity': 123, 'exact': true},
            },
          },
          'dates': ['2026-11-29'],
          'schedule': {'enabled': true, 'cron': ''},
        });
      }
      return _jsonResponse({});
    });

    await GetStorage().remove(StorageKey.uiFontScale.name);
    Get.put<WebSocketService>(_FakeWebSocketService());
    final scriptService = Get.put<ScriptService>(_FakeScriptService());
    _seedSampleScripts(scriptService, names: const ['大号', '小号1', '小号2']);
    scriptService.scriptModelMap['大号']!
      ..runningTask.value = TaskItemModel('大号', '', '')
      ..pendingTaskList.value = const []
      ..waitingTaskList.value = [
        TaskItemModel('大号', 'RealmRaid', '2026-11-29 18:18:51'),
        TaskItemModel('大号', 'Orochi', '2026-11-29 19:20:00'),
        TaskItemModel('大号', 'Sougenbi', '2026-11-29 20:10:00'),
        TaskItemModel('大号', 'WantedQuests', '2026-11-29 21:00:00'),
      ];
    scriptService.scriptModelMap['小号2']!.state.value = ScriptState.warning;

    Get.lazyPut<ArgsController>(() => ArgsController(), fenix: true);
    final dashboard = Get.put(
      HomeDashboardController(storage: _MemoryDashboardStorage()),
    );
    final statsController = Get.put<HomeStatisticsController>(
      _TestStatisticsController(),
    );
    statsController.connectionState.value =
        ScriptStatisticsConnectionState.connected;
    statsController.statistics.value = ScriptStatisticsDay(
      scriptName: '大号',
      dateKey: '2026-11-29',
      totalRuntimeSeconds: 10 * 3600 + 42 * 60 + 30,
      totalTaskRunCount: 13,
      totalBattleCount: 12,
      tasks: {
        'AreaBoss': ScriptTaskStatistics(
          runCount: 4,
          totalDurationSeconds: 270,
          battle: ScriptStatisticsBattleSummary(
            count: 4,
            avgDurationSeconds: 38.0,
          ),
          runs: const [],
          latestRunStartTime: null,
        ),
        'KekkaiUtilize': ScriptTaskStatistics(
          runCount: 9,
          totalDurationSeconds: 695,
          battle: ScriptStatisticsBattleSummary(
            count: 8,
            avgDurationSeconds: 40.1,
          ),
          runs: const [],
          latestRunStartTime: null,
        ),
      },
    );

    final themeService = Get.put(ThemeService());
    _registerSettingsTestServices();
    dashboard.syncWorkspaceState();
    dashboard.isStartupChecking.value = true;
    await dashboard.checkStartupConnection();
    dashboard.isStartupChecking.value = false;

    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    ThemeData withPreviewFont(ThemeData base) {
      if (previewFontFamily == null) return base;
      return base.copyWith(
        textTheme: base.textTheme.apply(fontFamily: previewFontFamily),
        primaryTextTheme: base.primaryTextTheme.apply(
          fontFamily: previewFontFamily,
        ),
      );
    }

    final captureKey = GlobalKey();
    final homeRoute = Routes.routes.firstWhere((r) => r.name == '/home');
    await tester.pumpWidget(
      Obx(
        () => GetMaterialApp(
          debugShowCheckedModeBanner: false,
          theme: withPreviewFont(themeService.lightThemeData),
          darkTheme: withPreviewFont(themeService.darkThemeData),
          themeMode: themeService.themeMode,
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          builder: (context, child) {
            return Obx(() {
              final scale = themeService.fontScale;
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: RepaintBoundary(
                  key: captureKey,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            });
          },
          home: homeRoute.page(),
        ),
      ),
    );
    await _pumpAsync(tester);

    Future<void> captureTo(String fileName) async {
      if (outDir.isEmpty) return;
      Directory(outDir).createSync(recursive: true);
      final element = find.byKey(captureKey).evaluate().single;
      final imageFuture = captureImage(element);
      await tester.runAsync(() async {
        final image = await imageFuture;
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File(
          '$outDir${Platform.pathSeparator}$fileName',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    expect(find.byType(OasConfigAvatar), findsNWidgets(3));
    expect(find.text('16m 5s'), findsOneWidget);
    expect(find.text('93,827'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureTo('verify_01_overview_desktop.png');

    themeService.setFontScale(1.30);
    await _pumpAsync(tester);
    expect(tester.takeException(), isNull);
    await captureTo('verify_01b_overview_font_130.png');
    themeService.setFontScale(1.0);
    await _pumpAsync(tester);

    await tester.tap(find.text('错误'));
    await _pumpAsync(tester);
    await tester.tap(find.textContaining('配置：大号'));
    await _pumpAsync(tester);
    expect(find.byType(LogCenterErrorDetailView), findsOneWidget);
    expect(find.text('错误摘要'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureTo('verify_02_error_detail.png');

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump();
    await tester.tap(find.text('系统设置').first);
    await tester.pump(const Duration(milliseconds: 500));
    themeService.setFontScale(1.15);
    await tester.pump();
    await tester.ensureVisible(find.byType(FontScaleControl));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SettingsView), findsOneWidget);
    expect(find.text('字体大小'), findsOneWidget);
    expect(find.text('115%'), findsOneWidget);
    expect(find.text('重置'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureTo('verify_03_settings_font_115.png');

    // 移动端紧凑工作台视觉回归截图
    themeService.setFontScale(1.0);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await _pumpAsync(tester);

    await tester.tap(find.byKey(const ValueKey<String>('compact-nav-status')));
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(CompactBottomNavigation), findsOneWidget);
    expect(find.byType(ActiveConfigPanel), findsOneWidget);
    expect(find.byType(TaskStatusPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureTo('verify_04_mobile_overview.png');

    await tester.tap(find.byKey(const ValueKey<String>('compact-nav-tasks')));
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(TaskCatalogPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureTo('verify_05_mobile_tasks.png');

    await tester.tap(find.byKey(const ValueKey<String>('compact-nav-logs')));
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(LogCenterPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureTo('verify_06_mobile_logs.png');

    await tester.tap(
      find.byKey(const ValueKey<String>('compact-config-switcher')),
    );
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(CompactConfigSwitcherSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureTo('verify_06b_mobile_config_switcher.png');
    await tester.binding.handlePopRoute();
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.byKey(const ValueKey<String>('compact-nav-settings')));
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey<String>('settings-entry-0')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureTo('verify_07_mobile_settings.png');

    await tester.tap(find.byKey(const ValueKey<String>('settings-entry-2')));
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(FontScaleControl), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureTo('verify_07b_mobile_settings_system.png');
    await tester.binding.handlePopRoute();
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 600));

    themeService.setFontScale(1.30);
    await tester.binding.setSurfaceSize(const Size(360, 740));
    await tester.tap(find.byKey(const ValueKey<String>('compact-nav-status')));
    await _pumpAsync(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    await captureTo('verify_08_mobile_font_130.png');
    themeService.setFontScale(1.0);
    await _pumpAsync(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets(
    'PopupMenuButton menus in side menu and scheduler render full width without clipping',
    (tester) async {
      Get.put<WebSocketService>(_FakeWebSocketService());
      final scriptService = Get.put<ScriptService>(_FakeScriptService());
      _seedSampleScripts(scriptService);
      Get.lazyPut<ArgsController>(() => ArgsController(), fenix: true);
      final dashboard = Get.put(
        HomeDashboardController(storage: _MemoryDashboardStorage()),
      );
      Get.put<HomeStatisticsController>(_TestStatisticsController());
      Get.put(ThemeService());
      dashboard.syncWorkspaceState();

      await tester.binding.setSurfaceSize(const Size(960, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        GetMaterialApp(
          theme: buildWorkbenchTheme(brightness: Brightness.light),
          translations: Messages(),
          locale: const Locale('zh', 'CN'),
          home: Scaffold(
            body: Row(
              children: [
                SizedBox(
                  width: 240,
                  child: ConfigSideMenuPanel(
                    controller: dashboard,
                    layoutMode: HomeWorkbenchLayoutMode.threePane,
                    onChangeTab: (_) async {},
                    onOpenTask: (_, __) async {},
                    onTogglePower: (_, __) async {},
                    onRenameScript: (_) async {},
                    onExportScript: (_) async {},
                    onDeleteScript: (_) async {},
                  ),
                ),
                Expanded(
                  child: ActiveConfigPanel(
                    controller: dashboard,
                    layoutMode: HomeWorkbenchLayoutMode.threePane,
                    onChangeTab: (_) async {},
                    onOpenTask: (_, __) async {},
                    onTogglePower: (_, __) async {},
                    onRenameScript: (_) async {},
                    onExportScript: (_) async {},
                    onDeleteScript: (_) async {},
                    onSetNextRun: (_, __) async {},
                    onQuickRun: (_) async {},
                    onQuickWait: (_) async {},
                    onBulkQuickRun: () async {},
                    onBulkQuickWait: () async {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await _pumpAsync(tester);

      final buttons = tester.widgetList<PopupMenuButton<String>>(
        find.byType(PopupMenuButton<String>),
      );
      expect(buttons.length, 2);
      for (final button in buttons) {
        expect(button.constraints, isNull);
      }

      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('重命名'), findsOneWidget);
      expect(find.text('导出'), findsOneWidget);
      expect(find.text('删除'), findsOneWidget);
      expect(
        tester.getSize(find.byType(PopupMenuItem<String>).first).width,
        greaterThanOrEqualTo(100),
      );

      Navigator.of(tester.element(find.text('重命名'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      await tester.tap(find.byIcon(Icons.bolt_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('全部立即执行'), findsOneWidget);
      expect(find.text('全部立即等待'), findsOneWidget);
      expect(find.text('导出'), findsOneWidget);
      expect(
        tester.getSize(find.byType(PopupMenuItem<String>).first).width,
        greaterThanOrEqualTo(100),
      );

      Navigator.of(tester.element(find.text('全部立即执行'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    },
  );
}
