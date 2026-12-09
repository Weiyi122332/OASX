import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/args/index.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/modules/home/widgets/task_json_transfer_actions.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

class TaskParameterPanel extends StatefulWidget {
  const TaskParameterPanel({
    super.key,
    required this.controller,
    required this.scriptModel,
    required this.onBack,
  });

  final HomeDashboardController controller;
  final ScriptModel scriptModel;
  final Future<void> Function() onBack;

  @override
  State<TaskParameterPanel> createState() => _TaskParameterPanelState();
}

class _TaskParameterPanelState extends State<TaskParameterPanel> {
  Future<void>? _loadFuture;
  String _loadKey = '';
  String _loadScopeKey = '';
  String _scriptName = '';
  String _taskName = '';
  int _reloadSerial = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureLoad();
  }

  @override
  void didUpdateWidget(covariant TaskParameterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureLoad();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;

    return Obx(() {
      _ensureLoad();
      final dragPayload = widget.controller.activeDragPayload.value;
      final canDragGroups = widget.controller.canUseDesktopDragCopy;
      if (_taskName.isEmpty) {
        return const SizedBox.shrink();
      }
      final future = _loadFuture;
      if (future == null) {
        return const SizedBox.shrink();
      }
      final canQuickRun =
          _taskName != I18n.script &&
          _taskName != I18n.globalGame &&
          widget.controller.canQuickScheduleTask(
            widget.scriptModel,
            _taskName,
          );

      final linked = widget.controller.isLinkModeEnabled.value;
      final linkedCount = widget.controller.validLinkedScripts.length;
      final parentHistory = widget.controller.taskParameterHistory;
      final breadcrumb = [
        I18n.homeTasksTab.tr,
        ...parentHistory.map((item) => item.tr),
        _taskName.tr,
      ].join(' / ');
      final backTooltip = parentHistory.isEmpty
          ? I18n.back.tr
          : '${I18n.back.tr} · ${parentHistory.last.tr}';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OasCard(
            enableGlass: true,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            margin: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                IconButton(
                  tooltip: backTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed: () async {
                    await widget.onBack();
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        breadcrumb,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _taskName.tr,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_scriptName.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            OasStatusBadge(
                              label: _scriptName,
                              tone: OasBadgeTone.primary,
                              compact: true,
                            ),
                          ],
                          if (linked && linkedCount > 1) ...[
                            const SizedBox(width: 6),
                            OasStatusBadge(
                              label: I18n.selectedCount.trParams({
                                'count': '$linkedCount',
                              }),
                              tone: OasBadgeTone.running,
                              compact: true,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (canQuickRun) ...[
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await widget.controller.quickScheduleTask(
                        scriptName: _scriptName,
                        taskName: _taskName,
                        runNow: true,
                      );
                      if (ok) {
                        Get.snackbar(I18n.success.tr, _taskName.tr);
                      }
                    },
                    icon: const Icon(Icons.flash_on_rounded, size: 15),
                    label: Text(I18n.homeQuickRun.tr),
                  ),
                  const SizedBox(width: 6),
                ],
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.cardInnerBackground,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: tokens.subtleBorderColor),
                  ),
                  child: TaskJsonTransferActions(
                    configName: _scriptName,
                    taskName: _taskName,
                    onImported: _reloadCurrentTask,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<void>(
              key: ValueKey(_loadKey),
              future: future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: OasCard(
                      enableGlass: true,
                      child: Text('${I18n.error.tr}: ${snapshot.error}'),
                    ),
                  );
                }
                return Args(
                  key: ValueKey<String>('args-$_loadKey'),
                  scriptName: _scriptName,
                  taskName: _taskName,
                  groupDraggable: canDragGroups,
                  stagingMode: true,
                  showSectionToc: true,
                  activeDragPayload: dragPayload,
                  groupDragPayloadBuilder: canDragGroups
                      ? (groupName) => widget.controller.buildGroupDragPayload(
                          sourceConfig: _scriptName,
                          taskName: _taskName,
                          groupName: groupName,
                        )
                      : null,
                  onGroupDragStarted: widget.controller.startConfigDrag,
                  onGroupDragEnded: widget.controller.clearConfigDrag,
                  onOpenSubtask: (targetTask) =>
                      _handleOpenSubtask(context, targetTask),
                  onCancel: () async {
                    await widget.controller.closeTaskParameters();
                  },
                );
              },
            ),
          ),
        ],
      );
    });
  }

  void _ensureLoad() {
    final nextTask = widget.controller.activeTaskName.value.trim();
    final nextScript = widget.scriptModel.name.trim();
    final nextScope = widget.controller.linkedScopeScriptsFor(nextScript);
    final argsController = Get.find<ArgsController>();
    final nextScopeKey = '$nextScript/$nextTask';
    if (nextTask.isEmpty || nextScopeKey == _loadScopeKey) {
      if (nextTask.isEmpty) {
        _loadKey = '';
        _loadScopeKey = '';
        _loadFuture = null;
        _scriptName = '';
        _taskName = '';
        argsController.updateScopeScripts(const []);
      } else {
        argsController.updateScopeScripts(nextScope, config: nextScript);
      }
      return;
    }
    _startLoad(nextScript, nextTask, nextScope);
  }

  Future<void> _reloadCurrentTask() async {
    final script = _scriptName.trim();
    final task = _taskName.trim();
    if (script.isEmpty || task.isEmpty) {
      return;
    }
    _reloadSerial++;
    final scope = widget.controller.linkedScopeScriptsFor(script);
    setState(() {
      _startLoad(script, task, scope, force: true);
    });
    await _loadFuture;
  }

  void _startLoad(
    String script,
    String task,
    List<String> scope, {
    bool force = false,
  }) {
    _scriptName = script;
    _taskName = task;
    _loadScopeKey = '$script/$task';
    if (force) {
      _loadKey = '$_loadScopeKey/$_reloadSerial';
    } else {
      _loadKey = _loadScopeKey;
    }
    final argsController = Get.find<ArgsController>();
    _loadFuture = argsController.loadGroups(
      config: _scriptName,
      task: _taskName,
      stagingMode: true,
      scopeScripts: scope,
      saveArgumentOverride: (config, task, group, argument, type, value) {
        return widget.controller.applyLinkedSetArgument(
          config: config,
          task: task,
          group: group,
          argument: argument,
          type: type,
          value: value,
        );
      },
    );
  }

  Future<void> _handleOpenSubtask(
    BuildContext context,
    String targetTask,
  ) async {
    final normalized = targetTask.trim();
    if (normalized.isEmpty || normalized == _taskName) {
      return;
    }
    final argsController = Get.find<ArgsController>();
    if (!argsController.isDraftMode.value || !argsController.hasDraftChanges) {
      widget.controller.openChildTaskParameters(normalized);
      return;
    }
    final decision = await showDialog<_SubtaskJumpDecision>(
      context: context,
      builder: (dialogContext) => OasDialog(
        title: I18n.argsTaskListOpenConfig.tr,
        icon: Icons.warning_amber_rounded,
        width: 420,
        content: Text(I18n.argsUnsavedJumpPrompt.tr),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_SubtaskJumpDecision.cancel),
            child: Text(I18n.cancel.tr),
          ),
          OutlinedButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_SubtaskJumpDecision.discard),
            child: Text(I18n.argsDiscardAndContinue.tr),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_SubtaskJumpDecision.save),
            child: Text(I18n.argsSaveAndContinue.tr),
          ),
        ],
      ),
    );
    switch (decision) {
      case null || _SubtaskJumpDecision.cancel:
        return;
      case _SubtaskJumpDecision.discard:
        await argsController.discardDraftChanges();
        widget.controller.openChildTaskParameters(normalized);
        return;
      case _SubtaskJumpDecision.save:
        final saved = await argsController.saveDraftChanges();
        if (!saved) {
          Get.snackbar(I18n.error.tr, I18n.argsValidationFailed.tr);
          return;
        }
        widget.controller.openChildTaskParameters(normalized);
        return;
    }
  }
}

enum _SubtaskJumpDecision { cancel, discard, save }
