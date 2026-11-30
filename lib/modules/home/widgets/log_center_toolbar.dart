part of 'log_center_panel.dart';

/// Header controls for the log center.
class LogCenterToolbar extends StatelessWidget {
  /// Creates toolbar controls.
  const LogCenterToolbar({
    super.key,
    required this.controller,
    required this.onToggleLineWrap,
    this.showOverviewToggle = false,
    this.overviewCollapsed = false,
    this.onToggleOverview,
    this.onOpenStats,
  });

  /// Log browser controller.
  final ScriptLogBrowserController controller;

  /// Toggles wrapping with panel-level scroll handling.
  final VoidCallback onToggleLineWrap;

  /// Whether to show the overview collapse toggle pill.
  final bool showOverviewToggle;

  /// Whether the overview strip is currently collapsed.
  final bool overviewCollapsed;

  /// Callback when toggling the overview strip.
  final VoidCallback? onToggleOverview;

  /// Optional quick navigation callback to open full statistics.
  final VoidCallback? onOpenStats;

  @override
  Widget build(BuildContext context) {
    return OverflowBar(
      alignment: MainAxisAlignment.spaceBetween,
      overflowAlignment: OverflowBarAlignment.start,
      spacing: 8,
      overflowSpacing: 4,
      children: [_leadingControls(context), _trailingControls()],
    );
  }

  Widget _leadingControls(BuildContext context) {
    return Obx(() {
      final isInfo = controller.activeTab.value == ScriptLogBrowserTab.info;
      return Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _tabSwitch(context),
          if (showOverviewToggle && isInfo && onToggleOverview != null)
            _ToolbarPillButton(
              icon: overviewCollapsed
                  ? Icons.expand_more_rounded
                  : Icons.expand_less_rounded,
              label: overviewCollapsed
                  ? I18n.homeExpandOverview.tr
                  : I18n.homeCollapseOverview.tr,
              active: false,
              onTap: onToggleOverview!,
            ),
          if (onOpenStats != null)
            _ToolbarPillButton(
              icon: Icons.bar_chart_rounded,
              label: I18n.homeStatsTab.tr,
              active: false,
              onTap: onOpenStats!,
            ),
        ],
      );
    });
  }

  /// Builds action buttons aligned to the right.
  Widget _trailingControls() {
    return Obx(() {
      if (!_shouldShowLogActions()) {
        return const SizedBox.shrink();
      }
      return Wrap(
        spacing: 4,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (controller.activeTab.value == ScriptLogBrowserTab.info)
            _autoScrollButton(),
          if (_shouldShowWrapAction()) _wrapButton(),
          _copyButton(),
          _clearButton(),
        ],
      );
    });
  }

  /// Returns whether the current view owns log text actions.
  bool _shouldShowLogActions() {
    if (controller.activeTab.value == ScriptLogBrowserTab.info) {
      return true;
    }
    return controller.errorDetailVisible.value;
  }

  /// Returns whether wrapping can affect the current log text.
  bool _shouldShowWrapAction() {
    return controller.activeTab.value == ScriptLogBrowserTab.info;
  }

  /// Builds the info/error tab selector.
  Widget _tabSwitch(BuildContext context) {
    return Obx(() {
      final errorCount = controller.errorItems
          .where((item) => item.scriptName != null)
          .length;
      final tokens = context.oasTokens;
      return SegmentedButton<ScriptLogBrowserTab>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        segments: [
          ButtonSegment(
            value: ScriptLogBrowserTab.info,
            label: Text(I18n.homeLogInfoTab.tr),
          ),
          ButtonSegment(
            value: ScriptLogBrowserTab.error,
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(I18n.homeLogErrorTab.tr),
                if (errorCount > 0) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.errorSoft,
                      borderRadius: BorderRadius.circular(tokens.pillRadius),
                    ),
                    child: Text(
                      '$errorCount',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: tokens.errorColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        selected: {controller.activeTab.value},
        onSelectionChanged: (values) => controller.selectTab(values.first),
      );
    });
  }

  Widget _autoScrollButton() {
    final enabled = controller.autoScroll.value;
    return Builder(
      builder: (context) => _ToolbarPillButton(
        icon: enabled ? Icons.flash_on_rounded : Icons.flash_off_rounded,
        label: I18n.homeLogAutoScroll.tr,
        active: enabled,
        onTap: controller.toggleAutoScroll,
      ),
    );
  }

  /// Builds the long-line wrapping action.
  Widget _wrapButton() {
    final enabled = controller.wrapLines.value;
    return Builder(
      builder: (context) => IconButton(
        tooltip: I18n.homeLogWrapLines.tr,
        visualDensity: VisualDensity.compact,
        onPressed: onToggleLineWrap,
        style: _iconButtonStyle(context, active: enabled),
        icon: Icon(enabled ? Icons.wrap_text : Icons.short_text, size: 18),
      ),
    );
  }

  /// Builds the copy action.
  Widget _copyButton() {
    return Builder(
      builder: (context) => IconButton(
        tooltip: I18n.copy.tr,
        visualDensity: VisualDensity.compact,
        onPressed: _copyCurrent,
        style: _iconButtonStyle(context),
        icon: const Icon(Icons.content_copy_rounded, size: 17),
      ),
    );
  }

  /// Builds the clear action.
  Widget _clearButton() {
    return Builder(
      builder: (context) => IconButton(
        tooltip: I18n.clearLog.tr,
        visualDensity: VisualDensity.compact,
        onPressed: controller.clearCurrentView,
        style: _iconButtonStyle(context),
        icon: const Icon(Icons.delete_outlined, size: 17),
      ),
    );
  }

  ButtonStyle _iconButtonStyle(BuildContext context, {bool active = false}) {
    final tokens = context.oasTokens;
    final colors = Theme.of(context).colorScheme;
    return IconButton.styleFrom(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.controlRadius),
      ),
      backgroundColor: active ? tokens.softAccent : null,
      foregroundColor: active ? colors.primary : null,
    );
  }

  void _copyCurrent() {
    controller.copyCurrentView();
  }
}

class _ToolbarPillButton extends StatelessWidget {
  const _ToolbarPillButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    return Material(
      color: active ? tokens.softAccent : tokens.cardInnerBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.controlRadius),
        side: BorderSide(
          color: active
              ? colors.primary.withValues(alpha: 0.3)
              : tokens.subtleBorderColor,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: active ? colors.primary : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: active ? colors.primary : colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
