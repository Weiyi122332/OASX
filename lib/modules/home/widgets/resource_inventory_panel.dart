import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/api/api_client.dart';
import 'package:oasx/modules/common/widgets/workbench_select.dart';
import 'package:oasx/modules/home/models/resource_inventory_models.dart';
import 'package:oasx/translation/i18n_content.dart';
import 'package:oasx/ui/oas_ui.dart';

typedef ResourceInventoryLoader =
    Future<ResourceInventoryResponse> Function(
      String scriptName,
      String? dateKey,
    );

class ResourceInventoryPanel extends StatefulWidget {
  const ResourceInventoryPanel({
    super.key,
    required this.scriptName,
    this.loader,
  });

  final String scriptName;
  final ResourceInventoryLoader? loader;

  @override
  State<ResourceInventoryPanel> createState() => _ResourceInventoryPanelState();
}

class _ResourceInventoryPanelState extends State<ResourceInventoryPanel> {
  ResourceInventoryResponse? _data;
  String? _selectedDate;
  String? _error;
  bool _loading = false;
  int _revision = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_load()),
    );
  }

  @override
  void didUpdateWidget(covariant ResourceInventoryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scriptName != widget.scriptName) {
      _revision++;
      _data = null;
      _selectedDate = null;
      _error = null;
      _loading = false;
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _revision++;
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || widget.scriptName.isEmpty) return;
    final revision = ++_revision;
    final scriptName = widget.scriptName;
    final selectedDate = _selectedDate;
    setState(() => _loading = true);
    try {
      final data =
          await (widget.loader?.call(scriptName, selectedDate) ??
              ApiClient().getResourceInventory(
                scriptName,
                dateKey: selectedDate,
              ));
      if (!mounted || revision != _revision) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } catch (error) {
      if (!mounted || revision != _revision) return;
      setState(() => _error = '${I18n.resourceReadFailed.tr}\n$error');
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  void _selectDate(String? value) {
    final selected = value == 'latest' ? null : value;
    if (_selectedDate == selected) return;
    setState(() {
      _revision++;
      _loading = false;
      _selectedDate = selected;
      _data = null;
      _error = null;
    });
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.oasTokens;
    final data = _data;
    final snapshot = data?.snapshot;
    final dates = data?.dates ?? const <String>[];
    final schedule = data == null
        ? I18n.resourceSchedule.tr
        : !data.enabled
        ? I18n.resourceScheduleDisabled.tr
        : data.cron == '0 23 * * *'
        ? I18n.resourceSchedule.tr
        : I18n.resourceCustomSchedule.trParams({'cron': data.cron});

    return ListView(
      key: ValueKey('resource-panel-${widget.scriptName}'),
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        OasCard(
          enableGlass: true,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OasSectionHeader(
                title: I18n.homeResourcesTab.tr,
                subtitle: snapshot?.capturedAtLabel,
                icon: Icons.inventory_2_outlined,
                trailing: IconButton(
                  tooltip: I18n.resourceRefresh.tr,
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
              const SizedBox(height: 10),
              WorkbenchSelect<String>(
                key: ValueKey('resource-date-${widget.scriptName}'),
                options: {
                  'latest',
                  ...dates,
                  if (_selectedDate != null) _selectedDate!,
                },
                value: _selectedDate ?? 'latest',
                optionLabel: (date) =>
                    date == 'latest' ? I18n.resourceLatest.tr : date,
                semanticLabel: I18n.homeStatsSelectedDate.tr,
                leadingIcon: Icons.calendar_today_outlined,
                onChanged: _selectDate,
              ),
            ],
          ),
        ),
        if (_loading) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(minHeight: 2),
        ],
        if (_error != null) ...[
          SizedBox(height: tokens.sectionGap),
          OasCard(
            borderColor: tokens.errorColor.withValues(alpha: 0.4),
            backgroundColor: tokens.errorSoft.withValues(alpha: 0.35),
            child: Text(_error!, style: TextStyle(color: tokens.errorColor)),
          ),
        ],
        if (snapshot == null && !_loading && _error == null) ...[
          SizedBox(height: tokens.sectionGap),
          OasCard(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Text(I18n.resourceEmpty.tr, textAlign: TextAlign.center),
          ),
        ],
        if (snapshot != null) ...[
          SizedBox(height: tokens.sectionGap),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 680
                  ? 4
                  : constraints.maxWidth >= 280
                  ? 2
                  : 1;
              const spacing = 10.0;
              final width =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final entry in <String, String>{
                    'coins': I18n.resourceCoins.tr,
                    'stamina': I18n.resourceStamina.tr,
                    'jade': I18n.resourceJade.tr,
                    'mystery_amulets': I18n.resourceAmulets.tr,
                  }.entries)
                    SizedBox(
                      width: width,
                      child: _ResourceCard(
                        resource: entry.key,
                        label: entry.value,
                        balance: snapshot.resources[entry.key],
                      ),
                    ),
                ],
              );
            },
          ),
          if (snapshot.status != 'complete') ...[
            const SizedBox(height: 10),
            OasCard(
              borderColor: tokens.errorColor.withValues(alpha: 0.35),
              backgroundColor: tokens.errorSoft.withValues(alpha: 0.35),
              padding: const EdgeInsets.all(12),
              child: Text(
                I18n.resourcePartial.tr,
                style: TextStyle(color: tokens.errorColor),
              ),
            ),
          ],
        ],
        SizedBox(height: tokens.sectionGap),
        OasCard(
          backgroundColor: tokens.menuBackground,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  schedule,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({
    required this.resource,
    required this.label,
    required this.balance,
  });

  final String resource;
  final String label;
  final ResourceBalance? balance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.oasTokens;
    final value = balance;
    final hint = value?.quantity == null
        ? I18n.resourceUnknown.tr
        : resource == 'mystery_amulets'
        ? I18n.resourceAmuletHint.tr
        : value!.exact
        ? ''
        : I18n.resourceCompact.tr;
    return Tooltip(
      message: value?.error ?? '',
      child: OasCard(
        enableGlass: true,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: tokens.canvasBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Image.asset(
                    'assets/images/resources/$resource.png',
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value?.formatted ?? '—',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hint.isEmpty ? ' ' : hint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
