import 'package:flutter/material.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/widgets/log_center_panel.dart';

/// 总览页右侧综合洞察与彩色实时日志主区（微工具条 + 折叠式双行洞察 + 终端日志）。
class WorkbenchSidebarPanel extends StatelessWidget {
  const WorkbenchSidebarPanel({
    super.key,
    required this.controller,
    required this.scriptName,
    this.onOpenStats,
    this.onOpenResources,
    this.onOpenTaskParams,
  });

  final HomeDashboardController controller;
  final String scriptName;
  final VoidCallback? onOpenStats;
  final VoidCallback? onOpenResources;
  final Future<void> Function(String taskName)? onOpenTaskParams;

  @override
  Widget build(BuildContext context) {
    return LogCenterPanel(
      scriptName: scriptName,
      splitCards: true,
      showInsightStrip: true,
      onOpenStats: onOpenStats,
      onOpenResources: onOpenResources,
      onOpenTaskParams: onOpenTaskParams,
    );
  }
}
