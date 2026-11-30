import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/common/widgets/compact_layout_scope.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/widgets/task_status_row.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

/// 总览页任务队列分组卡片（运行中 / 队列中 / 等待中）。
class TaskStatusPanel extends StatefulWidget {
  const TaskStatusPanel({
    super.key,
    required this.controller,
    required this.scriptModel,
    required this.canQuickScheduleTask,
    required this.onSetNextRun,
    required this.onQuickRun,
    required this.onQuickWait,
    required this.onEditTask,
  });

  final HomeDashboardController controller;
  final ScriptModel scriptModel;
  final bool Function(String taskName) canQuickScheduleTask;
  final Future<void> Function(String taskName, String nextRun) onSetNextRun;
  final Future<void> Function(String taskName) onQuickRun;
  final Future<void> Function(String taskName) onQuickWait;
  final Future<void> Function(String taskName) onEditTask;

  @override
  State<TaskStatusPanel> createState() => _TaskStatusPanelState();
}

enum _QueueFilterMode { all, pending, waiting }

class _TaskStatusPanelState extends State<TaskStatusPanel> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Set<String> _hiddenTaskIds = <String>{};
  String _searchQuery = '';
  _QueueFilterMode _filterMode = _QueueFilterMode.all;

  @override
  void didUpdateWidget(covariant TaskStatusPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scriptModel.name == widget.scriptModel.name) {
      return;
    }
    _clearSearchState();
    _scrollTaskListToTop();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = 8.0;
    final scope = CompactLayoutScope.of(context);
    final compact = scope?.compact ?? false;
    final onRefresh = compact ? scope?.onRefresh : null;
    return Obx(() {
      final dragPayload = widget.controller.activeDragPayload.value;
      final quickScheduleLocked = widget.controller.isBulkQuickScheduling;
      final rawTasks = _collectTasks(widget.scriptModel);
      _pruneHiddenTaskIds(rawTasks);
      final visibleTasks = rawTasks
          .where((task) => !_hiddenTaskIds.contains(task.rowId))
          .where(_matchesTaskQuery)
          .where(_matchesFilterMode)
          .toList();

      final runningTasks = visibleTasks
          .where((t) => t.type == TaskStatusType.running)
          .toList();
      final pendingTasks = visibleTasks
          .where((t) => t.type == TaskStatusType.pending)
          .toList();
      final waitingTasks = visibleTasks
          .where((t) => t.type == TaskStatusType.waiting)
          .toList();
      final showRunningCard = runningTasks.isNotEmpty;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFilterHeader(),
          const SizedBox(height: gap),
          if (showRunningCard) ...[
            _RunningTaskCard(
              tasks: runningTasks,
              emptyText: I18n.homeNoTask.tr,
              buildRow: (task) => _buildRow(
                task,
                compact: compact,
                quickScheduleLocked: quickScheduleLocked,
                dragPayload: dragPayload,
              ),
            ),
            const SizedBox(height: gap),
          ],
          Expanded(
            child: _UnifiedQueueCard(
              pendingTasks: pendingTasks,
              waitingTasks: waitingTasks,
              scrollController: _scrollController,
              emptyText: visibleTasks.isEmpty && _searchQuery.isNotEmpty
                  ? I18n.taskNotFound.tr
                  : I18n.homeNoTask.tr,
              dragEnabled: widget.controller.canUseDesktopDragCopy,
              onRefresh: onRefresh,
              buildRow: (task) => _buildRow(
                task,
                compact: compact,
                quickScheduleLocked: quickScheduleLocked,
                dragPayload: dragPayload,
              ),
            ),
          ),
        ],
      );
    });
  }

  bool _matchesFilterMode(TaskStatusViewData task) {
    return switch (_filterMode) {
      _QueueFilterMode.all => true,
      _QueueFilterMode.pending => task.type == TaskStatusType.pending,
      _QueueFilterMode.waiting => task.type == TaskStatusType.waiting,
    };
  }

  Widget _buildRow(
    TaskStatusViewData task, {
    required bool compact,
    required bool quickScheduleLocked,
    required dynamic dragPayload,
  }) {
    return TaskStatusRow(
      key: ValueKey(task.rowId),
      controller: widget.controller,
      sourceScriptName: widget.scriptModel.name,
      task: task,
      canQuickSchedule: widget.canQuickScheduleTask(task.name),
      quickScheduleLocked: quickScheduleLocked,
      onSetNextRun: widget.onSetNextRun,
      onQuickRun: widget.onQuickRun,
      onQuickWait: widget.onQuickWait,
      onEditTask: widget.onEditTask,
      onDisableTask: _disableTask,
      onDismissed: _markTaskHidden,
      dragEnabled: widget.controller.canUseDesktopDragCopy,
      swipeEnabled: !_isSwipeDisabled(task),
      activeDragPayload: dragPayload,
      compactLayout: compact,
    );
  }

  Widget _buildFilterHeader() {
    final tokens = context.oasTokens;
    return OasCard(
      enableGlass: true,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              style: Theme.of(context).textTheme.bodySmall,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 7,
                ),
                fillColor: tokens.cardInnerBackground,
                prefixIcon: const Icon(Icons.search_rounded, size: 16),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 30,
                  minHeight: 30,
                ),
                hintText: I18n.taskSearchHint.tr,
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
              onChanged: (value) => setState(() {
                _searchQuery = value.trim().toLowerCase();
              }),
            ),
          ),
          const SizedBox(width: 6),
          _QueueFilterChip(
            label: I18n.homeQueueFilterAll.tr,
            selected: _filterMode == _QueueFilterMode.all,
            onTap: () => setState(() => _filterMode = _QueueFilterMode.all),
          ),
          const SizedBox(width: 2),
          _QueueFilterChip(
            label: I18n.homeQueueFilterPending.tr,
            selected: _filterMode == _QueueFilterMode.pending,
            onTap: () =>
                setState(() => _filterMode = _QueueFilterMode.pending),
          ),
          const SizedBox(width: 2),
          _QueueFilterChip(
            label: I18n.homeQueueFilterWaiting.tr,
            selected: _filterMode == _QueueFilterMode.waiting,
            onTap: () =>
                setState(() => _filterMode = _QueueFilterMode.waiting),
          ),
        ],
      ),
    );
  }

  List<TaskStatusViewData> _collectTasks(ScriptModel model) {
    final tasks = <TaskStatusViewData>[];
    final runningName = model.runningTask.value.taskName.value.trim();
    if (runningName.isNotEmpty) {
      tasks.add(
        TaskStatusViewData(
          rowId: 'running::$runningName',
          name: runningName,
          type: TaskStatusType.running,
        ),
      );
    }
    for (final entry in model.pendingTaskList.indexed) {
      final name = entry.$2.taskName.value.trim();
      if (name.isEmpty) {
        continue;
      }
      final timeText = entry.$2.nextRun.value.trim();
      tasks.add(
        TaskStatusViewData(
          rowId: 'pending::${entry.$1}::$name::$timeText',
          name: name,
          type: TaskStatusType.pending,
          timeText: timeText,
        ),
      );
    }
    for (final entry in model.waitingTaskList.indexed) {
      final name = entry.$2.taskName.value.trim();
      if (name.isEmpty) {
        continue;
      }
      final timeText = entry.$2.nextRun.value.trim();
      tasks.add(
        TaskStatusViewData(
          rowId: 'waiting::${entry.$1}::$name::$timeText',
          name: name,
          type: TaskStatusType.waiting,
          timeText: timeText,
        ),
      );
    }
    return tasks;
  }

  bool _matchesTaskQuery(TaskStatusViewData task) {
    if (_searchQuery.isEmpty) {
      return true;
    }
    final localized = task.name.tr.toLowerCase();
    final original = task.name.toLowerCase();
    return localized.contains(_searchQuery) || original.contains(_searchQuery);
  }

  Future<bool> _disableTask(String taskName) {
    return widget.controller.toggleTaskEnabled(
      scriptName: widget.scriptModel.name,
      taskName: taskName,
      enable: false,
    );
  }

  bool _isSwipeDisabled(TaskStatusViewData task) {
    return widget.scriptModel.state.value == ScriptState.running &&
        task.type == TaskStatusType.running;
  }

  void _markTaskHidden(String rowId) {
    setState(() {
      _hiddenTaskIds.add(rowId);
    });
  }

  void _clearSearchState() {
    _hiddenTaskIds.clear();
    _searchController.clear();
    _searchQuery = '';
  }

  void _scrollTaskListToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      _scrollController.jumpTo(0);
    });
  }

  void _pruneHiddenTaskIds(List<TaskStatusViewData> tasks) {
    final activeIds = tasks.map((task) => task.rowId).toSet();
    final staleIds = _hiddenTaskIds
        .where((rowId) => !activeIds.contains(rowId))
        .toList();
    if (staleIds.isEmpty) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || staleIds.isEmpty) {
        return;
      }
      setState(() {
        _hiddenTaskIds.removeAll(staleIds);
      });
    });
  }
}

class _QueueFilterChip extends StatelessWidget {
  const _QueueFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = context.oasTokens;
    return Material(
      color: selected ? tokens.softAccent : Colors.transparent,
      borderRadius: BorderRadius.circular(7),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: selected ? colors.primary : colors.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _RunningTaskCard extends StatelessWidget {
  const _RunningTaskCard({
    required this.tasks,
    required this.emptyText,
    required this.buildRow,
  });

  final List<TaskStatusViewData> tasks;
  final String emptyText;
  final Widget Function(TaskStatusViewData task) buildRow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    return OasCard(
      enableGlass: true,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '${I18n.homeRunningTask.tr} (${tasks.length})',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (tasks.isNotEmpty)
                Text(
                  I18n.trayRunningConfigs.tr,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.runningColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (tasks.isEmpty)
            Text(
              emptyText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            )
          else
            for (final task in tasks) buildRow(task),
        ],
      ),
    );
  }
}

class _UnifiedQueueCard extends StatelessWidget {
  const _UnifiedQueueCard({
    required this.pendingTasks,
    required this.waitingTasks,
    required this.scrollController,
    required this.emptyText,
    required this.dragEnabled,
    required this.buildRow,
    this.onRefresh,
  });

  final List<TaskStatusViewData> pendingTasks;
  final List<TaskStatusViewData> waitingTasks;
  final ScrollController scrollController;
  final String emptyText;
  final bool dragEnabled;
  final Widget Function(TaskStatusViewData task) buildRow;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final hasAny = pendingTasks.isNotEmpty || waitingTasks.isNotEmpty;
    final showSectionHeaders =
        pendingTasks.isNotEmpty && waitingTasks.isNotEmpty;
    final summaryParts = <String>[
      if (pendingTasks.isNotEmpty) '${I18n.pending.tr} ${pendingTasks.length}',
      if (waitingTasks.isNotEmpty) '${I18n.waiting.tr} ${waitingTasks.length}',
    ];

    final listView = ListView(
      key: const PageStorageKey<String>('home-task-status-list'),
      controller: scrollController,
      physics: onRefresh != null ? const AlwaysScrollableScrollPhysics() : null,
      padding: EdgeInsets.zero,
      children: [
        if (pendingTasks.isNotEmpty) ...[
          if (showSectionHeaders) ...[
            _QueueSubsectionLabel(
              label: I18n.homePendingTask.tr,
              count: pendingTasks.length,
              color: tokens.warningColor,
            ),
            const SizedBox(height: 4),
          ],
          for (final (index, task) in pendingTasks.indexed) ...[
            if (index > 0) const SizedBox(height: 5),
            buildRow(task),
          ],
        ],
        if (waitingTasks.isNotEmpty) ...[
          if (pendingTasks.isNotEmpty)
            SizedBox(height: showSectionHeaders ? 10 : 6),
          if (showSectionHeaders) ...[
            _QueueSubsectionLabel(
              label: I18n.homeWaitingTask.tr,
              count: waitingTasks.length,
              color: colors.primary,
            ),
            const SizedBox(height: 4),
          ],
          for (final (index, task) in waitingTasks.indexed) ...[
            if (index > 0) const SizedBox(height: 5),
            buildRow(task),
          ],
        ],
      ],
    );

    final Widget bodyContent;
    if (onRefresh != null) {
      bodyContent = hasAny
          ? RefreshIndicator(onRefresh: onRefresh!, child: listView)
          : LayoutBuilder(
              builder: (context, constraints) => RefreshIndicator(
                onRefresh: onRefresh!,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: constraints.maxHeight,
                    child: _QueueEmptyState(text: emptyText),
                  ),
                ),
              ),
            );
    } else {
      bodyContent = hasAny ? listView : _QueueEmptyState(text: emptyText);
    }

    return OasCard(
      enableGlass: true,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                I18n.homeTasksTab.tr,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                summaryParts.isEmpty ? '0' : summaryParts.join(' · '),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(child: bodyContent),
          const SizedBox(height: 8),
          Divider(height: 1, color: tokens.subtleBorderColor),
          const SizedBox(height: 6),
          Text(
            dragEnabled
                ? I18n.homeQueueDragHint.tr
                : I18n.homeQueueSwipeHint.tr,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueEmptyState extends StatelessWidget {
  const _QueueEmptyState({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 28,
            color: colors.onSurfaceVariant.withValues(alpha: .45),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueSubsectionLabel extends StatelessWidget {
  const _QueueSubsectionLabel({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          '$count',
          style: theme.textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
