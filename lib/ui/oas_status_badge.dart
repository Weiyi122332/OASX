import 'package:flutter/material.dart';
import 'package:oasx/ui/oas_design_tokens.dart';

/// 状态徽章语义色调。
enum OasBadgeTone { running, warning, stopped, primary, info, error, neutral }

/// 统一胶囊状态徽章。
class OasStatusBadge extends StatelessWidget {
  const OasStatusBadge({
    super.key,
    required this.label,
    this.tone = OasBadgeTone.neutral,
    this.showDot = false,
    this.icon,
    this.compact = false,
  });

  final String label;
  final OasBadgeTone tone;
  final bool showDot;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final (bg, fg) = switch (tone) {
      OasBadgeTone.running => (tokens.runningSoft, tokens.runningColor),
      OasBadgeTone.warning => (tokens.warningSoft, tokens.warningColor),
      OasBadgeTone.stopped => (tokens.stoppedSoft, tokens.stoppedColor),
      OasBadgeTone.primary => (tokens.softAccent, colors.primary),
      OasBadgeTone.info => (tokens.infoSoft, tokens.infoColor),
      OasBadgeTone.error => (tokens.errorSoft, tokens.errorColor),
      OasBadgeTone.neutral => (colors.surfaceContainerHigh, colors.onSurfaceVariant),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(tokens.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: compact ? 6 : 7,
              height: compact ? 6 : 7,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  (compact
                          ? theme.textTheme.labelSmall
                          : theme.textTheme.labelMedium)
                      ?.copyWith(color: fg, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
