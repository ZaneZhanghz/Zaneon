import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/common.dart';
import 'package:bett_box/models/profile.dart';
import 'package:bett_box/models/widget.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/views/proxies/list.dart';
import 'package:bett_box/views/proxies/providers.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profiles/managed_options.dart' show showManagedOptions;
import '../profiles/script_options.dart'
    show showGroupSwitchOptions, showScriptCustomOptions;
import 'advanced_settings.dart';
import 'delay_stability.dart';
import 'setting.dart';
import 'tab.dart';

class ProxiesView extends ConsumerStatefulWidget {
  const ProxiesView({super.key});

  @override
  ConsumerState<ProxiesView> createState() => _ProxiesViewState();
}

class _ProxiesViewState extends ConsumerState<ProxiesView> {
  final GlobalKey<ProxiesTabViewState> _proxiesTabKey = GlobalKey();
  final GlobalKey<ProxiesListViewState> _proxiesListKey = GlobalKey();
  final TextEditingController _searchController = TextEditingController();
  bool _hasProviders = false;
  bool _isTab = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Inline group/node search box, bound to the same [queryProvider]
  /// the app-bar search writes, so both stay in sync.
  Widget _buildSearchBox(BuildContext context) {
    final query = ref.watch(queryProvider);
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: TextField(
        controller: _searchController,
        onChanged: _onSearch,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: appLocalizations.search,
          prefixIcon: const AppIcon(Icons.search, size: 20),
          // 42dp field: prefix/suffix icons default to a 48dp
          // minimum and would push the height back to 48, so both
          // constraints shrink to 42 and the decoration floors at
          // minHeight 42 (a floor, not a fixed height, so large
          // text scales grow instead of clipping).
          constraints: const BoxConstraints(minHeight: 42),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 42,
          ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 42,
          ),
          suffixIcon: query.isEmpty
              ? null
              : IconButton(
                  tooltip: appLocalizations.cancel,
                  onPressed: () => _onSearch(''),
                  // The button itself also defaults to 48dp; keep
                  // its tap target at the field's 42dp.
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 42,
                  ),
                  icon: const AppIcon(Icons.close, size: 18),
                ),
          filled: true,
          fillColor: colorScheme.surfaceContainerLow,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
        ),
      ),
    );
  }

  List<Widget> _buildActions() {
    final (autoStickyHeader, showHiddenItems, hideTimeoutProxies) = ref.watch(
      proxiesStyleSettingProvider.select(
        (state) => (
          state.autoStickyHeader,
          state.showHiddenItems,
          state.hideTimeoutProxies,
        ),
      ),
    );
    final compatible = ref.watch(
      currentProfileScriptProvider.select(
        (script) => script?.compatible ?? false,
      ),
    );
    final managed = ref.watch(
      currentProfileProvider.select((p) => p?.isManaged ?? false),
    );
    final hasScriptCustom = managed || compatible;
    final hasGroupCustom =
        !hasScriptCustom && ref.read(currentProfileIdProvider) != null;
    final hasCustom = hasScriptCustom || hasGroupCustom;
    return [
      if (_isTab)
        IconButton(
          onPressed: () {
            _proxiesTabKey.currentState?.scrollToGroupSelected();
          },
          tooltip: appLocalizations.locate,
          icon: const AppIcon(Icons.adjust, weight: 1),
        ),
      if (hasCustom)
        IconButton(
          onPressed: _handleCustomOptions,
          icon: const AppIcon(Icons.tune),
          tooltip: appLocalizations.custom,
        ),
      CommonPopupBox(
        targetBuilder: (open) {
          return IconButton(
            onPressed: () {
              open(offset: const Offset(0, 20));
            },
            tooltip: appLocalizations.more,
            icon: const AppIcon(Icons.more_vert),
          );
        },
        popup: CommonPopupMenu(
          items: [
            PopupMenuItemData(
              icon: Icons.tune,
              label: appLocalizations.settings,
              onPressed: () {
                showSheet(
                  context: context,
                  props: SheetProps(isScrollControlled: true),
                  builder: (_, type) {
                    return AdaptiveSheetScaffold(
                      type: type,
                      body: const ProxiesSetting(),
                      title: appLocalizations.settings,
                    );
                  },
                );
              },
            ),
            if (_hasProviders)
              PopupMenuItemData(
                icon: Icons.poll_outlined,
                label: appLocalizations.providers,
                onPressed: () {
                  showExtend(
                    context,
                    builder: (_, type) {
                      return ProvidersView(type: type);
                    },
                  );
                },
              ),
            PopupMenuItemData(
              icon: Icons.settings_suggest,
              label: appLocalizations.advancedSettings,
              onPressed: () {
                showExtend(
                  context,
                  builder: (_, type) {
                    return AdaptiveSheetScaffold(
                      type: type,
                      body: const ProxiesAdvancedSettings(),
                      title: appLocalizations.advancedSettings,
                    );
                  },
                );
              },
            ),
            PopupMenuItemData(
              icon: Icons.monitor_heart_outlined,
              label: appLocalizations.historyHealth,
              onPressed: () => showDelayHealth(context),
            ),
            if (!_isTab)
              PopupMenuItemData(
                icon: autoStickyHeader
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
                label: appLocalizations.autoStickyHeader,
                onPressed: () {
                  ref
                      .read(proxiesStyleSettingProvider.notifier)
                      .updateState(
                        (state) =>
                            state.copyWith(autoStickyHeader: !autoStickyHeader),
                      );
                },
              ),
            PopupMenuItemData(
              icon: showHiddenItems
                  ? Icons.check_circle_rounded
                  : Icons.circle_outlined,
              label: appLocalizations.showHiddenItems,
              onPressed: () {
                ref
                    .read(proxiesStyleSettingProvider.notifier)
                    .updateState(
                      (state) =>
                          state.copyWith(showHiddenItems: !showHiddenItems),
                    );
              },
            ),
            PopupMenuItemData(
              icon: hideTimeoutProxies
                  ? Icons.check_circle_rounded
                  : Icons.circle_outlined,
              label: appLocalizations.hideTimeoutProxies,
              onPressed: () {
                ref
                    .read(proxiesStyleSettingProvider.notifier)
                    .updateState(
                      (state) => state.copyWith(
                        hideTimeoutProxies: !hideTimeoutProxies,
                      ),
                    );
                globalState.appController.addSortNum();
              },
            ),
          ],
        ),
      ),
    ];
  }

  Widget? _buildFAB() {
    if (!_isTab || globalState.isAndroidTV) return null;
    return Consumer(
      builder: (_, ref, _) {
        final isMobileView = ref.watch(isMobileViewProvider);
        final currentGroupName = ref.watch(
          proxiesTabControllerStateProvider.select((state) => state.b),
        );
        return Padding(
          padding: EdgeInsets.only(
            bottom: isMobileView
                ? getFloatingBottomBarFABReserveHeight(context)
                : 0,
          ),
          child: DelayTestButton(
            groupName: currentGroupName ?? '',
            onClick: () async {
              await _proxiesTabKey.currentState?.delayTestCurrentGroup();
            },
          ),
        );
      },
    );
  }

  void _collapseAllGroups() {
    _proxiesListKey.currentState?.collapseAll();
  }

  void _onSearch(String value) {
    ref.read(queryProvider.notifier).value = value;
  }

  Future<void> _handleCustomOptions() async {
    final profile = ref.read(currentProfileProvider);
    if (profile?.isManaged ?? false) {
      await showManagedOptions(context);
      return;
    }
    final script = ref.read(currentProfileScriptProvider);
    if (script != null && script.compatible) {
      await showScriptCustomOptions(context, script: script);
      return;
    }
    final profileId = ref.read(currentProfileIdProvider);
    if (profileId != null) {
      await showGroupSwitchOptions(context, profileId: profileId);
    }
  }

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(queryProvider);
    // Keep the inline box in sync when the app-bar search (or the clear
    // button) changes the query; typing here already matches, so this
    // is a no-op for local edits.
    ref.listenManual(queryProvider, (prev, next) {
      if (_searchController.text != next) {
        _searchController.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    });
    ref.listenManual(providersProvider.select((state) => state.isNotEmpty), (
      prev,
      next,
    ) {
      if (prev != next) {
        setState(() {
          _hasProviders = next;
        });
      }
    }, fireImmediately: true);
    ref.listenManual(
      proxiesStyleSettingProvider.select(
        (state) => state.type == ProxiesType.tab,
      ),
      (prev, next) {
        if (prev != next) {
          setState(() {
            _isTab = next;
          });
        }
      },
      fireImmediately: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final (proxiesType, autoStickyHeader) = ref.watch(
      proxiesStyleSettingProvider.select(
        (state) => (state.type, state.autoStickyHeader),
      ),
    );
    final hasGroups = ref.watch(
      groupsProvider.select((state) => state.isNotEmpty),
    );
    final isDirect = ref.watch(
      patchClashConfigProvider.select((state) => state.mode == Mode.direct),
    );
    ref.watch(appSettingProvider.select((state) => state.locale));
    return CommonScaffold(
      floatingActionButton: _buildFAB(),
      actions: _buildActions(),
      title: appLocalizations.proxies,
      scrollEdgeFade: proxiesType == ProxiesType.list && !autoStickyHeader,
      onAppBarDoubleTap: proxiesType == ProxiesType.list
          ? _collapseAllGroups
          : null,
      searchState: AppBarSearchState(onSearch: _onSearch),
      body: switch (hasGroups) {
        false => NullStatus(
          label: appLocalizations.noProxy,
          icon: Icons.cloud_off_outlined,
          description: appLocalizations.noProxyDesc,
          action: FilledButton.tonalIcon(
            onPressed: globalState.appController.toProfiles,
            icon: const AppIcon(Icons.add, size: 18),
            label: Text(appLocalizations.addProfile),
          ),
        ),
        true when isDirect => NullStatus(
          label: appLocalizations.directModeNoProxy,
          icon: Icons.cloud_off_outlined,
        ),
        true => Column(
          children: [
            _buildSearchBox(context),
            Expanded(
              child: switch (proxiesType) {
                ProxiesType.tab => ProxiesTabView(key: _proxiesTabKey),
                ProxiesType.list => ProxiesListView(key: _proxiesListKey),
              },
            ),
          ],
        ),
      },
    );
  }
}
