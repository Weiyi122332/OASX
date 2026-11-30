import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/args/index.dart';
import 'package:oasx/modules/common/models/config_drag_payload.dart';
import 'package:oasx/modules/common/widgets/drag_copy_feedback.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/widgets/split_scroll_row.dart';
import 'package:oasx/modules/home/widgets/task_status_swipe_container.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

part 'task_status_row_parts.dart';

/// Describes one task row rendered inside the overview task list.
class TaskStatusViewData {
  const TaskStatusViewData({
    required this.rowId,
    required this.name,
    required this.type,
    this.timeText = '',
  });

  final String rowId;
  final String name;
  final TaskStatusType type;
  final String timeText;
}

/// Defines the three task states rendered in the overview tab.
enum TaskStatusType { running, pending, waiting }

/// Renders one swipe-to-disable task row for the overview tab.
class TaskStatusRow extends StatelessWidget {
  const TaskStatusRow({
    super.key,
    required this.controller,
    required this.sourceScriptName,
    required this.task,
    required this.canQuickSchedule,
    required this.quickScheduleLocked,
    required this.onSetNextRun,
    required this.onQuickRun,
    required this.onQuickWait,
    required this.onEditTask,
    required this.onDisableTask,
    required this.onDismissed,
    required this.dragEnabled,
    required this.swipeEnabled,
    required this.activeDragPayload,
    this.compactLayout = false,
  });

  final HomeDashboardController controller;
  final String sourceScriptName;
  final TaskStatusViewData task;
  final bool canQuickSchedule;
  final bool quickScheduleLocked;
  final Future<void> Function(String taskName, String nextRun) onSetNextRun;
  final Future<void> Function(String taskName) onQuickRun;
  final Future<void> Function(String taskName) onQuickWait;
  final Future<void> Function(String taskName) onEditTask;
  final Future<bool> Function(String taskName) onDisableTask;
  final ValueChanged<String> onDismissed;
  final bool dragEnabled;
  final bool swipeEnabled;
  final ConfigDragPayload? activeDragPayload;
  final bool compactLayout;
  static const double _actionExtent = 108;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    final rowBackground = _rowBackground(context);
    final barColor = _barColor(context);

    final swipeBackground = !compactLayout
        ? const SizedBox.expand()
        : DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.errorSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.block_rounded,
                      size: 18,
                      color: tokens.errorColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      I18n.compactDisableTask.tr,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: tokens.errorColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

    final Widget rowContent = compactLayout
        ? _buildCompactRow(context, rowBackground: rowBackground, barColor: barColor)
        : DecoratedBox(
            decoration: BoxDecoration(
              color: _foregroundColor(context, rowBackground),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: task.type == TaskStatusType.running
                    ? tokens.runningColor.withValues(alpha: 0.25)
                    : tokens.subtleBorderColor,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: SplitScrollRow(
                minHeight: 30,
                trailingExtent: _actionExtent,
                trailingBackgroundColor: rowBackground,
                trailing: _TaskActionBar(
                  onQuickRun: !quickScheduleLocked && canQuickSchedule
                      ? () => onQuickRun(task.name)
                      : null,
                  onQuickWait: !quickScheduleLocked && canQuickSchedule
                      ? () => onQuickWait(task.name)
                      : null,
                  onEditTask: () => onEditTask(task.name),
                ),
                leading: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 3.5,
                      height: 24,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(tokens.pillRadius),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _TaskMeta(
                      controller: controller,
                      sourceScriptName: sourceScriptName,
                      task: task,
                      onSetNextRun: onSetNextRun,
                      dragEnabled: dragEnabled,
                    ),
                  ],
                ),
              ),
            ),
          );

    return TaskStatusSwipeContainer(
      enabled: swipeEnabled,
      background: swipeBackground,
      onConfirmDismiss: () => onDisableTask(task.name),
      onDismissed: () => onDismissed(task.rowId),
      child: rowContent,
    );
  }

  Widget _buildCompactRow(
    BuildContext context, {
    required Color rowBackground,
    required Color barColor,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final canQuick = !quickScheduleLocked && canQuickSchedule;
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: _foregroundColor(context, rowBackground),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: task.type == TaskStatusType.running
                ? tokens.runningColor.withValues(alpha: 0.25)
                : tokens.subtleBorderColor,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => unawaited(onEditTask(task.name)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 3.5,
                    height: 28,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(tokens.pillRadius),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.name.tr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge,
                        ),
                        if (task.timeText.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => showOasDateTimePicker(
                              context,
                              value: task.timeText,
                              onConfirm: (v) =>
                                  unawaited(onSetNextRun(task.name, v)),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                task.timeText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CompactQuickButton(
                    key: ValueKey<String>('compact-task-run-${task.name}'),
                    icon: Icons.flash_on_rounded,
                    tooltip: I18n.homeQuickRun.tr,
                    color: tokens.warningColor,
                    onPressed: canQuick
                        ? () => unawaited(onQuickRun(task.name))
                        : null,
                  ),
                  const SizedBox(width: 6),
                  _CompactQuickButton(
                    key: ValueKey<String>('compact-task-wait-${task.name}'),
                    icon: Icons.pause_rounded,
                    tooltip: I18n.homeQuickWait.tr,
                    color: colors.onSurfaceVariant,
                    onPressed: canQuick
                        ? () => unawaited(onQuickWait(task.name))
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _barColor(BuildContext context) {
    final tokens = context.oasTokens;
    return switch (task.type) {
      TaskStatusType.running => tokens.runningColor,
      TaskStatusType.pending => tokens.warningColor,
      TaskStatusType.waiting => Theme.of(context).colorScheme.primary,
    };
  }

  Color _rowBackground(BuildContext context) {
    final tokens = context.oasTokens;
    return switch (task.type) {
      TaskStatusType.running => tokens.runningSoft.withValues(alpha: 0.55),
      TaskStatusType.pending => tokens.cardInnerBackground,
      TaskStatusType.waiting => tokens.cardInnerBackground,
    };
  }

  Color _foregroundColor(BuildContext context, Color fallback) {
    final isDraggingTask =
        activeDragPayload?.matchesTask(sourceScriptName, task.name) ?? false;
    if (!isDraggingTask) {
      return fallback;
    }
    return context.oasTokens.softAccent;
  }
}

class _CompactQuickButton extends StatelessWidget {
  const _CompactQuickButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: tokens.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: tokens.subtleBorderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Icon(
                icon,
                size: 20,
                color: onPressed == null
                    ? color.withValues(alpha: 0.38)
                    : color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
