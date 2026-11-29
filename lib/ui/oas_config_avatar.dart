import 'package:flutter/material.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/widgets/config_state_indicator.dart';
import 'package:oasx/ui/oas_design_tokens.dart';

const List<Color> _avatarPalette = <Color>[
  Color(0xff0f766e),
  Color(0xff3b5bdb),
  Color(0xffc2415a),
  Color(0xffb45309),
  Color(0xff6d4aff),
  Color(0xff0284c7),
];

/// ALAS 风格的一级导航栏配置实例头像按钮，带运行状态点、连接器角标与拖拽高亮。
class OasConfigAvatar extends StatelessWidget {
  const OasConfigAvatar({
    super.key,
    required this.name,
    required this.state,
    this.selected = false,
    this.showLinkBadge = false,
    this.linked = false,
    this.isDragHighlighted = false,
    this.isBusy = false,
    this.size = 40,
    this.onTap,
    this.onSecondaryTapDown,
    this.onLongPress,
    this.onLinkBadgeTap,
  });

  final String name;
  final HomeScriptStateFilter state;
  final bool selected;
  final bool showLinkBadge;
  final bool linked;
  final bool isDragHighlighted;
  final bool isBusy;
  final double size;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onSecondaryTapDown;
  final VoidCallback? onLongPress;
  final VoidCallback? onLinkBadgeTap;

  /// 根据配置名生成稳定色值。
  static Color colorForName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return _avatarPalette.first;
    }
    var hash = 0;
    for (final code in trimmed.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return _avatarPalette[hash % _avatarPalette.length];
  }

  /// 提取头像展示字符（支持多配置简称辨识）。
  static String initialForName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return '?';
    }
    final runes = trimmed.runes.toList(growable: false);
    if (runes.length <= 2) {
      return trimmed.toUpperCase();
    }
    final lastChar = String.fromCharCode(runes.last);
    if (RegExp(r'^[0-9]$').hasMatch(lastChar)) {
      final firstChar = String.fromCharCode(runes.first).toUpperCase();
      return '$firstChar$lastChar';
    }
    return String.fromCharCodes(runes.take(2)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final initial = initialForName(name);
    final isTwoChars = initial.runes.length >= 2;
    final dotColor = switch (state) {
      HomeScriptStateFilter.running => tokens.runningColor,
      HomeScriptStateFilter.abnormal => tokens.warningColor,
      HomeScriptStateFilter.offline => tokens.infoColor,
      HomeScriptStateFilter.stopped ||
      HomeScriptStateFilter.all => tokens.stoppedColor,
    };

    final avatarBox = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected ? colors.primary : tokens.cardInnerBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDragHighlighted
              ? colors.primary
              : selected
              ? colors.primary
              : tokens.borderColor,
          width: isDragHighlighted ? 2.2 : 1.2,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Center(
        child: isBusy
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: selected ? colors.onPrimary : colors.primary,
                ),
              )
            : Text(
                initial,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style:
                    (isTwoChars
                            ? theme.textTheme.labelMedium?.copyWith(
                                fontSize: 12.5,
                                letterSpacing: -0.3,
                              )
                            : theme.textTheme.titleMedium)
                        ?.copyWith(
                          color: selected ? colors.onPrimary : colors.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
              ),
      ),
    );

    return Tooltip(
      message: '$name · ${state.label}',
      child: SizedBox(
        width: size + 16,
        height: size + 8,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // 左侧选中指示条
            Positioned(
              left: 0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 3.5,
                height: selected ? size * 0.62 : 0,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(tokens.pillRadius),
                ),
              ),
            ),
            GestureDetector(
              onSecondaryTapDown: onSecondaryTapDown,
              onLongPress: onLongPress,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(13),
                  onTap: isBusy ? null : onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: avatarBox,
                  ),
                ),
              ),
            ),
            // 右下角运行状态色点
            Positioned(
              right: 5,
              bottom: 1,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.railBackground, width: 2),
                ),
              ),
            ),
            // 连接器联动角标
            if (showLinkBadge)
              Positioned(
                right: 3,
                top: 0,
                child: GestureDetector(
                  onTap: onLinkBadgeTap,
                  child: Container(
                    width: 17,
                    height: 17,
                    decoration: BoxDecoration(
                      color: linked ? colors.primary : tokens.cardBackground,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: linked ? tokens.railBackground : colors.outline,
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      linked ? Icons.check_rounded : Icons.link_rounded,
                      size: 10,
                      color: linked
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
