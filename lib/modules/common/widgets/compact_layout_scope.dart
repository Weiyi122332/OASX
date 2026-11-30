import 'package:flutter/widgets.dart';

/// 由 PrimaryNavigationShell 注入，告诉下层当前是否为紧凑（移动端/窄窗口）布局。
class CompactLayoutScope extends InheritedWidget {
  const CompactLayoutScope({
    super.key,
    required this.compact,
    this.onOpenConfigSwitcher,
    this.onRefresh,
    required super.child,
  });

  final bool compact;
  final VoidCallback? onOpenConfigSwitcher;
  final Future<void> Function()? onRefresh;

  static CompactLayoutScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CompactLayoutScope>();

  static bool? maybeOf(BuildContext context) => of(context)?.compact;

  @override
  bool updateShouldNotify(CompactLayoutScope oldWidget) =>
      oldWidget.compact != compact ||
      oldWidget.onOpenConfigSwitcher != onOpenConfigSwitcher ||
      oldWidget.onRefresh != onRefresh;
}
