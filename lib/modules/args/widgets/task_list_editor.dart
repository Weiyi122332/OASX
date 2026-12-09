part of args;

/// 任务组的任务列表：一行一个任务，可以「新增任务」加进来、拖动改顺序、点 ✕ 删掉。
///
/// 服务端把这个字段标成 `task_list`（见 OAS 的 tasks/TaskGroup/config.py），
/// 和普通的多选下拉框（multi_enum）不同：这里的顺序就是任务组跑的顺序，
/// 所以要能拖。
class TaskListEditor extends StatelessWidget {
  const TaskListEditor({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.errorText,
    this.enabled = true,
    this.maxCount,
    this.optionLabel,
    this.semanticLabel,
    this.menuLoader,
    this.onOpenTask,
    this.canOpenTask,
  });

  final List<String> value;
  final List<String> options;
  final ValueChanged<List<String>> onChanged;
  final String? errorText;
  final bool enabled;
  final int? maxCount;
  final String Function(String)? optionLabel;
  final String? semanticLabel;
  final Future<Map<String, List<String>>> Function()? menuLoader;
  final ValueChanged<String>? onOpenTask;
  final bool Function(String task)? canOpenTask;

  bool get _isFull => maxCount != null && value.length >= maxCount!;

  String _displayTask(String task) => optionLabel?.call(task) ?? task.tr;

  /// 还没加进来的任务（已经加过的不再出现在可勾选项里）。
  List<String> get _remaining {
    final selected = value.toSet();
    return options
        .where((option) => !selected.contains(option))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        value.isEmpty ? _buildEmpty(context) : _buildList(context),
        const SizedBox(height: 6),
        _buildFooter(context),
        if (value.length > 1)
          Text(
            I18n.argsTaskListReorder.tr,
            style: Theme.of(context).textTheme.bodySmall,
          ).padding(top: 4),
        if (errorText != null && errorText!.isNotEmpty)
          Text(
            errorText!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ).padding(top: 4),
      ],
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        I18n.argsTaskListEmpty.tr,
        style: Theme.of(context).textTheme.bodySmall,
      ).paddingSymmetric(horizontal: 12, vertical: 12),
    );
  }

  Widget _buildList(BuildContext context) {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      padding: EdgeInsets.zero,
      itemCount: value.length,
      onReorder: _onReorder,
      itemBuilder: (context, index) => _buildRow(context, index),
    );
  }

  Widget _buildRow(BuildContext context, int index) {
    final task = value[index];
    final canOpen = onOpenTask != null && (canOpenTask?.call(task) ?? true);
    return Container(
      key: ValueKey<String>('task-list-$task'),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Tooltip(
            message: I18n.argsTaskListReorder.tr,
            child: enabled
                ? ReorderableDragStartListener(
                    index: index,
                    child: const Icon(
                      Icons.drag_indicator_outlined,
                    ).paddingSymmetric(horizontal: 6, vertical: 10),
                  )
                : const Icon(
                    Icons.drag_indicator_outlined,
                  ).paddingSymmetric(horizontal: 6, vertical: 10),
          ),
          Expanded(
            child: Text(
              '${index + 1}. ${_displayTask(task)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyLarge,
            ).paddingSymmetric(horizontal: 4),
          ),
          if (canOpen) ...[
            _buildOpenConfigButton(context, task),
            const SizedBox(width: 2),
          ],
          IconButton(
            tooltip: I18n.argsTaskListRemove.tr,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: enabled ? () => _onRemove(index) : null,
          ),
        ],
      ),
    );
  }

  Widget _buildOpenConfigButton(BuildContext context, String task) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    return Tooltip(
      message: '${I18n.argsTaskListOpenConfig.tr} · ${_displayTask(task)}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey<String>('task-list-config-$task'),
          onTap: () => onOpenTask!(task),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: tokens.cardBackground,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: tokens.subtleBorderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.tune_rounded, size: 14, color: colors.primary),
                const SizedBox(width: 4),
                Text(
                  I18n.setting.tr,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final remaining = _remaining;
    final canAdd = enabled && !_isFull && remaining.isNotEmpty;
    final counter = maxCount == null
        ? '${value.length}'
        : '${value.length}/$maxCount';
    final hint = _isFull && maxCount != null
        ? I18n.argsTaskListFullHint.tr
        : I18n.argsTaskListAdd.tr;
    return Row(
      children: [
        Expanded(
          child: WorkbenchPickerField(
            key: const ValueKey<String>('task-list-add-button'),
            text: '',
            hintText: hint,
            semanticLabel: semanticLabel ?? I18n.argsTaskListAdd.tr,
            leadingIcon: Icons.add_rounded,
            trailingIcon: Icons.grid_view_rounded,
            onPressed: canAdd ? () => _openPicker(context) : null,
          ),
        ),
        const SizedBox(width: 8),
        Text(counter, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  Future<void> _openPicker(BuildContext context) async {
    if (_isFull) {
      return;
    }
    final picked = await showTaskGroupPicker(
      context: context,
      existingTasks: value,
      options: options,
      optionLabel: optionLabel,
      maxCount: maxCount,
      menuLoader: menuLoader,
    );
    if (picked == null || picked.isEmpty) {
      return;
    }
    _onAddBatch(picked);
  }

  void _onAddBatch(List<String> added) {
    if (_isFull || added.isEmpty) {
      return;
    }
    final next = <String>[...value];
    final seen = next.toSet();
    final validSet = options.toSet();
    for (final task in added) {
      if (maxCount != null && next.length >= maxCount!) {
        break;
      }
      if (validSet.contains(task) && seen.add(task)) {
        next.add(task);
      }
    }
    if (next.length != value.length) {
      onChanged(next);
    }
  }

  void _onRemove(int index) {
    final next = <String>[...value]..removeAt(index);
    onChanged(next);
  }

  /// 拖动改顺序：往下拖时要减 1，这是 ReorderableListView 的老规矩。
  void _onReorder(int oldIndex, int newIndex) {
    if (!enabled) {
      return;
    }
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }
    if (oldIndex == newIndex) {
      return;
    }
    final next = <String>[...value];
    next.insert(newIndex, next.removeAt(oldIndex));
    onChanged(next);
  }
}
