import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_card.dart';
import 'package:oasx/ui/oas_design_tokens.dart';

/// Describes a single action row inside [OasActionSheet].
class OasSheetAction<T> {
  const OasSheetAction({
    required this.value,
    required this.icon,
    required this.label,
    this.enabled = true,
    this.destructive = false,
    this.iconColor,
  });

  final T value;
  final IconData icon;
  final String label;
  final bool enabled;
  final bool destructive;
  final Color? iconColor;
}

/// Presents a rounded floating glass action sheet following the OASX style.
Future<T?> showOasActionSheet<T>({
  required BuildContext context,
  String? title,
  String? subtitle,
  required List<OasSheetAction<T>> actions,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => OasActionSheet<T>(
      title: title,
      subtitle: subtitle,
      actions: actions,
    ),
  );
}

/// Floating glass bottom action sheet for mobile-friendly one-handed actions.
class OasActionSheet<T> extends StatelessWidget {
  const OasActionSheet({
    super.key,
    this.title,
    this.subtitle,
    required this.actions,
  });

  final String? title;
  final String? subtitle;
  final List<OasSheetAction<T>> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final hasTitle = title != null && title!.trim().isNotEmpty;
    final hasSubtitle = subtitle != null && subtitle!.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: OasCard(
        enableGlass: true,
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: colors.outlineVariant,
                  borderRadius: BorderRadius.circular(tokens.pillRadius),
                ),
              ),
            ),
            if (hasTitle)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (hasSubtitle) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final action in actions)
                      _OasSheetActionRow<T>(action: action),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: tokens.subtleBorderColor),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(context).pop(null),
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: Text(
                      I18n.cancel.tr,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OasSheetActionRow<T> extends StatelessWidget {
  const _OasSheetActionRow({required this.action});

  final OasSheetAction<T> action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final iconBg = action.destructive ? tokens.errorSoft : tokens.softAccent;
    final iconFg = !action.enabled
        ? theme.disabledColor
        : action.destructive
            ? tokens.errorColor
            : (action.iconColor ?? colors.primary);
    final labelColor = !action.enabled
        ? theme.disabledColor
        : (action.destructive ? tokens.errorColor : colors.onSurface);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: action.enabled
            ? () => Navigator.of(context).pop(action.value)
            : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(action.icon, size: 18, color: iconFg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    action.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: labelColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
