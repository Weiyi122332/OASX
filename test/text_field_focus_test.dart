import 'dart:convert';
import 'dart:io';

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
import 'package:oasx/modules/common/widgets/add_config_dialog_body.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/models/home_workbench_layout.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/models/taskitem_model.dart';
import 'package:oasx/modules/home/tool_view.dart';
import 'package:oasx/modules/home/widgets/config_collection_panel.dart';
import 'package:oasx/modules/home/widgets/config_side_menu_panel.dart';
import 'package:oasx/modules/home/widgets/task_status_panel.dart';
import 'package:oasx/modules/server/widgets/deploy_yaml_editor.dart';
import 'package:oasx/modules/settings/controllers/settings_controller.dart';
import 'package:oasx/modules/settings/illustration_card.dart';
import 'package:oasx/modules/settings/system_card.dart';
import 'package:oasx/modules/settings/user_card.dart';
import 'package:oasx/service/illustration_service.dart';
import 'package:oasx/service/script_service.dart';
import 'package:oasx/service/theme_service.dart';
import 'package:oasx/service/websocket_service.dart';
import 'package:oasx/translation/i18n.dart';

class _MemoryStorage implements HomeDashboardStorage {
  final Map<String, dynamic> _data = <String, dynamic>{};

  @override
  dynamic read(String key) => _data[key];

  @override
  void write(String key, dynamic value) => _data[key] = value;
}

class _FakeScriptService extends ScriptService {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}

  @override
  Future<void> reloadFromServer() async {}
}

class _FakeSettingsController extends SettingsController {
  @override
  // ignore: must_call_super
  void onInit() {
    temporaryDirectory = '';
    address.value = 'http://127.0.0.1:22288';
    username.value = 'admin';
    password.value = 'secret';
    updateProxyUrl.value = 'http://127.0.0.1:7897';
  }
}

class _FakeWebSocketService extends WebSocketService {}

class _MockArgsHttpAdapter implements HttpClientAdapter {
  _MockArgsHttpAdapter(this.payload);

  final Map<String, dynamic> payload;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(payload),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

class _SilentArgsInterceptor extends ApiInterceptor {
  @override
  void showNetErrCodeSnackBar(String msg, int code) {}

  @override
  void showErrSnackBar(String title, int code, String msg) {}
}

Map<String, dynamic> _sampleArgsPayload() => {
  'settings_layout_config': [
    {
      'name': 'merged_settings_enable',
      'type': 'boolean',
      'value': true,
      'ui_hidden': true,
      'ui_layout': {
        'version': 1,
        'sections': [
          {
            'id': 'account_slots',
            'title': {'zh_CN': '账号列表'},
            'select_variant': true,
            'summary_fields': {'primary': 'account', 'enable': 'enable'},
            'variants': [
              {
                'id': 'account_list_1',
                'label': {'zh_CN': '账号 1'},
                'groups': [
                  {'name': 'account_list_1'},
                ],
              },
            ],
          },
        ],
      },
    },
  ],
  'account_list_1': [
    {'name': 'enable', 'type': 'boolean', 'value': true},
    {'name': 'account', 'type': 'string', 'value': 'alice@163.com'},
  ],
  'basic_group': [
    {'name': 'text_arg', 'type': 'string', 'value': 'hello'},
    {'name': 'multi_arg', 'type': 'multi_line', 'value': 'line1\nline2'},
    {'name': 'int_arg', 'type': 'integer', 'value': 10},
    {'name': 'num_arg', 'type': 'number', 'value': 1.5},
    {
      'name': 'dependent_arg',
      'type': 'string',
      'value': 'child',
      'ui_visible_when': {'text_arg': 'hello'},
    },
  ],
};

void _installMockArgsAdapter() {
  final api = ApiClient();
  final dio = NetOptions.instance.dio;
  final previousAdapter = dio.httpClientAdapter;
  final previousAddress = api.address;
  final previousInterceptors = dio.interceptors.toList(growable: false);
  dio.httpClientAdapter = _MockArgsHttpAdapter(_sampleArgsPayload());
  dio.interceptors.removeWhere(
    (entry) =>
        entry is ApiInterceptor ||
        entry.runtimeType.toString().contains('Cache'),
  );
  dio.interceptors.add(_SilentArgsInterceptor());
  api.setAddress('http://oasx-focus-test.invalid');
  addTearDown(() {
    dio.httpClientAdapter = previousAdapter;
    dio.interceptors
      ..clear()
      ..addAll(previousInterceptors);
    api.setAddress(previousAddress);
  });
}

Future<void> _assertClearKeepsFocus(
  WidgetTester tester,
  Finder fieldFinder, {
  required String expectedInitial,
  required String replacement,
  Duration waitAfterClear = const Duration(milliseconds: 250),
}) async {
  await tester.ensureVisible(fieldFinder);
  await tester.pump();
  await tester.tap(fieldFinder);
  await tester.pump();

  EditableText editable() => tester.widget<EditableText>(
    find.descendant(of: fieldFinder, matching: find.byType(EditableText)),
  );

  expect(editable().controller.text, expectedInitial);
  expect(editable().focusNode.hasFocus, isTrue, reason: 'tap 后应获得焦点');

  // 直接通过当前活跃的 IME 连接把文本全删掉，不重新 tap/showKeyboard
  tester.testTextInput.enterText('');
  await tester.pump();
  await tester.pump(waitAfterClear);
  await tester.pump();

  expect(editable().controller.text, '');
  expect(
    editable().focusNode.hasFocus,
    isTrue,
    reason: '清空全部文本后应保持焦点',
  );

  // 不重新点击，直接通过当前活跃连接继续输入新文本
  tester.testTextInput.enterText(replacement);
  await tester.pump();
  await tester.pump(waitAfterClear);
  await tester.pump();

  expect(editable().controller.text, replacement);
  expect(
    editable().focusNode.hasFocus,
    isTrue,
    reason: '清空后继续输入应仍保持焦点',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('oasx-focus-test-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (call) async => 'wifi',
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    await GetStorage.init();
    await GetStorage().write(StorageKey.temporaryDirectory.name, tempDir.path);
  });

  tearDown(() {
    Get.reset();
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  testWidgets('Args staging string/multi_line/integer/number/variant fields keep focus after clearing', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    _installMockArgsAdapter();
    final controller = Get.put(ArgsController());
    Get.put(ThemeService());
    await tester.runAsync(
      () => controller.loadGroups(
        config: 'oas1',
        task: 'SampleTask',
        stagingMode: true,
      ),
    );
    expect(controller.groupsData.value.keys, contains('basic_group'));

    await tester.pumpWidget(
      GetMaterialApp(
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        theme: lightTheme,
        home: const Scaffold(
          body: Args(
            scriptName: 'oas1',
            taskName: 'SampleTask',
            stagingMode: true,
            showSectionToc: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final stringField = find.descendant(
      of: find.byKey(
        const ValueKey('args-oas1-SampleTask-basic_group-text_arg'),
      ),
      matching: find.byType(TextField),
    );
    await _assertClearKeepsFocus(
      tester,
      stringField,
      expectedInitial: 'hello',
      replacement: 'world',
    );

    final multiField = find.descendant(
      of: find.byKey(
        const ValueKey('args-oas1-SampleTask-basic_group-multi_arg'),
      ),
      matching: find.byType(TextField),
    );
    await _assertClearKeepsFocus(
      tester,
      multiField,
      expectedInitial: 'line1\nline2',
      replacement: 'line3',
    );

    final intField = find.descendant(
      of: find.byKey(
        const ValueKey('args-oas1-SampleTask-basic_group-int_arg'),
      ),
      matching: find.byType(TextField),
    );
    await _assertClearKeepsFocus(
      tester,
      intField,
      expectedInitial: '10',
      replacement: '25',
    );

    final numField = find.descendant(
      of: find.byKey(
        const ValueKey('args-oas1-SampleTask-basic_group-num_arg'),
      ),
      matching: find.byType(TextField),
    );
    await _assertClearKeepsFocus(
      tester,
      numField,
      expectedInitial: '1.5',
      replacement: '2.5',
    );

    final variantField = find.descendant(
      of: find.byKey(
        const ValueKey('args-oas1-SampleTask-account_list_1-account'),
      ),
      matching: find.byType(TextField),
    );
    await _assertClearKeepsFocus(
      tester,
      variantField,
      expectedInitial: 'alice@163.com',
      replacement: 'bob@126.com',
    );

    // 再次清空并恢复为原始值，验证 dirtyFieldKeys 增删切换与目录脏计数均正常且不丢焦点
    expect(controller.isFieldDirty('basic_group', 'text_arg'), isTrue);
    await _assertClearKeepsFocus(
      tester,
      stringField,
      expectedInitial: 'world',
      replacement: 'hello',
    );
    expect(controller.isFieldDirty('basic_group', 'text_arg'), isFalse);

    // 外部触发 groupsData.refresh()（例如依赖显隐刷新）时同样不丢焦点
    final editable = tester.widget<EditableText>(
      find.descendant(of: stringField, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    controller.groupsData.refresh();
    await tester.pump();
    expect(editable.focusNode.hasFocus, isTrue);

    // 手动收起「账号列表」分组后，继续在另一分组编辑/清空文本框，收起状态与焦点均应保留
    await tester.tap(find.text('账号列表').first);
    await tester.pumpAndSettle();
    expect(
      find.byKey(
        const ValueKey('args-oas1-SampleTask-account_list_1-account'),
      ),
      findsNothing,
    );

    await _assertClearKeepsFocus(
      tester,
      stringField,
      expectedInitial: 'hello',
      replacement: 'kept',
    );
    expect(
      find.byKey(
        const ValueKey('args-oas1-SampleTask-account_list_1-account'),
      ),
      findsNothing,
      reason: '编辑另一分组文本框不应重置已收起分组的折叠状态',
    );
  });

  testWidgets('Settings fields keep focus after clearing', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Get.put<SettingsController>(_FakeSettingsController());
    final illustration = Get.put(IllustrationService());

    await tester.pumpWidget(
      GetMaterialApp(
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        theme: lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const UserSettingsCard(),
                const UpdateProxyUrlField(),
                IllustrationSettingsCard(service: illustration),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await _assertClearKeepsFocus(
      tester,
      fields.at(0),
      expectedInitial: 'http://127.0.0.1:22288',
      replacement: 'http://127.0.0.1:22267',
    );
    await _assertClearKeepsFocus(
      tester,
      fields.at(1),
      expectedInitial: 'admin',
      replacement: 'root',
    );
    await _assertClearKeepsFocus(
      tester,
      fields.at(2),
      expectedInitial: 'secret',
      replacement: 'pass',
    );
    await _assertClearKeepsFocus(
      tester,
      fields.at(3),
      expectedInitial: 'http://127.0.0.1:7897',
      replacement: 'http://127.0.0.1:7890',
    );
    await _assertClearKeepsFocus(
      tester,
      find.byKey(const ValueKey('illustration-interval')),
      expectedInitial: '15',
      replacement: '20',
    );
  });

  testWidgets('DeployYamlEditor field keeps focus after clearing', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const sampleYaml = '''
Deploy:
  Git:
    Repository: https://example.com/repo.git
    Branch: mine
''';

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: DeployYamlEditor(
            content: sampleYaml,
            maxHeight: 500,
            onSave: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final branchField = find.byType(TextField).at(1);
    await _assertClearKeepsFocus(
      tester,
      branchField,
      expectedInitial: 'mine',
      replacement: 'dev',
    );
  });

  testWidgets('Search fields keep focus after clearing text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Get.put<WebSocketService>(_FakeWebSocketService());
    final scriptService = Get.put<ScriptService>(_FakeScriptService());
    final model = ScriptModel('主号')
      ..state.value = ScriptState.running
      ..waitingTaskList.value = [TaskItemModel('主号', 'Orochi', '10:00:00')];
    scriptService.scriptModelMap['主号'] = model;
    scriptService.scriptOrderList.assignAll(['主号']);
    final dashboard = Get.put(
      HomeDashboardController(storage: _MemoryStorage()),
    );
    dashboard.activeScriptName.value = '主号';
    dashboard.setSearchQuery('主号');

    await tester.pumpWidget(
      GetMaterialApp(
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        theme: lightTheme,
        home: Scaffold(
          body: Row(
            children: [
              SizedBox(
                width: 320,
                child: ConfigCollectionPanel(
                  controller: dashboard,
                  fillHeight: true,
                  loadingAddScript: false,
                  refreshingScripts: false,
                  onAddScriptTap: () {},
                  onRefreshScriptsTap: () {},
                  onActivateScript: (_) async {},
                  onTogglePower: (_, __) async {},
                  onRenameScript: (_) async {},
                  onExportScript: (_) async {},
                  onDeleteScript: (_) async {},
                ),
              ),
              SizedBox(
                width: 300,
                child: ConfigSideMenuPanel(
                  controller: dashboard,
                  layoutMode: HomeWorkbenchLayoutMode.values.first,
                  onChangeTab: (_) async {},
                  onOpenTask: (_, __) async {},
                  onTogglePower: (_, __) async {},
                  onRenameScript: (_) async {},
                  onExportScript: (_) async {},
                  onDeleteScript: (_) async {},
                ),
              ),
              Expanded(
                child: TaskStatusPanel(
                  controller: dashboard,
                  scriptModel: model,
                  onSetNextRun: (_, __) async {},
                  onQuickRun: (_) async {},
                  onQuickWait: (_) async {},
                  onEditTask: (_) async {},
                  canQuickScheduleTask: (_) => true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final collectionSearch = find.descendant(
      of: find.byType(ConfigCollectionPanel),
      matching: find.byType(TextField),
    );
    await _assertClearKeepsFocus(
      tester,
      collectionSearch,
      expectedInitial: '主号',
      replacement: '主号',
    );

    final sideMenuSearch = find.descendant(
      of: find.byType(ConfigSideMenuPanel),
      matching: find.byType(TextField),
    );
    await tester.enterText(sideMenuSearch, 'Orochi');
    await tester.pump();
    await _assertClearKeepsFocus(
      tester,
      sideMenuSearch,
      expectedInitial: 'Orochi',
      replacement: 'RealmRaid',
    );

    final statusSearch = find.descendant(
      of: find.byType(TaskStatusPanel),
      matching: find.byType(TextField),
    );
    await tester.enterText(statusSearch, 'Orochi');
    await tester.pump();
    await _assertClearKeepsFocus(
      tester,
      statusSearch,
      expectedInitial: 'Orochi',
      replacement: 'Sougenbi',
    );
  });

  testWidgets('NotifyTest and AddConfigDialogBody keep focus after clearing', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        theme: lightTheme,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                NotifyTest(),
                AddConfigDialogBody(
                  initialName: 'oas2',
                  configAll: ['template'],
                  defaultTemplate: 'template',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final notifyField = find
        .descendant(
          of: find.byType(NotifyTest),
          matching: find.byType(TextField),
        )
        .first;
    await _assertClearKeepsFocus(
      tester,
      notifyField,
      expectedInitial: 'provider:',
      replacement: 'custom:',
    );

    final addConfigField = find.descendant(
      of: find.byType(AddConfigDialogBody),
      matching: find.byType(TextField),
    );
    await _assertClearKeepsFocus(
      tester,
      addConfigField,
      expectedInitial: 'oas2',
      replacement: 'oas3',
    );
  });
}
