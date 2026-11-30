import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:oasx/modules/common/widgets/compact_layout_scope.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/widgets/config_state_indicator.dart';
import 'package:oasx/modules/server/index.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

Widget getTitle(BuildContext context, {String? routePath}) {
  final resolvedRoutePath = _resolveRoutePath(context, routePath: routePath);
  return switch (resolvedRoutePath) {
    '/settings' => const SettingTitle(),
    '/server' => const ServerTitle(),
    _ => const HomeTitleBar(),
  };
}

String _resolveRoutePath(BuildContext context, {String? routePath}) {
  final explicitRoute = routePath?.trim() ?? '';
  if (explicitRoute.isNotEmpty) {
    return explicitRoute;
  }

  final routingCurrent = Get.routing.current;
  if (routingCurrent.isNotEmpty) {
    return routingCurrent;
  }

  final routeName = ModalRoute.of(context)?.settings.name;
  if (routeName != null && routeName.isNotEmpty) {
    return routeName;
  }
  return Get.currentRoute;
}

class HomeTitleBar extends StatelessWidget {
  const HomeTitleBar({super.key});

  @override
  Widget build(BuildContext context) {
    final icon = ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: Image.asset(
        'assets/images/Icon-app.png',
        height: 24,
        width: 24,
        fit: BoxFit.cover,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 110) {
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: icon,
          );
        }
        if (!Get.isRegistered<HomeDashboardController>()) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 10),
              Flexible(
                child: _TitleLabel(text: 'OASX', segments: [I18n.home.tr]),
              ),
            ],
          );
        }
        final scope = CompactLayoutScope.of(context);
        if (scope?.compact == true && scope?.onOpenConfigSwitcher != null) {
          return _CompactConfigTitle(
            icon: icon,
            onTap: scope!.onOpenConfigSwitcher!,
          );
        }
        final controller = Get.find<HomeDashboardController>();
        return Obx(() {
          final script = controller.activeScriptModel;
          final activeTask = controller.activeTaskName.value.trim();
          final tab = controller.activeWorkbenchTab.value;
          final linked = controller.isLinkModeEnabled.value;
          final linkedCount = controller.validLinkedScripts.length;
          final pageLabel = activeTask.isNotEmpty
              ? activeTask.tr
              : switch (tab) {
                  HomeWorkbenchTab.status => I18n.overview.tr,
                  HomeWorkbenchTab.tasks => I18n.homeTasksTab.tr,
                  HomeWorkbenchTab.stats => I18n.homeStatsTab.tr,
                  HomeWorkbenchTab.resources => I18n.homeResourcesTab.tr,
                  HomeWorkbenchTab.logs => I18n.log.tr,
                };
          final segments = <String>[
            if (script != null) script.name else I18n.home.tr,
            if (script != null) pageLabel,
          ];
          final showPills = constraints.maxWidth >= 360 && script != null;
          final state = script == null
              ? HomeScriptStateFilter.stopped
              : controller.scriptStateFor(script);
          final badgeTone = switch (state) {
            HomeScriptStateFilter.running => OasBadgeTone.running,
            HomeScriptStateFilter.abnormal => OasBadgeTone.warning,
            HomeScriptStateFilter.offline => OasBadgeTone.info,
            HomeScriptStateFilter.stopped ||
            HomeScriptStateFilter.all => OasBadgeTone.stopped,
          };

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 10),
              Flexible(
                child: _TitleLabel(text: 'OASX', segments: segments),
              ),
              if (showPills) ...[
                const SizedBox(width: 10),
                OasStatusBadge(
                  label: state.label,
                  tone: badgeTone,
                  showDot: true,
                  compact: true,
                ),
                if (linked && linkedCount > 0) ...[
                  const SizedBox(width: 6),
                  OasStatusBadge(
                    label: I18n.selectedCount.trParams({
                      'count': '$linkedCount',
                    }),
                    tone: OasBadgeTone.primary,
                    compact: true,
                  ),
                ],
              ],
            ],
          );
        });
      },
    );
  }
}

class _CompactConfigTitle extends StatelessWidget {
  const _CompactConfigTitle({required this.icon, required this.onTap});

  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<HomeDashboardController>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;

    return Obx(() {
      final script = controller.activeScriptModel;
      final linked = controller.isLinkModeEnabled.value;
      final linkedCount = controller.validLinkedScripts.length;
      final state = script == null
          ? HomeScriptStateFilter.stopped
          : controller.scriptStateFor(script);
      final dotColor = switch (state) {
        HomeScriptStateFilter.running => tokens.runningColor,
        HomeScriptStateFilter.abnormal => tokens.warningColor,
        HomeScriptStateFilter.offline => tokens.infoColor,
        HomeScriptStateFilter.stopped ||
        HomeScriptStateFilter.all => tokens.stoppedColor,
      };

      return Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey<String>('compact-config-switcher'),
          borderRadius: BorderRadius.circular(tokens.pillRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                const SizedBox(width: 8),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    script?.name ?? I18n.home.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                Icon(
                  Icons.expand_more_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
                if (linked && linkedCount > 0) ...[
                  const SizedBox(width: 4),
                  OasStatusBadge(
                    label: I18n.selectedCount.trParams({'count': '$linkedCount'}),
                    tone: OasBadgeTone.primary,
                    compact: true,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    });
  }
}

class SettingTitle extends StatelessWidget {
  const SettingTitle({super.key});

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
    final backButton =
        canPop &&
        switch (Theme.of(context).platform) {
          TargetPlatform.android => false,
          TargetPlatform.iOS => false,
          _ => true,
        };
    return Padding(
      padding: const EdgeInsets.only(left: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (backButton) ...[
            BackButton(onPressed: _backHomeOrPop),
            const SizedBox(width: 6),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: Image.asset(
              'assets/images/Icon-app.png',
              height: 24,
              width: 24,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: _TitleLabel(text: 'OASX', segments: [I18n.setting.tr]),
          ),
        ],
      ),
    );
  }

  void _backHomeOrPop() {
    final canPop = Get.key.currentState?.canPop() ?? false;
    if (canPop || Get.previousRoute.isNotEmpty) {
      Get.back();
      return;
    }
    Get.offAllNamed('/home');
  }
}

class ServerTitle extends StatelessWidget {
  const ServerTitle({super.key});

  @override
  Widget build(BuildContext context) {
    final backButton = switch (Theme.of(context).platform) {
      TargetPlatform.android => false,
      TargetPlatform.iOS => false,
      _ => true,
    };
    return Padding(
      padding: const EdgeInsets.only(left: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Obx(() {
            if (backButton &&
                !Get.find<ServerController>().isDeployLoading.value) {
              return const Row(
                mainAxisSize: MainAxisSize.min,
                children: [BackButton(), SizedBox(width: 6)],
              );
            }
            return const SizedBox.shrink();
          }),
          ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: Image.asset(
              'assets/images/Icon-app.png',
              height: 24,
              width: 24,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: _TitleLabel(text: 'OASX', segments: [I18n.setupDeploy.tr]),
          ),
        ],
      ),
    );
  }
}

class _TitleLabel extends StatelessWidget {
  const _TitleLabel({required this.text, this.segments = const []});

  final String text;
  final List<String> segments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasSegments = segments.isNotEmpty;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: hasSegments ? colors.onSurfaceVariant : colors.onSurface,
          ),
        ),
        for (var i = 0; i < segments.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Text(
              '/',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ),
          ),
          Flexible(
            child: Text(
              segments[i],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: i == segments.length - 1
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: i == segments.length - 1
                    ? colors.onSurface
                    : colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
