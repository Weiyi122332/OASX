import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_design_tokens.dart';

/// 统一视觉规范的模态对话框壳。
class OasDialog extends StatelessWidget {
  const OasDialog({
    super.key,
    required this.title,
    required this.content,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.width = 400,
    this.maxHeight,
    this.scrollable = true,
    this.actions,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget content;
  final double width;
  final double? maxHeight;
  final bool scrollable;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final resolvedMaxHeight =
        maxHeight ??
        (MediaQuery.sizeOf(context).height * 0.65).clamp(240.0, 620.0);
    final effectiveActions =
        actions ??
        [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(I18n.close.tr),
          ),
        ];

    return Dialog(
      backgroundColor: tokens.cardBackground,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: tokens.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: (iconColor ?? colors.primary).withValues(
                          alpha: 0.14,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        icon,
                        size: 19,
                        color: iconColor ?? colors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle != null &&
                            subtitle!.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: resolvedMaxHeight),
                  child: scrollable
                      ? SingleChildScrollView(child: content)
                      : content,
                ),
              ),
              if (effectiveActions.isNotEmpty) ...[
                const SizedBox(height: 18),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  overflowSpacing: 8,
                  children: effectiveActions,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
