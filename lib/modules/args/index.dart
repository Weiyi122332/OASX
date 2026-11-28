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

import '../../translation/i18n_content.dart';

part 'widgets/group_view.dart';
part 'widgets/date_time_picker.dart';
part 'widgets/time_delta_picker.dart';
part 'widgets/time_picker.dart';
part 'widgets/argument_view.dart';
part 'widgets/argument_view_actions.dart';
part 'widgets/multi_enum_dropdown.dart';
part 'widgets/task_list_editor.dart';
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

class Args extends StatelessWidget {
  const Args({
    Key? key,
    this.scriptName,
    this.taskName,
    this.groupDraggable = true,
    this.stagingMode = false,
    this.lockImmediateScheduling = false,
    this.activeDragPayload,
    this.groupDragPayloadBuilder,
    this.onGroupDragStarted,
    this.onGroupDragEnded,
    this.setArgumentOverride,
    this.onCancel,
  }) : super(key: key);

  final String? scriptName;
  final String? taskName;
  final bool groupDraggable;
  final bool stagingMode;
  final bool lockImmediateScheduling;
  final ConfigDragPayload? activeDragPayload;
  final ConfigDragPayload Function(String groupName)? groupDragPayloadBuilder;
  final ValueChanged<ConfigDragPayload>? onGroupDragStarted;
  final VoidCallback? onGroupDragEnded;
  final SetArgumentCallback? setArgumentOverride;
  final Future<void> Function()? onCancel;

  @override
  Widget build(BuildContext context) {
    return GetX<ArgsController>(
      builder: (controller) {
        final selectedScript = (scriptName ?? Get.parameters['script'] ?? '')
            .trim();
        final selectedTask = (taskName ?? Get.parameters['task'] ?? '').trim();
        final groupNames = controller.groupsName.value;
        final panels = _settingsPanels(controller.groupsData.value, groupNames);
        final content = SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: ExpansionTileGroup(
            spaceBetweenItem: 10,
            children: panels.map((panel) {
              final singleGroup = panel.groups.length == 1
                  ? panel.groups.single.name
                  : null;
              return ExpansionTileItem(
                key: ValueKey<String>(
                  'args-group-$selectedScript-$selectedTask-${panel.id}',
                ),
                initiallyExpanded: true,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                title: Row(
                  children: [
                    if (groupDraggable && singleGroup != null)
                      _buildGroupDragHandle(
                        context,
                        selectedScript,
                        selectedTask,
                        singleGroup,
                      ),
                    Flexible(
                      child: Text(
                        panel.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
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
        if (!stagingMode) {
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
                onCancel: onCancel,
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
      if (groupDraggable && showGroupHandles)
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
    final setArgument = setArgumentOverride ?? controller.setArgument;
    final groupName = group.name;
    final groupsModel = controller.groupsData.value[groupName]!;
    final result = <Widget>[const Divider()];
    for (int i = 0; i < groupsModel.members.length; i++) {
      final member = groupsModel.members[i] as ArgumentModel;
      if (!group.names.contains(member.title)) {
        continue;
      }
      result.add(
        ArgumentView(
          key: ValueKey<String>(
            'args-$selectedScript-$selectedTask-$groupName-${member.title}',
          ),
          scriptName: scriptName,
          taskName: taskName,
          setArgument: setArgument,
          getGroupName: groupsModel.getGroupName,
          displayTitle: group.labels[member.title] == null
              ? null
              : _settingsText(group.labels[member.title], member.displayTitle),
          lockImmediateScheduling: lockImmediateScheduling,
          index: i,
        ),
      );
    }
    return result;
  }

  Widget _buildGroupDragHandle(
    BuildContext context,
    String selectedScript,
    String selectedTask,
    String groupName,
  ) {
    final payload = groupDragPayloadBuilder?.call(groupName);
    if (payload == null) {
      return const Icon(Icons.drag_indicator_outlined);
    }
    return Draggable<ConfigDragPayload>(
      data: payload,
      feedback: DragCopyFeedback(label: payload.displayLabel),
      onDragStarted: () => onGroupDragStarted?.call(payload),
      onDragCompleted: () => onGroupDragEnded?.call(),
      onDraggableCanceled: (_, __) => onGroupDragEnded?.call(),
      onDragEnd: (_) => onGroupDragEnded?.call(),
      child: const Icon(Icons.drag_indicator_outlined),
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
      final hasPending = dirtyCount > 0;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: hasPending
              ? colors.surfaceContainerHigh
              : colors.surfaceContainerLow,
          border: Border(
            top: BorderSide(
              color: hasPending
                  ? colors.primary.withValues(alpha: 0.35)
                  : colors.outlineVariant.withValues(alpha: 0.7),
            ),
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
