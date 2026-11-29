import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:oasx/service/app_update/models/app_update_plan.dart';
import 'package:oasx/service/app_update_service.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

/// Renders the shared app update dialog.
class AppUpdateDialog extends StatelessWidget {
  const AppUpdateDialog({
    super.key,
    required this.plan,
    required this.service,
  });

  final AppUpdatePlan plan;
  final AppUpdateService service;

  @override
  Widget build(BuildContext context) {
    return OasDialog(
      title: I18n.findNewVersion.tr,
      icon: Icons.system_update_rounded,
      width: 440,
      scrollable: false,
      content: _buildContent(context),
      actions: [_buildActions(context)],
    );
  }

  Widget _buildContent(BuildContext context) {
    final tokens = context.oasTokens;
    return SizedBox(
      height: 320,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OasStatusBadge(
                label:
                    '${I18n.latestVersion.tr}: ${plan.release.version ?? 'v0.0.0'}',
                tone: OasBadgeTone.primary,
                showDot: true,
              ),
              OasStatusBadge(
                label: '${I18n.currentVersion.tr}: ${plan.currentVersion}',
                tone: OasBadgeTone.neutral,
              ),
            ],
          ),
          if (!plan.canInstallInApp) ...[
            const SizedBox(height: 8),
            Text(
              I18n.updateReleasePageOnly.tr,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.canvasBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.borderColor),
              ),
              child: SingleChildScrollView(
                child: MarkdownBody(data: plan.release.body ?? ''),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressSection() {
    if (!service.isInstalling.value) {
      return const SizedBox.shrink();
    }
    final progress = service.downloadProgress.value;
    final hasKnownTotal = progress >= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        LinearProgressIndicator(value: hasKnownTotal ? progress : null),
        const SizedBox(height: 6),
        Text(service.downloadProgressLabel.value),
      ],
    );
  }

  Widget _buildActions(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Obx(() {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildProgressSection(),
            if (service.isInstalling.value) const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => service.openReleasePage(plan.release),
                  child: Text(I18n.openReleasePage.tr),
                ),
                if (plan.canInstallInApp) ...[
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: service.isInstalling.value
                        ? null
                        : () => service.installUpdate(plan),
                    child: Text(
                      service.isInstalling.value
                          ? I18n.updateDownloading.tr
                          : plan.installActionKey.tr,
                    ),
                  ),
                ],
              ],
            ),
          ],
        );
      }),
    );
  }
}
