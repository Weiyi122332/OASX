import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/common/widgets/compact_layout_scope.dart';
import 'package:oasx/modules/common/widgets/workbench_select.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/models/home_workbench_layout.dart';
import 'package:oasx/modules/home/widgets/config_state_indicator.dart';
import 'package:oasx/modules/home/widgets/log_center_panel.dart';
import 'package:oasx/modules/home/widgets/resource_inventory_panel.dart';
import 'package:oasx/modules/home/widgets/statistics_panel.dart';
import 'package:oasx/modules/home/widgets/task_catalog_panel.dart';
import 'package:oasx/modules/home/widgets/task_status_panel.dart';
import 'package:oasx/service/theme_service.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

class ActiveConfigPanel extends StatelessWidget {
  const ActiveConfigPanel({
    super.key,
    required this.controller,
    required this.layoutMode,
    required this.onChangeTab,
    required this.onOpenTask,
    required this.onTogglePower,
    required this.onRenameScript,
    required this.onExportScript,
    required this.onDeleteScript,
    required this.onSetNextRun,
    required this.onQuickRun,
    required this.onQuickWait,
    required this.onBulkQuickRun,
    required this.onBulkQuickWait,
    this.onExpandRightSidebar,
    this.onBackToScripts,
    this.showSinglePaneHeader = true,
  });

  final HomeDashboardController controller;
  final HomeWorkbenchLayoutMode layoutMode;
  final Future<void> Function(HomeWorkbenchTab tab) onChangeTab;
  final Future<void> Function(
    String taskName,
    HomeTaskParameterEntrySource source,
  )
  onOpenTask;
  final Future<void> Function(String scriptName, bool enable) onTogglePower;
  final Future<void> Function(String scriptName) onRenameScript;
  final Future<void> Function(String scriptName) onExportScript;
  final Future<void> Function(String scriptName) onDeleteScript;
  final Future<void> Function(String taskName, String nextRun) onSetNextRun;
  final Future<void> Function(String taskName) onQuickRun;
  final Future<void> Function(String taskName) onQuickWait;
  final Future<void> Function() onBulkQuickRun;
  final Future<void> Function() onBulkQuickWait;
  final VoidCallback? onExpandRightSidebar;
  final VoidCallback? onBackToScripts;
  final bool showSinglePaneHeader;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final script = controller.activeScriptModel;
      final currentTab = controller.displayedWorkbenchTabFor(layoutMode);
      if (script == null) {
        return Center(
          child: OasCard(
            child: Text(
              I18n.homeNoScriptSelected.tr,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        );
      }

      final isSinglePane = layoutMode == HomeWorkbenchLayoutMode.singlePane;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isSinglePane && showSinglePaneHeader) ...[
            _SinglePaneHeader(
              controller: controller,
              script: script,
              currentTab: currentTab,
              onBackToScripts: onBackToScripts,
              onChangeTab: onChangeTab,
              onTogglePower: onTogglePower,
            ),
            const SizedBox(height: 10),
          ],
          Expanded(child: _buildTabContent(context, script, currentTab)),
        ],
      );
    });
  }

  Widget _buildTabContent(
    BuildContext context,
    ScriptModel script,
    HomeWorkbenchTab currentTab,
  ) {
    return switch (currentTab) {
      HomeWorkbenchTab.status => _OverviewContent(
        controller: controller,
        script: script,
        layoutMode: layoutMode,
        onOpenLogs: () => onChangeTab(HomeWorkbenchTab.logs),
        onTogglePower: onTogglePower,
        onExportScript: () => onExportScript(script.name),
        onSetNextRun: onSetNextRun,
        onQuickRun: onQuickRun,
        onQuickWait: onQuickWait,
        onBulkQuickRun: onBulkQuickRun,
        onBulkQuickWait: onBulkQuickWait,
        onExpandRightSidebar: onExpandRightSidebar,
        onEditTask: (taskName) =>
            onOpenTask(taskName, HomeTaskParameterEntrySource.overview),
      ),
      HomeWorkbenchTab.tasks => TaskCatalogPanel(
        controller: controller,
        scriptModel: script,
        onOpenTask: (taskName) =>
            onOpenTask(taskName, HomeTaskParameterEntrySource.tasks),
        onQuickRun: onQuickRun,
        onQuickWait: onQuickWait,
      ),
      HomeWorkbenchTab.stats => ScriptStatisticsPanel(
        scriptName: script.name,
        onOpenResources: () => onChangeTab(HomeWorkbenchTab.resources),
      ),
      HomeWorkbenchTab.resources => ResourceInventoryPanel(
        scriptName: script.name,
      ),
      HomeWorkbenchTab.logs => LogCenterPanel(
        scriptName: script.name,
        splitCards: true,
        onOpenTaskParams: (taskName) =>
            onOpenTask(taskName, HomeTaskParameterEntrySource.tasks),
      ),
    };
  }
}

class _SinglePaneHeader extends StatelessWidget {
  const _SinglePaneHeader({
    required this.controller,
    required this.script,
    required this.currentTab,
    required this.onBackToScripts,
    required this.onChangeTab,
    required this.onTogglePower,
  });

  final HomeDashboardController controller;
  final ScriptModel script;
  final HomeWorkbenchTab currentTab;
  final VoidCallback? onBackToScripts;
  final Future<void> Function(HomeWorkbenchTab tab) onChangeTab;
  final Future<void> Function(String scriptName, bool enable) onTogglePower;

  @override
  Widget build(BuildContext context) {
    final isRunning = script.state.value == ScriptState.running;
    final state = controller.scriptStateFor(script);
    final tokens = context.oasTokens;
    final tabs = controller.workbenchTabsFor(HomeWorkbenchLayoutMode.singlePane);
    return OasCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              if (onBackToScripts != null)
                IconButton(
                  tooltip: I18n.scriptList.tr,
                  onPressed: onBackToScripts,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      script.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    ConfigStateIndicator(state: state),
                  ],
                ),
              ),
              IconButton.filled(
                tooltip: isRunning ? I18n.stop.tr : I18n.run.tr,
                style: isRunning
                    ? IconButton.styleFrom(
                        backgroundColor: tokens.errorSoft,
                        foregroundColor: tokens.errorColor,
                      )
                    : null,
                onPressed: () => onTogglePower(script.name, !isRunning),
                icon: Icon(
                  isRunning ? Icons.stop_rounded : Icons.play_arrow_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          WorkbenchSelect<HomeWorkbenchTab>(
            options: tabs,
            value: currentTab,
            optionLabel: _tabLabel,
            leadingIcon: Icons.layers_outlined,
            onChanged: (tab) => onChangeTab(tab),
          ),
        ],
      ),
    );
  }

  String _tabLabel(HomeWorkbenchTab tab) {
    return switch (tab) {
      HomeWorkbenchTab.status => I18n.overview.tr,
      HomeWorkbenchTab.tasks => I18n.homeTasksTab.tr,
      HomeWorkbenchTab.logs => I18n.log.tr,
      HomeWorkbenchTab.stats => I18n.homeStatsTab.tr,
      HomeWorkbenchTab.resources => I18n.homeResourcesTab.tr,
    };
  }
}

class _OverviewContent extends StatelessWidget {
  const _OverviewContent({
    required this.controller,
    required this.script,
    required this.layoutMode,
    required this.onOpenLogs,
    required this.onTogglePower,
    required this.onExportScript,
    required this.onSetNextRun,
    required this.onQuickRun,
    required this.onQuickWait,
    required this.onBulkQuickRun,
    required this.onBulkQuickWait,
    required this.onExpandRightSidebar,
    required this.onEditTask,
  });

  final HomeDashboardController controller;
  final ScriptModel script;
  final HomeWorkbenchLayoutMode layoutMode;
  final VoidCallback onOpenLogs;
  final Future<void> Function(String scriptName, bool enable) onTogglePower;
  final VoidCallback onExportScript;
  final Future<void> Function(String taskName, String nextRun) onSetNextRun;
  final Future<void> Function(String taskName) onQuickRun;
  final Future<void> Function(String taskName) onQuickWait;
  final Future<void> Function() onBulkQuickRun;
  final Future<void> Function() onBulkQuickWait;
  final VoidCallback? onExpandRightSidebar;
  final Future<void> Function(String taskName) onEditTask;

  @override
  Widget build(BuildContext context) {
    final compact = Get.isRegistered<ThemeService>()
        ? Get.find<ThemeService>().isCompact
        : false;
    final gap = compact ? 7.0 : 8.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CompactSchedulerHeaderCard(
          controller: controller,
          script: script,
          layoutMode: layoutMode,
          onOpenLogs: onOpenLogs,
          onTogglePower: onTogglePower,
          onExportScript: onExportScript,
          onBulkQuickRun: onBulkQuickRun,
          onBulkQuickWait: onBulkQuickWait,
          onExpandRightSidebar: onExpandRightSidebar,
        ),
        SizedBox(height: gap),
        Expanded(
          child: TaskStatusPanel(
            controller: controller,
            scriptModel: script,
            canQuickScheduleTask: (taskName) =>
                controller.canQuickScheduleTask(script, taskName),
            onSetNextRun: onSetNextRun,
            onQuickRun: onQuickRun,
            onQuickWait: onQuickWait,
            onEditTask: onEditTask,
          ),
        ),
      ],
    );
  }
}

class _CompactSchedulerHeaderCard extends StatelessWidget {
  const _CompactSchedulerHeaderCard({
    required this.controller,
    required this.script,
    required this.layoutMode,
    required this.onOpenLogs,
    required this.onTogglePower,
    required this.onExportScript,
    required this.onBulkQuickRun,
    required this.onBulkQuickWait,
    required this.onExpandRightSidebar,
  });

  final HomeDashboardController controller;
  final ScriptModel script;
  final HomeWorkbenchLayoutMode layoutMode;
  final VoidCallback onOpenLogs;
  final Future<void> Function(String scriptName, bool enable) onTogglePower;
  final VoidCallback onExportScript;
  final Future<void> Function() onBulkQuickRun;
  final Future<void> Function() onBulkQuickWait;
  final VoidCallback? onExpandRightSidebar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final compact = CompactLayoutScope.maybeOf(context) ?? false;

    return Obx(() {
      final isRunning = script.state.value == ScriptState.running;
      final state = controller.scriptStateFor(script);
      final enabledCount = controller.enabledTaskNamesFor(script).length;
      final bulkMode = controller.bulkQuickScheduleMode.value;
      final hasBulkTasks = controller
          .quickSchedulableTaskNamesFor(script)
          .isNotEmpty;
      final isBulkIdle = bulkMode == HomeBulkQuickScheduleMode.none;

      return OasCard(
        enableGlass: true,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    I18n.scheduler.tr,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${state.label} · ${I18n.homeTaskEnabled.tr} $enabledCount',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (onExpandRightSidebar != null) ...[
              IconButton.filledTonal(
                key: const ValueKey<String>(
                  'home-workbench-expand-right-sidebar',
                ),
                tooltip: I18n.homeRestoreSidebar.tr,
                visualDensity: VisualDensity.compact,
                onPressed: onExpandRightSidebar,
                icon: const Icon(
                  Icons.keyboard_double_arrow_left_rounded,
                  size: 17,
                ),
              ),
              const SizedBox(width: 4),
            ],
            if (layoutMode == HomeWorkbenchLayoutMode.twoPane)
              IconButton(
                tooltip: I18n.log.tr,
                visualDensity: VisualDensity.compact,
                onPressed: onOpenLogs,
                icon: const Icon(Icons.terminal_rounded, size: 17),
              ),
            if (compact)
              IconButton(
                key: const ValueKey<String>('compact-scheduler-bulk'),
                tooltip: I18n.homeMoreActions.tr,
                onPressed: () => unawaited(
                  _showBulkActionsSheet(
                    context,
                    isBulkIdle: isBulkIdle,
                    hasBulkTasks: hasBulkTasks,
                  ),
                ),
                icon: bulkMode != HomeBulkQuickScheduleMode.none
                    ? const SizedBox.square(
                        dimension: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.bolt_rounded,
                        size: 20,
                        color: tokens.warningColor,
                      ),
              )
            else
              PopupMenuButton<String>(
                tooltip: I18n.homeMoreActions.tr,
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  fixedSize: const Size(30, 30),
                  minimumSize: const Size(30, 30),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: bulkMode != HomeBulkQuickScheduleMode.none
                    ? const SizedBox.square(
                        dimension: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.bolt_rounded,
                        size: 18,
                        color: tokens.warningColor,
                      ),
                onSelected: (value) {
                  switch (value) {
                    case 'run_all':
                      if (isBulkIdle && hasBulkTasks) {
                        onBulkQuickRun();
                      }
                      break;
                    case 'wait_all':
                      if (isBulkIdle && hasBulkTasks) {
                        onBulkQuickWait();
                      }
                      break;
                    case 'export':
                      onExportScript();
                      break;
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'run_all',
                    enabled: isBulkIdle && hasBulkTasks,
                    child: Row(
                      children: [
                        const Icon(Icons.flash_on_rounded, size: 17),
                        const SizedBox(width: 8),
                        Text(I18n.homeQuickRunAll.tr),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'wait_all',
                    enabled: isBulkIdle && hasBulkTasks,
                    child: Row(
                      children: [
                        const Icon(Icons.schedule_rounded, size: 17),
                        const SizedBox(width: 8),
                        Text(I18n.homeQuickWaitAll.tr),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'export',
                    child: Row(
                      children: [
                        const Icon(Icons.file_upload_outlined, size: 17),
                        const SizedBox(width: 8),
                        Text(I18n.configExport.tr),
                      ],
                    ),
                  ),
                ],
              ),
            const SizedBox(width: 6),
            Tooltip(
              message: isRunning ? I18n.stop.tr : I18n.run.tr,
              child: InkWell(
                onTap: () => onTogglePower(script.name, !isRunning),
                borderRadius: BorderRadius.circular(999),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: compact ? 40 : 34,
                  height: compact ? 40 : 34,
                  decoration: BoxDecoration(
                    color: isRunning ? tokens.errorSoft : tokens.runningSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: (isRunning ? tokens.errorColor : tokens.runningColor)
                          .withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(
                    Icons.power_settings_new_rounded,
                    size: compact ? 20 : 18,
                    color: isRunning ? tokens.errorColor : tokens.runningColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Future<void> _showBulkActionsSheet(
    BuildContext context, {
    required bool isBulkIdle,
    required bool hasBulkTasks,
  }) async {
    final tokens = context.oasTokens;
    final selected = await showOasActionSheet<String>(
      context: context,
      title: I18n.scheduler.tr,
      actions: [
        OasSheetAction<String>(
          value: 'run_all',
          icon: Icons.flash_on_rounded,
          iconColor: tokens.warningColor,
          label: I18n.homeQuickRunAll.tr,
          enabled: isBulkIdle && hasBulkTasks,
        ),
        OasSheetAction<String>(
          value: 'wait_all',
          icon: Icons.schedule_rounded,
          label: I18n.homeQuickWaitAll.tr,
          enabled: isBulkIdle && hasBulkTasks,
        ),
        OasSheetAction<String>(
          value: 'export',
          icon: Icons.file_upload_outlined,
          label: I18n.configExport.tr,
        ),
      ],
    );
    switch (selected) {
      case 'run_all':
        if (isBulkIdle && hasBulkTasks) {
          await onBulkQuickRun();
        }
        break;
      case 'wait_all':
        if (isBulkIdle && hasBulkTasks) {
          await onBulkQuickWait();
        }
        break;
      case 'export':
        onExportScript();
        break;
    }
  }
}
