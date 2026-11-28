import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:oasx/config/theme.dart';
import 'package:oasx/modules/common/models/storage_key.dart';
import 'package:oasx/service/system_tray_service.dart';

class ThemeService extends GetxService {
  final _storage = GetStorage();
  final _themeMode = ThemeMode.light.obs;
  final _palette = WorkbenchPalette.jade.obs;
  final _density = WorkbenchDensity.comfortable.obs;

  ThemeMode get themeMode => _themeMode.value;
  WorkbenchPalette get palette => _palette.value;
  WorkbenchDensity get density => _density.value;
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
    _applyTheme();
    super.onInit();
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
