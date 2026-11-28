part of args;

class ArgsController extends GetxController {
  final groups = Rx<List<GroupsModel>>([]);
  final groupsName = Rx<List<String>>([]);
  final groupsData = Rx<Map<String, GroupsModel>>({});
  final dirtyFieldKeys = <String>{}.obs;
  final fieldErrors = <String, String>{}.obs;
  final isDraftMode = false.obs;
  final isSavingDraft = false.obs;
  final scopeScriptCount = 1.obs;
  static const String schedulerGroup = 'scheduler';
  static const String nextRunArg = 'next_run';
  static const String enableArg = 'enable';
  static final RegExp _dateTimePattern = RegExp(
    r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$',
  );
  static final RegExp _timePattern = RegExp(r'^\d{2}:\d{2}:\d{2}$');
  static final RegExp _timeDeltaPattern = RegExp(r'^\d{2,} \d{2}:\d{2}:\d{2}$');

  final Map<String, dynamic> _originalValues = {};
  final _selectedSettingsVariants = <(String, String, String), String>{}.obs;
  final summaryVersion = 0.obs;
  String _loadedConfig = '';
  String _loadedTask = '';
  List<String> _scopeScripts = const [];
  SaveArgumentCallback? _saveArgumentOverride;

  static bool isImmediateSchedulingField(String group, String argument) {
    return group == schedulerGroup && argument == nextRunArg;
  }

  void loadModel(Map<String, dynamic> json) {
    groups.value = [];
    json.forEach((key, value) {
      final members = <ArgumentModel>[];
      if (value is List) {
        for (final argument in value) {
          if (argument is Map) {
            members.add(
              ArgumentModel.fromJson(Map<String, dynamic>.from(argument)),
            );
          }
        }
      }
      groups.value.add(GroupsModel(groupName: key, members: members));
    });
  }

  void loadModelfromStr(String json) {
    loadModel(jsonDecode(json));
  }

  Future<void> loadGroups({
    String config = '',
    String task = '',
    bool stagingMode = false,
    List<String> scopeScripts = const [],
    SaveArgumentCallback? saveArgumentOverride,
  }) async {
    _loadedConfig = config;
    _loadedTask = task;
    updateScopeScripts(scopeScripts, config: config);
    _saveArgumentOverride = saveArgumentOverride;
    isDraftMode.value = stagingMode;
    dirtyFieldKeys.clear();
    fieldErrors.clear();
    _originalValues.clear();

    final groupsMap = <String, GroupsModel>{};
    final names = <String>[];
    final json = await ApiClient().getScriptTask(config, task);
    for (final entry in json.entries) {
      names.add(entry.key);
      final arguments = <ArgumentModel>[];
      for (final argument in entry.value) {
        arguments.add(ArgumentModel.fromJson(argument));
      }
      groupsMap[entry.key] = GroupsModel(
        groupName: entry.key,
        members: arguments,
      );
    }
    groupsData.value = groupsMap;
    groupsName.value = names;
    _snapshotOriginalValues();
    if (!stagingMode || _scopeScripts.length <= 1) {
      return;
    }
  }

  Future<dynamic> getArgValue(
    String config,
    String task,
    String group,
    String argument,
  ) {
    if (groupsData.value.isEmpty) {
      loadGroups(config: config, task: task);
    }
    return groupsData.value[group]!.members
        .map((e) => e as ArgumentModel)
        .firstWhere((element) => element.title == argument)
        .value;
  }

  Future<bool> setArgument(
    String? config,
    String? task,
    String group,
    String argument,
    String type,
    dynamic value,
  ) async {
    if (config == null || task == null || config.isEmpty || task.isEmpty) {
      return false;
    }
    final ret = await ApiClient().putScriptArg(
      config,
      task,
      group,
      argument,
      type,
      value,
    );
    if (ret && group == schedulerGroup) {
      await Get.find<WebSocketService>().send(config, 'get_schedule');
    }
    if (ret && findArgument(group, argument)?.reloadArgs == true) {
      await reloadCurrentGroups();
    }
    return ret;
  }

  void notifyFieldValueChanged() {
    summaryVersion.value++;
  }

  Future<void> reloadCurrentGroups() async {
    if (_loadedConfig.isEmpty || _loadedTask.isEmpty) {
      return;
    }
    await loadGroups(
      config: _loadedConfig,
      task: _loadedTask,
      stagingMode: isDraftMode.value,
      scopeScripts: _scopeScripts,
      saveArgumentOverride: _saveArgumentOverride,
    );
  }

  Future<bool> updateScriptTaskNextRun(
    String config,
    String task,
    String nextRun,
  ) async {
    return setArgument(
      config,
      task,
      schedulerGroup,
      nextRunArg,
      'next_run',
      nextRun,
    );
  }

  Future<bool> updateScriptTask(String config, String task, bool enable) async {
    return setArgument(
      config,
      task,
      schedulerGroup,
      enableArg,
      'boolean',
      enable,
    );
  }

  void stageArgumentChange(
    String group,
    String argument,
    dynamic value,
    String type,
  ) {
    final model = findArgument(group, argument);
    if (model == null) {
      return;
    }
    model.value = value;
    final key = _fieldKey(group, argument);
    if (_isEqualValue(_originalValues[key], value)) {
      dirtyFieldKeys.remove(key);
    } else {
      dirtyFieldKeys.add(key);
    }
    final error = validateArgument(model, value);
    if (error == null || error.isEmpty) {
      fieldErrors.remove(key);
    } else {
      fieldErrors[key] = error;
    }
    if (!dirtyFieldKeys.contains(key)) {
      fieldErrors.remove(key);
    }
    fieldErrors.refresh();
    _refreshDependentFields(group, argument);
    notifyFieldValueChanged();
  }

  void discardDraftField(String group, String argument) {
    final key = _fieldKey(group, argument);
    final model = findArgument(group, argument);
    final hasOriginal = _originalValues.containsKey(key);
    var shouldRefreshModel = false;
    if (model != null &&
        hasOriginal &&
        !_isEqualValue(model.value, _originalValues[key])) {
      model.value = _originalValues[key];
      shouldRefreshModel = true;
    }
    final removedDirty = dirtyFieldKeys.remove(key);
    final removedError = fieldErrors.remove(key) != null;
    if (!shouldRefreshModel && !removedDirty && !removedError) {
      return;
    }
    dirtyFieldKeys.refresh();
    fieldErrors.refresh();
    if (shouldRefreshModel) {
      groups.refresh();
      groupsData.refresh();
    }
  }

  ArgumentModel? findArgument(String group, String argument) {
    final groupModel = groupsData.value[group];
    if (groupModel == null) {
      return null;
    }
    return groupModel.members.cast<ArgumentModel>().firstWhereOrNull(
      (item) => item.title == argument,
    );
  }

  bool _isArgumentVisible(String group, ArgumentModel model) => model
      .visibleWhen
      .entries
      .every((entry) => findArgument(group, entry.key)?.value == entry.value);

  void _refreshDependentFields(String group, String argument) {
    final members = groupsData.value[group]?.members.cast<ArgumentModel>();
    if (members?.any((model) => model.visibleWhen.containsKey(argument)) ==
        true) {
      groupsData.refresh();
    }
  }

  bool isFieldDirty(String group, String argument) {
    return dirtyFieldKeys.contains(_fieldKey(group, argument));
  }

  String? fieldError(String group, String argument) {
    return fieldErrors[_fieldKey(group, argument)];
  }

  bool get hasDraftChanges => dirtyFieldKeys.isNotEmpty;

  String get currentConfig => _loadedConfig;

  String get currentTask => _loadedTask;

  List<String> get scopeScripts => _scopeScripts;

  void updateScopeScripts(List<String> scopeScripts, {String config = ''}) {
    _scopeScripts = _normalizeScope(scopeScripts, config);
    scopeScriptCount.value = _scopeScripts.isEmpty ? 1 : _scopeScripts.length;
  }

  Future<void> discardDraftChanges() async {
    for (final entry in groupsData.value.entries) {
      for (final member in entry.value.members.cast<ArgumentModel>()) {
        final key = _fieldKey(entry.key, member.title);
        if (_originalValues.containsKey(key)) {
          member.value = _originalValues[key];
        }
      }
    }
    dirtyFieldKeys.clear();
    fieldErrors.clear();
    groups.refresh();
    groupsData.refresh();
    notifyFieldValueChanged();
  }

  Future<bool> saveDraftChanges() async {
    if (!isDraftMode.value || _loadedConfig.isEmpty || _loadedTask.isEmpty) {
      return false;
    }
    final errors = _collectValidationErrors();
    fieldErrors
      ..clear()
      ..addAll(errors);
    fieldErrors.refresh();
    if (errors.isNotEmpty) {
      return false;
    }
    if (dirtyFieldKeys.isEmpty) {
      return true;
    }

    isSavingDraft.value = true;
    var allSuccess = true;
    var shouldReload = false;
    final targets = _saveArgumentOverride == null
        ? (_scopeScripts.isEmpty ? [_loadedConfig] : _scopeScripts)
        : [_loadedConfig];
    final savedKeys = <String>{};
    try {
      for (final key in dirtyFieldKeys.toList()) {
        final field = _decodeFieldKey(key);
        final model = findArgument(field.group, field.argument);
        if (model == null) {
          continue;
        }
        var fieldSuccess = true;
        for (final config in targets) {
          final ret = await _persistArgument(
            config: config,
            task: _loadedTask,
            group: field.group,
            argument: field.argument,
            type: model.type,
            value: model.value,
          );
          fieldSuccess = ret && fieldSuccess;
        }
        allSuccess = fieldSuccess && allSuccess;
        if (fieldSuccess) {
          _originalValues[key] = model.value;
          savedKeys.add(key);
          if (model.reloadArgs) {
            shouldReload = true;
          }
        }
      }
      if (savedKeys.isNotEmpty) {
        dirtyFieldKeys.removeAll(savedKeys);
      }
      dirtyFieldKeys.refresh();
      if (allSuccess && shouldReload) {
        await reloadCurrentGroups();
      }
      return allSuccess;
    } finally {
      isSavingDraft.value = false;
    }
  }

  String? validateArgument(ArgumentModel model, dynamic value) {
    final current = value?.toString() ?? '';
    return switch (model.type) {
      'integer' => _validateInteger(model, current),
      'number' => _validateNumber(model, current),
      'date_time' =>
        _dateTimePattern.hasMatch(current) ? null : I18n.argsInvalidDateTime.tr,
      'time' => _timePattern.hasMatch(current) ? null : I18n.argsInvalidTime.tr,
      'time_delta' =>
        _timeDeltaPattern.hasMatch(current)
            ? null
            : I18n.argsInvalidTimeDelta.tr,
      'enum' => _validateEnum(model, current),
      'multi_enum' => _validateMultiEnum(model, value),
      'task_list' => _validateTaskList(model, value),
      _ => null,
    };
  }

  Map<String, String> _collectValidationErrors() {
    final errors = <String, String>{};
    for (final entry in groupsData.value.entries) {
      for (final model in entry.value.members.cast<ArgumentModel>()) {
        final error = validateArgument(model, model.value);
        if (error != null && error.isNotEmpty) {
          errors[_fieldKey(entry.key, model.title)] = error;
        }
      }
    }
    return errors;
  }

  Future<bool> _persistArgument({
    required String config,
    required String task,
    required String group,
    required String argument,
    required String type,
    required dynamic value,
  }) async {
    if (_saveArgumentOverride != null) {
      return _saveArgumentOverride!(config, task, group, argument, type, value);
    }
    return setArgument(config, task, group, argument, type, value);
  }

  List<String> _normalizeScope(List<String> raw, String config) {
    final result =
        raw
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    if (config.isNotEmpty && !result.contains(config)) {
      result.insert(0, config);
    }
    return result;
  }

  void _snapshotOriginalValues() {
    for (final entry in groupsData.value.entries) {
      for (final model in entry.value.members.cast<ArgumentModel>()) {
        _originalValues[_fieldKey(entry.key, model.title)] = model.value;
      }
    }
  }

  bool _isEqualValue(dynamic left, dynamic right) {
    return left?.toString() == right?.toString();
  }

  String _fieldKey(String group, String argument) {
    return '$group::$argument';
  }

  _FieldDescriptor _decodeFieldKey(String value) {
    final parts = value.split('::');
    return _FieldDescriptor(
      group: parts.first,
      argument: parts.length > 1 ? parts[1] : '',
    );
  }

  String? _validateEnum(ArgumentModel model, String value) {
    final options = model.enumEnum ?? const <String>[];
    if (options.isEmpty || options.contains(value)) {
      return null;
    }
    return I18n.argsInvalidEnum.tr;
  }

  String? _validateMultiEnum(ArgumentModel model, dynamic value) {
    final options = model.enumEnum ?? const <String>[];
    final selected = ArgumentModel.normalizeMultiEnumValue(value);
    if (model.maxItems == 1 && selected.length > 1) {
      return I18n.argsInvalidEnum.tr;
    }
    if (options.isEmpty || selected.every(options.contains)) {
      return null;
    }
    return I18n.argsInvalidEnum.tr;
  }

  /// 任务组的任务列表：值必须是下拉里有的任务，而且不能超过服务端给的上限。
  String? _validateTaskList(ArgumentModel model, dynamic value) {
    final invalid = _validateMultiEnum(model, value);
    if (invalid != null) {
      return invalid;
    }
    final maxCount = model.maxItems;
    final selected = ArgumentModel.normalizeMultiEnumValue(value);
    if (maxCount != null && selected.length > maxCount) {
      return '${I18n.argsTaskListLimit.tr} $maxCount';
    }
    return null;
  }

  String? _validateInteger(ArgumentModel model, String value) {
    final parsed = int.tryParse(value);
    if (parsed == null) {
      return I18n.argsInvalidInteger.tr;
    }
    final minimum = _numValue(model.minimum);
    if (minimum != null && parsed < minimum) {
      return '${I18n.argsMinValue.tr} $minimum';
    }
    final maximum = _numValue(model.maximum);
    if (maximum != null && parsed > maximum) {
      return '${I18n.argsMaxValue.tr} $maximum';
    }
    return null;
  }

  String? _validateNumber(ArgumentModel model, String value) {
    final parsed = num.tryParse(value);
    if (parsed == null) {
      return I18n.argsInvalidNumber.tr;
    }
    final minimum = _numValue(model.minimum);
    if (minimum != null && parsed < minimum) {
      return '${I18n.argsMinValue.tr} $minimum';
    }
    final maximum = _numValue(model.maximum);
    if (maximum != null && parsed > maximum) {
      return '${I18n.argsMaxValue.tr} $maximum';
    }
    return null;
  }

  num? _numValue(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is num) {
      return value;
    }
    return num.tryParse(value.toString());
  }
}

class GroupsModel {
  final String groupName;
  List<dynamic> members;

  GroupsModel({required this.groupName, required this.members});

  String getGroupName() => groupName;
}

class ArgumentModel {
  final String title;
  dynamic value;
  final String type;
  final String? description;
  final List<String>? enumEnum;
  final dynamic minimum;
  final dynamic maximum;
  final dynamic defaultValue;

  /// 列表类型的参数最多能放几项（服务端给的，例如任务组最多 10 个任务）
  final int? maxItems;
  final bool hidden;
  final bool secret;
  final bool reloadArgs;
  final Map<String, dynamic> visibleWhen;
  final dynamic groupTitle;
  final dynamic uiLayout;
  final Map<dynamic, dynamic> uiText;

  ArgumentModel(
    this.enumEnum,
    this.minimum,
    this.maximum,
    this.defaultValue,
    this.description, {
    required this.title,
    required this.value,
    required this.type,
    this.maxItems,
    this.hidden = false,
    this.secret = false,
    this.reloadArgs = false,
    this.visibleWhen = const {},
    this.groupTitle,
    this.uiLayout,
    this.uiText = const {},
  });

  factory ArgumentModel.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String;
    return ArgumentModel(
      List<String>.from(json['enumEnum']?.map((item) => item) ?? []),
      json['minimum'],
      json['maximum'],
      json['defaultValue'] ?? json['default'],
      json['description'],
      title: json['name'] as String,
      value: listArgumentTypes.contains(type)
          ? normalizeMultiEnumValue(json['value'])
          : json['value'],
      type: type,
      maxItems: _asInt(json['maxItems']),
      hidden: json['ui_hidden'] == true,
      secret: json['ui_secret'] == true,
      reloadArgs: json['ui_reload_args'] == true,
      visibleWhen: json['ui_visible_when'] is Map<String, dynamic>
          ? json['ui_visible_when'] as Map<String, dynamic>
          : const {},
      groupTitle: json['ui_group_title'],
      uiLayout: json['ui_layout'],
      uiText: json['ui_text'] is Map ? json['ui_text'] as Map : const {},
    );
  }

  Map<dynamic, dynamic> get _localizedSettings {
    final locale = Get.locale?.toString().replaceAll('-', '_') ?? 'zh_CN';
    final value = uiText[locale] ?? uiText['en_US'] ?? uiText['zh_CN'];
    return value is Map ? value : const {};
  }

  String get displayTitle =>
      _settingsText(_localizedSettings['title'], title.tr);

  String get displayDescription =>
      _settingsText(_localizedSettings['description'], description?.tr ?? '');

  String displayOption(String option) {
    final options = _localizedSettings['options'];
    return _settingsText(options is Map ? options[option] : null, option.tr);
  }

  static int? _asInt(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value.toString());
  }

  static List<String> normalizeMultiEnumValue(dynamic value) {
    if (value is List) {
      return value.map((item) => item.toString()).toList(growable: false);
    }
    if (value is String && value.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is List) {
          return decoded.map((item) => item.toString()).toList(growable: false);
        }
      } on FormatException {
        // An invalid stored value is treated as an empty selection.
      }
    }
    return const <String>[];
  }

  set setValue(dynamic newValue) => value = newValue;
}

class _FieldDescriptor {
  const _FieldDescriptor({required this.group, required this.argument});

  final String group;
  final String argument;
}
