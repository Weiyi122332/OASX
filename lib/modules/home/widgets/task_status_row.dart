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
  static const double _actionExtent = 108;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    final rowBackground = _rowBackground(context);
    final barColor = _barColor(context);

    return TaskStatusSwipeContainer(
      enabled: swipeEnabled,
      onConfirmDismiss: () => onDisableTask(task.name),
      onDismissed: () => onDismissed(task.rowId),
      child: DecoratedBox(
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
