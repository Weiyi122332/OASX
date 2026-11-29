import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:oasx/config/theme.dart';
import 'package:oasx/modules/common/models/storage_key.dart';
import 'package:oasx/service/system_tray_service.dart';

class ThemeService extends GetxService {
  static const double minFontScale = 0.85;
  static const double maxFontScale = 1.30;
  static const double defaultFontScale = 1.0;
  static const double fontScaleStep = 0.05;

  final _storage = GetStorage();
  final _themeMode = ThemeMode.light.obs;
  final _palette = WorkbenchPalette.lavenderMist.obs;
  final _density = WorkbenchDensity.comfortable.obs;
  final _fontScale = defaultFontScale.obs;

  ThemeMode get themeMode => _themeMode.value;
  WorkbenchPalette get palette => _palette.value;
  WorkbenchDensity get density => _density.value;
  double get fontScale => _fontScale.value;
  int get fontScalePercent => (_fontScale.value * 100).round();
  bool get isCompact => _density.value.isCompact;

  bool get isDarkMode {
    if (_themeMode.value == ThemeMode.system) {
      return ui.PlatformDispatcher.instance.platformBrightness ==
          Brightness.dark;
    }
    return _themeMode.value == ThemeMode.dark;
  }

  Color get color =>
      isDarkMode ? _palette.value.darkPrimary : _palette.value.lightPrimary;

  ThemeData get lightThemeData => buildWorkbenchTheme(
    brightness: Brightness.light,
    palette: _palette.value,
    density: _density.value,
  );

  ThemeData get darkThemeData => buildWorkbenchTheme(
    brightness: Brightness.dark,
    palette: _palette.value,
    density: _density.value,
  );

  @override
  void onInit() {
    final savedMode = _storage.read<String>(StorageKey.themeMode.name);
    if (savedMode != null) {
      _themeMode.value = _parseThemeMode(savedMode);
    } else {
      final legacyDark = _storage.read<bool>(StorageKey.dark.name) ?? false;
      _themeMode.value = legacyDark ? ThemeMode.dark : ThemeMode.light;
    }
    _palette.value = WorkbenchPalette.fromId(
      _storage.read<String>(StorageKey.themePalette.name),
    );
    _density.value = WorkbenchDensity.fromId(
      _storage.read<String>(StorageKey.uiDensity.name),
    );
    final savedFontScale = _storage.read(StorageKey.uiFontScale.name);
    final parsedScale = switch (savedFontScale) {
      num() => savedFontScale.toDouble(),
      String() => double.tryParse(savedFontScale),
      _ => null,
    };
    _fontScale.value = normalizeFontScale(parsedScale ?? defaultFontScale);
    _applyTheme();
    super.onInit();
  }

  static double normalizeFontScale(double value) {
    if (!value.isFinite) {
      return defaultFontScale;
    }
    final clamped = value.clamp(minFontScale, maxFontScale);
    final stepped = (clamped / fontScaleStep).round() * fontScaleStep;
    return double.parse(
      stepped.clamp(minFontScale, maxFontScale).toStringAsFixed(2),
    );
  }

  void setFontScale(double value) {
    final normalized = normalizeFontScale(value);
    if ((_fontScale.value - normalized).abs() < 0.001) {
      return;
    }
    _fontScale.value = normalized;
    _storage.write(StorageKey.uiFontScale.name, normalized);
  }

  void resetFontScale() {
    setFontScale(defaultFontScale);
  }

  void switchTheme([bool? dark]) {
    final nextDark = dark ?? !isDarkMode;
    setThemeMode(nextDark ? ThemeMode.dark : ThemeMode.light);
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode.value = mode;
    _storage.write(StorageKey.themeMode.name, mode.name);
    _storage.write(StorageKey.dark.name, isDarkMode);
    _applyTheme();
  }

  void setPalette(WorkbenchPalette nextPalette) {
    if (_palette.value == nextPalette) {
      return;
    }
    _palette.value = nextPalette;
    _storage.write(StorageKey.themePalette.name, nextPalette.id);
    _applyTheme();
  }

  void setDensity(WorkbenchDensity nextDensity) {
    if (_density.value == nextDensity) {
      return;
    }
    _density.value = nextDensity;
    _storage.write(StorageKey.uiDensity.name, nextDensity.id);
    _applyTheme();
  }

  void _applyTheme() {
    Get.changeThemeMode(_themeMode.value);
    Get.changeTheme(isDarkMode ? darkThemeData : lightThemeData);
    if (Get.isRegistered<SystemTrayService>()) {
      Get.find<SystemTrayService>().syncTrayTheme(isDarkMode);
    }
  }

  ThemeMode _parseThemeMode(String raw) {
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }
}
