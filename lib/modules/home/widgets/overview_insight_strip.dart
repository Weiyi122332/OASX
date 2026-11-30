import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:oasx/api/api_client.dart';
import 'package:oasx/modules/home/controllers/statistics_controller.dart';
import 'package:oasx/modules/home/models/resource_inventory_models.dart';
import 'package:oasx/modules/home/models/script_statistics_models.dart';
import 'package:oasx/modules/home/widgets/statistics_formatters.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

typedef OverviewResourceLoader =
    Future<ResourceInventoryResponse> Function(String scriptName);

/// 总览页双行紧凑洞察浮卡：上行今日统计 4 项（实时 SSE）+ 下行账号资源 4 项。
class OverviewInsightStrip extends StatelessWidget {
  const OverviewInsightStrip({
    super.key,
    required this.scriptName,
    this.onOpenStats,
    this.onOpenResources,
    this.resourceLoader,
  });

  final String scriptName;
  final VoidCallback? onOpenStats;
  final VoidCallback? onOpenResources;
  final OverviewResourceLoader? resourceLoader;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    return OasCard(
      enableGlass: true,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TodayStatsMiniRow(onTap: onOpenStats),
          SizedBox(height: tokens.sectionGap - 2),
          ResourceSnapshotStrip(
            scriptName: scriptName,
            compactStrip: true,
            loader: resourceLoader,
            onTap: onOpenResources,
          ),
        ],
      ),
    );
  }
}

class _TodayStatsMiniRow extends StatelessWidget {
  const _TodayStatsMiniRow({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasStats = Get.isRegistered<HomeStatisticsController>();
    if (!hasStats) {
      return _buildStatsGrid(context, null, ScriptStatisticsConnectionState.idle);
    }
    final statsController = Get.find<HomeStatisticsController>();
    return Obx(() {
      return _buildStatsGrid(
        context,
        statsController.statistics.value,
        statsController.connectionState.value,
      );
    });
  }

  Widget _buildStatsGrid(
    BuildContext context,
    ScriptStatisticsDay? stats,
    ScriptStatisticsConnectionState connState,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;

    final taskDurationSeconds = stats?.totalTaskDurationSeconds ?? 0;
    final onlineSeconds = stats?.totalRuntimeSeconds ?? 0;
    final taskCount = stats?.taskCount ?? 0;
    final runCount = stats?.totalTaskRunCount ?? 0;
    final battleCount = stats?.totalBattleCount ?? 0;
    final avgBattleSec = _avgBattleDuration(stats);

    final sseBadge = switch (connState) {
      ScriptStatisticsConnectionState.connected => I18n.homeStatsConnected.tr,
      ScriptStatisticsConnectionState.reconnecting =>
        I18n.homeStatsReconnecting.tr,
      _ => stats?.dateKey ?? I18n.homeStatsToday.tr,
    };

    final sseColor = switch (connState) {
      ScriptStatisticsConnectionState.connected => tokens.runningColor,
      ScriptStatisticsConnectionState.reconnecting => tokens.warningColor,
      _ => tokens.stoppedColor,
    };

    final items = [
      (
        value: stats == null ? '—' : formatStatisticsDuration(taskDurationSeconds),
        label: I18n.homeStatsTaskTotalDuration.tr,
        sub: '',
        subTooltip: null as String?,
        cardTooltip: stats == null
            ? null
            : '${I18n.homeStatsOnlineDuration.tr}: ${formatStatisticsDuration(onlineSeconds)}',
        statusTooltip: sseBadge,
        statusColor: sseColor,
        dot: colors.primary,
        ratio: stats == null || taskDurationSeconds <= 0
            ? 0.0
            : (taskDurationSeconds / (2 * 3600)).clamp(0.08, 1.0),
      ),
      (
        value: stats == null ? '—' : '$taskCount',
        label: I18n.homeStatsSummaryRunTaskCount.tr,
        sub: '',
        subTooltip: null as String?,
        cardTooltip: null as String?,
        statusTooltip: null as String?,
        statusColor: null as Color?,
        dot: tokens.runningColor,
        ratio: stats == null ? 0.0 : (taskCount / 18).clamp(0.08, 1.0),
      ),
      (
        value: stats == null ? '—' : '$runCount',
        label: I18n.homeStatsRunCount.tr,
        sub: stats == null || runCount == 0
            ? '—'
            : formatStatisticsDuration(taskDurationSeconds / runCount),
        subTooltip: I18n.homeStatsAvgRunDuration.tr as String?,
        cardTooltip: null as String?,
        statusTooltip: null as String?,
        statusColor: null as Color?,
        dot: tokens.infoColor,
        ratio: stats == null ? 0.0 : (runCount / 40).clamp(0.08, 1.0),
      ),
      (
        value: stats == null ? '—' : '$battleCount',
        label: I18n.homeStatsSummaryTotalBattleCount.tr,
        sub: avgBattleSec > 0 ? '${avgBattleSec.toStringAsFixed(1)}s' : '—',
        subTooltip: I18n.homeStatsBattleAvgDuration.tr as String?,
        cardTooltip: null as String?,
        statusTooltip: null as String?,
        statusColor: null as Color?,
        dot: tokens.warningColor,
        ratio: stats == null ? 0.0 : (battleCount / 200).clamp(0.08, 1.0),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 440 ? 4 : 2;
        const spacing = 8.0;
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: itemWidth,
                child: _wrapTooltipIfNeeded(
                  message: item.cardTooltip,
                  child: Material(
                    color: tokens.cardInnerBackground,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: tokens.subtleBorderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: item.dot,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      item.value,
                                      maxLines: 1,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (item.statusTooltip != null &&
                                  item.statusColor != null) ...[
                                const SizedBox(width: 4),
                                Tooltip(
                                  message: item.statusTooltip!,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: item.statusColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ] else if (item.sub.isNotEmpty) ...[
                                const SizedBox(width: 4),
                                Flexible(
                                  flex: 0,
                                  child: _wrapTooltipIfNeeded(
                                    message: item.subTooltip == null
                                        ? null
                                        : '${item.subTooltip}: ${item.sub}',
                                    child: Text(
                                      item.sub,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            fontSize: 10.5,
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 11,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: item.ratio,
                              minHeight: 2.5,
                              backgroundColor: tokens.subtleBorderColor,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                item.dot,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              ),
          ],
        );
      },
    );
  }

  Widget _wrapTooltipIfNeeded({String? message, required Widget child}) {
    if (message == null || message.isEmpty) {
      return child;
    }
    return Tooltip(message: message, child: child);
  }

  double _avgBattleDuration(ScriptStatisticsDay? stats) {
    if (stats == null || stats.totalBattleCount <= 0) {
      return 0;
    }
    var weighted = 0.0;
    var count = 0;
    for (final task in stats.tasks.values) {
      if (task.battleCount > 0 && task.battleAvgDurationSeconds > 0) {
        weighted += task.battleAvgDurationSeconds * task.battleCount;
        count += task.battleCount;
      }
    }
    return count == 0 ? 0 : weighted / count;
  }
}

/// 账号 4 项资源快照条（总览 4 列紧凑横条 / 统计页 2x2 账本快照共享）。
class ResourceSnapshotStrip extends StatefulWidget {
  const ResourceSnapshotStrip({
    super.key,
    required this.scriptName,
    this.compactStrip = true,
    this.loader,
    this.onTap,
  });

  final String scriptName;
  final bool compactStrip;
  final OverviewResourceLoader? loader;
  final VoidCallback? onTap;

  @override
  State<ResourceSnapshotStrip> createState() => _ResourceSnapshotStripState();
}

class _ResourceSnapshotStripState extends State<ResourceSnapshotStrip> {
  ResourceInventoryResponse? _data;
  bool _loading = false;
  int _revision = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_load()),
    );
  }

  @override
  void didUpdateWidget(covariant ResourceSnapshotStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scriptName != widget.scriptName) {
      _revision++;
      _data = null;
      _loading = false;
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _revision++;
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final script = widget.scriptName.trim();
    if (_loading || script.isEmpty) {
      return;
    }
    final revision = ++_revision;
    if (mounted) {
      setState(() => _loading = true);
    }
    try {
      final response =
          await (widget.loader?.call(script) ??
              ApiClient().getResourceInventory(script));
      if (!mounted || revision != _revision) {
        return;
      }
      setState(() {
        _data = response;
      });
    } catch (_) {
      // 无后端或网络不可达时静默显示占位符号，保持界面可用。
    } finally {
      if (mounted && revision == _revision) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final snapshot = _data?.snapshot;
    final timeSub = _formatCapturedRelative(snapshot?.capturedAt);

    final items = <(String key, String label)>[
      ('stamina', I18n.resourceStamina.tr),
      ('jade', I18n.resourceJade.tr),
      ('coins', I18n.resourceCoins.tr),
      ('mystery_amulets', I18n.resourceAmulets.tr),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = widget.compactStrip
            ? (constraints.maxWidth >= 440 ? 4 : 2)
            : (constraints.maxWidth >= 260 ? 2 : 1);
        const spacing = 8.0;
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: itemWidth,
                child: _ResourceStripTile(
                  resourceKey: item.$1,
                  label: item.$2,
                  valueText: snapshot?.resources[item.$1]?.formatted ?? '—',
                  subText: timeSub,
                  tokens: tokens,
                  colors: colors,
                  theme: theme,
                  onTap: widget.onTap,
                ),
              ),
          ],
        );
      },
    );
  }

  String _formatCapturedRelative(DateTime? capturedAt) {
    if (capturedAt == null) {
      return I18n.resourceUnknown.tr;
    }
    final local = capturedAt.toUtc().add(const Duration(hours: 8));
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    final diff = now.difference(local);
    if (diff.inMinutes < 1) {
      return DateFormat('HH:mm').format(local);
    }
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours}h';
    }
    return DateFormat('MM-dd HH:mm').format(local);
  }
}

class _ResourceStripTile extends StatelessWidget {
  const _ResourceStripTile({
    required this.resourceKey,
    required this.label,
    required this.valueText,
    required this.subText,
    required this.tokens,
    required this.colors,
    required this.theme,
    this.onTap,
  });

  final String resourceKey;
  final String label;
  final String valueText;
  final String subText;
  final OasDesignTokens tokens;
  final ColorScheme colors;
  final ThemeData theme;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tokens.cardInnerBackground,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: tokens.subtleBorderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: tokens.cardBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: tokens.subtleBorderColor),
                ),
                child: Image.asset(
                  'assets/images/resources/$resourceKey.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.inventory_2_outlined,
                    size: 14,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          valueText,
                          maxLines: 1,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    Text(
                      '$label · $subText',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
