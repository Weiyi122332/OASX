import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:chinese_font_library/chinese_font_library.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_design_tokens.dart';

const List<String> _webChineseFontFallback = <String>[
  'PingFang SC',
  'Hiragino Sans GB',
  'Microsoft YaHei',
  'Noto Sans SC',
  'Noto Sans CJK SC',
  'Source Han Sans SC',
  'WenQuanYi Micro Hei',
  'sans-serif',
];

/// 兼容旧枚举导出。
enum ColorSeed {
  baseColor('M3 Baseline', Color(0xff6750a4)),
  indigo('Indigo', Colors.indigo),
  blue('Blue', Colors.blue),
  teal('Teal', Colors.teal),
  green('Green', Colors.green),
  yellow('Yellow', Colors.yellow),
  orange('Orange', Colors.orange),
  deepOrange('Deep Orange', Colors.deepOrange),
  pink('Pink', Colors.pink);

  const ColorSeed(this.label, this.color);
  final String label;
  final Color color;
}

const Map<String, Color> colorSeedMap = {
  'M3 Baseline': Color(0xff6750a4),
  'Indigo': Colors.indigo,
  'Blue': Colors.blue,
  'Teal': Colors.teal,
  'Green': Colors.green,
  'Yellow': Colors.yellow,
  'Orange': Colors.orange,
  'Deep Orange': Colors.deepOrange,
  'Pink': Colors.pink,
};

/// 现代工作台精选色彩风格（浅/深双模式独立调校）。
enum WorkbenchPalette {
  lavenderMist(
    id: 'lavender_mist',
    i18nKey: I18n.paletteLavender,
    lightPrimary: Color(0xff5b4ce6),
    darkPrimary: Color(0xff8b7fff),
    accent: Color(0xff7c6ef5),
    lightCanvas: Color(0xffe6e2ee),
    darkCanvas: Color(0xff11131c),
    darkCard: Color(0xff191d2a),
  ),
  jade(
    id: 'jade',
    i18nKey: I18n.paletteJade,
    lightPrimary: Color(0xff0f766e),
    darkPrimary: Color(0xff5eead4),
    accent: Color(0xff14b8a6),
    lightCanvas: Color(0xffe5efef),
    darkCanvas: Color(0xff0d1115),
    darkCard: Color(0xff151c22),
  ),
  indigo(
    id: 'indigo',
    i18nKey: I18n.paletteIndigo,
    lightPrimary: Color(0xff3b5bdb),
    darkPrimary: Color(0xff93b4ff),
    accent: Color(0xff6366f1),
    lightCanvas: Color(0xffe7ebf4),
    darkCanvas: Color(0xff0d1017),
    darkCard: Color(0xff151a24),
  ),
  sakura(
    id: 'sakura',
    i18nKey: I18n.paletteSakura,
    lightPrimary: Color(0xffc2415a),
    darkPrimary: Color(0xfff49ca6),
    accent: Color(0xffe11d48),
    lightCanvas: Color(0xfff1e7ea),
    darkCanvas: Color(0xff140f12),
    darkCard: Color(0xff1e161b),
  ),
  amber(
    id: 'amber',
    i18nKey: I18n.paletteAmber,
    lightPrimary: Color(0xffb45309),
    darkPrimary: Color(0xfffbbf64),
    accent: Color(0xffd97706),
    lightCanvas: Color(0xfff1ebe1),
    darkCanvas: Color(0xff14110c),
    darkCard: Color(0xff1e1912),
  ),
  violet(
    id: 'violet',
    i18nKey: I18n.paletteViolet,
    lightPrimary: Color(0xff6d4aff),
    darkPrimary: Color(0xffc4b5fd),
    accent: Color(0xff8b5cf6),
    lightCanvas: Color(0xffebe6f4),
    darkCanvas: Color(0xff100e18),
    darkCard: Color(0xff191625),
  ),
  graphite(
    id: 'graphite',
    i18nKey: I18n.paletteGraphite,
    lightPrimary: Color(0xff334155),
    darkPrimary: Color(0xffcbd5e1),
    accent: Color(0xff64748b),
    lightCanvas: Color(0xffe8ebf0),
    darkCanvas: Color(0xff0f1115),
    darkCard: Color(0xff181b20),
  );

  const WorkbenchPalette({
    required this.id,
    required this.i18nKey,
    required this.lightPrimary,
    required this.darkPrimary,
    required this.accent,
    required this.lightCanvas,
    required this.darkCanvas,
    required this.darkCard,
  });

  final String id;
  final String i18nKey;
  final Color lightPrimary;
  final Color darkPrimary;
  final Color accent;
  final Color lightCanvas;
  final Color darkCanvas;
  final Color darkCard;

  static WorkbenchPalette fromId(String? value) {
    for (final item in WorkbenchPalette.values) {
      if (item.id == value) {
        return item;
      }
    }
    return WorkbenchPalette.lavenderMist;
  }
}

/// 界面行密度：影响参数表单、任务目录与列表的垂直留白。
enum WorkbenchDensity {
  comfortable('comfortable'),
  compact('compact');

  const WorkbenchDensity(this.id);
  final String id;

  bool get isCompact => this == WorkbenchDensity.compact;

  static WorkbenchDensity fromId(String? value) {
    return value == WorkbenchDensity.compact.id
        ? WorkbenchDensity.compact
        : WorkbenchDensity.comfortable;
  }
}

const workbenchSeed = Color(0xff5b4ce6);

final lightTheme = buildWorkbenchTheme(brightness: Brightness.light);
final darkTheme = buildWorkbenchTheme(brightness: Brightness.dark);

ThemeData buildWorkbenchTheme({
  required Brightness brightness,
  WorkbenchPalette palette = WorkbenchPalette.lavenderMist,
  WorkbenchDensity density = WorkbenchDensity.comfortable,
}) {
  final isLight = brightness == Brightness.light;
  final compact = density.isCompact;
  final isLavender = palette == WorkbenchPalette.lavenderMist;
  final baseColors = ColorScheme.fromSeed(
    seedColor: palette.lightPrimary,
    brightness: brightness,
    primary: isLight ? palette.lightPrimary : palette.darkPrimary,
  );
  final colors = isLight
      ? baseColors.copyWith(
          surface: const Color(0xffffffff),
          surfaceContainerLowest: const Color(0xffffffff),
          surfaceContainerLow: palette.lightCanvas,
          surfaceContainer: Color.alphaBlend(
            palette.lightPrimary.withValues(alpha: 0.04),
            isLavender ? const Color(0xfff4f1fa) : const Color(0xfff1f4f6),
          ),
          surfaceContainerHigh: Color.alphaBlend(
            palette.lightPrimary.withValues(alpha: 0.07),
            isLavender ? const Color(0xffede9f7) : const Color(0xffeaedf1),
          ),
          outlineVariant: isLavender
              ? const Color(0xffdad5e6)
              : const Color(0xffdde3ea),
        )
      : baseColors.copyWith(
          surface: palette.darkCard,
          surfaceContainerLowest: palette.darkCanvas,
          surfaceContainerLow: palette.darkCanvas,
          surfaceContainer: Color.alphaBlend(
            Colors.white.withValues(alpha: 0.04),
            palette.darkCard,
          ),
          surfaceContainerHigh: Color.alphaBlend(
            Colors.white.withValues(alpha: 0.07),
            palette.darkCard,
          ),
          outlineVariant: isLavender
              ? const Color(0xff2b3042)
              : const Color(0xff2a323e),
        );

  final tokens = OasDesignTokens.fromPalette(
    brightness: brightness,
    palette: palette,
    density: density,
  );
  final softBorderColor = tokens.borderColor;
  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(tokens.controlRadius),
    borderSide: BorderSide(color: softBorderColor),
  );
  final menuShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
    side: BorderSide(color: softBorderColor),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    extensions: <ThemeExtension<dynamic>>[tokens],
    visualDensity: compact
        ? const VisualDensity(horizontal: -1, vertical: -1.5)
        : VisualDensity.standard,
    textTheme: _buildTextTheme(brightness),
    scaffoldBackgroundColor: tokens.canvasBackground,
    cardTheme: CardThemeData(
      elevation: 0,
      color: tokens.cardBackground,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        side: BorderSide(color: softBorderColor),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant.withValues(alpha: isLight ? 0.65 : 0.6),
      thickness: 1,
      space: 1,
    ),
    appBarTheme: AppBarThemeData(
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        elevation: 0,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 14 : 16,
          vertical: compact ? 10 : 12,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: softBorderColor),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 14,
          vertical: compact ? 9 : 11,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      isDense: true,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 13,
        vertical: compact ? 10 : 12,
      ),
      prefixIconConstraints: BoxConstraints(
        minWidth: 40,
        minHeight: compact ? 38 : 42,
      ),
      suffixIconConstraints: BoxConstraints(
        minWidth: 38,
        minHeight: compact ? 38 : 42,
      ),
      errorMaxLines: 3,
      fillColor: isLight ? colors.surfaceContainerLow : colors.surfaceContainer,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      disabledBorder: fieldBorder.copyWith(
        borderSide: BorderSide(
          color: colors.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      errorBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: colors.error),
      ),
      focusedErrorBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: colors.error, width: 1.8),
      ),
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 1.8),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(4),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
        side: WidgetStatePropertyAll(BorderSide(color: softBorderColor)),
        shape: WidgetStatePropertyAll(menuShape),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: MenuItemButton.styleFrom(
        minimumSize: Size(0, compact ? 40 : kMinInteractiveDimension),
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 6 : 8,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shape: menuShape,
      position: PopupMenuPosition.under,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: softBorderColor),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: colors.primaryContainer,
        selectedForegroundColor: colors.onPrimaryContainer,
        side: BorderSide(color: softBorderColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: isLight ? const Color(0xff1e293b) : const Color(0xffe2e8f0),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(
        color: isLight ? Colors.white : const Color(0xff0f172a),
        fontSize: 12,
      ),
    ),
    scrollbarTheme: ScrollbarThemeData(
      radius: const Radius.circular(999),
      thickness: const WidgetStatePropertyAll(6),
      thumbColor: WidgetStateProperty.resolveWith((states) {
        final hovered = states.contains(WidgetState.hovered);
        return colors.onSurfaceVariant.withValues(alpha: hovered ? 0.45 : 0.25);
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.primaryContainer,
      selectedIconTheme: IconThemeData(color: colors.onPrimaryContainer),
      unselectedIconTheme: IconThemeData(color: colors.onSurfaceVariant),
      selectedLabelTextStyle: TextStyle(
        color: colors.primary,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: colors.onSurfaceVariant,
        fontWeight: FontWeight.w500,
        fontSize: 12,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: compact ? 62 : 68,
      backgroundColor: colors.surface,
      indicatorColor: colors.primaryContainer,
    ),
  );
}

TextTheme _buildTextTheme(Brightness brightness) {
  const baseTheme = TextTheme(
    bodyLarge: TextStyle(height: 1.35),
    bodyMedium: TextStyle(height: 1.35),
    bodySmall: TextStyle(height: 1.35),
    labelLarge: TextStyle(fontWeight: FontWeight.w600),
    labelMedium: TextStyle(fontWeight: FontWeight.w500),
    labelSmall: TextStyle(),
    titleLarge: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.2),
    titleMedium: TextStyle(fontWeight: FontWeight.w600),
    titleSmall: TextStyle(fontWeight: FontWeight.w600),
  );
  if (kIsWeb) {
    return _applyFontFallback(baseTheme, _webChineseFontFallback);
  }
  return baseTheme
      .apply(fontFamily: 'LatoLato')
      .useSystemChineseFont(brightness);
}

TextTheme _applyFontFallback(TextTheme textTheme, List<String> fallback) {
  return textTheme.copyWith(
    bodyLarge: _applyTextStyleFallback(textTheme.bodyLarge, fallback),
    bodyMedium: _applyTextStyleFallback(textTheme.bodyMedium, fallback),
    bodySmall: _applyTextStyleFallback(textTheme.bodySmall, fallback),
    labelLarge: _applyTextStyleFallback(textTheme.labelLarge, fallback),
    labelMedium: _applyTextStyleFallback(textTheme.labelMedium, fallback),
    labelSmall: _applyTextStyleFallback(textTheme.labelSmall, fallback),
    titleLarge: _applyTextStyleFallback(textTheme.titleLarge, fallback),
    titleMedium: _applyTextStyleFallback(textTheme.titleMedium, fallback),
    titleSmall: _applyTextStyleFallback(textTheme.titleSmall, fallback),
  );
}

TextStyle? _applyTextStyleFallback(TextStyle? style, List<String> fallback) {
  return style?.copyWith(fontFamilyFallback: fallback);
}
