library args;

import 'dart:async';
import 'dart:convert';

import 'package:expansion_tile_group/expansion_tile_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pickers/pickers.dart';
import 'package:flutter_pickers/style/picker_style.dart';
import 'package:flutter_pickers/time_picker/model/date_mode.dart';
import 'package:flutter_pickers/time_picker/model/pduration.dart';
import 'package:flutter_pickers/time_picker/model/suffix.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/common/widgets/workbench_select.dart';
import 'package:oasx/api/api_client.dart';
import 'package:oasx/config/constants.dart';
import 'package:oasx/modules/common/models/config_drag_payload.dart';
import 'package:oasx/modules/common/widgets/drag_copy_feedback.dart';
import 'package:oasx/service/theme_service.dart';
import 'package:oasx/service/websocket_service.dart';
import 'package:oasx/utils/platform_utils.dart';
import 'package:styled_widget/styled_widget.dart';
import 'package:oasx/ui/oas_ui.dart';

import '../../translation/i18n_content.dart';

part 'widgets/group_view.dart';
part 'widgets/date_time_picker.dart';
part 'widgets/time_delta_picker.dart';
part 'widgets/time_picker.dart';
part 'widgets/argument_view.dart';
part 'widgets/argument_view_actions.dart';
part 'widgets/multi_enum_dropdown.dart';
part 'widgets/task_list_editor.dart';
part 'widgets/task_picker_dialog.dart';
part 'widgets/settings_layout.dart';
part 'controllers/args_controller.dart';

typedef SetArgumentCallback =
    void Function(
      String? config,
      String? task,
      String group,
      String argument,
      String type,
      dynamic value,
    );

typedef SaveArgumentCallback =
    Future<bool> Function(
      String config,
      String task,
      String group,
      String argument,
      String type,
      dynamic value,
    );

class Args extends StatefulWidget {
  const Args({
    Key? key,
    this.scriptName,
    this.taskName,
    this.groupDraggable = true,
    this.stagingMode = false,
    this.lockImmediateScheduling = false,
    this.showSectionToc = false,
    this.activeDragPayload,
    this.groupDragPayloadBuilder,
    this.onGroupDragStarted,
    this.onGroupDragEnded,
    this.setArgumentOverride,
    this.onOpenSubtask,
    this.onCancel,
  }) : super(key: key);

  final String? scriptName;
  final String? taskName;
  final bool groupDraggable;
  final bool stagingMode;
  final bool lockImmediateScheduling;
  final bool showSectionToc;
  final ConfigDragPayload? activeDragPayload;
  final ConfigDragPayload Function(String groupName)? groupDragPayloadBuilder;
  final ValueChanged<ConfigDragPayload>? onGroupDragStarted;
  final VoidCallback? onGroupDragEnded;
  final SetArgumentCallback? setArgumentOverride;
  final Future<void> Function(String taskName)? onOpenSubtask;
  final Future<void> Function()? onCancel;

  @override
  State<Args> createState() => _ArgsState();
}

class _ArgsState extends State<Args> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _panelKeys = <String, GlobalKey>{};
  final Map<String, GlobalKey<ExpansionTileCoreState>> _expansionTileKeys =
      <String, GlobalKey<ExpansionTileCoreState>>{};
  String? _selectedPanelId;

  @override
  void didUpdateWidget(covariant Args oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scriptName != widget.scriptName ||
        oldWidget.taskName != widget.taskName) {
      _panelKeys.clear();
      _expansionTileKeys.clear();
      _selectedPanelId = null;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  GlobalKey _keyForPanel(String id) {
    return _panelKeys.putIfAbsent(id, () => GlobalKey());
  }

  GlobalKey<ExpansionTileCoreState> _expansionKeyForPanel(String itemKey) {
    return _expansionTileKeys.putIfAbsent(
      itemKey,
      () => GlobalKey<ExpansionTileCoreState>(),
    );
  }

  Future<void> _scrollToPanel(String panelId) async {
    setState(() => _selectedPanelId = panelId);
    final ctx = _panelKeys[panelId]?.currentContext;
    if (ctx == null) {
      return;
    }
    await Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: 0.02,
    );
  }

  int _dirtyCountForPanel(ArgsController controller, _SettingsPanel panel) {
    var count = 0;
    for (final group in panel.groups) {
      for (final name in group.names) {
        if (controller.isFieldDirty(group.name, name)) {
          count++;
        }
      }
    }
    for (final variant in panel.variants) {
      count += _dirtyCountForPanel(controller, variant);
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    return GetX<ArgsController>(
      builder: (controller) {
        final selectedScript =
            (widget.scriptName ?? Get.parameters['script'] ?? '').trim();
        final selectedTask = (widget.taskName ?? Get.parameters['task'] ?? '')
            .trim();
        final groupNames = controller.groupsName.value;
        final panels = _settingsPanels(controller.groupsData.value, groupNames);
        final tokens = context.oasTokens;
        final activePanelId =
            _selectedPanelId != null &&
                panels.any((p) => p.id == _selectedPanelId)
            ? _selectedPanelId!
            : (panels.isNotEmpty ? panels.first.id : '');

        final listScroll = SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(0, 0, 2, 10),
          child: ExpansionTileGroup(
            spaceBetweenItem: tokens.sectionGap,
            children: panels.map((panel) {
              final singleGroup = panel.groups.length == 1
                  ? panel.groups.single.name
                  : null;
              final groupIcon = _groupIconFor(panel.id, panel.title);
              final itemKey =
                  'args-group-$selectedScript-$selectedTask-${panel.id}';
              return ExpansionTileItem(
                key: ValueKey<String>(itemKey),
                expansionKey: _expansionKeyForPanel(itemKey),
                initiallyExpanded: true,
                decoration: BoxDecoration(
                  color: tokens.cardBackground,
                  borderRadius: BorderRadius.circular(tokens.cardRadius),
                  border: Border.all(color: tokens.borderColor),
                ),
                title: Container(
                  key: _keyForPanel(panel.id),
                  child: Row(
                    children: [
                      if (widget.groupDraggable && singleGroup != null)
                        _buildGroupDragHandle(
                          context,
                          selectedScript,
                          selectedTask,
                          singleGroup,
                        ),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: tokens.softAccent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          groupIcon,
                          size: 16,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          panel.title,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
                children: panel.variants.isEmpty
                    ? _panelFields(
                        context,
                        panel,
                        selectedScript,
                        selectedTask,
                        showGroupHandles: singleGroup == null,
                      )
                    : [
                        _SettingsVariantPicker(
                          controller: controller,
                          section: (selectedScript, selectedTask, panel.id),
                          variants: panel.variants,
                          summaryFields: panel.summaryFields,
                          buildFields: (variant) => Column(
                            children: _panelFields(
                              context,
                              variant,
                              selectedScript,
                              selectedTask,
                              showGroupHandles: false,
                            ),
                          ),
                        ),
                      ],
              );
            }).toList(),
          ),
        );

        final content = LayoutBuilder(
          builder: (context, constraints) {
            final showToc =
                widget.showSectionToc &&
                panels.length > 1 &&
                constraints.maxWidth >= 820;
            if (!showToc) {
              return listScroll;
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: listScroll),
                const SizedBox(width: 10),
                SizedBox(
                  width: 196,
                  child: _ArgsSectionToc(
                    controller: controller,
                    panels: panels,
                    activePanelId: activePanelId,
                    dirtyCountFor: (panel) =>
                        _dirtyCountForPanel(controller, panel),
                    onSelectPanel: _scrollToPanel,
                  ),
                ),
              ],
            );
          },
        );

        if (!widget.stagingMode) {
          return content;
        }
        Future<void> triggerSave() async {
          if (controller.isSavingDraft.value ||
              controller.dirtyFieldKeys.isEmpty) {
            return;
          }
          final ret = await controller.saveDraftChanges();
          if (ret) {
            final localizedTaskName = selectedTask.tr;
            final contextText = selectedScript.isEmpty
                ? localizedTaskName
                : '$selectedScript / $localizedTaskName';
            Get.snackbar(I18n.settingSaved.tr, contextText);
            return;
          }
          Get.snackbar(I18n.error.tr, I18n.argsValidationFailed.tr);
        }

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.keyS, control: true):
                () => unawaited(triggerSave()),
            const SingleActivator(LogicalKeyboardKey.keyS, meta: true):
                () => unawaited(triggerSave()),
          },
          child: Column(
            children: [
              Expanded(child: content),
              ArgsDraftBar(
                scriptName: selectedScript,
                taskName: selectedTask,
                onCancel: widget.onCancel,
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _panelFields(
    BuildContext context,
    _SettingsPanel panel,
    String selectedScript,
    String selectedTask, {
    required bool showGroupHandles,
  }) => [
    for (final group in panel.groups) ...[
      if (widget.groupDraggable && showGroupHandles)
        Align(
          alignment: Alignment.centerLeft,
          child: _buildGroupDragHandle(
            context,
            selectedScript,
            selectedTask,
            group.name,
          ),
        ),
      ..._children(
        group: group,
        selectedScript: selectedScript,
        selectedTask: selectedTask,
      ),
    ],
  ];

  List<Widget> _children({
    required _SettingsFields group,
    required String selectedScript,
    required String selectedTask,
  }) {
    final controller = Get.find<ArgsController>();
    final setArgument = widget.setArgumentOverride ?? controller.setArgument;
    final groupName = group.name;
    final groupsModel = controller.groupsData.value[groupName]!;
    final result = <Widget>[const Divider(height: 1)];
    for (int i = 0; i < groupsModel.members.length; i++) {
      final member = groupsModel.members[i] as ArgumentModel;
      if (!group.names.contains(member.title)) {
        continue;
      }
      if (result.length > 1) {
        result.add(const Divider(height: 1, indent: 12, endIndent: 12));
      }
      result.add(
        ArgumentView(
          key: ValueKey<String>(
            'args-$selectedScript-$selectedTask-$groupName-${member.title}',
          ),
          scriptName: widget.scriptName,
          taskName: widget.taskName,
          setArgument: setArgument,
          getGroupName: groupsModel.getGroupName,
          displayTitle: group.labels[member.title] == null
              ? null
              : _settingsText(group.labels[member.title], member.displayTitle),
          lockImmediateScheduling: widget.lockImmediateScheduling,
          onOpenSubtask: widget.onOpenSubtask,
          index: i,
        ),
      );
    }
    return result;
  }

  IconData _groupIconFor(String panelId, String title) {
    final raw = '${panelId.toLowerCase()} ${title.toLowerCase()}';
    if (raw.contains('scheduler') || raw.contains('调度')) {
      return Icons.schedule_rounded;
    }
    if (raw.contains('battle') || raw.contains('战斗')) {
      return Icons.shield_outlined;
    }
    if (raw.contains('account') || raw.contains('账号')) {
      return Icons.manage_accounts_outlined;
    }
    if (raw.contains('reward') || raw.contains('奖励') || raw.contains('gift')) {
      return Icons.card_giftcard_outlined;
    }
    if (raw.contains('switch') || raw.contains('切换')) {
      return Icons.swap_horiz_rounded;
    }
    return Icons.tune_rounded;
  }

  Widget _buildGroupDragHandle(
    BuildContext context,
    String selectedScript,
    String selectedTask,
    String groupName,
  ) {
    final payload = widget.groupDragPayloadBuilder?.call(groupName);
    if (payload == null) {
      return const Icon(Icons.drag_indicator_outlined);
    }
    return Draggable<ConfigDragPayload>(
      data: payload,
      feedback: DragCopyFeedback(label: payload.displayLabel),
      onDragStarted: () => widget.onGroupDragStarted?.call(payload),
      onDragCompleted: () => widget.onGroupDragEnded?.call(),
      onDraggableCanceled: (_, __) => widget.onGroupDragEnded?.call(),
      onDragEnd: (_) => widget.onGroupDragEnded?.call(),
      child: const Icon(Icons.drag_indicator_outlined),
    );
  }
}

class _ArgsSectionToc extends StatelessWidget {
  const _ArgsSectionToc({
    required this.controller,
    required this.panels,
    required this.activePanelId,
    required this.dirtyCountFor,
    required this.onSelectPanel,
  });

  final ArgsController controller;
  final List<_SettingsPanel> panels;
  final String activePanelId;
  final int Function(_SettingsPanel panel) dirtyCountFor;
  final Future<void> Function(String panelId) onSelectPanel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Obx(() {
      controller.dirtyFieldKeys.length;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OasCard(
            enableGlass: true,
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                  child: Text(
                    I18n.argsSectionTocTitle.tr,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (final panel in panels) ...[
                  _TocEntryButton(
                    title: panel.title,
                    selected: panel.id == activePanelId,
                    dirtyCount: dirtyCountFor(panel),
                    onTap: () => onSelectPanel(panel.id),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          OasCard(
            enableGlass: true,
            padding: const EdgeInsets.all(10),
            child: Text(
              I18n.argsShortcutsTip.tr,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ),
        ],
      );
    });
  }
}

class _TocEntryButton extends StatelessWidget {
  const _TocEntryButton({
    required this.title,
    required this.selected,
    required this.dirtyCount,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final int dirtyCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? tokens.softAccent : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: selected
                ? Border(left: BorderSide(color: colors.primary, width: 2.5))
                : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: selected ? colors.primary : colors.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (dirtyCount > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.softAccent,
                    borderRadius: BorderRadius.circular(tokens.pillRadius),
                  ),
                  child: Text(
                    '$dirtyCount',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ArgsDraftBar extends StatelessWidget {
  const ArgsDraftBar({
    super.key,
    required this.scriptName,
    required this.taskName,
    this.onCancel,
  });

  final String scriptName;
  final String taskName;
  final Future<void> Function()? onCancel;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = Get.find<ArgsController>();
      final dirtyCount = controller.dirtyFieldKeys.length;
      final scopeCount = controller.scopeScriptCount.value;
      final pendingCount = dirtyCount * scopeCount;
      final colors = Theme.of(context).colorScheme;
      final tokens = context.oasTokens;
      final hasPending = dirtyCount > 0;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.only(top: 8),
        decoration: BoxDecoration(
          color: hasPending ? tokens.softAccent : tokens.cardBackground,
          borderRadius: BorderRadius.circular(tokens.cardRadius),
          border: Border.all(
            color: hasPending
                ? colors.primary.withValues(alpha: 0.45)
                : tokens.borderColor,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: hasPending
                          ? colors.primaryContainer
                          : colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${I18n.argsDraftDirty.tr}: $pendingCount',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: hasPending
                            ? colors.onPrimaryContainer
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (hasPending && PlatformUtils.isDesktop) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        I18n.argsSaveShortcutHint.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            TextButton(
              onPressed: () async {
                await controller.discardDraftChanges();
                await onCancel?.call();
              },
              child: Text(I18n.cancel.tr),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: controller.isSavingDraft.value || dirtyCount == 0
                  ? null
                  : () async {
                      final ret = await controller.saveDraftChanges();
                      if (ret) {
                        final localizedTaskName = taskName.tr;
                        final contextText = scriptName.isEmpty
                            ? localizedTaskName
                            : '$scriptName / $localizedTaskName';
                        Get.snackbar(I18n.settingSaved.tr, contextText);
                        return;
                      }
                      Get.snackbar(I18n.error.tr, I18n.argsValidationFailed.tr);
                    },
              icon: controller.isSavingDraft.value
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded, size: 18),
              label: Text(I18n.argsSaveChanges.tr),
            ),
          ],
        ).paddingSymmetric(horizontal: 14, vertical: 10),
      );
    });
  }
}
