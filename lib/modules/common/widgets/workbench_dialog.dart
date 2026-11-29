import 'package:flutter/material.dart';
import 'package:oasx/ui/oas_ui.dart';

/// A scrollable detail or confirmation dialog with a bounded content width.
class WorkbenchDialog extends StatelessWidget {
  const WorkbenchDialog({
    super.key,
    required this.title,
    required this.content,
    this.width = 380,
    this.actions,
    this.icon,
    this.subtitle,
    this.iconColor,
  });

  final String title;
  final Widget content;
  final double width;
  final List<Widget>? actions;
  final IconData? icon;
  final String? subtitle;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => OasDialog(
    title: title,
    subtitle: subtitle,
    icon: icon,
    iconColor: iconColor,
    width: width,
    content: content,
    actions: actions,
  );
}
