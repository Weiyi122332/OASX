import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:oasx/config/theme.dart';
import 'package:oasx/modules/args/index.dart';
import 'package:oasx/modules/common/models/config_drag_payload.dart';
import 'package:oasx/modules/common/widgets/add_config_dialog.dart';
import 'package:oasx/modules/common/widgets/appbar.dart';
import 'package:oasx/modules/common/widgets/compact_layout_scope.dart';
import 'package:oasx/modules/common/widgets/compact_navigation.dart';
import 'package:oasx/modules/common/widgets/script_context_menu.dart';
import 'package:oasx/modules/home/config_actions.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/index.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/models/home_workbench_layout.dart';
import 'package:oasx/modules/settings/index.dart';
import 'package:oasx/service/script_service.dart';
import 'package:oasx/service/theme_service.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';
import 'package:oasx/utils/platform_utils.dart';

/// 一级配置图标栏宽度。
const double kPrimaryNavigationRailWidth = 60;

/// 应用主导航壳层：桌面端为独立圆角浮卡配置栏，窄屏切换为标题栏配置切换与底部悬浮导航。
class PrimaryNavigationShell extends StatefulWidget {
  const PrimaryNavigationShell({super.key, required this.initialRoutePath});

  final String initialRoutePath;

  @override
  State<PrimaryNavigationShell> createState() => _PrimaryNavigationShellState();
}

class _PrimaryNavigationShellState extends State<PrimaryNavigationShell> {
  final GlobalKey _contentKey = GlobalKey();
  late String _routePath;
  late final Set<int> _builtIndexes;
  bool _addingConfig = false;
  bool _refreshingConfigs = false;
  DateTime? _lastBackPressedAt;

  @override
  void initState() {
    super.initState();
    _routePath = _normalizeRoutePath(widget.initialRoutePath);
    _builtIndexes = <int>{_selectedIndexForRoute(_routePath)};
  }

  @override
  void didUpdateWidget(covariant PrimaryNavigationShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextRoutePath = _normalizeRoutePath(widget.initialRoutePath);
    if (nextRoutePath == _routePath) {
      return;
    }
    final previousRoutePath = _routePath;
    _routePath = nextRoutePath;
    _builtIndexes.add(_selectedIndexForRoute(nextRoutePath));
    _handleRouteExit(previousRoutePath, nextRoutePath);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final selectedIndex = _selectedIndexForRoute(_routePath);
        final showRail = _shouldShowRail(constraints.maxWidth);
        final content = _PrimaryNavigationContent(
          key: _contentKey,
          selectedIndex: selectedIndex,
          builtIndexes: _builtIndexes,
          onOpenSettings: () => _handleDestinationSelected(1),
        );
        return PopScope(
          canPop: showRail,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              unawaited(_handleCompactBack());
            }
          },
          child: CompactLayoutScope(
            compact: !showRail,
            onOpenConfigSwitcher: _showConfigSwitcherSheet,
            onRefresh: _handlePullRefresh,
            child: Scaffold(
              appBar: buildPlatformAppBar(context, routePath: _routePath),
              resizeToAvoidBottomInset: false,
              body: showRail
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                      child: Row(
                        children: [
                          _OasIconRail(
                            selectedIndex: selectedIndex,
                            addingConfig: _addingConfig,
                            refreshingConfigs: _refreshingConfigs,
                            onSelectHome: () => _handleBrandTap(),
                            onSelectSettings: () =>
                                _handleDestinationSelected(1),
                            onActivateScript: _handleActivateScript,
                            onAddConfig: _handleAddConfig,
                            onRefreshConfigs: _handleRefreshConfigs,
                            onRenameScript: _handleRenameScript,
                            onDeleteScript: _handleDeleteScript,
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: content),
                        ],
                      ),
                    )
                  : content,
              bottomNavigationBar: showRail
                  ? null
                  : CompactBottomNavigation(
                      settingsSelected: selectedIndex == 1,
                      onSelectTab: _handleCompactTabSelected,
                      onSelectSettings: () => _handleDestinationSelected(1),
                    ),
            ),
          ),
        );
      },
    );
  }

  bool _shouldShowRail(double maxWidth) => !isCompactLayoutWidth(maxWidth);

  String _normalizeRoutePath(String value) {
    return value == '/settings' ? '/settings' : '/home';
  }

  int _selectedIndexForRoute(String value) {
    return value == '/settings' ? 1 : 0;
  }

  String _routePathForIndex(int index) {
    return index == 1 ? '/settings' : '/home';
  }

  void _handleDestinationSelected(int index) {
    final nextRoutePath = _routePathForIndex(index);
    if (nextRoutePath == _routePath) {
      return;
    }
    final previousRoutePath = _routePath;
    setState(() {
      _routePath = nextRoutePath;
      _builtIndexes.add(index);
    });
    _handleRouteExit(previousRoutePath, nextRoutePath);
  }

  void _handleRouteExit(String previousRoutePath, String nextRoutePath) {
    if (previousRoutePath == '/settings' && nextRoutePath != '/settings') {
      unawaited(handleSettingsLeaveEffect());
    }
  }

  void _handleBrandTap() {
    _handleDestinationSelected(0);
    if (!Get.isRegistered<HomeDashboardController>()) {
      return;
    }
    final controller = Get.find<HomeDashboardController>();
    if (controller.activeTaskName.value.trim().isNotEmpty) {
      return;
    }
    controller.setActiveWorkbenchTabValue(HomeWorkbenchTab.status);
  }

  Future<void> _handleActivateScript(String scriptName) async {
    _handleDestinationSelected(0);
    if (!Get.isRegistered<HomeDashboardController>()) {
      return;
    }
    final controller = Get.find<HomeDashboardController>();
    if (controller.activeScriptName.value.trim() == scriptName.trim()) {
      return;
    }
    if (!await _confirmDiscardDraft()) {
      return;
    }
    controller.setActiveScript(scriptName);
  }

  Future<void> _handleAddConfig() async {
    if (_addingConfig || !mounted) {
      return;
    }
    setState(() => _addingConfig = true);
    try {
      final createdConfig = await showAddConfigDialog(
        context,
        onSubmitDone: () {
          if (Get.isRegistered<HomeDashboardController>()) {
            Get.find<HomeDashboardController>().syncWorkspaceState();
          }
        },
      );
      if (createdConfig == null || createdConfig.isEmpty) {
        return;
      }
      _handleDestinationSelected(0);
      if (Get.isRegistered<HomeDashboardController>()) {
        Get.find<HomeDashboardController>().setActiveScript(createdConfig);
      }
    } finally {
      if (mounted) {
        setState(() => _addingConfig = false);
      }
    }
  }

  Future<void> _handleRefreshConfigs() async {
    if (_refreshingConfigs || !Get.isRegistered<HomeDashboardController>()) {
      return;
    }
    setState(() => _refreshingConfigs = true);
    try {
      final controller = Get.find<HomeDashboardController>();
      await controller.retryStartupConnection();
      controller.syncWorkspaceState();
    } catch (_) {
      Get.snackbar(I18n.loginError.tr, I18n.loginErrorMsg.tr);
    } finally {
      if (mounted) {
        setState(() => _refreshingConfigs = false);
      }
    }
  }

  Future<void> _handleRenameScript(String scriptName) async {
    if (!Get.isRegistered<ScriptService>() || !await _confirmDiscardDraft()) {
      return;
    }
    final scriptService = Get.find<ScriptService>();
    final renamed = await ConfigActions.showRenameDialog(
      scriptService: scriptService,
      oldName: scriptName,
    );
    if (!Get.isRegistered<HomeDashboardController>()) {
      return;
    }
    final controller = Get.find<HomeDashboardController>();
    if (renamed != null &&
        controller.activeScriptName.value.trim() == scriptName.trim()) {
      controller.setActiveScript(renamed);
    }
    controller.syncWorkspaceState();
  }

  Future<void> _handleDeleteScript(String scriptName) async {
    if (!Get.isRegistered<ScriptService>() || !await _confirmDiscardDraft()) {
      return;
    }
    await ConfigActions.showDeleteDialog(
      scriptService: Get.find<ScriptService>(),
      name: scriptName,
    );
    if (Get.isRegistered<HomeDashboardController>()) {
      Get.find<HomeDashboardController>().syncWorkspaceState();
    }
  }

  Future<bool> _confirmDiscardDraft() async {
    if (!Get.isRegistered<ArgsController>()) {
      return true;
    }
    final argsController = Get.find<ArgsController>();
    if (!argsController.isDraftMode.value || !argsController.hasDraftChanges) {
      return true;
    }
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => OasDialog(
        title: I18n.argsDiscardChanges.tr,
        icon: Icons.warning_amber_rounded,
        width: 380,
        content: Text(I18n.argsUnsavedPrompt.tr),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(I18n.cancel.tr),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(I18n.confirm.tr),
          ),
        ],
      ),
    );
    if (result != true) {
      return false;
    }
    await argsController.discardDraftChanges();
    return true;
  }

  Future<void> _handleCompactTabSelected(HomeWorkbenchTab tab) async {
    if (_routePath != '/home') {
      _handleDestinationSelected(0);
    }
    if (!Get.isRegistered<HomeDashboardController>()) {
      return;
    }
    final controller = Get.find<HomeDashboardController>();
    if (controller.activeWorkbenchTab.value == tab &&
        controller.activeTaskName.value.trim().isEmpty) {
      return;
    }
    if (!await _confirmDiscardDraft()) {
      return;
    }
    controller.clearActiveTask();
    controller.setActiveWorkbenchTabValue(tab);
  }

  Future<void> _showConfigSwitcherSheet() async {
    if (!mounted || !Get.isRegistered<HomeDashboardController>()) {
      return;
    }
    final controller = Get.find<HomeDashboardController>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => CompactConfigSwitcherSheet(
        controller: controller,
        onActivateScript: (scriptName) async {
          Navigator.of(sheetContext).pop();
          await _handleActivateScript(scriptName);
        },
        onAddConfig: () async {
          Navigator.of(sheetContext).pop();
          await _handleAddConfig();
        },
        onRefreshConfigs: _handleRefreshConfigs,
        onRenameScript: _handleRenameScript,
        onDeleteScript: _handleDeleteScript,
      ),
    );
  }

  Future<void> _handlePullRefresh() async {
    if (!Get.isRegistered<ScriptService>()) {
      return;
    }
    try {
      await Get.find<ScriptService>().refreshScriptsFromServer();
    } catch (_) {
      Get.snackbar(I18n.loginError.tr, I18n.loginErrorMsg.tr);
      return;
    }
    if (Get.isRegistered<HomeDashboardController>()) {
      Get.find<HomeDashboardController>().syncWorkspaceState();
    }
  }

  Future<void> _handleCompactBack() async {
    if (_routePath == '/settings') {
      _handleDestinationSelected(0);
      return;
    }
    if (!Get.isRegistered<HomeDashboardController>()) {
      _handleExitRequest();
      return;
    }
    final controller = Get.find<HomeDashboardController>();
    if (controller.activeTaskName.value.trim().isNotEmpty) {
      if (!await _confirmDiscardDraft()) {
        return;
      }
      await controller.closeTaskParameters();
      return;
    }
    if (controller.activeWorkbenchTab.value != HomeWorkbenchTab.status) {
      controller.setActiveWorkbenchTabValue(HomeWorkbenchTab.status);
      return;
    }
    _handleExitRequest();
  }

  void _handleExitRequest() {
    final now = DateTime.now();
    if (_lastBackPressedAt != null &&
        now.difference(_lastBackPressedAt!) < const Duration(seconds: 2)) {
      _lastBackPressedAt = null;
      unawaited(SystemNavigator.pop());
      return;
    }
    _lastBackPressedAt = now;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(I18n.compactPressBackAgainToExit.tr),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }
}

class _PrimaryNavigationContent extends StatelessWidget {
  const _PrimaryNavigationContent({
    super.key,
    required this.selectedIndex,
    required this.builtIndexes,
    required this.onOpenSettings,
  });

  final int selectedIndex;
  final Set<int> builtIndexes;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: selectedIndex,
      children: [
        builtIndexes.contains(0)
            ? HomeView(standalone: false, onOpenSettings: onOpenSettings)
            : const SizedBox.shrink(),
        builtIndexes.contains(1)
            ? const SettingsView(standalone: false)
            : const SizedBox.shrink(),
      ],
    );
  }
}

class _OasIconRail extends StatelessWidget {
  const _OasIconRail({
    required this.selectedIndex,
    required this.addingConfig,
    required this.refreshingConfigs,
    required this.onSelectHome,
    required this.onSelectSettings,
    required this.onActivateScript,
    required this.onAddConfig,
    required this.onRefreshConfigs,
    required this.onRenameScript,
    required this.onDeleteScript,
  });

  final int selectedIndex;
  final bool addingConfig;
  final bool refreshingConfigs;
  final VoidCallback onSelectHome;
  final VoidCallback onSelectSettings;
  final Future<void> Function(String scriptName) onActivateScript;
  final Future<void> Function() onAddConfig;
  final Future<void> Function() onRefreshConfigs;
  final Future<void> Function(String scriptName) onRenameScript;
  final Future<void> Function(String scriptName) onDeleteScript;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final hasDashboard = Get.isRegistered<HomeDashboardController>();
    final hasScriptService = Get.isRegistered<ScriptService>();
    final hasThemeService = Get.isRegistered<ThemeService>();

    return SizedBox(
      width: kPrimaryNavigationRailWidth,
      child: OasCard(
        enableGlass: true,
        padding: const EdgeInsets.symmetric(vertical: 10),
        backgroundColor: tokens.railBackground,
        child: Column(
          children: [
            _BrandLogoButton(selected: selectedIndex == 0, onTap: onSelectHome),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Divider(height: 1, color: tokens.subtleBorderColor),
            ),
            Expanded(
              child: hasDashboard && hasScriptService
                  ? _RailScriptList(
                      controller: Get.find<HomeDashboardController>(),
                      isHomeSelected: selectedIndex == 0,
                      addingConfig: addingConfig,
                      refreshingConfigs: refreshingConfigs,
                      onActivateScript: onActivateScript,
                      onAddConfig: onAddConfig,
                      onRefreshConfigs: onRefreshConfigs,
                      onRenameScript: onRenameScript,
                      onDeleteScript: onDeleteScript,
                    )
                  : const SizedBox.shrink(),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Divider(height: 1, color: tokens.subtleBorderColor),
            ),
            if (hasThemeService)
              _RailQuickAppearanceControls(
                themeService: Get.find<ThemeService>(),
              ),
            if (PlatformUtils.isDesktop) ...[
              const SizedBox(height: 2),
              _RailDestinationIcon(
                tooltip: I18n.setupDeploy.tr,
                icon: Icons.dns_outlined,
                selectedIcon: Icons.dns_rounded,
                selected: false,
                activeColor: colors.primary,
                onTap: () => Get.toNamed('/server'),
              ),
            ],
            const SizedBox(height: 2),
            _RailDestinationIcon(
              tooltip: I18n.setting.tr,
              icon: Icons.settings_outlined,
              selectedIcon: Icons.settings_rounded,
              selected: selectedIndex == 1,
              activeColor: colors.primary,
              onTap: onSelectSettings,
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandLogoButton extends StatelessWidget {
  const _BrandLogoButton({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: I18n.home.tr,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: selected ? colors.primary : colors.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Image.asset(
                'assets/images/Icon-app.png',
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Center(
                  child: Text(
                    'O',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: selected
                          ? colors.onPrimary
                          : colors.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RailScriptList extends StatelessWidget {
  const _RailScriptList({
    required this.controller,
    required this.isHomeSelected,
    required this.addingConfig,
    required this.refreshingConfigs,
    required this.onActivateScript,
    required this.onAddConfig,
    required this.onRefreshConfigs,
    required this.onRenameScript,
    required this.onDeleteScript,
  });

  final HomeDashboardController controller;
  final bool isHomeSelected;
  final bool addingConfig;
  final bool refreshingConfigs;
  final Future<void> Function(String scriptName) onActivateScript;
  final Future<void> Function() onAddConfig;
  final Future<void> Function() onRefreshConfigs;
  final Future<void> Function(String scriptName) onRenameScript;
  final Future<void> Function(String scriptName) onDeleteScript;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = context.oasTokens;
    return Obx(() {
      final scripts = controller.orderedScripts;
      final activeName = controller.activeScriptName.value.trim();
      final linkMode = controller.isLinkModeEnabled.value;
      final linkedCount = controller.validLinkedScripts.length;

      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final script in scripts) ...[
              _RailScriptAvatarTarget(
                controller: controller,
                script: script,
                selected: isHomeSelected && activeName == script.name,
                showLinkBadge: linkMode,
                linked: controller.isScriptLinked(script.name),
                onTap: () => unawaited(onActivateScript(script.name)),
                onToggleLink: () => controller.setScriptLinked(
                  script.name,
                  !controller.isScriptLinked(script.name),
                ),
                onContextMenu: (position) => showScriptContextMenu(
                  context: context,
                  controller: controller,
                  script: script,
                  globalPosition: position,
                  onRenameScript: onRenameScript,
                  onDeleteScript: onDeleteScript,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Tooltip(
              message: I18n.configAdd.tr,
              child: InkWell(
                onTap: addingConfig ? null : () => unawaited(onAddConfig()),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: tokens.cardBackground.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.outline.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Center(
                    child: addingConfig
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.add_rounded,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Tooltip(
              message: linkMode
                  ? '${I18n.closeTheLinker.tr} ($linkedCount)'
                  : I18n.turnOnTheLinker.tr,
              child: InkWell(
                onTap: controller.toggleLinkMode,
                borderRadius: BorderRadius.circular(11),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 38,
                  height: 34,
                  decoration: BoxDecoration(
                    color: linkMode ? tokens.softAccent : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    border: linkMode
                        ? Border.all(
                            color: colors.primary.withValues(alpha: 0.45),
                          )
                        : null,
                  ),
                  child: Icon(
                    Icons.link_rounded,
                    size: 19,
                    color: linkMode ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Tooltip(
              message: I18n.homeConnectionRetryAction.tr,
              child: IconButton(
                onPressed: refreshingConfigs
                    ? null
                    : () => unawaited(onRefreshConfigs()),
                icon: refreshingConfigs
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        size: 19,
                        color: colors.onSurfaceVariant,
                      ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _RailScriptAvatarTarget extends StatelessWidget {
  const _RailScriptAvatarTarget({
    required this.controller,
    required this.script,
    required this.selected,
    required this.showLinkBadge,
    required this.linked,
    required this.onTap,
    required this.onToggleLink,
    required this.onContextMenu,
  });

  final HomeDashboardController controller;
  final ScriptModel script;
  final bool selected;
  final bool showLinkBadge;
  final bool linked;
  final VoidCallback onTap;
  final VoidCallback onToggleLink;
  final ValueChanged<Offset> onContextMenu;

  @override
  Widget build(BuildContext context) {
    return DragTarget<ConfigDragPayload>(
      onWillAcceptWithDetails: (details) {
        return details.data.canDropOn(script.name) &&
            !controller.isDragCopyPendingFor(script.name);
      },
      onAcceptWithDetails: (details) async {
        controller.clearConfigDrag();
        await controller.acceptConfigDrag(
          payload: details.data,
          destinationConfig: script.name,
        );
      },
      builder: (context, candidateData, _) {
        final candidate = candidateData.isNotEmpty ? candidateData.first : null;
        final isHighlighted =
            candidate != null &&
            candidate.canDropOn(script.name) &&
            !controller.isDragCopyPendingFor(script.name);
        return Obx(() {
          final isBusy = controller.isDragCopyPendingFor(script.name);
          final state = controller.scriptCollectionStateFor(script);
          return OasConfigAvatar(
            name: script.name,
            state: state,
            selected: selected,
            showLinkBadge: showLinkBadge,
            linked: linked,
            size: 38,
            isDragHighlighted: isHighlighted,
            isBusy: isBusy,
            onTap: onTap,
            onLinkBadgeTap: onToggleLink,
            onSecondaryTapDown: (details) =>
                onContextMenu(details.globalPosition),
            onLongPress: () {
              final box = context.findRenderObject() as RenderBox?;
              if (box == null) return;
              onContextMenu(box.localToGlobal(box.size.centerRight(Offset.zero)));
            },
          );
        });
      },
    );
  }
}

class _RailDestinationIcon extends StatelessWidget {
  const _RailDestinationIcon({
    required this.tooltip,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = context.oasTokens;
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 56,
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: 0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 3.5,
                height: selected ? 22 : 0,
                decoration: BoxDecoration(
                  color: activeColor,
                  borderRadius: BorderRadius.circular(tokens.pillRadius),
                ),
              ),
            ),
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected ? tokens.softAccent : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  selected ? selectedIcon : icon,
                  size: 21,
                  color: selected ? activeColor : colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailQuickAppearanceControls extends StatelessWidget {
  const _RailQuickAppearanceControls({required this.themeService});

  final ThemeService themeService;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = themeService.isDarkMode;
      final activePalette = themeService.palette;
      final activeFontScale = themeService.fontScale;
      final colors = Theme.of(context).colorScheme;
      final tokens = context.oasTokens;
      final swatch = isDark
          ? activePalette.darkPrimary
          : activePalette.lightPrimary;
      const fontPresets = <(double scale, String? labelKey)>[
        (0.85, null),
        (0.90, I18n.uiFontScaleSmall),
        (1.00, I18n.uiFontScaleDefault),
        (1.10, I18n.uiFontScaleLarge),
        (1.20, I18n.uiFontScaleXLarge),
        (1.30, null),
      ];
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PopupMenuButton<WorkbenchPalette>(
            tooltip: I18n.themePalette.tr,
            initialValue: activePalette,
            onSelected: themeService.setPalette,
            itemBuilder: (context) => [
              for (final palette in WorkbenchPalette.values)
                PopupMenuItem<WorkbenchPalette>(
                  value: palette,
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: isDark
                              ? palette.darkPrimary
                              : palette.lightPrimary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(palette.i18nKey.tr)),
                      if (palette == activePalette)
                        Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: colors.primary,
                        ),
                    ],
                  ),
                ),
            ],
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: swatch.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: swatch.withValues(alpha: 0.45)),
              ),
              child: Center(
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: swatch,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          PopupMenuButton<double>(
            tooltip: '${I18n.uiFontScale.tr} (${themeService.fontScalePercent}%)',
            initialValue: activeFontScale,
            onSelected: themeService.setFontScale,
            itemBuilder: (context) => [
              for (final preset in fontPresets)
                PopupMenuItem<double>(
                  value: preset.$1,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          preset.$2?.tr ?? '${(preset.$1 * 100).round()}%',
                        ),
                      ),
                      if ((activeFontScale - preset.$1).abs() < 0.01)
                        Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: colors.primary,
                        ),
                    ],
                  ),
                ),
            ],
            child: Container(
              width: 36,
              height: 34,
              decoration: BoxDecoration(
                color: (activeFontScale - 1.0).abs() > 0.01
                    ? tokens.softAccent
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tokens.subtleBorderColor),
              ),
              child: Icon(
                Icons.format_size_rounded,
                size: 18,
                color: (activeFontScale - 1.0).abs() > 0.01
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 4),
          IconButton(
            tooltip: isDark ? I18n.themeModeLight.tr : I18n.themeModeDark.tr,
            onPressed: () => themeService.switchTheme(),
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              size: 20,
            ),
          ),
        ],
      );
    });
  }
}
