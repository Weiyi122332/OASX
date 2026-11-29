import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/common/widgets/workbench_select.dart';
import 'package:oasx/modules/home/controllers/statistics_controller.dart';
import 'package:oasx/modules/home/models/script_statistics_models.dart';
import 'package:oasx/modules/home/widgets/overview_insight_strip.dart';
import 'package:oasx/modules/home/widgets/statistics_detail_section.dart';
import 'package:oasx/modules/home/widgets/statistics_formatters.dart';
import 'package:oasx/modules/home/widgets/statistics_history_chart.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

const _kStatisticsSummarySpacing = 8.0;
const _kStatisticsVisibleItems = 4;

/// Main statistics tab content for the active script.
class ScriptStatisticsPanel extends StatelessWidget {
  const ScriptStatisticsPanel({
    super.key,
    this.scriptName = '',
    this.onOpenResources,
  });

  final String scriptName;
  final VoidCallback? onOpenResources;

  HomeStatisticsController get controller =>
      Get.find<HomeStatisticsController>();

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    return Obx(() {
      final statistics = controller.statistics.value;
      final availableDates = controller.availableDateKeys.toList(
        growable: false,
      );
      if (statistics == null) {
        return _StatisticsPlaceholder(
          label: _placeholderLabel(),
          message: controller.lastErrorMessage.value,
          loading: _placeholderIsLoading(),
        );
      }
      final entries = controller.historyTaskEntries;
      final detailRuns = controller.selectedHistoryDetailRuns;
      final canSortByTime = controller.canSortByTime;

      return ListView(
        padding: const EdgeInsets.only(bottom: 8),
        children: [
          _HeaderSection(
            statistics: statistics,
            availableDateKeys: availableDates,
            controller: controller,
            canSortByTime: canSortByTime,
          ),
          SizedBox(height: tokens.sectionGap),
          _StatsMetricGrid(statistics: statistics),
          SizedBox(height: tokens.sectionGap),
          _ChartCard(
            controller: controller,
            entries: entries,
            detailRuns: detailRuns,
            scriptName: scriptName,
            onOpenResources: onOpenResources,
          ),
        ],
      );
    });
  }

  String _placeholderLabel() {
    if (controller.datesLoading.value || controller.statisticsLoading.value) {
      return I18n.homeStatsLoadingMessage.tr;
    }
    if (controller.availableDateKeys.isEmpty) {
      return controller.lastErrorMessage.value.isEmpty
          ? I18n.homeStatsHistoryDateEmpty.tr
          : I18n.error.tr;
    }
    if (controller.isTodaySelected) {
      return switch (controller.connectionState.value) {
        ScriptStatisticsConnectionState.connecting =>
          I18n.homeStatsLoadingMessage.tr,
        ScriptStatisticsConnectionState.reconnecting =>
          I18n.homeStatsReconnecting.tr,
        ScriptStatisticsConnectionState.error => I18n.homeStatsStreamError.tr,
        _ => I18n.homeStatsWaitingSnapshot.tr,
      };
    }
    return controller.lastErrorMessage.value.isEmpty
        ? I18n.homeStatsChartEmpty.tr
        : I18n.error.tr;
  }

  bool _placeholderIsLoading() {
    if (controller.datesLoading.value || controller.statisticsLoading.value) {
      return true;
    }
    return controller.isTodaySelected &&
        controller.connectionState.value !=
            ScriptStatisticsConnectionState.error &&
        controller.availableDateKeys.isNotEmpty;
  }
}

class _StatsMetricGrid extends StatelessWidget {
  const _StatsMetricGrid({required this.statistics});

  final ScriptStatisticsDay statistics;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = context.oasTokens;
    final items = [
      (
        label: I18n.homeStatsTaskTotalDuration.tr,
        value: formatStatisticsDuration(statistics.totalTaskDurationSeconds),
        sub:
            '${I18n.homeStatsOnlineDuration.tr} ${formatStatisticsDuration(statistics.totalRuntimeSeconds)}',
        subTooltip:
            '${I18n.homeStatsOnlineDuration.tr}: ${formatStatisticsDuration(statistics.totalRuntimeSeconds)}',
        icon: Icons.timer_outlined,
        color: colors.primary,
        softBg: tokens.softAccent,
      ),
      (
        label: I18n.homeStatsSummaryRunTaskCount.tr,
        value: '${statistics.taskCount}',
        sub: '',
        subTooltip: '',
        icon: Icons.task_alt_rounded,
        color: tokens.runningColor,
        softBg: tokens.runningSoft,
      ),
      (
        label: I18n.homeStatsRunCount.tr,
        value: '${statistics.totalTaskRunCount}',
        sub: '',
        subTooltip: '',
        icon: Icons.repeat_rounded,
        color: tokens.infoColor,
        softBg: tokens.infoSoft,
      ),
      (
        label: I18n.homeStatsSummaryTotalBattleCount.tr,
        value: '${statistics.totalBattleCount}',
        sub: '',
        subTooltip: '',
        icon: Icons.shield_outlined,
        color: tokens.warningColor,
        softBg: tokens.warningSoft,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680
            ? 4
            : constraints.maxWidth >= 360
            ? 2
            : 1;
        const spacing = 10.0;
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: cardWidth,
                child: OasCard(
                  enableGlass: true,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: item.softBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(item.icon, size: 15, color: item.color),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                item.value,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                          ),
                          if (item.sub.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Tooltip(
                                message: item.subTooltip,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Text(
                                    item.sub,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _HeaderSection extends StatelessWidget {
  const _HeaderSection({
    required this.statistics,
    required this.availableDateKeys,
    required this.controller,
    required this.canSortByTime,
  });

  final ScriptStatisticsDay statistics;
  final List<String> availableDateKeys;
  final HomeStatisticsController controller;
  final bool canSortByTime;

  @override
  Widget build(BuildContext context) {
    return OasCard(
      enableGlass: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HeaderTopRow(
            statistics: statistics,
            availableDateKeys: availableDateKeys,
            controller: controller,
          ),
          const SizedBox(height: 10),
          _HeaderFiltersRow(
            controller: controller,
            canSortByTime: canSortByTime,
          ),
        ],
      ),
    );
  }
}

class _HeaderTopRow extends StatelessWidget {
  const _HeaderTopRow({
    required this.statistics,
    required this.availableDateKeys,
    required this.controller,
  });

  final ScriptStatisticsDay statistics;
  final List<String> availableDateKeys;
  final HomeStatisticsController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: OasSectionHeader(
            title: I18n.homeStatsTab.tr,
            icon: Icons.bar_chart_rounded,
          ),
        ),
        _StatusIcon(controller: controller),
        const SizedBox(width: _kStatisticsSummarySpacing),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 185),
            child: _HistoryDateDropdown(
              values: availableDateKeys,
              selectedValue: controller.selectedDateKey.value,
              onChanged: controller.selectHistoryDate,
            ),
          ),
        ),
      ],
    );
  }
}

class _HeaderFiltersRow extends StatelessWidget {
  const _HeaderFiltersRow({
    required this.controller,
    required this.canSortByTime,
  });

  final HomeStatisticsController controller;
  final bool canSortByTime;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final metric = controller.historyMetric.value;
      final sortField = controller.historySortField.value;
      final descending = controller.historySortDescending.value;
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.clamp(0.0, 540.0).toDouble();
          final inline = width >= MediaQuery.textScalerOf(context).scale(310);
          const spacing = _kStatisticsSummarySpacing;
          final sortWidth = inline
              ? (width - 44 - 2 * spacing) * 0.42
              : (width - 44 - spacing).clamp(0.0, width).toDouble();
          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: inline ? width - sortWidth - 44 - 2 * spacing : width,
                child: _MetricDropdown(
                  value: metric,
                  onChanged: controller.selectHistoryMetric,
                ),
              ),
              SizedBox(
                width: sortWidth,
                child: _SortFieldDropdown(
                  value: sortField,
                  allowTime: canSortByTime,
                  onChanged: controller.selectHistorySortField,
                ),
              ),
              SizedBox.square(
                dimension: 44,
                child: IconButton.outlined(
                  tooltip: descending
                      ? I18n.homeStatsSortAscending.tr
                      : I18n.homeStatsSortDescending.tr,
                  onPressed: controller.toggleHistorySortDirection,
                  icon: Icon(
                    descending
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    size: 18,
                  ),
                ),
              ),
            ],
          );
        },
      );
    });
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.controller});

  final HomeStatisticsController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    final colors = Theme.of(context).colorScheme;
    Color tone;
    Color bg;
    if (controller.lastErrorMessage.value.isNotEmpty ||
        controller.connectionState.value ==
            ScriptStatisticsConnectionState.error) {
      tone = tokens.errorColor;
      bg = tokens.errorSoft;
    } else if (controller.isTodaySelected &&
        controller.connectionState.value ==
            ScriptStatisticsConnectionState.connected) {
      tone = tokens.runningColor;
      bg = tokens.runningSoft;
    } else {
      tone = colors.primary;
      bg = tokens.softAccent;
    }
    return Tooltip(
      message: _statusLabel(),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Icon(_statusIcon(), size: 17, color: tone),
      ),
    );
  }

  String _statusLabel() {
    if (controller.datesLoading.value || controller.statisticsLoading.value) {
      return I18n.homeStatsLoadingMessage.tr;
    }
    if (!controller.isTodaySelected) {
      return controller.lastErrorMessage.value.isEmpty
          ? ''
          : I18n.homeStatsStreamError.tr;
    }
    return switch (controller.connectionState.value) {
      ScriptStatisticsConnectionState.reconnecting =>
        I18n.homeStatsReconnecting.tr,
      ScriptStatisticsConnectionState.error => I18n.homeStatsStreamError.tr,
      _ => '',
    };
  }

  IconData _statusIcon() {
    if (controller.lastErrorMessage.value.isNotEmpty) {
      return Icons.error_outline_rounded;
    }
    if (controller.datesLoading.value || controller.statisticsLoading.value) {
      return Icons.hourglass_top_rounded;
    }
    if (!controller.isTodaySelected) {
      return Icons.cloud_done_outlined;
    }
    return switch (controller.connectionState.value) {
      ScriptStatisticsConnectionState.connected => Icons.wifi_tethering_rounded,
      ScriptStatisticsConnectionState.reconnecting => Icons.sync_rounded,
      ScriptStatisticsConnectionState.error => Icons.error_outline_rounded,
      _ => Icons.hourglass_top_rounded,
    };
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.controller,
    required this.entries,
    required this.detailRuns,
    required this.scriptName,
    this.onOpenResources,
  });

  final HomeStatisticsController controller;
  final List<MapEntry<String, ScriptTaskStatistics>> entries;
  final List<ScriptTaskRunRecord> detailRuns;
  final String scriptName;
  final VoidCallback? onOpenResources;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    return Obx(() {
      final loading = controller.historyChartLoading.value;
      final chartCard = OasCard(
        enableGlass: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OasSectionHeader(
              title: I18n.homeStatsHistoryChartTitle.tr,
              icon: Icons.insights_rounded,
            ),
            const SizedBox(height: 12),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(child: Text(I18n.homeStatsChartEmpty.tr)),
              )
            else ...[
              if (loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                ),
              Opacity(
                opacity: loading ? 0.32 : 1,
                child: IgnorePointer(
                  ignoring: loading,
                  child: ScriptStatisticsHistoryChart(
                    entries: entries,
                    metric: controller.historyMetric.value,
                    focusedTaskName: controller.selectedTaskName.value,
                    onSelectTask: controller.selectHistoryTask,
                    flashingTaskName: controller.latestUpdatedTaskName.value,
                    flashToken: controller.latestUpdatedTaskPulse.value,
                    highlightRealtimeTask: controller.isTodaySelected,
                  ),
                ),
              ),
            ],
          ],
        ),
      );

      final detailCard = OasCard(
        enableGlass: true,
        child: ScriptStatisticsDetailSection(
          taskName: controller.selectedTaskName.value,
          runs: detailRuns,
        ),
      );

      final resourceCard = scriptName.trim().isEmpty
          ? null
          : OasCard(
              enableGlass: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OasSectionHeader(
                    title: I18n.homeResourceSnapshotTitle.tr,
                    icon: Icons.inventory_2_outlined,
                    trailing: onOpenResources == null
                        ? null
                        : TextButton(
                            onPressed: onOpenResources,
                            child: Text(I18n.homeOpenFullResources.tr),
                          ),
                  ),
                  const SizedBox(height: 10),
                  ResourceSnapshotStrip(
                    scriptName: scriptName,
                    compactStrip: false,
                    onTap: onOpenResources,
                  ),
                ],
              ),
            );

      return LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                chartCard,
                SizedBox(height: tokens.sectionGap),
                detailCard,
                if (resourceCard != null) ...[
                  SizedBox(height: tokens.sectionGap),
                  resourceCard,
                ],
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 14, child: chartCard),
              SizedBox(width: tokens.sectionGap),
              Expanded(
                flex: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    detailCard,
                    if (resourceCard != null) ...[
                      SizedBox(height: tokens.sectionGap),
                      resourceCard,
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      );
    });
  }
}

class _MetricDropdown extends StatelessWidget {
  const _MetricDropdown({required this.value, required this.onChanged});

  final ScriptStatisticsChartMetric value;
  final ValueChanged<ScriptStatisticsChartMetric> onChanged;

  @override
  Widget build(BuildContext context) {
    return WorkbenchSelect<ScriptStatisticsChartMetric>(
      options: ScriptStatisticsChartMetric.values,
      value: value,
      optionLabel: _labelForMetric,
      visibleItems: _kStatisticsVisibleItems,
      onChanged: onChanged,
    );
  }

  String _labelForMetric(ScriptStatisticsChartMetric metric) {
    return switch (metric) {
      ScriptStatisticsChartMetric.totalDuration =>
        I18n.homeStatsTotalDuration.tr,
      ScriptStatisticsChartMetric.runCount => I18n.homeStatsMetricRunCount.tr,
      ScriptStatisticsChartMetric.battleCount =>
        I18n.homeStatsMetricBattleCount.tr,
      ScriptStatisticsChartMetric.battleAvgDuration =>
        I18n.homeStatsMetricBattleAvgDuration.tr,
      ScriptStatisticsChartMetric.avgRunDuration =>
        I18n.homeStatsMetricAvgRunDuration.tr,
    };
  }
}

class _SortFieldDropdown extends StatelessWidget {
  const _SortFieldDropdown({
    required this.value,
    required this.allowTime,
    required this.onChanged,
  });

  final ScriptStatisticsChartSortField value;
  final bool allowTime;
  final ValueChanged<ScriptStatisticsChartSortField> onChanged;

  @override
  Widget build(BuildContext context) {
    return WorkbenchSelect<ScriptStatisticsChartSortField>(
      options: [
        ScriptStatisticsChartSortField.data,
        if (allowTime) ScriptStatisticsChartSortField.time,
      ],
      value: allowTime ? value : ScriptStatisticsChartSortField.data,
      optionLabel: (field) => field == ScriptStatisticsChartSortField.data
          ? I18n.homeStatsSortByData.tr
          : I18n.homeStatsSortByTime.tr,
      visibleItems: _kStatisticsVisibleItems,
      onChanged: onChanged,
    );
  }
}

class _HistoryDateDropdown extends StatelessWidget {
  const _HistoryDateDropdown({
    required this.values,
    required this.selectedValue,
    required this.onChanged,
  });

  final List<String> values;
  final String selectedValue;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const SizedBox.shrink();
    return WorkbenchSelect<String>(
      options: values,
      value: values.contains(selectedValue) ? selectedValue : values.first,
      optionLabel: formatStatisticsDayLabel,
      semanticLabel: I18n.homeStatsSelectedDate.tr,
      visibleItems: _kStatisticsVisibleItems,
      onChanged: onChanged,
    );
  }
}

class _StatisticsPlaceholder extends StatelessWidget {
  const _StatisticsPlaceholder({
    required this.label,
    this.message = '',
    this.loading = false,
  });

  final String label;
  final String message;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: OasCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading) ...[
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 2.6),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                label,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              if (message.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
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
