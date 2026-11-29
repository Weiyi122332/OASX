import 'package:flutter/material.dart';
import 'package:oasx/modules/settings/widgets/setting_item.dart';
import 'package:oasx/ui/oas_ui.dart';

class SettingCard extends StatelessWidget {
  final String title;
  final List<SettingItem> items;
  final IconData? icon;

  const SettingCard({
    super.key,
    required this.title,
    required this.items,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    return OasCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OasSectionHeader(title: title, icon: icon),
          const SizedBox(height: 12),
          for (final (index, item) in items.indexed) ...[
            if (index > 0)
              Divider(height: 16, color: tokens.subtleBorderColor),
            item,
          ],
        ],
      ),
    );
  }
}
