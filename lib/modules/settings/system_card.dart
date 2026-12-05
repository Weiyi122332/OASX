import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:styled_widget/styled_widget.dart';

import 'package:oasx/config/global.dart';
import 'package:oasx/config/theme.dart';
import 'package:oasx/modules/settings/controllers/settings_controller.dart';
import 'package:oasx/modules/settings/widgets/setting_card.dart';
import 'package:oasx/modules/settings/widgets/setting_item.dart';
import 'package:oasx/service/autostart_service.dart';
import 'package:oasx/service/app_exit_service.dart';
import 'package:oasx/service/app_update_service.dart';
import 'package:oasx/service/locale_service.dart';
import 'package:oasx/service/theme_service.dart';
import 'package:oasx/service/window_service.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/utils/check_version.dart';
import 'package:oasx/utils/platform_utils.dart';

class SystemSettingsCard extends StatelessWidget {
  const SystemSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingCard(
      title: I18n.systemSetting.tr,
      icon: Icons.tune_rounded,
      items: [
        SettingItem(
          left: Text(I18n.appearanceMode.tr),
          right: const ThemeSwitcher(),
        ),
        SettingItem(
          left: Text(I18n.themePalette.tr),
          right: const PalettePicker(),
        ),
        SettingItem(
          left: Text(I18n.uiDensity.tr),
          right: const DensitySwitcher(),
        ),
        SettingItem(
          left: Text(I18n.uiFontScale.tr),
          right: const FontScaleControl(),
        ),
        SettingItem(
          left: Text(I18n.changeLanguage.tr),
          right: const LanguageToggle(),
        ),
        if (PlatformUtils.isDesktop)
          SettingItem(
            left: Text(I18n.rememberWindowPositionSize.tr),
            right: const WindowStateSwitch(),
          ),
        if (PlatformUtils.isDesktop)
          SettingItem(
            left: Row(
              children: [
                Text(I18n.minimizeToSystemTray.tr),
                Tooltip(
                  message: I18n.minimizeToSystemTrayHelp.tr,
                  child: const Icon(Icons.help_outline, size: 16),
                ).paddingOnly(left: 5),
              ],
            ),
            right: const SystemTraySwitch(),
          ),
        if (PlatformUtils.isDesktop)
          SettingItem(
            left: Row(
              children: [
                Text(I18n.shutdownOasOnExit.tr),
                Tooltip(
                  message: I18n.shutdownOasOnExitHelp.tr,
                  child: const Icon(Icons.help_outline, size: 16),
                ).paddingOnly(left: 5),
              ],
            ),
            right: const ShutdownOasOnExitSwitch(),
          ),
        if (PlatformUtils.isDesktop)
          SettingItem(
            left: Row(
              children: [
                Text(I18n.launchAtStartup.tr),
                Tooltip(
                  message: I18n.launchAtStartupHelp.tr,
                  child: const Icon(Icons.help_outline, size: 16),
                ).paddingOnly(left: 5),
              ],
            ),
            right: const LaunchAtStartupSwitch(),
          ),
        if (!PlatformUtils.isWeb)
          SettingItem(
            left: Row(
              children: [
                Text(I18n.updateProxyUrl.tr),
                Tooltip(
                  message: I18n.updateProxyUrlHelp.tr,
                  child: const Icon(Icons.help_outline, size: 16),
                ).paddingOnly(left: 5),
              ],
            ),
            right: const UpdateProxyUrlField(),
          ),
        SettingItem(
          left: Text('${I18n.currentVersion.tr}: ${GlobalVar.version}'),
          right: PlatformUtils.isWeb
              ? const SizedBox.shrink()
              : const CheckUpdateButton(),
        ),
      ],
    );
  }
}

class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final localeService = Get.find<LocaleService>();
    return Obx(() {
      final isSelected = switch (localeService.language.value) {
        'zh-CN' => [true, false],
        'en-US' => [false, true],
        _ => [true, false],
      };
      return ToggleButtons(
        isSelected: isSelected,
        onPressed: (index) {
          localeService.switchLanguage(index == 0 ? 'zh-CN' : 'en-US');
        },
        borderRadius: BorderRadius.circular(10),
        children: [
          Text(I18n.zhCn.tr).paddingSymmetric(horizontal: 10),
          Text(I18n.enUs.tr).paddingSymmetric(horizontal: 10),
        ],
      ).constrained(maxHeight: 40);
    });
  }
}

class ThemeSwitcher extends StatelessWidget {
  const ThemeSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final themeService = Get.find<ThemeService>();
    return Obx(() {
      return SegmentedButton<ThemeMode>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment<ThemeMode>(
            value: ThemeMode.system,
            icon: const Icon(Icons.brightness_auto_rounded, size: 16),
            label: Text(I18n.themeModeSystem.tr),
          ),
          ButtonSegment<ThemeMode>(
            value: ThemeMode.light,
            icon: const Icon(Icons.light_mode_rounded, size: 16),
            label: Text(I18n.themeModeLight.tr),
          ),
          ButtonSegment<ThemeMode>(
            value: ThemeMode.dark,
            icon: const Icon(Icons.dark_mode_rounded, size: 16),
            label: Text(I18n.themeModeDark.tr),
          ),
        ],
        selected: {themeService.themeMode},
        onSelectionChanged: (selection) {
          if (selection.isNotEmpty) {
            themeService.setThemeMode(selection.first);
          }
        },
      );
    });
  }
}

class PalettePicker extends StatelessWidget {
  const PalettePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final themeService = Get.find<ThemeService>();
    return Obx(() {
      final active = themeService.palette;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final colors = Theme.of(context).colorScheme;
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            for (final palette in WorkbenchPalette.values)
              _PaletteChip(
                palette: palette,
                selected: palette == active,
                swatchColor: isDark ? palette.darkPrimary : palette.lightPrimary,
                borderColor: colors.outlineVariant,
                onTap: () => themeService.setPalette(palette),
              ),
          ],
        ),
      );
    });
  }
}

class _PaletteChip extends StatelessWidget {
  const _PaletteChip({
    required this.palette,
    required this.selected,
    required this.swatchColor,
    required this.borderColor,
    required this.onTap,
  });

  final WorkbenchPalette palette;
  final bool selected;
  final Color swatchColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? swatchColor.withValues(alpha: 0.14)
          : colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? swatchColor : borderColor,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: swatchColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                palette.i18nKey.tr,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected ? colors.onSurface : colors.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DensitySwitcher extends StatelessWidget {
  const DensitySwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final themeService = Get.find<ThemeService>();
    return Obx(() {
      return SegmentedButton<WorkbenchDensity>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment<WorkbenchDensity>(
            value: WorkbenchDensity.comfortable,
            icon: const Icon(Icons.view_agenda_outlined, size: 16),
            label: Text(I18n.densityComfortable.tr),
          ),
          ButtonSegment<WorkbenchDensity>(
            value: WorkbenchDensity.compact,
            icon: const Icon(Icons.view_headline_rounded, size: 16),
            label: Text(I18n.densityCompact.tr),
          ),
        ],
        selected: {themeService.density},
        onSelectionChanged: (selection) {
          if (selection.isNotEmpty) {
            themeService.setDensity(selection.first);
          }
        },
      );
    });
  }
}

class FontScaleControl extends StatelessWidget {
  const FontScaleControl({super.key});

  @override
  Widget build(BuildContext context) {
    final themeService = Get.find<ThemeService>();
    final colors = Theme.of(context).colorScheme;
    return Obx(() {
      final scale = themeService.fontScale;
      final percent = themeService.fontScalePercent;
      final canDecrease = scale > ThemeService.minFontScale + 0.001;
      final canIncrease = scale < ThemeService.maxFontScale - 0.001;
      final isDefault = (scale - ThemeService.defaultFontScale).abs() < 0.001;
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Row(
          children: [
            IconButton(
              tooltip: I18n.uiFontScaleSmall.tr,
              visualDensity: VisualDensity.compact,
              onPressed: canDecrease
                  ? () => themeService.setFontScale(
                      scale - ThemeService.fontScaleStep,
                    )
                  : null,
              icon: const Icon(Icons.text_decrease_rounded, size: 18),
            ),
            Expanded(
              child: Slider(
                value: scale,
                min: ThemeService.minFontScale,
                max: ThemeService.maxFontScale,
                divisions: 9,
                label: '$percent%',
                onChanged: themeService.setFontScale,
              ),
            ),
            IconButton(
              tooltip: I18n.uiFontScaleLarge.tr,
              visualDensity: VisualDensity.compact,
              onPressed: canIncrease
                  ? () => themeService.setFontScale(
                      scale + ThemeService.fontScaleStep,
                    )
                  : null,
              icon: const Icon(Icons.text_increase_rounded, size: 18),
            ),
            SizedBox(
              width: 44,
              child: Text(
                '$percent%',
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (!isDefault) ...[
              const SizedBox(width: 4),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: themeService.resetFontScale,
                child: Text(
                  I18n.uiFontScaleReset.tr,
                  style: TextStyle(color: colors.primary),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}

class WindowStateSwitch extends StatelessWidget {
  const WindowStateSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final windowService = Get.find<WindowService>();
    return Obx(
      () => Switch(
        value: windowService.enableWindowState.value,
        onChanged: windowService.updateWindowStateEnable,
      ),
    );
  }
}

class SystemTraySwitch extends StatelessWidget {
  const SystemTraySwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final windowService = Get.find<WindowService>();
    return Obx(
      () => Switch(
        value: windowService.enableSystemTray.value,
        onChanged: windowService.updateSystemTrayEnable,
      ),
    );
  }
}

class ShutdownOasOnExitSwitch extends StatelessWidget {
  const ShutdownOasOnExitSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final appExitService = Get.find<AppExitService>();
    return Obx(
      () => Switch(
        value: appExitService.shutdownOasOnExit.value,
        onChanged: appExitService.updateShutdownOasOnExit,
      ),
    );
  }
}

class LaunchAtStartupSwitch extends StatelessWidget {
  const LaunchAtStartupSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final autoStartService = Get.find<AutoStartService>();
    return Obx(
      () => Switch(
        value: autoStartService.enableLaunchAtStartup.value,
        onChanged: autoStartService.isApplying.value
            ? null
            : autoStartService.updateLaunchAtStartupEnable,
      ),
    );
  }
}

class UpdateProxyUrlField extends StatefulWidget {
  const UpdateProxyUrlField({super.key});

  @override
  State<UpdateProxyUrlField> createState() => _UpdateProxyUrlFieldState();
}

class _UpdateProxyUrlFieldState extends State<UpdateProxyUrlField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  late final SettingsController _settingsController;

  @override
  void initState() {
    super.initState();
    _settingsController = Get.find<SettingsController>();
    _controller = TextEditingController(
      text: _settingsController.updateProxyUrl.value,
    );
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      _syncTextController();
      return SizedBox(
        width: 220,
        child: TextField(
          controller: _controller,
          focusNode: _focusNode,
          keyboardType: TextInputType.url,
          scrollPadding: EdgeInsets.only(
            left: 12,
            top: 12,
            right: 12,
            bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'http://127.0.0.1:7897'),
          onTapOutside: PlatformUtils.isWeb
              ? null
              : (_) => _focusNode.unfocus(),
          onEditingComplete: PlatformUtils.isWeb ? null : _focusNode.unfocus,
          onChanged: _settingsController.updateUpdateProxyUrl,
        ),
      );
    });
  }

  void _syncTextController() {
    final current = _settingsController.updateProxyUrl.value;
    if (_focusNode.hasFocus) {
      return;
    }
    if (_controller.text == current) {
      return;
    }
    _controller.value = TextEditingValue(
      text: current,
      selection: TextSelection.collapsed(offset: current.length),
    );
  }
}

class CheckUpdateButton extends StatelessWidget {
  const CheckUpdateButton({super.key});

  @override
  Widget build(BuildContext context) {
    final appUpdateService = Get.find<AppUpdateService>();
    return Obx(() {
      return ElevatedButton(
        onPressed: appUpdateService.isCheckingForUpdates.value
            ? null
            : () async => await checkUpdate(showTip: true, forceCheck: true),
        child: appUpdateService.isCheckingForUpdates.value
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(I18n.executeUpdate.tr),
      );
    });
  }
}
