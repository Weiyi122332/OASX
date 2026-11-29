import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';

import 'package:oasx/modules/common/widgets/workbench_select.dart';
import 'package:oasx/modules/common/widgets/appbar.dart';
import 'package:oasx/modules/settings/oas_card.dart';
import 'package:oasx/modules/settings/settings_leave_handler.dart';
import 'package:oasx/modules/settings/system_card.dart';
import 'package:oasx/modules/settings/user_card.dart';
import 'package:oasx/modules/settings/illustration_card.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';
import 'package:oasx/utils/platform_utils.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key, this.standalone = true});

  final bool standalone;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  static const double _layoutSpacing = 12.0;
  static const double _wideLayoutBreakpoint = 960.0;
  static const double _navWidth = 220.0;
  static const double _topAlignmentTolerance = 12.0;

  final ScrollController _scrollController = ScrollController();
  final GlobalKey _scrollViewKey = GlobalKey();
  late final List<_SettingsSection> _sections = [
    _SettingsSection(
      icon: Icons.manage_accounts_outlined,
      navTitleBuilder: () => I18n.userSetting.tr,
      cardBuilder: () => const UserSettingsCard(),
    ),
    _SettingsSection(
      icon: Icons.dns_outlined,
      navTitleBuilder: () => 'OAS ${I18n.setting.tr}',
      cardBuilder: () => const OasSettingsCard(),
    ),
    _SettingsSection(
      icon: Icons.tune_rounded,
      navTitleBuilder: () => I18n.systemSetting.tr,
      cardBuilder: () => const SystemSettingsCard(),
    ),
    _SettingsSection(
      icon: Icons.image_outlined,
      navTitleBuilder: () => I18n.illustrationSettings.tr,
      cardBuilder: () => const IllustrationSettingsCard(),
    ),
  ];

  int? _selectedSectionIndex;
  bool _isAutoScrolling = false;
  bool _lockSelectionToClickedNav = false;
  bool _hasHandledLeave = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _syncSelectedSectionByViewport();
    });
  }

  @override
  void dispose() {
    _handleLeaveSettings();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final body = SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= _wideLayoutBreakpoint;
          final settingList = _buildSettingList(keyboardInset);

          if (!isWide) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WorkbenchSelect<int>(
                    options: Iterable<int>.generate(_sections.length),
                    value: _selectedSectionIndex ?? 0,
                    optionLabel: (index) => _sections[index].navTitleBuilder(),
                    leadingIcon: _sections[_selectedSectionIndex ?? 0].icon,
                    semanticLabel: I18n.setting.tr,
                    onChanged: _scrollToSection,
                  ),
                  const SizedBox(height: 12),
                  Expanded(child: settingList),
                ],
              ),
            );
          }

          return Padding(
            padding: widget.standalone
                ? const EdgeInsets.fromLTRB(10, 4, 10, 10)
                : EdgeInsets.zero,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPrimaryNav(),
                const SizedBox(width: 10),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: settingList,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (!widget.standalone) {
      return body;
    }
    return Scaffold(
      appBar: buildPlatformAppBar(context, routePath: '/settings'),
      body: body,
    );
  }

  void _handleLeaveSettings() {
    if (_hasHandledLeave) {
      return;
    }
    _hasHandledLeave = true;
    unawaited(handleSettingsLeaveEffect());
  }

  void _handleScroll() {
    if (_isAutoScrolling || _lockSelectionToClickedNav || !mounted) {
      return;
    }
    _syncSelectedSectionByViewport();
  }

  void _syncSelectedSectionByViewport() {
    final sectionIndex = _findCurrentSectionIndex();
    if (sectionIndex == _selectedSectionIndex) {
      return;
    }
    setState(() => _selectedSectionIndex = sectionIndex);
  }

  int? _findCurrentSectionIndex() {
    final viewportContext = _scrollViewKey.currentContext;
    if (viewportContext == null) {
      return _selectedSectionIndex;
    }

    final viewportRenderObject = viewportContext.findRenderObject();
    if (viewportRenderObject is! RenderBox || !viewportRenderObject.hasSize) {
      return _selectedSectionIndex;
    }

    final viewportTop = viewportRenderObject.localToGlobal(Offset.zero).dy;
    int? passedTopSectionIndex;
    int? upcomingSectionIndex;
    var nearestUpcomingTop = double.infinity;

    for (var index = 0; index < _sections.length; index++) {
      final sectionContext = _sections[index].key.currentContext;
      if (sectionContext == null) {
        continue;
      }
      final sectionRenderObject = sectionContext.findRenderObject();
      if (sectionRenderObject is! RenderBox || !sectionRenderObject.hasSize) {
        continue;
      }

      final sectionTop =
          sectionRenderObject.localToGlobal(Offset.zero).dy - viewportTop;
      if (sectionTop <= _topAlignmentTolerance) {
        passedTopSectionIndex = index;
        continue;
      }
      if (sectionTop < nearestUpcomingTop) {
        nearestUpcomingTop = sectionTop;
        upcomingSectionIndex = index;
      }
    }

    return passedTopSectionIndex ??
        upcomingSectionIndex ??
        _selectedSectionIndex;
  }

  Future<void> _scrollToSection(int index) async {
    if (index < 0 || index >= _sections.length) {
      return;
    }

    final targetContext = _sections[index].key.currentContext;
    if (targetContext == null) {
      return;
    }

    setState(() {
      _selectedSectionIndex = index;
      _lockSelectionToClickedNav = true;
    });

    _isAutoScrolling = true;
    await Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOutCubic,
      alignment: 0,
    );
    _isAutoScrolling = false;
  }

  Widget _buildSettingList(double keyboardInset) {
    return Scrollbar(
      controller: _scrollController,
      child: NotificationListener<UserScrollNotification>(
        onNotification: (notification) {
          if (_isAutoScrolling || !mounted) {
            return false;
          }
          if (notification.direction != ScrollDirection.idle &&
              _lockSelectionToClickedNav) {
            setState(() => _lockSelectionToClickedNav = false);
          }
          return false;
        },
        child: SingleChildScrollView(
          key: _scrollViewKey,
          controller: _scrollController,
          keyboardDismissBehavior: PlatformUtils.isWeb
              ? ScrollViewKeyboardDismissBehavior.manual
              : ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.only(
            bottom: keyboardInset > 0 ? keyboardInset + 24 : 0,
          ),
          child: Column(
            children: _sections
                .map(
                  (section) => Container(
                    key: section.key,
                    margin: const EdgeInsets.only(bottom: _layoutSpacing),
                    child: section.cardBuilder(),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(
    BuildContext context,
    _SettingsSection section,
    bool selected,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(
          section.icon,
          size: 19,
          color: selected ? colors.primary : colors.onSurfaceVariant,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            section.navTitleBuilder(),
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: selected ? colors.primary : colors.onSurface,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryNav() {
    final tokens = context.oasTokens;
    final theme = Theme.of(context);
    return SizedBox(
      width: _navWidth,
      child: OasCard(
        enableGlass: true,
        padding: EdgeInsets.zero,
        backgroundColor: tokens.menuBackground,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Text(
              I18n.setting.tr,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Divider(height: 1, color: tokens.subtleBorderColor),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(8),
              children: [
                for (final (index, section) in _sections.indexed) ...[
                  Material(
                    color: index == _selectedSectionIndex
                        ? tokens.softAccent
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _scrollToSection(index),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: _sectionLabel(
                          context,
                          section,
                          index == _selectedSectionIndex,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _SettingsSection {
  _SettingsSection({
    required this.icon,
    required this.navTitleBuilder,
    required this.cardBuilder,
  });

  final GlobalKey key = GlobalKey();
  final IconData icon;
  final String Function() navTitleBuilder;
  final Widget Function() cardBuilder;
}
