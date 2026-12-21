import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/views/icon_sets.dart';
import 'package:bett_box/views/profiles/script_options.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'managed_options/regions.dart';
part 'managed_options/route_sheet.dart';
part 'managed_options/rule_sets.dart';

const _rejectTarget = 'REJECT';
const _largeRuleSetCount = 10000;

final _searchKeyPattern = RegExp(r'[^\p{L}\p{N}]', unicode: true);

Future<void> showManagedOptions(BuildContext context) async {
  await showExtend(
    context,
    builder: (_, type) => ManagedOptionsSheet(type: type),
  );
}

String _targetLabel(String target) =>
    target == _rejectTarget ? appLocalizations.reject : target;

String _searchKey(String value) =>
    value.toLowerCase().replaceAll(_searchKeyPattern, '');

String _iconName(String icon) {
  final name = icon.substring(icon.lastIndexOf('/') + 1);
  return name.endsWith('.svg') ? name.substring(0, name.length - 4) : name;
}

class _SearchIndex<T> {
  final List<T> items;
  final Iterable<String> Function(T item) _fields;
  late final _keys = [
    for (final item in items)
      [for (final value in _fields(item)) _searchKey(value)],
  ];
  String _query = '';
  late List<T> _result = items;

  _SearchIndex(this.items, this._fields);

  List<T> search(String input) {
    final query = _searchKey(input);
    if (query == _query) return _result;
    _query = query;
    return _result = query.isEmpty ? items : _rank(query);
  }

  List<T> _rank(String query) {
    final ranked = <({int score, int index})>[];
    for (final (index, keys) in _keys.indexed) {
      var score = -1;
      for (final key in keys) {
        final current = key == query
            ? 0
            : key.startsWith(query)
            ? 1
            : key.contains(query)
            ? 2
            : -1;
        if (current >= 0 && (score < 0 || current < score)) score = current;
      }
      if (score >= 0) ranked.add((score: score, index: index));
    }
    ranked.sort(
      (a, b) => a.score != b.score
          ? a.score.compareTo(b.score)
          : a.index.compareTo(b.index),
    );
    return [for (final entry in ranked) items[entry.index]];
  }
}

typedef _Preset = ({String name, String? icon, bool enabled, bool removed});

typedef _RouteChanges = ({
  List<CustomRoute> added,
  Set<String> removed,
  Map<String, bool> presets,
});

String _categoryLabel(RouteCategory category) => switch (category) {
  RouteCategory.ai => appLocalizations.routeCategoryAi,
  RouteCategory.streaming => appLocalizations.routeCategoryStreaming,
  RouteCategory.social => appLocalizations.routeCategorySocial,
  RouteCategory.gaming => appLocalizations.routeCategoryGaming,
  RouteCategory.developer => appLocalizations.routeCategoryDeveloper,
  RouteCategory.finance => appLocalizations.routeCategoryFinance,
  RouteCategory.tech => appLocalizations.routeCategoryTech,
  RouteCategory.other => appLocalizations.other,
};

int _ruleCount(RouteCatalogIndex catalog, List<String> keys) =>
    keys.fold(0, (sum, key) => sum + (catalog.sets[key]?.count ?? 0));

class _RouteIcon extends StatelessWidget {
  final String? url;
  final double size;

  const _RouteIcon({required this.url, this.size = 24});

  @override
  Widget build(BuildContext context) {
    final src = url;
    if (src == null || src.isEmpty) return AppIcon(Icons.alt_route, size: size);
    return CommonTargetIcon(src: src, size: size);
  }
}

class _ServicePill extends StatelessWidget {
  final String? icon;
  final String label;
  final bool selected;
  final bool present;
  final bool removing;
  final bool enabled;
  final String? tag;
  final VoidCallback? onTap;

  const _ServicePill({
    super.key,
    required this.icon,
    required this.label,
    this.selected = false,
    this.present = false,
    this.removing = false,
    this.enabled = true,
    this.tag,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final tag = this.tag;
    final trailing = removing
        ? AppIcon(Icons.remove_circle, size: 16, color: colorScheme.error)
        : !enabled
        ? Text(appLocalizations.disabled, style: textTheme.labelSmall?.toLight)
        : present
        ? AppIcon(Icons.check_circle, size: 16, color: colorScheme.primary)
        : tag == null
        ? null
        : Text(
            tag,
            style: textTheme.labelSmall?.copyWith(color: colorScheme.tertiary),
          );
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: removing
            ? colorScheme.errorContainer.withValues(alpha: 0.5)
            : selected
            ? colorScheme.secondaryContainer
            : present
            ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.7)
            : colorScheme.surfaceContainerLowest,
        shape: StadiumBorder(
          side: BorderSide(
            color: removing
                ? colorScheme.error
                : selected
                ? colorScheme.primary
                : colorScheme.outlineVariant.withValues(alpha: 0.5),
            width: removing || selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(10, 8, trailing == null ? 14 : 12, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                _RouteIcon(url: icon, size: 22),
                Text(label, style: textTheme.labelLarge),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final String hintText;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  const _SearchField({
    required this.hintText,
    required this.onChanged,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final onSubmitted = this.onSubmitted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: TvTextField(
        builder: (tv) => TextField(
          focusNode: tv.focusNode,
          readOnly: tv.readOnly,
          showCursor: tv.showCursor,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          textInputAction: onSubmitted == null
              ? TextInputAction.search
              : TextInputAction.done,
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: const AppIcon(Icons.search),
          ),
        ),
      ),
    );
  }
}

class ManagedOptionsSheet extends ConsumerStatefulWidget
    with WallpaperProfilesTarget {
  final SheetType type;

  const ManagedOptionsSheet({super.key, required this.type});

  @override
  ConsumerState<ManagedOptionsSheet> createState() =>
      _ManagedOptionsSheetState();
}

class _ManagedOptionsSheetState extends ConsumerState<ManagedOptionsSheet> {
  RouteCatalogIndex? _catalog;
  Set<String> _groupNames = {};
  List<String> _others = [];
  Map<String, bool> _options = {};
  Map<String, String> _icons = {};
  Map<String, bool> _defaults = {};
  List<String> _presets = [];
  late Set<String> _removed;
  late List<CustomRoute> _routes;
  late List<CustomRegion> _customRegions;
  late List<String>? _enabledRegions;
  List<String> _regions = [];
  Map<String, String?> _regionIcons = {};
  List<String> _order = [];
  bool _reordered = false;
  bool _sorting = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final props = ref.read(managedSettingProvider);
    _routes = props.routes;
    _customRegions = props.customRegions;
    _removed = props.removed.toSet();
    _enabledRegions = props.regions;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.afterRouteTransition(_load);
    });
  }

  Future<void> _load() async {
    if (!mounted) return;
    final props = ref.read(managedSettingProvider);
    final data = await globalState.appController.safeRun(
      silence: false,
      () async {
        final (catalog, script) = await (
          ManagedScript.catalog(),
          ManagedScript.optionsScript(props),
        ).wait;
        final options = await JavaScriptRuntimeManager.extractScriptOptions(
          script,
        );
        return (catalog: catalog, script: script, options: options);
      },
    );
    if (!mounted) return;
    if (data == null) {
      Navigator.of(context).pop();
      return;
    }
    final (:options, :icons, :policyGroupOptions) = processScriptOptions(
      data.options,
      data.script,
    );
    final presets = [
      for (final name in policyGroupOptions)
        if (options.containsKey(name)) name,
    ];
    final defaults = data.options['options'];
    setState(() {
      _presets = presets;
      _defaults = {
        for (final name in presets)
          name: defaults is Map && defaults[name] is bool
              ? defaults[name] as bool
              : true,
      };
      _catalog = data.catalog;
      _groupNames = policyGroupOptions;
      _others = [
        for (final key in options.keys)
          if (!policyGroupOptions.contains(key)) key,
      ];
      _options = options;
      _icons = {
        for (final MapEntry(:key, :value) in managedRateGroupIcons.entries)
          key: ?routeIconUrl(value),
        managedOtherRegionGroup: ?routeIconUrl(managedOtherRegionIcon),
        ...icons,
      };
      _regions = managedRegions(
        data.catalog.catalog,
        _enabledRegions,
        _customRegions,
      );
      _regionIcons = {
        for (final region in data.catalog.catalog.regions)
          region.name: routeIconUrl(region.icon),
        for (final cr in _customRegions)
          cr.name: routeIconUrl(
            defaultRouteAliases[cr.name.trim().toLowerCase()] ??
                defaultRouteAliases[cr.name.trim()],
          ),
      };
      _order = _arrange(props.order);
    });
  }

  List<String> get _rateGroups => managedRateGroups(_options);

  List<String> _arrange(List<String> saved) => orderManagedGroups(
    presets: [
      for (final name in _presets)
        if (!_removed.contains(name)) name,
    ],
    customs: [for (final route in _routes) route.name],
    saved: saved,
    regions: [..._regions, ..._rateGroups],
    tail: const [managedOtherRegionGroup],
  );

  void _change(VoidCallback callback) {
    setState(() {
      callback();
      _dirty = true;
    });
  }

  void _handleAdded(CustomRoute route) {
    _change(() {
      _routes = [..._routes, route];
      final order = List.of(_order);
      final anchor = order.indexOf(managedAnchorGroup);
      order.insert(anchor < 0 ? order.length : anchor, route.name);
      _order = order;
    });
  }

  void _handleApplied(_RouteChanges changes) {
    final removed = {
      for (final route in _routes)
        if (changes.removed.contains(route.id)) route.name,
    };
    _change(() {
      _routes = [
        for (final route in _routes)
          if (!changes.removed.contains(route.id)) route,
        ...changes.added,
      ];
      final order = [
        for (final name in _order)
          if (!removed.contains(name)) name,
      ];
      final anchor = order.indexOf(managedAnchorGroup);
      order.insertAll(anchor < 0 ? order.length : anchor, [
        for (final route in changes.added) route.name,
      ]);
      for (final MapEntry(key: name, value: kept) in changes.presets.entries) {
        if (kept) {
          _removed.remove(name);
        } else {
          _removed.add(name);
        }
        _options[name] = kept;
      }
      _order = _arrange(order);
    });
  }

  void _handleReset() {
    _change(() {
      _removed.clear();
      _options.addAll(_defaults);
      _order = _arrange(_order);
    });
  }

  void _handleUpdated(CustomRoute previous, CustomRoute route) {
    _change(() {
      _routes = [
        for (final item in _routes) item.id == route.id ? route : item,
      ];
      _order = [
        for (final name in _order) name == previous.name ? route.name : name,
      ];
    });
  }

  void _handleDeleted(CustomRoute route) {
    _change(() {
      _routes = [
        for (final item in _routes)
          if (item.id != route.id) item,
      ];
      _order = [
        for (final name in _order)
          if (name != route.name) name,
      ];
    });
  }

  ManagedProps _currentProps() {
    final saved = ref.read(managedSettingProvider);
    return saved.copyWith(
      options: Map<String, bool>.from(_options),
      routes: _routes,
      order: _reordered || saved.order.isNotEmpty
          ? _order
          : const <String>[],
      removed: [..._removed],
      regions: _enabledRegions,
      customRegions: _customRegions,
    );
  }

  void _persist() {
    final props = _currentProps();
    globalState.appController.updateManagedSetting((_) => props);
    _dirty = false;
  }

  static const _templateType = 'zaneon-managed-template';
  static const _templateVersion = 1;

  /// Templates are meant to be shared, so import treats them as
  /// untrusted input: unknown keys are refused instead of silently
  /// dropped by fromJson, and no string anywhere may carry a file:
  /// scheme — a route set like `domain:file:///path` (or the bare
  /// `domain:file:path`, which a ^file:// check would miss) would
  /// make the managed script copy that local file into the ruleset
  /// dir. The whitelist below mirrors exactly what export writes
  /// (ManagedProps.toJson and its nested routes/customRegions/rules),
  /// so a normal export → import round trip is never refused.
  static final _fileSchemePattern = RegExp(
    r'(^|[^a-zA-Z0-9+.-])file:',
    caseSensitive: false,
  );
  static final _builtinSetPattern = RegExp(r'^(geosite|geoip):(.+)$');
  static final _builtinIconPattern = RegExp(
    r'^[\p{L}\p{N}][\p{L}\p{N} _.\-/]*$',
    unicode: true,
  );

  static void _rejectUnknownKeys(
    Map<String, dynamic> map,
    Set<String> allowed,
  ) {
    for (final key in map.keys) {
      if (!allowed.contains(key)) {
        throw FormatException('unknown template key: $key');
      }
    }
  }

  static void _rejectFileUrls(Object? value) {
    if (value is String) {
      if (_fileSchemePattern.hasMatch(value)) {
        throw const FormatException('template contains a file: reference');
      }
    } else if (value is Map) {
      for (final entry in value.entries) {
        _rejectFileUrls(entry.key);
        _rejectFileUrls(entry.value);
      }
    } else if (value is List) {
      for (final item in value) {
        _rejectFileUrls(item);
      }
    }
  }

  /// One route set key: a built-in `geosite:`/`geoip:` catalog key,
  /// or a custom `domain:`/`ipcidr:` rule set whose URL is http(s)
  /// with a host. A file: scheme in any position is refused outright.
  static void _validateTemplateSet(Object? value) {
    if (value is! String || value.trim().isEmpty) {
      throw const FormatException('template route set is not a string');
    }
    final key = value.trim();
    final custom = CustomRuleSet.parse(key);
    if (custom != null) {
      final uri = Uri.tryParse(custom.url.trim());
      if (uri?.scheme.toLowerCase() == 'file') {
        throw const FormatException(
          'template route set uses a file: reference',
        );
      }
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty) {
        throw FormatException('template route set is not http(s): $key');
      }
      return;
    }
    final builtin = _builtinSetPattern.firstMatch(key);
    if (builtin != null) {
      final tag = builtin.group(2)!.trim();
      if (tag.isEmpty ||
          tag.contains(RegExp(r'\s')) ||
          _fileSchemePattern.hasMatch(tag) ||
          tag.toLowerCase().startsWith('file:')) {
        throw FormatException('template route set is invalid: $key');
      }
      return;
    }
    throw FormatException('unknown template route set: $key');
  }

  /// route.icon: a built-in icon name/path (e.g. `OpenAI.svg`,
  /// `flag/Hong_Kong.svg` — what routeIconValue exports) or an
  /// http(s) URL with a host. Anything else (file:, data:, absolute
  /// or parent paths, other schemes) is refused.
  static void _validateTemplateIcon(Object? value) {
    if (value == null) return;
    if (value is! String) {
      throw const FormatException('template route icon is not a string');
    }
    final icon = value.trim();
    if (icon.isEmpty) return;
    final uri = Uri.tryParse(icon);
    if (uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty) {
      return;
    }
    if (!_builtinIconPattern.hasMatch(icon) || icon.contains('..')) {
      throw FormatException('template route icon is not allowed: $icon');
    }
  }

  static void _validateTemplateProps(Map<String, dynamic> props) {
    _rejectUnknownKeys(props, const {
      'options',
      'syncedVersion',
      'routes',
      'order',
      'removed',
      'regions',
      'customRegions',
      'rules',
    });
    void checkItems(String field, Set<String> allowed) {
      final items = props[field];
      if (items == null) return;
      if (items is! List) {
        throw FormatException('template $field is not a list');
      }
      for (final item in items) {
        if (item is! Map) {
          throw FormatException('template $field item is not an object');
        }
        _rejectUnknownKeys(Map<String, dynamic>.from(item), allowed);
      }
    }

    void checkStringList(String field) {
      final items = props[field];
      if (items == null) return;
      if (items is! List || items.any((item) => item is! String)) {
        throw FormatException('template $field is not a string list');
      }
    }

    checkItems('routes', const {
      'id',
      'name',
      'icon',
      'sets',
      'target',
      'enabled',
    });
    checkItems('customRegions', const {'name', 'regex'});
    checkItems('rules', const {'id', 'value'});
    checkStringList('order');
    checkStringList('removed');
    checkStringList('regions');

    final options = props['options'];
    if (options != null &&
        (options is! Map ||
            options.entries.any(
              (entry) => entry.key is! String || entry.value is! bool,
            ))) {
      throw const FormatException('template options is not a bool map');
    }
    if (props['syncedVersion'] != null && props['syncedVersion'] is! String) {
      throw const FormatException('template syncedVersion is not a string');
    }

    final routes = props['routes'];
    if (routes is List) {
      for (final route in routes) {
        if (route is! Map) continue;
        _validateTemplateIcon(route['icon']);
        final sets = route['sets'];
        if (sets != null) {
          if (sets is! List) {
            throw const FormatException('template route sets is not a list');
          }
          for (final set in sets) {
            _validateTemplateSet(set);
          }
        }
      }
    }

    final customRegions = props['customRegions'];
    if (customRegions is List) {
      for (final region in customRegions) {
        if (region is! Map) continue;
        final name = region['name'];
        final regex = region['regex'];
        if (name is! String || regex is! String) {
          throw const FormatException(
            'template custom region needs name/regex strings',
          );
        }
        try {
          RegExp(regex);
        } on FormatException {
          throw FormatException(
            'template custom region regex is invalid: $name',
          );
        }
      }
    }

    _rejectFileUrls(props);
  }

  /// Templates carry only managed-aggregation settings (options,
  /// routes, order, regions, rules) — never subscription URLs, nodes
  /// or secrets — so they are safe to share for trial setups.
  Future<void> _handleExportTemplate() async {
    final res = await globalState.appController.safeRun<bool>(
      () async {
        final content = const JsonEncoder.withIndent('  ').convert({
          'type': _templateType,
          'version': _templateVersion,
          'props': _currentProps().toJson(),
        });
        final value = await picker.saveFile(
          'zaneon-managed-template.json',
          utf8.encode(content),
          allowedExtensions: ['json'],
        );
        return value != null;
      },
      needLoading: true,
      title: appLocalizations.tip,
    );
    if (res == true && mounted) {
      unawaited(context.showNotifier(appLocalizations.exportSuccess));
    }
  }

  Future<void> _handleImportTemplate(RouteCatalog catalog) async {
    final file = await globalState.appController.safeRun(
      () => picker.pickerFile(allowedExtensions: const ['json']),
    );
    if (file == null || !mounted) return;
    final ManagedProps imported;
    try {
      // A template is small JSON (<=256KB). Pre-check the
      // reported length when known, then read bounded: abort
      // as soon as the accumulated bytes pass the cap, so an
      // oversized or length-lying file never fully lands in
      // memory. Final length re-checked after the read.
      const maxTemplateBytes = 256 * 1024;
      final declaredLength = file.lengthSync() ?? await file.length();
      if (declaredLength != null && declaredLength > maxTemplateBytes) {
        throw const FormatException('template file too large');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        builder.add(chunk);
        if (builder.length > maxTemplateBytes) {
          throw const FormatException('template file too large');
        }
      }
      final bytes = builder.takeBytes();
      if (bytes.length > maxTemplateBytes) {
        throw const FormatException('template file too large');
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) {
        throw const FormatException('template is not a JSON object');
      }
      final map = Map<String, dynamic>.from(decoded);
      final Map<String, dynamic> props;
      if (map['type'] == _templateType) {
        _rejectUnknownKeys(map, const {'type', 'version', 'props'});
        if (map['version'] != _templateVersion) {
          throw const FormatException('unsupported template version');
        }
        if (map['props'] is! Map) {
          throw const FormatException('template props missing');
        }
        props = Map<String, dynamic>.from(map['props'] as Map);
      } else {
        props = map;
      }
      _validateTemplateProps(props);
      imported = ManagedProps.fromJson(props);
    } catch (e) {
      if (!mounted) return;
      await globalState.showMessage(
        title: appLocalizations.import,
        message: TextSpan(text: '${appLocalizations.importFailed}: $e'),
        cancelable: false,
      );
      return;
    }
    if (!mounted) return;
    final res = await globalState.showMessage(
      title: appLocalizations.import,
      message: TextSpan(
        text:
            '导入配置模板将覆盖当前托管选项'
            '（${imported.routes.length} 条自定义路由、'
            '${imported.rules.length} 条规则）。'
            '只导入可信来源的模板；模板可包含远程规则集地址'
            '与自定义地区正则，应用后会在生成配置时生效。/ '
            'Importing replaces current managed options. '
            'Only import templates from trusted sources: a template '
            'can carry remote rule-set URLs and custom region '
            'regexes, which take effect when the config is '
            'generated.',
      ),
    );
    if (res != true || !mounted) return;
    // Keep the local syncedVersion: it tracks the bundled managed
    // script, not user settings, and must not travel with a template.
    final syncedVersion = ref.read(managedSettingProvider).syncedVersion;
    final applied = imported.copyWith(syncedVersion: syncedVersion);
    globalState.appController.updateManagedSetting((_) => applied);
    setState(() {
      _routes = applied.routes;
      _customRegions = applied.customRegions;
      _removed = applied.removed.toSet();
      _enabledRegions = applied.regions;
      _options = Map<String, bool>.from(applied.options);
      _regions = managedRegions(catalog, _enabledRegions, _customRegions);
      _regionIcons = {
        for (final region in catalog.regions)
          region.name: routeIconUrl(region.icon),
        for (final cr in _customRegions)
          cr.name: routeIconUrl(
            defaultRouteAliases[cr.name.trim().toLowerCase()] ??
                defaultRouteAliases[cr.name.trim()],
          ),
      };
      _order = _arrange(applied.order);
      _reordered = false;
      _dirty = false;
    });
    unawaited(context.showNotifier(appLocalizations.success));
  }

  Future<void> _handleSave() async {
    if (!_dirty) return;
    _persist();
    if (mounted) Navigator.of(context).pop();
  }

  Future<bool> _confirmDiscard() async {
    if (_sorting) {
      setState(() => _sorting = false);
      return false;
    }
    if (!_dirty) return true;
    return showSaveChangesDialog(onSave: _handleSave);
  }

  Future<void> _handleOpenOtherOptions() async {
    await showScriptOtherOptions(
      context,
      values: {for (final key in _others) key: _options[key] ?? true},
      icons: _icons,
      onSave: (values) async {
        if (!mounted) return;
        setState(() {
          _options.addAll(values);
          _order = _arrange(_order);
          _persist();
        });
      },
    );
  }

  Future<void> _handleOpenRegions(RouteCatalog catalog) async {
    await showSheet(
      context: context,
      builder: (_, type) => _RegionsSheet(
        type: type,
        regions: catalog.regions,
        customRegions: _customRegions,
        icons: _regionIcons,
        enabled: _regions,
        onSave: (enabled, customRegions) {
          if (!mounted) return;
          setState(() {
            _enabledRegions = enabled;
            _regions = enabled;
            _customRegions = customRegions;
            _regionIcons = {
              for (final region in catalog.regions)
                region.name: routeIconUrl(region.icon),
              for (final cr in _customRegions)
                cr.name: routeIconUrl(
                  defaultRouteAliases[cr.name.trim().toLowerCase()] ??
                      defaultRouteAliases[cr.name.trim()],
                ),
            };
            _order = _arrange(_order);
            _persist();
          });
        },
      ),
    );
  }

  Future<void> _handleEdit(
    RouteCatalogIndex catalog, [
    CustomRoute? route,
  ]) async {
    await showExtend(
      context,
      builder: (_, type) => _RouteSheet(
        type: type,
        catalog: catalog,
        route: route,
        presets: [
          for (final name in _order)
            if (_groupNames.contains(name))
              (
                name: name,
                icon: _icons[name],
                enabled: _options[name] ?? true,
                removed: false,
              ),
          for (final name in _presets)
            if (_removed.contains(name))
              (name: name, icon: _icons[name], enabled: false, removed: true),
        ],
        routes: [
          for (final item in _routes)
            if (item.id != route?.id) item,
        ],
        reserved: {
          ...catalog.catalog.reserved,
          ..._groupNames,
          for (final item in _routes)
            if (item.id != route?.id) item.name,
        },
        targets: [
          for (final target in catalog.catalog.targets)
            if (_regions.contains(target) ||
                !catalog.catalog.regions.any((item) => item.name == target))
              target,
          for (final cr in _customRegions)
            if (_regions.contains(cr.name)) cr.name,
        ],
        onSave: (value) =>
            route == null ? _handleAdded(value) : _handleUpdated(route, value),
        onApply: route == null ? _handleApplied : null,
        onReset: route == null ? _handleReset : null,
        onDelete: route == null ? null : () => _handleDeleted(route),
      ),
    );
  }

  Widget _buildItem(
    BuildContext context,
    RouteCatalogIndex catalog,
    Map<String, CustomRoute> routes,
    String name,
    int index,
  ) {
    final route = routes[name];
    final tile = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: _RouteIcon(
        url: route == null
            ? _icons[name] ?? _regionIcons[name]
            : catalog.iconUrlOf(route),
      ),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: route == null || route.sets.isEmpty
          ? null
          : Text(
              {
                for (final key in route.sets)
                  catalog.sets[key]?.label ??
                      CustomRuleSet.parse(key)?.name ??
                      key.split(':').last,
              }.join('、'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.bodySmall?.toLight,
            ),
      trailing: _sorting
          ? ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: AppIcon(
                  Icons.drag_handle,
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : Switch(
              value: route?.enabled ?? _options[name] ?? true,
              onChanged: (value) => route == null
                  ? _change(() => _options[name] = value)
                  : _handleUpdated(route, route.copyWith(enabled: value)),
            ),
      onTap: _sorting || route == null
          ? null
          : () => _handleEdit(catalog, route),
    );
    return Padding(
      key: ValueKey(name),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: CommonCard(
        type: CommonCardType.filled,
        child: _sorting
            ? ReorderableDelayedDragStartListener(index: index, child: tile)
            : tile,
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final catalog = _catalog;
    if (catalog == null) {
      return const Center(
        child: SyncedLoading(size: 40, child: CircularProgressIndicator()),
      );
    }
    final routes = {for (final route in _routes) route.name: route};
    final hidden = {..._regions, ..._rateGroups, managedOtherRegionGroup};
    final items = _sorting
        ? _order
        : [
            for (final name in _order)
              if (!hidden.contains(name)) name,
          ];
    final regions = catalog.catalog.regions;
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      proxyDecorator: proxyDecorator,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      header: _sorting
          ? Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Text(
                appLocalizations.groupOrderTip,
                style: context.textTheme.labelSmall?.toLight,
              ),
            )
          : null,
      footer: _sorting
          ? null
          : Column(
              children: [
                if (regions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: CommonCard(
                      type: CommonCardType.filled,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
                        leading: const AppIcon(Icons.public),
                        title: Text(appLocalizations.regionGroups),
                        subtitle: _regions.isEmpty
                            ? null
                            : Text(
                                _regions.join('、'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.bodySmall?.toLight,
                              ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${_regions.length}',
                              style: context.textTheme.labelLarge?.toLight,
                            ),
                            const AppIcon(Icons.chevron_right),
                          ],
                        ),
                        onTap: () => _handleOpenRegions(catalog.catalog),
                      ),
                    ),
                  ),
                if (_others.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: CommonCard(
                      type: CommonCardType.filled,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
                        leading: const AppIcon(Icons.settings_outlined),
                        title: Text(appLocalizations.scriptOtherOptions),
                        trailing: const AppIcon(Icons.chevron_right),
                        onTap: _handleOpenOtherOptions,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: CommonCard(
                    type: CommonCardType.filled,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      leading: const AppIcon(Icons.file_upload_outlined),
                      title: const Text('导入配置模板 / Import template'),
                      trailing: const AppIcon(Icons.chevron_right),
                      onTap: () => _handleImportTemplate(catalog.catalog),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: CommonCard(
                    type: CommonCardType.filled,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      leading: const AppIcon(Icons.file_download_outlined),
                      title: const Text('导出配置模板 / Export template'),
                      trailing: const AppIcon(Icons.chevron_right),
                      onTap: _handleExportTemplate,
                    ),
                  ),
                ),
              ],
            ),
      itemCount: items.length,
      onReorderItem: (oldIndex, newIndex) => _change(() {
        final order = List.of(_order);
        order.insert(newIndex, order.removeAt(oldIndex));
        _order = order;
        _reordered = true;
      }),
      itemBuilder: (context, index) =>
          _buildItem(context, catalog, routes, items[index], index),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = _catalog;
    return CommonPopScope(
      onPop: _confirmDiscard,
      child: AdaptiveSheetScaffold(
        type: widget.type,
        title: appLocalizations.builtInManagedMode,
        actions: _sorting
            ? [
                IconButton(
                  onPressed: () => setState(() => _sorting = false),
                  icon: const AppIcon(Icons.check),
                  tooltip: appLocalizations.confirm,
                ),
              ]
            : [
                if (_dirty)
                  IconButton(
                    onPressed: _handleSave,
                    icon: const AppIcon(Icons.save),
                    tooltip: appLocalizations.save,
                  ),
                IconButton(
                  onPressed: catalog == null
                      ? null
                      : () => _handleEdit(catalog),
                  icon: const AppIcon(Icons.add),
                  tooltip: appLocalizations.addRoute,
                ),
                IconButton(
                  onPressed: catalog == null
                      ? null
                      : () => setState(() => _sorting = true),
                  icon: const AppIcon(Icons.swap_vert),
                  tooltip: appLocalizations.ruleSort,
                ),
              ],
        body: FadeBox(alignment: Alignment.center, child: _buildBody(context)),
      ),
    );
  }
}
