import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/api/api_client.dart';
import 'package:oasx/modules/common/models/config_drag_payload.dart';
import 'package:oasx/modules/common/widgets/drag_copy_feedback.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/models/home_workbench_layout.dart';
import 'package:oasx/modules/home/widgets/config_state_indicator.dart';
import 'package:oasx/modules/home/widgets/task_catalog_panel.dart';
import 'package:oasx/modules/log/script_log_browser_controller.dart';
import 'package:oasx/service/theme_service.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

/// 融合设计二级菜单浮卡：紧凑实例头 + 核心视图入口 + OAS 任务分组树 + 底部常驻搜索框。
class ConfigSideMenuPanel extends StatefulWidget {
  const ConfigSideMenuPanel({
    super.key,
    required this.controller,
    required this.layoutMode,
    required this.onChangeTab,
    required this.onOpenTask,
    required this.onTogglePower,
    required this.onRenameScript,
    required this.onExportScript,
    required this.onDeleteScript,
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

  @override
  State<ConfigSideMenuPanel> createState() => _ConfigSideMenuPanelState();
}

class _ConfigSideMenuPanelState extends State<ConfigSideMenuPanel> {
  late Future<Map<String, List<String>>> _menuFuture;
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _expandedGroups = <String>{};
  final Set<String> _togglingTasks = <String>{};
  String _searchQuery = '';
  bool _seededDefaultGroups = false;
  String _lastAutoExpandedTask = '';

  @override
  void initState() {
    super.initState();
    _menuFuture = _loadMenu();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<Map<String, List<String>>> _loadMenu() async {
    final menu = await ApiClient().getScriptMenu();
    if (!_seededDefaultGroups && _expandedGroups.isEmpty && menu.isNotEmpty) {
      _seededDefaultGroups = true;
      final activeScript = widget.controller.activeScriptModel;
      final enabledSet = activeScript == null
          ? const <String>{}
          : widget.controller.enabledTaskNamesFor(activeScript);
      for (final entry in menu.entries) {
        if (entry.value.any(enabledSet.contains)) {
          _expandedGroups.add(entry.key);
        }
        if (_expandedGroups.length >= 2) {
          break;
        }
      }
      if (_expandedGroups.isEmpty) {
        for (final key in menu.keys.take(2)) {
          _expandedGroups.add(key);
        }
      }
    }
    return menu;
  }

  void _retryMenu() {
    setState(() {
      _seededDefaultGroups = false;
      _menuFuture = _loadMenu();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    return OasCard(
      enableGlass: true,
      padding: EdgeInsets.zero,
      backgroundColor: tokens.menuBackground,
      child: Obx(() {
        final script = widget.controller.activeScriptModel;
        final currentTab = widget.controller.displayedWorkbenchTabFor(
          widget.layoutMode,
        );
        final activeTask = widget.controller.activeTaskName.value.trim();
        final linked = widget.controller.isLinkModeEnabled.value;
        final dragEnabled = widget.controller.canUseDesktopDragCopy;
        final activeDragPayload = widget.controller.activeDragPayload.value;
        final errorCount = _resolveErrorCount(script?.name);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildConfigHeader(context, script, linked),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                children: [
                  _NavMenuItem(
                    icon: Icons.dashboard_rounded,
                    label: I18n.overview.tr,
                    selected:
                        activeTask.isEmpty &&
                        currentTab == HomeWorkbenchTab.status,
                    onTap: () => widget.onChangeTab(HomeWorkbenchTab.status),
                  ),
                  _NavMenuItem(
                    icon: Icons.checklist_rounded,
                    label: I18n.homeTasksTab.tr,
                    selected:
                        activeTask.isEmpty &&
                        currentTab == HomeWorkbenchTab.tasks,
                    onTap: () async {
                      await widget.onChangeTab(HomeWorkbenchTab.tasks);
                    },
                  ),
                  _NavMenuItem(
                    icon: Icons.bar_chart_rounded,
                    label: I18n.homeStatsTab.tr,
                    selected:
                        activeTask.isEmpty &&
                        currentTab == HomeWorkbenchTab.stats,
                    onTap: () => widget.onChangeTab(HomeWorkbenchTab.stats),
                  ),
                  _NavMenuItem(
                    icon: Icons.inventory_2_outlined,
                    label: I18n.homeResourcesTab.tr,
                    selected:
                        activeTask.isEmpty &&
                        currentTab == HomeWorkbenchTab.resources,
                    onTap: () => widget.onChangeTab(HomeWorkbenchTab.resources),
                  ),
                  _NavMenuItem(
                    icon: Icons.article_outlined,
                    label: I18n.log.tr,
                    badgeCount: errorCount,
                    selected:
                        activeTask.isEmpty &&
                        currentTab == HomeWorkbenchTab.logs,
                    onTap: () => widget.onChangeTab(HomeWorkbenchTab.logs),
                  ),
                  if (script != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: Divider(
                        height: 1,
                        color: tokens.subtleBorderColor,
                      ),
                    ),
                    _buildTaskMenuTree(
                      context,
                      script,
                      activeTask: activeTask,
                      dragEnabled: dragEnabled,
                      activeDragPayload: activeDragPayload,
                    ),
                  ],
                ],
              ),
            ),
            if (script != null) _buildBottomSearchBar(context),
          ],
        );
      }),
    );
  }

  int _resolveErrorCount(String? scriptName) {
    final normalized = scriptName?.trim() ?? '';
    if (normalized.isEmpty ||
        !Get.isRegistered<ScriptLogBrowserController>(tag: normalized)) {
      return 0;
    }
    final logCtrl = Get.find<ScriptLogBrowserController>(tag: normalized);
    return logCtrl.errorItems.where((item) => item.scriptName != null).length;
  }

  Widget _buildConfigHeader(
    BuildContext context,
    ScriptModel? script,
    bool linked,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final compact = Get.isRegistered<ThemeService>()
        ? Get.find<ThemeService>().isCompact
        : false;

    if (script == null) {
      return Container(
        padding: EdgeInsets.all(compact ? 12 : 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tokens.subtleBorderColor)),
        ),
        child: Text(
          I18n.homeNoScriptSelected.tr,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      );
    }

    final isRunning = script.state.value == ScriptState.running;
    final state = widget.controller.scriptStateFor(script);
    final enabledCount = widget.controller.enabledTaskNamesFor(script).length;
    final stateDotColor = switch (state) {
      HomeScriptStateFilter.running => tokens.runningColor,
      HomeScriptStateFilter.abnormal => tokens.warningColor,
      HomeScriptStateFilter.offline => tokens.infoColor,
      HomeScriptStateFilter.stopped ||
      HomeScriptStateFilter.all => tokens.stoppedColor,
    };
    final isLinkedScript = widget.controller.isScriptLinked(script.name);

    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        compact ? 9 : 11,
        8,
        compact ? 9 : 11,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.subtleBorderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tooltip(
                      message: script.name,
                      child: Text(
                        script.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: stateDotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            '${state.label} · $enabledCount',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: isRunning ? I18n.stop.tr : I18n.run.tr,
                child: InkWell(
                  onTap: () => widget.onTogglePower(script.name, !isRunning),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isRunning ? tokens.errorSoft : tokens.runningSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isRunning
                          ? Icons.stop_rounded
                          : Icons.play_arrow_rounded,
                      size: 16,
                      color: isRunning
                          ? tokens.errorColor
                          : tokens.runningColor,
                    ),
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: I18n.homeMoreActions.tr,
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  fixedSize: const Size(28, 28),
                  minimumSize: const Size(28, 28),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.more_horiz_rounded,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                onSelected: (value) async {
                  if (value == 'rename') {
                    await widget.onRenameScript(script.name);
                  } else if (value == 'export') {
                    await widget.onExportScript(script.name);
                  } else if (value == 'delete') {
                    await widget.onDeleteScript(script.name);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'rename', child: Text(I18n.rename.tr)),
                  PopupMenuItem(
                    value: 'export',
                    child: Text(I18n.configExport.tr),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      I18n.delete.tr,
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (linked) ...[
            const SizedBox(height: 7),
            InkWell(
              onTap: () => widget.controller.setScriptLinked(
                script.name,
                !isLinkedScript,
              ),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: tokens.softAccent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      isLinkedScript
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      size: 15,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        I18n.selectedCount.trParams({
                          'count':
                              '${widget.controller.validLinkedScripts.length}',
                        }),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomSearchBar(BuildContext context) {
    final tokens = context.oasTokens;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.subtleBorderColor)),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) =>
            setState(() => _searchQuery = value.trim().toLowerCase()),
        style: Theme.of(context).textTheme.bodySmall,
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 8,
          ),
          fillColor: tokens.cardInnerBackground,
          hintText: I18n.taskSearchHint.tr,
          prefixIcon: const Icon(Icons.search_rounded, size: 16),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 32,
            minHeight: 32,
          ),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
                  tooltip: I18n.clear.tr,
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  icon: const Icon(Icons.close_rounded, size: 15),
                ),
        ),
      ),
    );
  }

  Widget _buildTaskMenuTree(
    BuildContext context,
    ScriptModel script, {
    required String activeTask,
    required bool dragEnabled,
    required ConfigDragPayload? activeDragPayload,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return FutureBuilder<Map<String, List<String>>>(
      future: _menuFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text(
                  I18n.taskMenuLoadFailed.tr,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: _retryMenu,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(I18n.retry.tr),
                ),
              ],
            ),
          );
        }
        final menu = snapshot.data ?? const <String, List<String>>{};
        if (activeTask.isEmpty) {
          _lastAutoExpandedTask = '';
        } else if (activeTask != _lastAutoExpandedTask) {
          _lastAutoExpandedTask = activeTask;
          for (final entry in menu.entries) {
            if (entry.value.any((item) => item.trim() == activeTask)) {
              _expandedGroups.add(entry.key);
              break;
            }
          }
        }
        final enabledSet = widget.controller.enabledTaskNamesFor(script);
        final sections = <_SideMenuGroup>[];
        for (final entry in menu.entries) {
          final allTasks = entry.value
              .map((item) => item.trim())
              .where((item) => item.isNotEmpty)
              .toList();
          final matchedTasks = _searchQuery.isEmpty
              ? allTasks
              : allTasks.where((name) {
                  final localized = name.tr.toLowerCase();
                  final raw = name.toLowerCase();
                  return localized.contains(_searchQuery) ||
                      raw.contains(_searchQuery);
                }).toList();
          if (matchedTasks.isNotEmpty) {
            sections.add(
              _SideMenuGroup(
                groupName: entry.key,
                tasks: matchedTasks,
                allTasks: allTasks,
              ),
            );
          }
        }
        if (sections.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
            child: Text(
              I18n.taskNotFound.tr,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in sections)
              _buildGroupNode(
                context,
                script,
                group: group,
                enabledSet: enabledSet,
                activeTask: activeTask,
                dragEnabled: dragEnabled,
                activeDragPayload: activeDragPayload,
              ),
          ],
        );
      },
    );
  }

  Widget _buildGroupNode(
    BuildContext context,
    ScriptModel script, {
    required _SideMenuGroup group,
    required Set<String> enabledSet,
    required String activeTask,
    required bool dragEnabled,
    required ConfigDragPayload? activeDragPayload,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final forceExpanded = _searchQuery.isNotEmpty;
    final expanded = forceExpanded || _expandedGroups.contains(group.groupName);
    final enabledCount = group.tasks
        .where(
          (t) =>
              isTaskCatalogSchedulable(group.groupName, t) &&
              enabledSet.contains(t),
        )
        .length;
    final groupPayload = widget.controller.buildTaskCatalogGroupDragPayload(
      sourceConfig: script.name,
      groupName: group.groupName,
      taskNames: group.allTasks,
    );
    final headerContent = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: forceExpanded
            ? null
            : () {
                setState(() {
                  if (_expandedGroups.contains(group.groupName)) {
                    _expandedGroups.remove(group.groupName);
                  } else {
                    _expandedGroups.add(group.groupName);
                  }
                });
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: [
              Icon(
                expanded
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  group.groupName.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: enabledCount > 0
                      ? tokens.softAccent
                      : colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(tokens.pillRadius),
                ),
                child: Text(
                  '$enabledCount/${group.tasks.length}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: enabledCount > 0
                        ? colors.primary
                        : colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        dragEnabled
            ? LongPressDraggable<ConfigDragPayload>(
                data: groupPayload,
                feedback: DragCopyFeedback(label: groupPayload.displayLabel),
                onDragStarted: () =>
                    widget.controller.startConfigDrag(groupPayload),
                onDragCompleted: widget.controller.clearConfigDrag,
                onDraggableCanceled: (_, __) =>
                    widget.controller.clearConfigDrag(),
                onDragEnd: (_) => widget.controller.clearConfigDrag(),
                child: headerContent,
              )
            : headerContent,
        if (expanded)
          for (final taskName in group.tasks)
            _buildTaskItem(
              context,
              script,
              groupName: group.groupName,
              taskName: taskName,
              enabled: enabledSet.contains(taskName),
              selected: activeTask == taskName,
              dragEnabled: dragEnabled,
              activeDragPayload: activeDragPayload,
            ),
      ],
    );
  }

  Widget _buildTaskItem(
    BuildContext context,
    ScriptModel script, {
    required String groupName,
    required String taskName,
    required bool enabled,
    required bool selected,
    required bool dragEnabled,
    required ConfigDragPayload? activeDragPayload,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final supportsEnable = isTaskCatalogSchedulable(groupName, taskName);
    final toggling = _togglingTasks.contains(taskName);
    final payload = widget.controller.buildTaskDragPayload(
      sourceConfig: script.name,
      taskName: taskName,
    );
    final isDragging =
        activeDragPayload?.matchesTask(script.name, taskName) ?? false;

    final row = Material(
      color: selected || isDragging ? tokens.softAccent : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => unawaited(
          widget.onOpenTask(taskName, HomeTaskParameterEntrySource.tasks),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 8, 6),
          child: Row(
            children: [
              if (supportsEnable)
                GestureDetector(
                  onTap: toggling
                      ? null
                      : () => _toggleTask(script, taskName, !enabled),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: Center(
                      child: toggling
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.8,
                              ),
                            )
                          : Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: enabled
                                    ? tokens.runningColor
                                    : Colors.transparent,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: enabled
                                      ? tokens.runningColor
                                      : colors.outline,
                                  width: 1.6,
                                ),
                              ),
                            ),
                    ),
                  ),
                )
              else
                const SizedBox(width: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  taskName.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: selected ? colors.primary : colors.onSurface,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!dragEnabled) {
      return row;
    }
    return LongPressDraggable<ConfigDragPayload>(
      data: payload,
      feedback: DragCopyFeedback(label: payload.displayLabel),
      onDragStarted: () => widget.controller.startConfigDrag(payload),
      onDragCompleted: widget.controller.clearConfigDrag,
      onDraggableCanceled: (_, __) => widget.controller.clearConfigDrag(),
      onDragEnd: (_) => widget.controller.clearConfigDrag(),
      child: row,
    );
  }

  Future<void> _toggleTask(
    ScriptModel script,
    String taskName,
    bool enable,
  ) async {
    if (_togglingTasks.contains(taskName)) {
      return;
    }
    setState(() => _togglingTasks.add(taskName));
    try {
      await widget.controller.quickToggleTaskEnabled(
        scriptName: script.name,
        taskName: taskName,
        enable: enable,
      );
    } finally {
      if (mounted) {
        setState(() => _togglingTasks.remove(taskName));
      }
    }
  }
}

class _NavMenuItem extends StatelessWidget {
  const _NavMenuItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? tokens.softAccent : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: selected ? colors.primary : colors.onSurface,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.errorSoft,
                      borderRadius: BorderRadius.circular(tokens.pillRadius),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: tokens.errorColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SideMenuGroup {
  const _SideMenuGroup({
    required this.groupName,
    required this.tasks,
    required this.allTasks,
  });

  final String groupName;
  final List<String> tasks;
  final List<String> allTasks;
}
