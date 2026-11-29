import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/api/api_client.dart';
import 'package:oasx/modules/home/widgets/overview_insight_strip.dart';
import 'package:oasx/modules/log/log_browser_models.dart';
import 'package:oasx/modules/log/models/error_report.dart';
import 'package:oasx/modules/log/script_log_browser_controller.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

part 'log_center_copy_dialog.dart';
part 'log_center_error_view.dart';
part 'log_center_error_detail_view.dart';
part 'log_center_error_image_card.dart';
part 'log_center_info_view.dart';
part 'log_center_log_text.dart';
part 'log_center_log_text_span_builder.dart';
part 'log_center_toolbar.dart';
part 'log_center_panel_scroll.dart';

/// Script log center backed by the `/logs` browser API.
class LogCenterPanel extends StatefulWidget {
  /// Creates one script log center.
  const LogCenterPanel({
    super.key,
    required this.scriptName,
    this.splitCards = false,
    this.showInsightStrip = false,
    this.onOpenStats,
    this.onOpenResources,
    this.onOpenTaskParams,
  });

  /// Active script name.
  final String scriptName;

  /// Whether toolbar, overview strip and log body render as separate floating cards.
  final bool splitCards;

  /// Whether the compact today stats + resource snapshot strip is shown above info logs.
  final bool showInsightStrip;

  final VoidCallback? onOpenStats;
  final VoidCallback? onOpenResources;
  final Future<void> Function(String taskName)? onOpenTaskParams;

  @override
  State<LogCenterPanel> createState() => _LogCenterPanelState();
}

class _LogCenterPanelState extends State<LogCenterPanel> {
  static const double _bottomThreshold = 80;
  static const int _prefetchRemainingLines = 50;
  static const double _estimatedLineExtent = 22;

  final Object _viewportOwner = Object();
  ScriptLogBrowserController? _controller;
  ScrollController? _scrollController;
  ScrollController? _horizontalScrollController;
  ScrollController? _errorListScrollController;
  ScrollController? _errorDetailScrollController;
  ScrollController? _errorDetailHorizontalScrollController;
  bool _suppressScrollHandling = false;
  int _bottomScrollToken = 0;
  int _scrollSuppressionToken = 0;
  bool _insightCollapsed = false;

  @override
  void initState() {
    super.initState();
    _horizontalScrollController = ScrollController();
    _errorListScrollController = ScrollController();
    _errorDetailScrollController = ScrollController();
    _errorDetailHorizontalScrollController = ScrollController();
    _bindController(widget.scriptName);
  }

  @override
  void didUpdateWidget(covariant LogCenterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scriptName == widget.scriptName) {
      return;
    }
    _saveLogCenterViewport(this);
    _releaseLogCenterController(this, suspend: true);
    _bindController(widget.scriptName);
  }

  @override
  void deactivate() {
    _saveLogCenterViewport(this);
    super.deactivate();
  }

  @override
  void dispose() {
    _saveLogCenterViewport(this);
    _releaseLogCenterController(this, suspend: true);
    _scrollController?.dispose();
    _horizontalScrollController?.dispose();
    _errorListScrollController?.dispose();
    _errorDetailScrollController?.dispose();
    _errorDetailHorizontalScrollController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.scriptName.trim().isEmpty) {
      final placeholder = Center(child: Text(I18n.homeNoScriptSelected.tr));
      return widget.splitCards
          ? OasCard(enableGlass: true, child: placeholder)
          : placeholder;
    }
    final controller = _controller;
    if (controller == null) {
      final placeholder = Center(child: Text(I18n.homeNoLog.tr));
      return widget.splitCards
          ? OasCard(enableGlass: true, child: placeholder)
          : placeholder;
    }

    final toolbar = LogCenterToolbar(
      controller: controller,
      onToggleLineWrap: () => _handleLogCenterLineWrapToggle(this),
      showOverviewToggle: widget.showInsightStrip,
      overviewCollapsed: _insightCollapsed,
      onToggleOverview: widget.showInsightStrip
          ? () => setState(() => _insightCollapsed = !_insightCollapsed)
          : null,
      onOpenStats: widget.onOpenStats,
    );

    final bodyContent = Obx(() {
      final isInfo = controller.activeTab.value == ScriptLogBrowserTab.info;
      final logContent = isInfo
          ? LogCenterInfoView(
              controller: controller,
              scrollController: _scrollController!,
              horizontalScrollController: _horizontalScrollController!,
              onScrollNotification: _handleScrollNotification,
            )
          : LogCenterErrorView(
              controller: controller,
              listScrollController: _errorListScrollController!,
              detailScrollController: _errorDetailScrollController!,
              detailHorizontalScrollController:
                  _errorDetailHorizontalScrollController!,
              onOpenTaskParams: widget.onOpenTaskParams,
            );

      if (!widget.splitCards) {
        return logContent;
      }

      final showStrip = widget.showInsightStrip && isInfo && !_insightCollapsed;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showStrip) ...[
            OverviewInsightStrip(
              scriptName: widget.scriptName,
              onOpenStats: widget.onOpenStats,
              onOpenResources: widget.onOpenResources,
            ),
            const SizedBox(height: 8),
          ],
          Expanded(
            child: OasCard(
              enableGlass: true,
              padding: const EdgeInsets.all(8),
              backgroundColor: isInfo
                  ? context.oasTokens.terminalBackground
                  : null,
              child: logContent,
            ),
          ),
        ],
      );
    });

    if (widget.splitCards) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OasCard(
            enableGlass: true,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: toolbar,
          ),
          const SizedBox(height: 8),
          Expanded(child: bodyContent),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        toolbar,
        const Divider(height: 16),
        Expanded(child: bodyContent),
      ],
    );
  }

  void _bindController(String scriptName) {
    final normalized = scriptName.trim();
    final previousScrollController = _scrollController;
    if (normalized.isEmpty) {
      _controller = null;
      _scrollController = ScrollController();
      previousScrollController?.dispose();
      return;
    }
    _controller = _resolveController(normalized);
    _scrollController = ScrollController(
      initialScrollOffset: _controller!.savedScrollOffset,
    );
    final controller = _controller!;
    controller.viewportOwner = _viewportOwner;
    controller.scrollToBottom = () => _scrollLogCenterToBottom(this);
    controller.restoreScrollOffset = (offset) {
      _restoreLogCenterScrollOffset(this, offset);
    };
    controller.preserveViewportAfterPrepend = (insertedCount) {
      _preserveLogCenterViewportAfterPrepend(this, insertedCount);
    };
    controller.resetErrorDetailViewport = () {
      _resetErrorDetailViewport(this);
    };
    previousScrollController?.dispose();
    _activateLogCenterControllerAfterFrame(this, controller);
  }

  ScriptLogBrowserController _resolveController(String scriptName) {
    if (Get.isRegistered<ScriptLogBrowserController>(tag: scriptName)) {
      return Get.find<ScriptLogBrowserController>(tag: scriptName);
    }
    return Get.put(
      ScriptLogBrowserController(scriptName: scriptName),
      tag: scriptName,
      permanent: true,
    );
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (_suppressScrollHandling) {
      return false;
    }
    if (notification is UserScrollNotification ||
        notification is ScrollUpdateNotification) {
      _handleLogCenterScrollPosition(this);
    }
    return false;
  }
}
