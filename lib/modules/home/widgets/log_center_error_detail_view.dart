part of 'log_center_panel.dart';

/// Error report export and screenshots captured with the error.
class LogCenterErrorDetailView extends StatelessWidget {
  const LogCenterErrorDetailView({
    super.key,
    required this.controller,
    required this.detailScrollController,
    required this.detailHorizontalScrollController,
    this.embeddedInSplitView = false,
    this.onOpenTaskParams,
  });
  final ScriptLogBrowserController controller;
  final ScrollController detailScrollController;
  final ScrollController detailHorizontalScrollController;
  final bool embeddedInSplitView;
  final Future<void> Function(String taskName)? onOpenTaskParams;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    return Obx(() {
      final detail = controller.selectedErrorDetail.value;
      final detailLoading = controller.errorDetailLoading.value;
      final detailErrorMessage = controller.errorMessage.value;
      final selectedErrorTitle = controller.selectedErrorTitle.value;
      final includeTaskSettings = controller.includeErrorTaskSettings.value;
      final errorLogLines = controller.selectedErrorLogLines.toList(
        growable: false,
      );
      final summary = detail == null
          ? null
          : ErrorLogSummary.parse(
              detail.log.content,
              truncated: detail.log.truncated,
            );
      final exporting = controller.exportingErrorReport.value;
      final taskName = summary?.task.trim() ?? '';
      final canJumpTask =
          onOpenTaskParams != null &&
          taskName.isNotEmpty &&
          taskName != '未知任务';

      if (embeddedInSplitView && detail == null && !detailLoading) {
        return Center(
          child: OasCard(
            showShadow: false,
            backgroundColor: tokens.cardInnerBackground,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.bug_report_outlined,
                  size: 28,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(
                  I18n.homeSelectErrorPrompt.tr,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!embeddedInSplitView || detail != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  if (!embeddedInSplitView) ...[
                    IconButton.filledTonal(
                      tooltip: I18n.back.tr,
                      onPressed: controller.backToErrorList,
                      style: IconButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_back_rounded, size: 19),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      summary?.task.tr ?? selectedErrorTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (canJumpTask) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => onOpenTaskParams!(taskName),
                      icon: const Icon(Icons.tune_rounded, size: 15),
                      label: Text(I18n.homeErrorJumpTask.tr),
                    ),
                  ],
                ],
              ),
            ),
          Expanded(
            child: detail == null
                ? Center(
                    child: detailLoading
                        ? const CircularProgressIndicator()
                        : Text(
                            detailErrorMessage.isEmpty
                                ? '请选择错误日志'
                                : detailErrorMessage,
                          ),
                  )
                : Scrollbar(
                    controller: detailScrollController,
                    thumbVisibility: true,
                    child: ListView(
                      controller: detailScrollController,
                      padding: const EdgeInsets.only(right: 8, bottom: 16),
                      children: [
                        _ErrorDetailSection(
                          borderColor: colors.error.withValues(alpha: .22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    color: colors.error,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '错误摘要',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SelectableText(
                                summary!.type,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.error,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                controller.formatErrorTimestamp(
                                  detail.timestampMs,
                                  detail.time,
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '配置：${detail.scriptName ?? "归属未确认"}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _ErrorDetailSection(
                          borderColor: colors.primary.withValues(alpha: .2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.description_outlined,
                                    size: 20,
                                    color: colors.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '导出错误报告',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              CheckboxListTile(
                                dense: true,
                                visualDensity: VisualDensity.compact,
                                contentPadding: EdgeInsets.zero,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    tokens.controlRadius,
                                  ),
                                ),
                                title: Text(
                                  '任务详细设置',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  '报告中以表格展示最后报错任务的当前设置；无可用设置时留空。',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                value: includeTaskSettings,
                                onChanged: exporting
                                    ? null
                                    : (value) {
                                        controller
                                                .includeErrorTaskSettings
                                                .value =
                                            value ?? false;
                                      },
                              ),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 46),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: exporting
                                    ? null
                                    : controller.exportErrorReport,
                                icon: exporting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.file_download_outlined,
                                        size: 20,
                                      ),
                                label: Text(
                                  exporting
                                      ? '正在制作报告…'
                                      : '下载 Markdown 报告（图片和日志）',
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '仅点击下载后制作。截图内嵌，需使用支持 data URI 的 Markdown 阅读器；设置为导出时的保存值，并非历史快照。',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (detail.log.truncated)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              '日志超过接口上限（1 MiB），报告仅包含返回的日志部分。',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.error,
                              ),
                            ),
                          ),
                        _ErrorDetailSection(
                          borderColor: colors.outlineVariant,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.image_outlined,
                                    size: 20,
                                    color: colors.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '错误截图',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${detail.images.length} 张',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (detail.images.isEmpty)
                                const Text('该错误没有保存截图。')
                              else
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final twoCols = constraints.maxWidth >= 520;
                                    if (!twoCols) {
                                      return Column(
                                        children: [
                                          for (final image in detail.images) ...[
                                            LogCenterErrorImageCard(
                                              key: ValueKey(
                                                '${detail.id}/${image.name}',
                                              ),
                                              controller: controller,
                                              detail: detail,
                                              image: image,
                                            ),
                                            const SizedBox(height: 10),
                                          ],
                                        ],
                                      );
                                    }
                                    const spacing = 10.0;
                                    final itemWidth =
                                        (constraints.maxWidth - spacing) / 2;
                                    return Wrap(
                                      spacing: spacing,
                                      runSpacing: spacing,
                                      children: [
                                        for (final image in detail.images)
                                          SizedBox(
                                            width: itemWidth,
                                            child: LogCenterErrorImageCard(
                                              key: ValueKey(
                                                '${detail.id}/${image.name}',
                                              ),
                                              controller: controller,
                                              detail: detail,
                                              image: image,
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                        if (errorLogLines.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _ErrorDetailSection(
                            borderColor: tokens.subtleBorderColor,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.terminal_rounded,
                                      size: 18,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      I18n.log.tr,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.terminalBackground,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: tokens.subtleBorderColor,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (final line
                                          in errorLogLines.skip(
                                            errorLogLines.length > 40
                                                ? errorLogLines.length - 40
                                                : 0,
                                          ))
                                        LogCenterLogText(
                                          line: line,
                                          maxLines: null,
                                          overflow: TextOverflow.clip,
                                          softWrap: true,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      );
    });
  }
}

class _ErrorDetailSection extends StatelessWidget {
  const _ErrorDetailSection({required this.child, required this.borderColor});
  final Widget child;
  final Color borderColor;

  @override
  Widget build(BuildContext context) => OasCard(
    padding: const EdgeInsets.all(14),
    showShadow: false,
    borderColor: borderColor,
    backgroundColor: context.oasTokens.cardInnerBackground,
    child: child,
  );
}
