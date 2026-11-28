import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:oasx/config/theme.dart';
import 'package:oasx/modules/args/index.dart';
import 'package:oasx/modules/common/widgets/workbench_select.dart';
import 'package:oasx/modules/home/widgets/task_catalog_panel.dart';
import 'package:oasx/translation/i18n.dart';
import 'package:oasx/translation/i18n_content.dart';

void _loadAccountSlots(ArgsController controller) {
  controller.loadModel({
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
              'summary_fields': {
                'primary': 'account',
                'badge': 'system',
                'enable': 'enable',
              },
              'variants': [
                for (var i = 1; i <= 10; i++)
                  {
                    'id': 'account_list_$i',
                    'label': {'zh_CN': '账号 $i'},
                    'groups': [
                      {'name': 'account_list_$i'},
                    ],
                  },
              ],
            },
          ],
        },
      },
    ],
    for (var i = 1; i <= 10; i++)
      'account_list_$i': [
        {
          'name': 'enable',
          'type': 'boolean',
          'value': true,
          'ui_text': {
            'zh_CN': {'title': '启用'},
          },
        },
        {
          'name': 'account',
          'type': 'string',
          'value': i == 1 ? 'alice@163.com' : '',
          'ui_text': {
            'zh_CN': {'title': '账号'},
          },
        },
        {
          'name': 'password',
          'type': 'string',
          'value': i == 1 ? 'secret123' : '',
          'ui_secret': true,
          'ui_text': {
            'zh_CN': {'title': '密码'},
          },
        },
        {
          'name': 'system',
          'type': 'enum',
          'value': i == 2 ? 'iOS' : 'Android',
          'enumEnum': ['Android', 'iOS'],
          'ui_text': {
            'zh_CN': {
              'title': '系统',
              'options': {'Android': '安卓', 'iOS': '苹果'},
            },
          },
        },
      ],
  });
  controller.groupsData.value = {
    for (final group in controller.groups.value) group.groupName: group,
  };
  controller.groupsName.value = controller.groupsData.value.keys.toList();
}

void main() {
  tearDown(Get.reset);

  testWidgets('account dropdown picker shows live summary and switches slots', (
    tester,
  ) async {
    final controller = Get.put(ArgsController());
    _loadAccountSlots(controller);

    await tester.pumpWidget(
      GetMaterialApp(
        translations: Messages(),
        locale: const Locale('zh', 'CN'),
        theme: lightTheme,
        home: const Scaffold(
          body: Args(
            scriptName: 'oas1',
            taskName: 'AutoSwitchAccount',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('账号列表'), findsOneWidget);
    expect(find.text('已启用 1 / 10'), findsOneWidget);
    expect(find.text('已填写 1 项'), findsOneWidget);
    expect(find.text('账号 1 · alice@163.com · 安卓'), findsOneWidget);

    // 密码字段默认密文隐藏，点击眼睛图标后切换为明文
    final pwdFinder = find.descendant(
      of: find.byKey(
        const ValueKey('args-oas1-AutoSwitchAccount-account_list_1-password'),
      ),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(pwdFinder).obscureText, isTrue);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(tester.widget<TextField>(pwdFinder).obscureText, isFalse);

    // 点击「下一项」切换到账号 2，并在输入框填写邮箱后校验顶部计数实时更新
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(find.text('账号 2 · 未配置'), findsOneWidget);

    final slot2Account = find.descendant(
      of: find.byKey(
        const ValueKey('args-oas1-AutoSwitchAccount-account_list_2-account'),
      ),
      matching: find.byType(TextField),
    );
    await tester.enterText(slot2Account, 'bob@126.com');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    expect(find.text('账号 2 · bob@126.com · 苹果'), findsOneWidget);
    expect(find.text('已启用 2 / 10'), findsOneWidget);
    expect(find.text('已填写 2 项'), findsOneWidget);

    // 打开下拉框可看到最多 10 项摘要列表
    final picker = find.byType(WorkbenchSelect<String>).first;
    await tester.tap(picker);
    await tester.pumpAndSettle();
    expect(find.text('账号 10 · 未配置'), findsOneWidget);
  });

  test('all modern palettes and densities build valid light and dark themes', () {
    for (final palette in WorkbenchPalette.values) {
      for (final density in WorkbenchDensity.values) {
        final light = buildWorkbenchTheme(
          brightness: Brightness.light,
          palette: palette,
          density: density,
        );
        final dark = buildWorkbenchTheme(
          brightness: Brightness.dark,
          palette: palette,
          density: density,
        );
        expect(light.colorScheme.brightness, Brightness.light);
        expect(dark.colorScheme.brightness, Brightness.dark);
        expect(light.colorScheme.primary, palette.lightPrimary);
        expect(dark.colorScheme.primary, palette.darkPrimary);
      }
    }
  });

  test('AutoSwitchAccount is schedulable in Script catalog group', () {
    expect(isTaskCatalogSchedulable(I18n.script, I18n.script), isFalse);
    expect(isTaskCatalogSchedulable(I18n.script, I18n.globalGame), isFalse);
    expect(isTaskCatalogSchedulable(I18n.script, I18n.restart), isTrue);
    expect(
      isTaskCatalogSchedulable(I18n.script, I18n.autoSwitchAccount),
      isTrue,
    );
    expect(isTaskCatalogSchedulable(I18n.dailyTask, I18n.pets), isTrue);
  });
}
