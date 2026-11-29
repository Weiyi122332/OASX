part of 'log_center_panel.dart';

/// Error log list and detail view.
class LogCenterErrorView extends StatelessWidget {
  /// Creates the error log view.
  const LogCenterErrorView({
    super.key,
    required this.controller,
    required this.listScrollController,
    required this.detailScrollController,
    required this.detailHorizontalScrollController,
    this.onOpenTaskParams,
  });

  /// Log browser controller.
  final ScriptLogBrowserController controller;

  /// Scroll controller for the error list.
  final ScrollController listScrollController;

  /// Scroll controller for the error detail.
  final ScrollController detailScrollController;

  /// Horizontal scroll controller for non-wrapped error detail text.
  final ScrollController detailHorizontalScrollController;

  /// Optional callback to jump directly to the failing task's parameter editor.
  final Future<void> Function(String taskName)? onOpenTaskParams;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isLoading = controller.errorListLoading.value;
      final errorMessage = controller.errorMessage.value;
      final errorItems = controller.errorItems.toList(growable: false);
      final detailVisible = controller.errorDetailVisible.value;
      final selectedErrorId = controller.selectedErrorId.value;
      final hasMore = controller.errorHasMore.value;

      if (isLoading && errorItems.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }
      if (errorMessage.isNotEmpty && errorItems.isEmpty) {
        return Center(child: Text(errorMessage));
      }
      if (errorItems.isEmpty) {
        return Center(child: Text(I18n.homeLogNoErrors.tr));
      }
      return LayoutBuilder(
        builder: (context, constraints) {
          final useSplitView = constraints.maxWidth >= 780;
          if (!useSplitView) {
            return detailVisible
                ? _buildDetail(context, embedded: false)
                : _buildList(
                    context,
                    errorItems: errorItems,
                    errorMessage: errorMessage,
                    selectedErrorId: selectedErrorId,
                    hasMore: hasMore,
                  );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 316,
                child: _buildList(
                  context,
                  errorItems: errorItems,
                  errorMessage: errorMessage,
                  selectedErrorId: selectedErrorId,
                  hasMore: hasMore,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _buildDetail(context, embedded: true)),
            ],
          );
        },
      );
    });
  }

  Widget _buildList(
    BuildContext context, {
    required List<ScriptErrorLogItem> errorItems,
    required String errorMessage,
    required String selectedErrorId,
    required bool hasMore,
  }) {
    final known = errorItems.where((item) => item.scriptName != null);
    final unknown = errorItems.where((item) => item.scriptName == null).toList();
    final entries = <ScriptErrorLogItem?>[
      ...known,
      if (unknown.isNotEmpty) null,
      ...unknown,
    ];
    return Column(
      children: [
        if (errorMessage.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              errorMessage,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Expanded(
          child: Scrollbar(
            controller: listScrollController,
            interactive: true,
            thumbVisibility: true,
            child: ListView.separated(
              controller: listScrollController,
              itemCount: entries.length,
              separatorBuilder: (context, index) {
                return const SizedBox(height: 8);
              },
              itemBuilder: (context, index) {
                final item = entries[index];
                if (item == null) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('归属未确认的旧日志（不计入当前配置）'),
                  );
                }
                return FutureBuilder<ErrorLogSummary>(
                  future: controller.errorSummary(item),
                  builder: (context, snapshot) {
                    final summary = snapshot.data;
                    final tokens = context.oasTokens;
                    final selected = selectedErrorId == item.id;
                    return OasCard(
                      padding: EdgeInsets.zero,
                      showShadow: false,
                      backgroundColor: selected
                          ? tokens.errorSoft.withValues(alpha: .42)
                          : tokens.cardInnerBackground,
                      borderColor: selected
                          ? tokens.errorColor.withValues(alpha: .55)
                          : tokens.errorColor.withValues(alpha: .24),
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          leading: Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: tokens.errorSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.error_outline_rounded,
                              color: tokens.errorColor,
                              size: 22,
                            ),
                          ),
                          title: Text(summary?.task.tr ?? '正在读取任务…'),
                          subtitle: Text(
                            '${_formatErrorTime(item)}\n配置：${item.scriptName ?? "未确认"}\n${summary?.type ?? "正在识别错误类型…"}',
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                          ),
                          onTap: () => controller.selectError(item.id),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
        if (hasMore) _buildLoadMore(context),
      ],
    );
  }

  Widget _buildLoadMore(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: () => controller.loadErrorList(),
        child: Text(I18n.homeLogLoadOlder.tr),
      ),
    );
  }

  Widget _buildDetail(BuildContext context, {required bool embedded}) {
    return LogCenterErrorDetailView(
      controller: controller,
      detailScrollController: detailScrollController,
      detailHorizontalScrollController: detailHorizontalScrollController,
      embeddedInSplitView: embedded,
      onOpenTaskParams: onOpenTaskParams,
    );
  }

  String _formatErrorTime(ScriptErrorLogItem item) {
    return controller.formatErrorTimestamp(item.timestampMs, item.time);
  }
}
