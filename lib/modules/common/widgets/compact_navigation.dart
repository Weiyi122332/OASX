import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/home/config_actions.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/widgets/config_collection_task_preview.dart';
import 'package:oasx/modules/log/script_log_browser_controller.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

/// Bottom sheet listing all configs for quick switching and management on mobile.
class CompactConfigSwitcherSheet extends StatefulWidget {
  const CompactConfigSwitcherSheet({
    super.key = const ValueKey<String>('compact-config-switcher-sheet'),
    required this.controller,
    required this.onActivateScript,
    required this.onAddConfig,
    required this.onRefreshConfigs,
    required this.onRenameScript,
    required this.onDeleteScript,
  });

  final HomeDashboardController controller;
  final Future<void> Function(String scriptName) onActivateScript;
  final Future<void> Function() onAddConfig;
  final Future<void> Function() onRefreshConfigs;
  final Future<void> Function(String scriptName) onRenameScript;
  final Future<void> Function(String scriptName) onDeleteScript;

  @override
  State<CompactConfigSwitcherSheet> createState() =>
      _CompactConfigSwitcherSheetState();
}

class _CompactConfigSwitcherSheetState
    extends State<CompactConfigSwitcherSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _refreshing = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    if (_refreshing) {
      return;
    }
    setState(() => _refreshing = true);
    try {
      await widget.onRefreshConfigs();
    } finally {
      if (mounted) {
        setState(() => _refreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.75;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: OasCard(
          enableGlass: true,
          padding: const EdgeInsets.all(8),
          child: Obx(() {
            final scripts = widget.controller.orderedScripts;
            final activeName = widget.controller.activeScriptName.value.trim();
            final linkMode = widget.controller.isLinkModeEnabled.value;
            final showSearch = scripts.length > 6;
            final normalizedQuery = _query.trim().toLowerCase();
            final filteredScripts = normalizedQuery.isEmpty
                ? scripts
                : scripts
                    .where(
                      (item) =>
                          item.name.toLowerCase().contains(normalizedQuery),
                    )
                    .toList();

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: colors.outlineVariant,
                      borderRadius: BorderRadius.circular(tokens.pillRadius),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          I18n.compactSwitchConfig.tr,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: linkMode
                            ? I18n.closeTheLinker.tr
                            : I18n.turnOnTheLinker.tr,
                        isSelected: linkMode,
                        style: linkMode
                            ? IconButton.styleFrom(
                                backgroundColor: tokens.softAccent,
                                foregroundColor: colors.primary,
                              )
                            : null,
                        onPressed: widget.controller.toggleLinkMode,
                        icon: const Icon(Icons.link_rounded),
                      ),
                      IconButton(
                        tooltip: I18n.homeConnectionRetryAction.tr,
                        onPressed: _refreshing ? null : _handleRefresh,
                        icon: _refreshing
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded),
                      ),
                      IconButton.filled(
                        tooltip: I18n.configAdd.tr,
                        onPressed: () => unawaited(widget.onAddConfig()),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                ),
                if (showSearch) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: I18n.homeScriptSearchHint.tr,
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: I18n.clear.tr,
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Flexible(
                  child: filteredScripts.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: Text(
                              scripts.isEmpty
                                  ? I18n.homeEmptyScriptHint.tr
                                  : I18n.homeNoMatchingConfigs.tr,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: filteredScripts.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 4),
                          itemBuilder: (context, index) {
                            final script = filteredScripts[index];
                            return Obx(() {
                              final isRunning =
                                  script.state.value == ScriptState.running;
                              final state = widget.controller
                                  .scriptCollectionStateFor(script);
                              final linked =
                                  widget.controller.isScriptLinked(script.name);
                              final selected = activeName == script.name;
                              return _buildConfigRow(
                                context,
                                script: script,
                                selected: selected,
                                isRunning: isRunning,
                                state: state,
                                linkMode: linkMode,
                                linked: linked,
                              );
                            });
                          },
                        ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildConfigRow(
    BuildContext context, {
    required ScriptModel script,
    required bool selected,
    required bool isRunning,
    required HomeScriptStateFilter state,
    required bool linkMode,
    required bool linked,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    return Material(
      key: ValueKey<String>('compact-config-row-${script.name}'),
      color: selected ? tokens.softAccent : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => unawaited(widget.onActivateScript(script.name)),
        onLongPress: () => unawaited(_showConfigActions(context, script)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                OasConfigAvatar(
                  name: script.name,
                  state: state,
                  selected: selected,
                  showLinkBadge: linkMode,
                  linked: linked,
                  size: 40,
                  onTap: () => unawaited(widget.onActivateScript(script.name)),
                  onLinkBadgeTap: () => widget.controller.setScriptLinked(
                    script.name,
                    !linked,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        script.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      ConfigCollectionTaskPreview(script: script),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                IconButton.filledTonal(
                  tooltip: isRunning ? I18n.stop.tr : I18n.run.tr,
                  style: IconButton.styleFrom(
                    backgroundColor:
                        isRunning ? tokens.errorSoft : tokens.runningSoft,
                    foregroundColor:
                        isRunning ? tokens.errorColor : tokens.runningColor,
                  ),
                  onPressed: () => unawaited(
                    widget.controller.applySelectionPowerToggle(
                      sourceScript: script.name,
                      enable: !isRunning,
                    ),
                  ),
                  icon: const Icon(Icons.power_settings_new_rounded, size: 20),
                ),
                IconButton(
                  tooltip: I18n.homeMoreActions.tr,
                  onPressed: () =>
                      unawaited(_showConfigActions(context, script)),
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showConfigActions(
    BuildContext context,
    ScriptModel script,
  ) async {
    final isRunning = script.state.value == ScriptState.running;
    final action = await showOasActionSheet<String>(
      context: context,
      title: script.name,
      actions: [
        OasSheetAction<String>(
          value: 'power',
          icon: isRunning ? Icons.stop_rounded : Icons.play_arrow_rounded,
          label: isRunning ? I18n.stop.tr : I18n.run.tr,
        ),
        OasSheetAction<String>(
          value: 'rename',
          icon: Icons.edit_outlined,
          label: I18n.rename.tr,
        ),
        OasSheetAction<String>(
          value: 'export',
          icon: Icons.file_upload_outlined,
          label: I18n.configExport.tr,
        ),
        OasSheetAction<String>(
          value: 'delete',
          icon: Icons.delete_outline_rounded,
          label: I18n.delete.tr,
          destructive: true,
        ),
      ],
    );
    switch (action) {
      case 'power':
        await widget.controller.applySelectionPowerToggle(
          sourceScript: script.name,
          enable: !isRunning,
        );
        break;
      case 'rename':
        await widget.onRenameScript(script.name);
        break;
      case 'export':
        await ConfigActions.exportScript(name: script.name);
        break;
      case 'delete':
        await widget.onDeleteScript(script.name);
        break;
    }
  }
}

/// Floating glass bottom navigation bar used in compact/mobile layouts.
class CompactBottomNavigation extends StatelessWidget {
  const CompactBottomNavigation({
    super.key = const ValueKey<String>('compact-bottom-nav'),
    required this.settingsSelected,
    required this.onSelectTab,
    required this.onSelectSettings,
  });

  final bool settingsSelected;
  final Future<void> Function(HomeWorkbenchTab tab) onSelectTab;
  final VoidCallback onSelectSettings;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    final hasDashboard = Get.isRegistered<HomeDashboardController>();

    Widget buildCard({
      required _CompactNavTarget selectedTarget,
      required int errorCount,
    }) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: OasCard(
            enableGlass: true,
            backgroundColor: tokens.railBackground,
            padding: const EdgeInsets.all(5),
            child: Row(
              children: [
                Expanded(
                  child: _CompactNavItem(
                    key: const ValueKey<String>('compact-nav-status'),
                    icon: Icons.dashboard_outlined,
                    selectedIcon: Icons.dashboard_rounded,
                    label: I18n.overview.tr,
                    selected: selectedTarget == _CompactNavTarget.status,
                    onTap: () => unawaited(onSelectTab(HomeWorkbenchTab.status)),
                  ),
                ),
                Expanded(
                  child: _CompactNavItem(
                    key: const ValueKey<String>('compact-nav-tasks'),
                    icon: Icons.checklist_rounded,
                    selectedIcon: Icons.checklist_rounded,
                    label: I18n.homeTasksTab.tr,
                    selected: selectedTarget == _CompactNavTarget.tasks,
                    onTap: () => unawaited(onSelectTab(HomeWorkbenchTab.tasks)),
                  ),
                ),
                Expanded(
                  child: _CompactNavItem(
                    key: const ValueKey<String>('compact-nav-logs'),
                    icon: Icons.article_outlined,
                    selectedIcon: Icons.article_rounded,
                    label: I18n.log.tr,
                    selected: selectedTarget == _CompactNavTarget.logs,
                    badgeCount: errorCount,
                    onTap: () => unawaited(onSelectTab(HomeWorkbenchTab.logs)),
                  ),
                ),
                Expanded(
                  child: _CompactNavItem(
                    key: const ValueKey<String>('compact-nav-stats'),
                    icon: Icons.bar_chart_rounded,
                    selectedIcon: Icons.bar_chart_rounded,
                    label: I18n.homeStatsTab.tr,
                    selected: selectedTarget == _CompactNavTarget.stats,
                    onTap: () => unawaited(onSelectTab(HomeWorkbenchTab.stats)),
                  ),
                ),
                Expanded(
                  child: _CompactNavItem(
                    key: const ValueKey<String>('compact-nav-settings'),
                    icon: Icons.settings_outlined,
                    selectedIcon: Icons.settings_rounded,
                    label: I18n.setting.tr,
                    selected: selectedTarget == _CompactNavTarget.settings,
                    onTap: onSelectSettings,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!hasDashboard) {
      return buildCard(
        selectedTarget: settingsSelected
            ? _CompactNavTarget.settings
            : _CompactNavTarget.status,
        errorCount: 0,
      );
    }

    final controller = Get.find<HomeDashboardController>();
    return Obx(() {
      final activeTab = controller.activeWorkbenchTab.value;
      final activeTask = controller.activeTaskName.value.trim();
      final activeScript = controller.activeScriptName.value.trim();
      final errorCount = _resolveErrorCount(activeScript);
      final target = _resolveSelectedTarget(
        settingsSelected: settingsSelected,
        activeTab: activeTab,
        activeTask: activeTask,
      );
      return buildCard(selectedTarget: target, errorCount: errorCount);
    });
  }

  _CompactNavTarget _resolveSelectedTarget({
    required bool settingsSelected,
    required HomeWorkbenchTab activeTab,
    required String activeTask,
  }) {
    if (settingsSelected) {
      return _CompactNavTarget.settings;
    }
    if (activeTask.isNotEmpty) {
      return _CompactNavTarget.tasks;
    }
    return switch (activeTab) {
      HomeWorkbenchTab.status => _CompactNavTarget.status,
      HomeWorkbenchTab.tasks => _CompactNavTarget.tasks,
      HomeWorkbenchTab.logs => _CompactNavTarget.logs,
      HomeWorkbenchTab.stats ||
      HomeWorkbenchTab.resources => _CompactNavTarget.stats,
    };
  }

  int _resolveErrorCount(String scriptName) {
    final normalized = scriptName.trim();
    if (normalized.isEmpty ||
        !Get.isRegistered<ScriptLogBrowserController>(tag: normalized)) {
      return 0;
    }
    final logCtrl = Get.find<ScriptLogBrowserController>(tag: normalized);
    return logCtrl.errorItems.where((item) => item.scriptName != null).length;
  }
}

enum _CompactNavTarget { status, tasks, logs, stats, settings }

class _CompactNavItem extends StatelessWidget {
  const _CompactNavItem({
    super.key,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final iconColor = selected ? colors.primary : colors.onSurfaceVariant;
    final iconWidget = Icon(
      selected ? selectedIcon : icon,
      size: 21,
      color: iconColor,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        splashColor: tokens.softAccent,
        highlightColor: tokens.softAccent.withValues(alpha: 0.5),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          decoration: BoxDecoration(
            color: selected
                ? tokens.softAccent
                : tokens.softAccent.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              badgeCount > 0
                  ? Badge(
                      backgroundColor: tokens.errorColor,
                      label: Text(badgeCount > 99 ? '99+' : '$badgeCount'),
                      child: iconWidget,
                    )
                  : iconWidget,
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: iconColor,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
