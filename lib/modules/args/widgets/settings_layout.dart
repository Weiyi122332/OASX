part of args;

String _settingsText(dynamic value, String fallback) {
  if (value is String) return value.tr;
  if (value is Map) {
    final locale = Get.locale?.toString().replaceAll('-', '_') ?? 'zh_CN';
    final translated = value[locale] ?? value['en_US'] ?? value['zh_CN'];
    if (translated is String && translated.isNotEmpty) return translated;
  }
  return fallback;
}

class _SettingsFields {
  const _SettingsFields(this.name, this.names, [this.labels = const {}]);

  final String name;
  final Set<String> names;
  final Map<dynamic, dynamic> labels;
}

class _SettingsPanel {
  const _SettingsPanel(
    this.id,
    this.title,
    this.groups, {
    this.variants = const [],
    this.summaryFields = const {},
  });

  final String id;
  final String title;
  final List<_SettingsFields> groups;
  final List<_SettingsPanel> variants;
  final Map<String, String> summaryFields;
}

Map<String, String> _parseSummaryFields(dynamic raw) {
  if (raw is! Map) {
    return const {};
  }
  final parsed = <String, String>{};
  raw.forEach((key, value) {
    if (key is String && value is String && value.trim().isNotEmpty) {
      parsed[key] = value.trim();
    }
  });
  return parsed;
}

List<_SettingsPanel> _settingsPanels(
  Map<String, GroupsModel> groups,
  List<String> groupNames,
) {
  final remaining = {
    for (final name in groupNames)
      if (groups.containsKey(name))
        name: {
          for (final field in groups[name]!.members.cast<ArgumentModel>())
            if (!field.hidden) field.title,
        },
  };
  final result = <_SettingsPanel>[];

  List<_SettingsFields> takeFields(dynamic specs) {
    final fields = <_SettingsFields>[];
    if (specs is! List) return fields;
    for (final spec in specs.whereType<Map>()) {
      final name = spec['name'];
      final available = remaining[name];
      if (name is! String || available == null) continue;
      final filter = spec['fields'];
      final selected = filter is List
          ? available.intersection(filter.whereType<String>().toSet())
          : available.toSet();
      if (selected.isEmpty) continue;
      final labels = spec['labels'];
      fields.add(
        _SettingsFields(name, selected, labels is Map ? labels : const {}),
      );
      available.removeAll(selected);
    }
    return fields;
  }

  final settings = groups['settings_layout_config']?.members
      .cast<ArgumentModel>();
  if (settings != null) {
    for (final field in settings) {
      final layout = field.uiLayout;
      if (field.value != true || layout is! Map || layout['version'] != 1) {
        continue;
      }
      final sections = layout['sections'];
      if (sections is! List) continue;
      for (final section in sections.whereType<Map>()) {
        final id = section['id'];
        if (id is! String) continue;
        final title = _settingsText(section['title'], id.tr);
        final summaryFields = _parseSummaryFields(section['summary_fields']);
        final variants = section['variants'];
        if (variants is List && variants.isNotEmpty) {
          final variantPanels = <_SettingsPanel>[];
          final usePicker = section['select_variant'] == true;
          for (final variant in variants.whereType<Map>()) {
            final key = variant['id'];
            if (key is! String) continue;
            final label = _settingsText(variant['label'], key.tr);
            final fields = takeFields(variant['groups']);
            if (fields.isEmpty) continue;
            variantPanels.add(
              _SettingsPanel(
                '$id-$key',
                usePicker ? label : '$title · $label',
                fields,
              ),
            );
          }
          if (usePicker && variantPanels.isNotEmpty) {
            result.add(
              _SettingsPanel(
                id,
                title,
                const [],
                variants: variantPanels,
                summaryFields: summaryFields,
              ),
            );
          } else {
            result.addAll(variantPanels);
          }
        } else {
          final fields = takeFields(section['groups']);
          if (fields.isNotEmpty) result.add(_SettingsPanel(id, title, fields));
        }
      }
    }
  }

  for (final entry in remaining.entries) {
    if (entry.value.isEmpty) continue;
    final group = groups[entry.key]!;
    final title = group.members.cast<ArgumentModel>().first.groupTitle;
    result.add(
      _SettingsPanel('group-${entry.key}', _settingsText(title, entry.key.tr), [
        _SettingsFields(entry.key, entry.value),
      ]),
    );
  }
  return result;
}

class _VariantSummaryInfo {
  const _VariantSummaryInfo({
    required this.label,
    required this.configured,
    required this.enabled,
    this.badgeText = '',
  });

  final String label;
  final bool configured;
  final bool enabled;
  final String badgeText;
}

class _SettingsVariantPicker extends StatelessWidget {
  const _SettingsVariantPicker({
    required this.controller,
    required this.section,
    required this.variants,
    required this.summaryFields,
    required this.buildFields,
  });

  final ArgsController controller;
  final (String, String, String) section;
  final List<_SettingsPanel> variants;
  final Map<String, String> summaryFields;
  final Widget Function(_SettingsPanel) buildFields;

  _VariantSummaryInfo _resolveSummary(_SettingsPanel variant) {
    if (summaryFields.isEmpty || variant.groups.isEmpty) {
      return _VariantSummaryInfo(
        label: variant.title,
        configured: false,
        enabled: true,
      );
    }
    final groupName = variant.groups.first.name;
    final primaryKey = summaryFields['primary'];
    final badgeKey = summaryFields['badge'];
    final enableKey = summaryFields['enable'];

    final primaryArg = primaryKey == null
        ? null
        : controller.findArgument(groupName, primaryKey);
    final badgeArg = badgeKey == null
        ? null
        : controller.findArgument(groupName, badgeKey);
    final enableArg = enableKey == null
        ? null
        : controller.findArgument(groupName, enableKey);

    final primaryText = (primaryArg?.value ?? '').toString().trim();
    final configured = primaryText.isNotEmpty;
    final enabled = enableArg == null ? true : enableArg.value == true;

    String badgeText = '';
    if (badgeArg != null) {
      final rawBadge = (badgeArg.value ?? '').toString().trim();
      if (rawBadge.isNotEmpty) {
        badgeText = badgeArg.displayOption(rawBadge);
      }
    }

    if (!configured) {
      return _VariantSummaryInfo(
        label: '${variant.title} · ${I18n.argsSlotUnconfigured.tr}',
        configured: false,
        enabled: enabled,
        badgeText: badgeText,
      );
    }
    final parts = <String>[variant.title, primaryText];
    if (badgeText.isNotEmpty) {
      parts.add(badgeText);
    }
    if (!enabled) {
      parts.add(I18n.argsSlotDisabled.tr);
    }
    return _VariantSummaryInfo(
      label: parts.join(' · '),
      configured: true,
      enabled: enabled,
      badgeText: badgeText,
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    // 触发 GetX 依赖订阅，使编辑表单后下拉选项与计数实时联动
    controller.summaryVersion.value;
    controller.groupsData.value;
    final selections = controller._selectedSettingsVariants;
    final previous = selections[section];
    final summaries = {
      for (final variant in variants) variant.id: _resolveSummary(variant),
    };
    final selected = summaries.containsKey(previous)
        ? previous!
        : variants.first.id;
    final selectedIndex = variants.indexWhere((v) => v.id == selected);
    final selectedSummary = summaries[selected]!;
    final hasSummary = summaryFields.isNotEmpty;
    final configuredCount = summaries.values
        .where((item) => item.configured)
        .length;
    final enabledCount = summaries.values
        .where((item) => item.configured && item.enabled)
        .length;
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasSummary) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _SummaryBadge(
                        icon: Icons.check_circle_outline_rounded,
                        text: I18n.argsSlotEnabledSummary.trParams({
                          'enabled': '$enabledCount',
                          'total': '${variants.length}',
                        }),
                        highlighted: enabledCount > 0,
                      ),
                      _SummaryBadge(
                        icon: Icons.badge_outlined,
                        text: I18n.argsSlotConfiguredSummary.trParams({
                          'configured': '$configuredCount',
                        }),
                        highlighted: false,
                      ),
                      if (selectedSummary.configured)
                        _SlotStatusDot(
                          enabled: selectedSummary.enabled,
                          badgeText: selectedSummary.badgeText,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    if (variants.length > 1) ...[
                      IconButton.outlined(
                        tooltip: I18n.argsPreviousItem.tr,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: selectedIndex > 0
                            ? () => selections[section] =
                                  variants[selectedIndex - 1].id
                            : null,
                        icon: const Icon(Icons.chevron_left_rounded, size: 20),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: WorkbenchSelect<String>(
                        options: summaries.keys,
                        value: selected,
                        optionLabel: (id) => summaries[id]!.label,
                        visibleItems: variants.length > 6 ? 10 : 6,
                        leadingIcon: hasSummary
                            ? Icons.manage_accounts_rounded
                            : Icons.tune_rounded,
                        onChanged: (id) => selections[section] = id,
                      ),
                    ),
                    if (variants.length > 1) ...[
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        tooltip: I18n.argsNextItem.tr,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed:
                            selectedIndex >= 0 &&
                                selectedIndex < variants.length - 1
                            ? () => selections[section] =
                                  variants[selectedIndex + 1].id
                            : null,
                        icon: const Icon(Icons.chevron_right_rounded, size: 20),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        for (final variant in variants)
          Visibility(
            key: ValueKey(variant.id),
            visible: variant.id == selected,
            maintainState: true,
            child: buildFields(variant),
          ),
      ],
    );
  });
}

class _SummaryBadge extends StatelessWidget {
  const _SummaryBadge({
    required this.icon,
    required this.text,
    required this.highlighted,
  });

  final IconData icon;
  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bg = highlighted
        ? colors.primaryContainer.withValues(alpha: 0.7)
        : colors.surfaceContainerHigh;
    final fg = highlighted
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            text,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

class _SlotStatusDot extends StatelessWidget {
  const _SlotStatusDot({required this.enabled, required this.badgeText});

  final bool enabled;
  final String badgeText;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dotColor = enabled ? colors.primary : colors.outline;
    final statusLabel = enabled
        ? (badgeText.isEmpty ? I18n.homeTaskEnabled.tr : badgeText)
        : I18n.argsSlotDisabled.tr;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          statusLabel,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: enabled ? colors.onSurface : colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
