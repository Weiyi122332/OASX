import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:oasx/config/theme.dart';
import 'package:oasx/modules/args/index.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/translation/i18n.dart';
import 'package:oasx/translation/i18n_content.dart';

class _MemoryDashboardStorage implements HomeDashboardStorage {
  final Map<String, dynamic> _data = <String, dynamic>{};

  @override
  dynamic read(String key) => _data[key];

  @override
  void write(String key, dynamic value) {
    _data[key] = value;
  }
}

Map<String, List<String>> _sampleMenu() => <String, List<String>>{
  'Overview': const <String>[],
  'Script': const <String>['Script', 'GlobalGame', 'Restart'],
  'Task Group': const <String>['TaskGroup1', 'TaskGroup2'],
  'Soul Zones': const <String>['Orochi', 'Sougenbi'],
  'Daily Task': const <String>['DailyTrifles', 'Pets', 'SoulsTidy'],
  'Guild': const <String>['KekkaiUtilize', 'RyouToppa', 'RealmRaid'],
};

const List<String> _sampleOptions = <String>[
  'Restart',
  'Orochi',
  'Sougenbi',
  'DailyTrifles',
  'Pets',
  'SoulsTidy',
  'KekkaiUtilize',
  'RyouToppa',
  'RealmRaid',
  'NewUnmappedTask',
];

Widget _buildTestHarness({
  required List<String> initialTasks,
  required ValueChanged<List<String>> onChanged,
  ValueChanged<String>? onOpenTask,
  bool Function(String task)? canOpenTask,
  int? maxCount = 4,
  double textScale = 1.0,
}) {
  var current = initialTasks;
  return GetMaterialApp(
    translations: Messages(),
    locale: const Locale('zh', 'CN'),
    theme: lightTheme,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: TaskListEditor(
              value: current,
              options: _sampleOptions,
              maxCount: maxCount,
              menuLoader: () async => _sampleMenu(),
              onOpenTask: onOpenTask,
              canOpenTask: canOpenTask,
              onChanged: (next) {
                setState(() => current = next);
                onChanged(next);
              },
            ),
          );
        },
      ),
    ),
  );
}

void main() {
  setUp(TaskGroupCatalogResolver.resetCache);

  test(
    'buildSections filters non-group items and keeps uncategorized options in Others',
    () {
      Get.testMode = true;
      final sections = TaskGroupCatalogResolver.buildSections(
        options: _sampleOptions,
        menu: _sampleMenu(),
      );

      expect(
        sections.map((s) => s.id).toList(),
        <String>[
          'Daily Task',
          'Soul Zones',
          'Guild',
          'Script',
          TaskGroupCatalogResolver.otherCategoryId,
        ],
      );
      expect(sections.firstWhere((s) => s.id == 'Script').tasks, <String>[
        'Restart',
      ]);
      expect(
        sections
            .firstWhere((s) => s.id == TaskGroupCatalogResolver.otherCategoryId)
            .tasks,
        <String>['NewUnmappedTask'],
      );
    },
  );

  testWidgets(
    'desktop dialog supports category filter, search, ordered multi-select and maxCount limit',
    (tester) async {
      tester.view.physicalSize = const Size(960, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      List<String> latest = <String>['DailyTrifles'];
      await tester.pumpWidget(
        _buildTestHarness(
          initialTasks: latest,
          maxCount: 3,
          onChanged: (next) => latest = next,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1/3'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('task-list-add-button')),
      );
      await tester.pumpAndSettle();

      // Wide viewport opens modal Dialog; capacity starts at 1 / 3.
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('容量 1 / 3'), findsOneWidget);
      expect(find.text(I18n.argsTaskListAddedBadge.tr), findsOneWidget);

      // Filter by Guild category chip.
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-cat-Guild')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('task-picker-option-RyouToppa')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('task-picker-option-Orochi')),
        findsNothing,
      );

      // Select RyouToppa (#1), then search English key 'Orochi' across all categories and select (#2).
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-option-RyouToppa')),
      );
      await tester.pump();

      final searchField = find.byKey(
        const ValueKey<String>('task-picker-search-field'),
      );
      await tester.enterText(searchField, 'orochi');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('task-picker-option-Orochi')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-option-Orochi')),
      );
      await tester.pump();

      // Capacity reached 3 / 3; clearing search keeps focus on search input and restores Guild filter.
      expect(find.text('容量 3 / 3'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-search-clear')),
      );
      await tester.pumpAndSettle();

      final editable = tester.widget<EditableText>(
        find.descendant(of: searchField, matching: find.byType(EditableText)),
      );
      expect(editable.focusNode.hasFocus, isTrue);

      // Switching back to All: trying to tap a 3rd task when at 3/3 limit does nothing.
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-cat-__all__')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-option-Pets')),
      );
      await tester.pump();
      expect(find.text('确认添加 (+2)'), findsOneWidget);

      // Switch to Guild chip to uncheck #1 (RyouToppa) -> promotes Orochi to #1, then select KekkaiUtilize (#2).
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-cat-Guild')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-option-RyouToppa')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-option-KekkaiUtilize')),
      );
      await tester.pump();

      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-confirm')),
      );
      await tester.pumpAndSettle();

      expect(latest, <String>['DailyTrifles', 'Orochi', 'KekkaiUtilize']);
      expect(find.text('3/3'), findsOneWidget);
      expect(find.text(I18n.argsTaskListFullHint.tr), findsOneWidget);
    },
  );

  testWidgets(
    'narrow viewport opens bottom sheet without overflow at 130% font scale',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      List<String> latest = const <String>[];
      await tester.pumpWidget(
        _buildTestHarness(
          initialTasks: latest,
          maxCount: 10,
          textScale: 1.3,
          onChanged: (next) => latest = next,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('task-list-add-button')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-option-Pets')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('task-picker-confirm')),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(latest, <String>['Pets']);
    },
  );

  testWidgets(
    'subtask rows show jump-to-config button and trigger callback without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final openedTasks = <String>[];
      await tester.pumpWidget(
        _buildTestHarness(
          initialTasks: const <String>['Orochi', 'RealmRaid'],
          textScale: 1.3,
          onOpenTask: openedTasks.add,
          canOpenTask: (task) =>
              TaskGroupCatalogResolver.isNavigableTaskIdentifier(
                task,
                ownerTask: 'TaskGroup1',
              ),
          onChanged: (_) {},
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final orochiBtn = find.byKey(
        const ValueKey<String>('task-list-config-Orochi'),
      );
      final raidBtn = find.byKey(
        const ValueKey<String>('task-list-config-RealmRaid'),
      );
      expect(orochiBtn, findsOneWidget);
      expect(raidBtn, findsOneWidget);

      await tester.tap(orochiBtn);
      await tester.pump();
      await tester.tap(raidBtn);
      await tester.pump();
      expect(openedTasks, <String>['Orochi', 'RealmRaid']);
    },
  );

  test(
    'isNavigableTaskIdentifier allows real subtasks and excludes non-task stages',
    () {
      expect(
        TaskGroupCatalogResolver.isNavigableTaskIdentifier(
          'Orochi',
          ownerTask: 'TaskGroup1',
        ),
        isTrue,
      );
      expect(
        TaskGroupCatalogResolver.isNavigableTaskIdentifier(
          'NewUnmappedTask',
          ownerTask: 'TaskGroup2',
        ),
        isTrue,
      );
      expect(
        TaskGroupCatalogResolver.isNavigableTaskIdentifier(
          '体力',
          ownerTask: 'ActivityShikigami',
        ),
        isFalse,
      );
      expect(
        TaskGroupCatalogResolver.isNavigableTaskIdentifier(
          '伪神/爬塔',
          ownerTask: 'ActivityShikigami',
        ),
        isFalse,
      );
      expect(
        TaskGroupCatalogResolver.isNavigableTaskIdentifier(
          'TaskGroup1',
          ownerTask: 'TaskGroup1',
        ),
        isFalse,
      );
    },
  );

  test(
    'openChildTaskParameters pushes parent task group onto return stack and closeTaskParameters unwinds back',
    () async {
      final controller = HomeDashboardController(
        storage: _MemoryDashboardStorage(),
      );
      controller.openTaskParameters(
        'TaskGroup1',
        source: HomeTaskParameterEntrySource.overview,
      );
      expect(controller.activeTaskName.value, 'TaskGroup1');
      expect(controller.taskParameterHistory, isEmpty);

      controller.openChildTaskParameters('Orochi');
      expect(controller.activeTaskName.value, 'Orochi');
      expect(controller.taskParameterHistory, <String>['TaskGroup1']);

      await controller.closeTaskParameters();
      expect(controller.activeTaskName.value, 'TaskGroup1');
      expect(controller.taskParameterHistory, isEmpty);
      expect(controller.activeWorkbenchTab.value, HomeWorkbenchTab.tasks);

      await controller.closeTaskParameters();
      expect(controller.activeTaskName.value, isEmpty);
      expect(controller.activeWorkbenchTab.value, HomeWorkbenchTab.status);
    },
  );
}
