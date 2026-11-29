import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:oasx/ui/oas_design_tokens.dart';

/// 统一圆角描边浮卡容器（支持柔雾微阴影与立绘毛玻璃质感）。
class OasCard extends StatelessWidget {
  const OasCard({
    super.key,
    required this.child,
    this.padding,
    this.margin = EdgeInsets.zero,
    this.backgroundColor,
    this.gradient,
    this.borderColor,
    this.borderWidth = 1,
    this.borderRadius,
    this.onTap,
    this.clipBehavior = Clip.antiAlias,
    this.enableGlass = false,
    this.showShadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry margin;
  final Color? backgroundColor;
  final Gradient? gradient;
  final Color? borderColor;
  final double borderWidth;
  final double? borderRadius;
  final VoidCallback? onTap;
  final Clip clipBehavior;
  final bool enableGlass;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    final radius = BorderRadius.circular(borderRadius ?? tokens.cardRadius);
    final effectivePadding = padding ?? EdgeInsets.all(tokens.cardPadding);
    final decoration = BoxDecoration(
      color: gradient == null
          ? (backgroundColor ?? tokens.cardBackground)
          : null,
      gradient: gradient,
      borderRadius: radius,
      border: Border.all(
        color: borderColor ?? tokens.borderColor,
        width: borderWidth,
      ),
      boxShadow: showShadow
          ? [
              BoxShadow(
                color: tokens.cardShadowColor,
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ]
          : null,
    );

    final inner = Padding(padding: effectivePadding, child: child);
    final cardContent = Container(
      decoration: decoration,
      clipBehavior: clipBehavior,
      child: onTap == null
          ? inner
          : Material(
              color: Colors.transparent,
              child: InkWell(borderRadius: radius, onTap: onTap, child: inner),
            ),
    );

    final useBlur = enableGlass && tokens.cardBlurSigma > 0;
    final wrapped = useBlur
        ? RepaintBoundary(
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: tokens.cardBlurSigma,
                  sigmaY: tokens.cardBlurSigma,
                ),
                child: cardContent,
              ),
            ),
          )
        : cardContent;

    if (margin == EdgeInsets.zero) {
      return wrapped;
    }
    return Padding(padding: margin, child: wrapped);
  }
}
