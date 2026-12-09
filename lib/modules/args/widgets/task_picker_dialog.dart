part of args;

class TaskPickerSection {
  const TaskPickerSection({
    required this.id,
    required this.label,
    required this.tasks,
  });

  final String id;
  final String label;
  final List<String> tasks;
}

class TaskGroupCatalogResolver {
  static const String allCategoryId = '__all__';
  static const String otherCategoryId = '__other__';

  static const Set<String> _ignoredGroups = <String>{
    'Overview',
    'TaskList',
    'Task Group',
    'Tools',
  };

  static const List<String> _preferredCategoryOrder = <String>[
    'Daily Task',
    'Soul Zones',
    'Guild',
    'Liver Emperor Exclusive',
    'Weekly Task',
    'Activity Task',
    'Script',
  ];

  static const Map<String, List<String>> _fallbackMenu = <String, List<String>>{
    'Daily Task': <String>[
      'DailyTrifles',
      'AreaBoss',
      'GoldYoukai',
      'ExperienceYoukai',
      'Nian',
      'TalismanPass',
      'DemonEncounter',
      'Pets',
      'SoulsTidy',
      'BlueDarumaFeed',
      'Delegation',
      'WantedQuests',
      'Tako',
      'AutoCheckinBigGod',
      'ResourceInventory',
    ],
    'Soul Zones': <String>[
      'Orochi',
      'Sougenbi',
      'FallenSun',
      'EternitySea',
      'SixRealms',
      'OtherWorldTwilight',
    ],
    'Guild': <String>[
      'KekkaiUtilize',
      'KekkaiActivation',
      'RealmRaid',
      'RyouToppa',
      'Dokan',
      'CollectiveMissions',
      'Hunt',
      'AbyssShadows',
      'GuildBanquet',
      'DemonRetreat',
      'GuildActivityMonitor',
    ],
    'Liver Emperor Exclusive': <String>[
      'BondlingFairyland',
      'EvoZone',
      'GoryouRealm',
      'Exploration',
      'Hyakkiyakou',
      'HeroTest',
      'FindJade',
      'MemoryScrolls',
    ],
    'Weekly Task': <String>[
      'TrueOrochi',
      'WeeklyPurchase',
      'Secret',
      'WeeklyTrifles',
      'MysteryShop',
      'Duel',
      'Chess',
      'DraftDuel',
    ],
    'Activity Task': <String>[
      'ActivityShikigami',
      'MartialArts',
      'MetaDemonTicket',
      'MetaDemon',
      'FrogBoss',
      'FloatParade',
      'LBS',
      'Quiz',
      'KittyShop',
      'DyeTrials',
      'GuguArtStudio',
    ],
    'Script': <String>['Restart', 'AutoSwitchAccount'],
  };

  static String? _cachedAddress;
  static Map<String, List<String>>? _cachedMenu;
  static Future<Map<String, List<String>>>? _inflight;

  static Map<String, List<String>> initialMenu() {
    final currentAddress = ApiClient().address;
    if (_cachedMenu != null &&
        _cachedMenu!.isNotEmpty &&
        _cachedAddress == currentAddress) {
      return _cachedMenu!;
    }
    return _fallbackMenu;
  }

  static Future<Map<String, List<String>>> loadMenu() async {
    final currentAddress = ApiClient().address;
    if (_cachedMenu != null &&
        _cachedMenu!.isNotEmpty &&
        _cachedAddress == currentAddress) {
      return _cachedMenu!;
    }
    if (_inflight != null && _cachedAddress == currentAddress) {
      return _inflight!;
    }
    _cachedAddress = currentAddress;
    final future = _fetchMenu(currentAddress);
    _inflight = future;
    return future;
  }

  static Future<Map<String, List<String>>> _fetchMenu(String address) async {
    try {
      final menu = await ApiClient().getScriptMenu();
      if (menu.isNotEmpty) {
        if (_cachedAddress == address) {
          _cachedMenu = menu;
        }
        return menu;
      }
    } catch (_) {
      // Offline or test environments safely fall back to built-in categories.
    } finally {
      if (_cachedAddress == address) {
        _inflight = null;
      }
    }
    return _fallbackMenu;
  }

  @visibleForTesting
  static void resetCache() {
    _cachedAddress = null;
    _cachedMenu = null;
    _inflight = null;
  }

  static final RegExp _taskIdentifierPattern = RegExp(r'^[A-Z][A-Za-z0-9]*$');

  /// 判断列表项是否为可跳转参数页的独立任务标识（排除式神活动内部「体力/百体」等阶段名）。
  static bool isNavigableTaskIdentifier(String task, {String? ownerTask}) {
    final normalized = task.trim();
    if (normalized.isEmpty) {
      return false;
    }
    final owner = (ownerTask ?? '').trim();
    if (owner.isNotEmpty && normalized == owner) {
      return false;
    }
    final menu = initialMenu();
    for (final entry in menu.entries) {
      if (_ignoredGroups.contains(entry.key)) {
        continue;
      }
      if (entry.value.contains(normalized)) {
        return true;
      }
    }
    if (owner.startsWith('TaskGroup') &&
        _taskIdentifierPattern.hasMatch(normalized)) {
      return true;
    }
    return false;
  }

  static List<TaskPickerSection> buildSections({
    required List<String> options,
    required Map<String, List<String>> menu,
  }) {
    final validOptions = <String>[];
    final validSet = <String>{};
    for (final raw in options) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty && validSet.add(trimmed)) {
        validOptions.add(trimmed);
      }
    }
    if (validOptions.isEmpty) {
      return const <TaskPickerSection>[];
    }

    final sourceMenu = menu.isEmpty ? _fallbackMenu : menu;
    final orderedCategoryIds = <String>[
      for (final key in _preferredCategoryOrder)
        if (sourceMenu.containsKey(key)) key,
      for (final key in sourceMenu.keys)
        if (!_ignoredGroups.contains(key) &&
            !_preferredCategoryOrder.contains(key))
          key,
    ];

    final assigned = <String>{};
    final sections = <TaskPickerSection>[];
    for (final categoryId in orderedCategoryIds) {
      final rawTasks = sourceMenu[categoryId] ?? const <String>[];
      final matched = <String>[];
      for (final raw in rawTasks) {
        final task = raw.trim();
        if (validSet.contains(task) && assigned.add(task)) {
          matched.add(task);
        }
      }
      if (matched.isNotEmpty) {
        sections.add(
          TaskPickerSection(
            id: categoryId,
            label: categoryId.tr,
            tasks: matched,
          ),
        );
      }
    }

    final uncategorized = <String>[
      for (final task in validOptions)
        if (!assigned.contains(task)) task,
    ];
    if (uncategorized.isNotEmpty) {
      sections.add(
        TaskPickerSection(
          id: otherCategoryId,
          label: I18n.argsTaskListOtherGroup.tr,
          tasks: uncategorized,
        ),
      );
    }
    return sections;
  }
}

Future<List<String>?> showTaskGroupPicker({
  required BuildContext context,
  required List<String> existingTasks,
  required List<String> options,
  String Function(String)? optionLabel,
  int? maxCount,
  Future<Map<String, List<String>>> Function()? menuLoader,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= 600;
  if (isWide) {
    return showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => _TaskGroupPickerDialog(
        existingTasks: existingTasks,
        options: options,
        optionLabel: optionLabel,
        maxCount: maxCount,
        menuLoader: menuLoader,
      ),
    );
  }
  return showModalBottomSheet<List<String>>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _TaskGroupPickerSheet(
      existingTasks: existingTasks,
      options: options,
      optionLabel: optionLabel,
      maxCount: maxCount,
      menuLoader: menuLoader,
    ),
  );
}

class _TaskGroupPickerDialog extends StatelessWidget {
  const _TaskGroupPickerDialog({
    required this.existingTasks,
    required this.options,
    this.optionLabel,
    this.maxCount,
    this.menuLoader,
  });

  final List<String> existingTasks;
  final List<String> options;
  final String Function(String)? optionLabel;
  final int? maxCount;
  final Future<Map<String, List<String>>> Function()? menuLoader;

  @override
  Widget build(BuildContext context) {
    final tokens = context.oasTokens;
    final screenSize = MediaQuery.sizeOf(context);
    final dialogHeight = (screenSize.height * 0.80).clamp(380.0, 620.0);
    return Dialog(
      backgroundColor: tokens.cardBackground,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: tokens.borderColor),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 640, maxHeight: dialogHeight),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: _TaskGroupPickerContent(
            existingTasks: existingTasks,
            options: options,
            optionLabel: optionLabel,
            maxCount: maxCount,
            menuLoader: menuLoader,
            isSheet: false,
          ),
        ),
      ),
    );
  }
}

class _TaskGroupPickerSheet extends StatelessWidget {
  const _TaskGroupPickerSheet({
    required this.existingTasks,
    required this.options,
    this.optionLabel,
    this.maxCount,
    this.menuLoader,
  });

  final List<String> existingTasks;
  final List<String> options;
  final String Function(String)? optionLabel;
  final int? maxCount;
  final Future<Map<String, List<String>>> Function()? menuLoader;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = context.oasTokens;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = (screenHeight * 0.86).clamp(340.0, 680.0);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.fromLTRB(8, 8, 8, bottomInset + 8),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: OasCard(
          enableGlass: true,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: colors.outlineVariant,
                    borderRadius: BorderRadius.circular(tokens.pillRadius),
                  ),
                ),
              ),
              Expanded(
                child: _TaskGroupPickerContent(
                  existingTasks: existingTasks,
                  options: options,
                  optionLabel: optionLabel,
                  maxCount: maxCount,
                  menuLoader: menuLoader,
                  isSheet: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerTaskEntry {
  const _PickerTaskEntry({
    required this.key,
    required this.label,
    required this.categoryId,
    required this.categoryLabel,
  });

  final String key;
  final String label;
  final String categoryId;
  final String categoryLabel;
}

class _TaskGroupPickerContent extends StatefulWidget {
  const _TaskGroupPickerContent({
    required this.existingTasks,
    required this.options,
    required this.isSheet,
    this.optionLabel,
    this.maxCount,
    this.menuLoader,
  });

  final List<String> existingTasks;
  final List<String> options;
  final bool isSheet;
  final String Function(String)? optionLabel;
  final int? maxCount;
  final Future<Map<String, List<String>>> Function()? menuLoader;

  @override
  State<_TaskGroupPickerContent> createState() =>
      _TaskGroupPickerContentState();
}

class _TaskGroupPickerContentState extends State<_TaskGroupPickerContent> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  late Map<String, List<String>> _menu;
  late Set<String> _existingSet;
  final List<String> _stagedTasks = <String>[];
  String _selectedCategory = TaskGroupCatalogResolver.allCategoryId;
  String _searchQuery = '';

  String _labelOf(String task) =>
      widget.optionLabel?.call(task) ?? task.tr;

  int get _totalUsed => _existingSet.length + _stagedTasks.length;

  bool get _atLimit =>
      widget.maxCount != null && _totalUsed >= widget.maxCount!;

  @override
  void initState() {
    super.initState();
    _existingSet = widget.existingTasks.toSet();
    _menu = widget.menuLoader != null
        ? const <String, List<String>>{}
        : TaskGroupCatalogResolver.initialMenu();
    _loadLatestMenu();
  }

  Future<void> _loadLatestMenu() async {
    final loader = widget.menuLoader ?? TaskGroupCatalogResolver.loadMenu;
    try {
      final fetched = await loader();
      if (!mounted || fetched.isEmpty) {
        return;
      }
      setState(() {
        _menu = fetched;
      });
    } catch (_) {
      // Keep fallback categories on failure.
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _selectCategory(String categoryId) {
    if (_selectedCategory == categoryId) {
      return;
    }
    setState(() {
      _selectedCategory = categoryId;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
    });
    _searchFocusNode.requestFocus();
  }

  void _toggleTask(String task) {
    if (_existingSet.contains(task)) {
      return;
    }
    setState(() {
      final existingIndex = _stagedTasks.indexOf(task);
      if (existingIndex >= 0) {
        _stagedTasks.removeAt(existingIndex);
      } else if (!_atLimit) {
        _stagedTasks.add(task);
      }
    });
  }

  void _clearStaged() {
    if (_stagedTasks.isEmpty) {
      return;
    }
    setState(_stagedTasks.clear);
  }

  void _confirmSelection() {
    if (_stagedTasks.isEmpty) {
      return;
    }
    Navigator.of(context).pop(List<String>.unmodifiable(_stagedTasks));
  }

  bool _matchesQuery(_PickerTaskEntry item, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) {
      return true;
    }
    final compactQ = q.replaceAll(' ', '');
    final labelLower = item.label.toLowerCase();
    final keyLower = item.key.toLowerCase();
    final categoryLower = item.categoryLabel.toLowerCase();
    return labelLower.contains(q) ||
        keyLower.contains(q) ||
        categoryLower.contains(q) ||
        labelLower.replaceAll(' ', '').contains(compactQ) ||
        keyLower.replaceAll(' ', '').contains(compactQ);
  }

  @override
  Widget build(BuildContext context) {
    final sections = TaskGroupCatalogResolver.buildSections(
      options: widget.options,
      menu: _menu,
    );
    final activeCategory = sections.any((s) => s.id == _selectedCategory)
        ? _selectedCategory
        : TaskGroupCatalogResolver.allCategoryId;
    final hasQuery = _searchQuery.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(context),
        const SizedBox(height: 12),
        _buildSearchField(context, sections),
        if (sections.length > 1) ...[
          const SizedBox(height: 10),
          _buildCategoryBar(context, sections, activeCategory, hasQuery),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: _buildTaskGridArea(
            context,
            sections: sections,
            activeCategory: activeCategory,
            hasQuery: hasQuery,
          ),
        ),
        const SizedBox(height: 12),
        _buildFooterBar(context),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final capacityLabel = widget.maxCount != null
        ? I18n.argsTaskListCapacity.trParams({
            'used': '$_totalUsed',
            'max': '${widget.maxCount}',
          })
        : I18n.selectedCount.trParams({'count': '$_totalUsed'});

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.playlist_add_rounded, size: 20, color: colors.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                I18n.argsTaskListAdd.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                I18n.argsTaskListPickerSubtitle.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          key: const ValueKey<String>('task-picker-capacity-badge'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _atLimit ? tokens.warningSoft : tokens.softAccent,
            borderRadius: BorderRadius.circular(tokens.pillRadius),
            border: Border.all(
              color: _atLimit
                  ? tokens.warningColor.withValues(alpha: 0.45)
                  : tokens.borderColor,
            ),
          ),
          child: Text(
            capacityLabel,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: _atLimit ? tokens.warningColor : colors.primary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField(
    BuildContext context,
    List<TaskPickerSection> sections,
  ) {
    return TextField(
      key: const ValueKey<String>('task-picker-search-field'),
      controller: _searchController,
      focusNode: _searchFocusNode,
      autofocus: !widget.isSheet,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isDense: true,
        prefixIcon: const Icon(Icons.search_rounded, size: 19),
        hintText: I18n.argsTaskListSearchHint.tr,
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                key: const ValueKey<String>('task-picker-search-clear'),
                tooltip: I18n.clear.tr,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: _clearSearch,
              )
            : null,
      ),
      onTapOutside: PlatformUtils.isWeb
          ? null
          : (_) => _searchFocusNode.unfocus(),
      onChanged: (value) => setState(() => _searchQuery = value),
      onSubmitted: (value) {
        if (value.trim().isEmpty) {
          return;
        }
        final matches = <_PickerTaskEntry>[
          for (final section in sections)
            for (final task in section.tasks)
              _PickerTaskEntry(
                key: task,
                label: _labelOf(task),
                categoryId: section.id,
                categoryLabel: section.label,
              ),
        ].where((item) =>
            !_existingSet.contains(item.key) && _matchesQuery(item, value));
        if (matches.length == 1) {
          _toggleTask(matches.single.key);
        }
      },
    );
  }

  Widget _buildCategoryBar(
    BuildContext context,
    List<TaskPickerSection> sections,
    String activeCategory,
    bool hasQuery,
  ) {
    final chips = <Widget>[
      _CategoryPill(
        chipKey: const ValueKey<String>('task-picker-cat-__all__'),
        label: I18n.homeFilterAll.tr,
        selected: !hasQuery &&
            activeCategory == TaskGroupCatalogResolver.allCategoryId,
        onTap: () {
          if (hasQuery) {
            _searchController.clear();
            _searchQuery = '';
          }
          _selectCategory(TaskGroupCatalogResolver.allCategoryId);
          setState(() {});
        },
      ),
      for (final section in sections)
        _CategoryPill(
          chipKey: ValueKey<String>('task-picker-cat-${section.id}'),
          label: section.label,
          selected: !hasQuery && activeCategory == section.id,
          onTap: () {
            if (hasQuery) {
              _searchController.clear();
              _searchQuery = '';
            }
            _selectCategory(section.id);
            setState(() {});
          },
        ),
    ];

    if (widget.isSheet) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              chips[i],
            ],
          ],
        ),
      );
    }

    return Wrap(spacing: 6, runSpacing: 6, children: chips);
  }

  Widget _buildTaskGridArea(
    BuildContext context, {
    required List<TaskPickerSection> sections,
    required String activeCategory,
    required bool hasQuery,
  }) {
    final textScaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount =
            constraints.maxWidth >= textScaler.scale(400) ? 2 : 1;
        final tileExtent = textScaler.scale(44).clamp(42.0, 68.0);
        final gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: 6,
          crossAxisSpacing: 8,
          mainAxisExtent: tileExtent,
        );

        if (hasQuery) {
          final matched = <_PickerTaskEntry>[
            for (final section in sections)
              for (final task in section.tasks)
                _PickerTaskEntry(
                  key: task,
                  label: _labelOf(task),
                  categoryId: section.id,
                  categoryLabel: section.label,
                ),
          ].where((item) => _matchesQuery(item, _searchQuery)).toList(
            growable: false,
          );

          if (matched.isEmpty) {
            return _buildEmptyMatchState(context);
          }

          return CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _buildTaskTile(
                    context,
                    matched[index],
                    showCategoryHint: true,
                  ),
                  childCount: matched.length,
                ),
                gridDelegate: gridDelegate,
              ),
            ],
          );
        }

        final visibleSections =
            activeCategory == TaskGroupCatalogResolver.allCategoryId
                ? sections
                : sections
                      .where((s) => s.id == activeCategory)
                      .toList(growable: false);

        if (visibleSections.isEmpty) {
          return _buildEmptyMatchState(context);
        }

        final showSectionHeaders = visibleSections.length > 1;
        return CustomScrollView(
          controller: _scrollController,
          slivers: [
            for (var sIdx = 0; sIdx < visibleSections.length; sIdx++) ...[
              if (showSectionHeaders)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: sIdx == 0 ? 2 : 12,
                      bottom: 6,
                      left: 2,
                      right: 2,
                    ),
                    child: _SectionGroupHeader(
                      title: visibleSections[sIdx].label,
                      count: visibleSections[sIdx].tasks.length,
                    ),
                  ),
                ),
              SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final section = visibleSections[sIdx];
                    final taskKey = section.tasks[index];
                    return _buildTaskTile(
                      context,
                      _PickerTaskEntry(
                        key: taskKey,
                        label: _labelOf(taskKey),
                        categoryId: section.id,
                        categoryLabel: section.label,
                      ),
                      showCategoryHint: false,
                    );
                  },
                  childCount: visibleSections[sIdx].tasks.length,
                ),
                gridDelegate: gridDelegate,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildEmptyMatchState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.cardInnerBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.subtleBorderColor),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            I18n.taskNotFound.tr,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTaskTile(
    BuildContext context,
    _PickerTaskEntry entry, {
    required bool showCategoryHint,
  }) {
    final inGroup = _existingSet.contains(entry.key);
    final stagedIndex = _stagedTasks.indexOf(entry.key);
    final isStaged = stagedIndex >= 0;
    final canTap = !inGroup && (isStaged || !_atLimit);

    return _TaskOptionCard(
      key: ValueKey<String>('task-picker-option-${entry.key}'),
      label: entry.label,
      categoryLabel: showCategoryHint ? entry.categoryLabel : null,
      inGroup: inGroup,
      stagedOrder: isStaged ? stagedIndex + 1 : null,
      enabled: canTap,
      onTap: canTap ? () => _toggleTask(entry.key) : null,
    );
  }

  Widget _buildFooterBar(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;

    final pendingSummary = _stagedTasks.isNotEmpty
        ? I18n.argsTaskListPendingOrder.trParams({
            'tasks': [
              for (var i = 0; i < _stagedTasks.length; i++)
                '${i + 1}.${_labelOf(_stagedTasks[i])}',
            ].join(' → '),
          })
        : (_atLimit
              ? I18n.argsTaskListFullHint.tr
              : I18n.argsTaskListSelectionHint.tr);

    final confirmLabel = _stagedTasks.isEmpty
        ? I18n.argsTaskListConfirmAdd.tr
        : I18n.argsTaskListConfirmAddCount.trParams({
            'count': '${_stagedTasks.length}',
          });

    return Container(
      padding: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.subtleBorderColor)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final actions = Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              if (_stagedTasks.isNotEmpty)
                TextButton(
                  key: const ValueKey<String>('task-picker-clear-staged'),
                  onPressed: _clearStaged,
                  child: Text(I18n.argsTaskListClearStaged.tr),
                ),
              TextButton(
                key: const ValueKey<String>('task-picker-cancel'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(I18n.cancel.tr),
              ),
              FilledButton.icon(
                key: const ValueKey<String>('task-picker-confirm'),
                onPressed: _stagedTasks.isEmpty ? null : _confirmSelection,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(confirmLabel),
              ),
            ],
          );

          final summaryText = Text(
            pendingSummary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: _stagedTasks.isNotEmpty
                  ? colors.primary
                  : colors.onSurfaceVariant,
              fontWeight: _stagedTasks.isNotEmpty
                  ? FontWeight.w600
                  : FontWeight.w400,
            ),
          );

          if (constraints.maxWidth < 460) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                summaryText,
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: actions),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: summaryText),
              const SizedBox(width: 12),
              actions,
            ],
          );
        },
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        key: chipKey,
        color: selected ? colors.primary : tokens.cardInnerBackground,
        borderRadius: BorderRadius.circular(tokens.pillRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(tokens.pillRadius),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(tokens.pillRadius),
              border: Border.all(
                color: selected ? colors.primary : tokens.borderColor,
              ),
            ),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: selected ? colors.onPrimary : colors.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionGroupHeader extends StatelessWidget {
  const _SectionGroupHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      children: [
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '($count)',
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _TaskOptionCard extends StatelessWidget {
  const _TaskOptionCard({
    super.key,
    required this.label,
    required this.inGroup,
    required this.enabled,
    this.categoryLabel,
    this.stagedOrder,
    this.onTap,
  });

  final String label;
  final String? categoryLabel;
  final bool inGroup;
  final int? stagedOrder;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = context.oasTokens;
    final isStaged = stagedOrder != null;

    final backgroundColor = inGroup
        ? colors.surfaceContainerHighest.withValues(alpha: 0.45)
        : isStaged
        ? tokens.softAccent
        : tokens.cardInnerBackground;

    final borderColor = isStaged
        ? colors.primary
        : inGroup
        ? tokens.subtleBorderColor
        : tokens.borderColor;

    Widget leadingIndicator;
    if (inGroup) {
      leadingIndicator = Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: colors.outlineVariant.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(
          Icons.check_rounded,
          size: 14,
          color: colors.onSurfaceVariant,
        ),
      );
    } else if (isStaged) {
      leadingIndicator = Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.primary,
          shape: BoxShape.circle,
        ),
        child: Text(
          '$stagedOrder',
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onPrimary,
            fontWeight: FontWeight.w700,
            height: 1.0,
          ),
        ),
      );
    } else {
      leadingIndicator = Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.outlineVariant, width: 1.4),
        ),
      );
    }

    String? trailingText;
    Color trailingColor = colors.onSurfaceVariant;
    FontWeight trailingWeight = FontWeight.w400;
    if (inGroup) {
      trailingText = I18n.argsTaskListAddedBadge.tr;
    } else if (isStaged) {
      trailingText = I18n.argsTaskListOrderBadge.trParams({
        'order': '$stagedOrder',
      });
      trailingColor = colors.primary;
      trailingWeight = FontWeight.w600;
    } else if (categoryLabel != null && categoryLabel!.isNotEmpty) {
      trailingText = categoryLabel;
    }

    final textOpacity = inGroup
        ? 0.58
        : !enabled
        ? 0.45
        : 1.0;

    return Semantics(
      button: true,
      selected: isStaged,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: textOpacity,
        child: Material(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(11),
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: borderColor,
                  width: isStaged ? 1.5 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  leadingIndicator,
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: isStaged
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (trailingText != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      trailingText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: trailingColor,
                        fontWeight: trailingWeight,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
