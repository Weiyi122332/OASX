import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:oasx/config/theme.dart';

/// OASX 融合设计系统令牌（ALAS 骨架 + SRC 功能密度 + OAS solana 柔雾/毛玻璃材质）。
@immutable
class OasDesignTokens extends ThemeExtension<OasDesignTokens> {
  const OasDesignTokens({
    required this.railBackground,
    required this.menuBackground,
    required this.canvasBackground,
    required this.cardBackground,
    required this.cardInnerBackground,
    required this.terminalBackground,
    required this.softAccent,
    required this.borderColor,
    required this.subtleBorderColor,
    required this.cardShadowColor,
    required this.runningColor,
    required this.runningSoft,
    required this.warningColor,
    required this.warningSoft,
    required this.stoppedColor,
    required this.stoppedSoft,
    required this.infoColor,
    required this.infoSoft,
    required this.errorColor,
    required this.errorSoft,
    required this.cardRadius,
    required this.controlRadius,
    required this.pillRadius,
    required this.sectionGap,
    required this.cardPadding,
    this.cardBlurSigma = 0.0,
  });

  /// 根据亮度、色彩风格与密度构建设计令牌。
  factory OasDesignTokens.fromPalette({
    required Brightness brightness,
    WorkbenchPalette palette = WorkbenchPalette.lavenderMist,
    WorkbenchDensity density = WorkbenchDensity.comfortable,
  }) {
    final isLight = brightness == Brightness.light;
    final compact = density.isCompact;
    final primary = isLight ? palette.lightPrimary : palette.darkPrimary;

    final canvasBackground = isLight ? palette.lightCanvas : palette.darkCanvas;
    final cardBackground = isLight
        ? const Color(0xffffffff).withValues(alpha: 0.96)
        : palette.darkCard;
    final cardInnerBackground = isLight
        ? Color.lerp(palette.lightCanvas, Colors.white, 0.56)!
        : Color.alphaBlend(
            Colors.white.withValues(alpha: 0.045),
            palette.darkCard,
          );
    final terminalBackground = isLight
        ? Color.lerp(palette.lightCanvas, Colors.white, 0.78)!
        : Color.lerp(palette.darkCanvas, palette.darkCard, 0.30)!;
    final railBackground = isLight
        ? const Color(0xffffffff).withValues(alpha: 0.88)
        : Color.lerp(palette.darkCanvas, Colors.black, 0.16)!;
    final menuBackground = isLight
        ? Color.alphaBlend(
            Colors.white.withValues(alpha: 0.95),
            palette.lightCanvas,
          )
        : palette.darkCard;
    final softAccent = isLight
        ? Color.alphaBlend(primary.withValues(alpha: 0.10), Colors.white)
        : Color.alphaBlend(primary.withValues(alpha: 0.16), palette.darkCard);
    final borderColor = isLight
        ? Color.alphaBlend(primary.withValues(alpha: 0.16), Colors.white)
        : Colors.white.withValues(alpha: 0.08);
    final subtleBorderColor = isLight
        ? Color.alphaBlend(primary.withValues(alpha: 0.09), Colors.white)
        : Colors.white.withValues(alpha: 0.055);

    return OasDesignTokens(
      railBackground: railBackground,
      menuBackground: menuBackground,
      canvasBackground: canvasBackground,
      cardBackground: cardBackground,
      cardInnerBackground: cardInnerBackground,
      terminalBackground: terminalBackground,
      softAccent: softAccent,
      borderColor: borderColor,
      subtleBorderColor: subtleBorderColor,
      cardShadowColor: isLight
          ? const Color(0x14241f3d)
          : const Color(0x38000000),
      runningColor: isLight
          ? const Color(0xff16a34a)
          : const Color(0xff34d399),
      runningSoft: isLight
          ? const Color(0xffdcfce7)
          : const Color(0xff143321),
      warningColor: isLight
          ? const Color(0xffd97706)
          : const Color(0xfffbbf24),
      warningSoft: isLight
          ? const Color(0xfffef3c7)
          : const Color(0xff382912),
      stoppedColor: isLight
          ? const Color(0xff64748b)
          : const Color(0xff94a3b8),
      stoppedSoft: isLight
          ? const Color(0xfff1f5f9)
          : const Color(0xff1e293b),
      infoColor: isLight ? const Color(0xff2563eb) : const Color(0xff60a5fa),
      infoSoft: isLight ? const Color(0xffdbeafe) : const Color(0xff172554),
      errorColor: isLight ? const Color(0xffdc2626) : const Color(0xfff87171),
      errorSoft: isLight ? const Color(0xfffee2e2) : const Color(0xff3b181b),
      cardRadius: 14.0,
      controlRadius: 9.0,
      pillRadius: 999.0,
      sectionGap: compact ? 8.0 : 10.0,
      cardPadding: compact ? 10.0 : 12.0,
      cardBlurSigma: 0.0,
    );
  }

  final Color railBackground;
  final Color menuBackground;
  final Color canvasBackground;
  final Color cardBackground;
  final Color cardInnerBackground;
  final Color terminalBackground;
  final Color softAccent;
  final Color borderColor;
  final Color subtleBorderColor;
  final Color cardShadowColor;
  final Color runningColor;
  final Color runningSoft;
  final Color warningColor;
  final Color warningSoft;
  final Color stoppedColor;
  final Color stoppedSoft;
  final Color infoColor;
  final Color infoSoft;
  final Color errorColor;
  final Color errorSoft;
  final double cardRadius;
  final double controlRadius;
  final double pillRadius;
  final double sectionGap;
  final double cardPadding;
  final double cardBlurSigma;

  @override
  OasDesignTokens copyWith({
    Color? railBackground,
    Color? menuBackground,
    Color? canvasBackground,
    Color? cardBackground,
    Color? cardInnerBackground,
    Color? terminalBackground,
    Color? softAccent,
    Color? borderColor,
    Color? subtleBorderColor,
    Color? cardShadowColor,
    Color? runningColor,
    Color? runningSoft,
    Color? warningColor,
    Color? warningSoft,
    Color? stoppedColor,
    Color? stoppedSoft,
    Color? infoColor,
    Color? infoSoft,
    Color? errorColor,
    Color? errorSoft,
    double? cardRadius,
    double? controlRadius,
    double? pillRadius,
    double? sectionGap,
    double? cardPadding,
    double? cardBlurSigma,
  }) {
    return OasDesignTokens(
      railBackground: railBackground ?? this.railBackground,
      menuBackground: menuBackground ?? this.menuBackground,
      canvasBackground: canvasBackground ?? this.canvasBackground,
      cardBackground: cardBackground ?? this.cardBackground,
      cardInnerBackground: cardInnerBackground ?? this.cardInnerBackground,
      terminalBackground: terminalBackground ?? this.terminalBackground,
      softAccent: softAccent ?? this.softAccent,
      borderColor: borderColor ?? this.borderColor,
      subtleBorderColor: subtleBorderColor ?? this.subtleBorderColor,
      cardShadowColor: cardShadowColor ?? this.cardShadowColor,
      runningColor: runningColor ?? this.runningColor,
      runningSoft: runningSoft ?? this.runningSoft,
      warningColor: warningColor ?? this.warningColor,
      warningSoft: warningSoft ?? this.warningSoft,
      stoppedColor: stoppedColor ?? this.stoppedColor,
      stoppedSoft: stoppedSoft ?? this.stoppedSoft,
      infoColor: infoColor ?? this.infoColor,
      infoSoft: infoSoft ?? this.infoSoft,
      errorColor: errorColor ?? this.errorColor,
      errorSoft: errorSoft ?? this.errorSoft,
      cardRadius: cardRadius ?? this.cardRadius,
      controlRadius: controlRadius ?? this.controlRadius,
      pillRadius: pillRadius ?? this.pillRadius,
      sectionGap: sectionGap ?? this.sectionGap,
      cardPadding: cardPadding ?? this.cardPadding,
      cardBlurSigma: cardBlurSigma ?? this.cardBlurSigma,
    );
  }

  @override
  OasDesignTokens lerp(covariant OasDesignTokens? other, double t) {
    if (other == null) {
      return this;
    }
    return OasDesignTokens(
      railBackground: Color.lerp(railBackground, other.railBackground, t)!,
      menuBackground: Color.lerp(menuBackground, other.menuBackground, t)!,
      canvasBackground: Color.lerp(
        canvasBackground,
        other.canvasBackground,
        t,
      )!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      cardInnerBackground: Color.lerp(
        cardInnerBackground,
        other.cardInnerBackground,
        t,
      )!,
      terminalBackground: Color.lerp(
        terminalBackground,
        other.terminalBackground,
        t,
      )!,
      softAccent: Color.lerp(softAccent, other.softAccent, t)!,
      borderColor: Color.lerp(borderColor, other.borderColor, t)!,
      subtleBorderColor: Color.lerp(
        subtleBorderColor,
        other.subtleBorderColor,
        t,
      )!,
      cardShadowColor: Color.lerp(cardShadowColor, other.cardShadowColor, t)!,
      runningColor: Color.lerp(runningColor, other.runningColor, t)!,
      runningSoft: Color.lerp(runningSoft, other.runningSoft, t)!,
      warningColor: Color.lerp(warningColor, other.warningColor, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      stoppedColor: Color.lerp(stoppedColor, other.stoppedColor, t)!,
      stoppedSoft: Color.lerp(stoppedSoft, other.stoppedSoft, t)!,
      infoColor: Color.lerp(infoColor, other.infoColor, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      errorColor: Color.lerp(errorColor, other.errorColor, t)!,
      errorSoft: Color.lerp(errorSoft, other.errorSoft, t)!,
      cardRadius: lerpDouble(cardRadius, other.cardRadius, t)!,
      controlRadius: lerpDouble(controlRadius, other.controlRadius, t)!,
      pillRadius: lerpDouble(pillRadius, other.pillRadius, t)!,
      sectionGap: lerpDouble(sectionGap, other.sectionGap, t)!,
      cardPadding: lerpDouble(cardPadding, other.cardPadding, t)!,
      cardBlurSigma: lerpDouble(cardBlurSigma, other.cardBlurSigma, t)!,
    );
  }
}

/// 从任意 BuildContext 安全获取 OASX 设计令牌（支持无主题扩展的测试环境）。
extension OasDesignTokensContext on BuildContext {
  OasDesignTokens get oasTokens {
    final theme = Theme.of(this);
    return theme.extension<OasDesignTokens>() ??
        OasDesignTokens.fromPalette(
          brightness: theme.brightness,
          palette: WorkbenchPalette.lavenderMist,
          density: WorkbenchDensity.comfortable,
        );
  }
}
